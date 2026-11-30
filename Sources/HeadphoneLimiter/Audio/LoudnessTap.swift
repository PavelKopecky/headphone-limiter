import AudioToolbox
import CoreAudio
import Foundation
import os

/// Measures the A-weighted power of the system output mix through a global Core Audio process tap.
/// The tap only reads audio (it is not in the playback path), so playback latency and quality are untouched.
/// The tapped mix is taken before the device volume is applied, so measurements are in dBFS of the signal.
/// `start`/`stop` run on one serial queue owned by the caller; `drain` only touches the shared accumulator.
final class LoudnessTap: @unchecked Sendable {
    enum StartError: LocalizedError {
        case tap(OSStatus), format, aggregate(OSStatus), ioProc(OSStatus), start(OSStatus)

        var errorDescription: String? {
            switch self {
            case .tap(let status): "Audio tap unavailable (\(status))"
            case .format: "Audio tap format unsupported"
            case .aggregate(let status): "Audio tap device unavailable (\(status))"
            case .ioProc(let status), .start(let status): "Audio tap could not start (\(status))"
            }
        }
    }

    /// What the tap measured since the last drain.
    struct Block {
        /// Mean A-weighted power, sine-referenced (a full-scale 1 kHz sine has power 1, i.e. 0 dBFS); 0 if no audio
        /// arrived.
        let power: Double
        /// Whether any sample was non-zero. A tap without capture permission delivers exact digital silence.
        let hasAudio: Bool
    }

    fileprivate struct Accumulator {
        var weightedEnergy = 0.0
        var frames = 0
        var hasAudio = false

        mutating func add(_ other: Accumulator) {
            weightedEnergy += other.weightedEnergy
            frames += other.frames
            hasAudio = hasAudio || other.hasAudio
        }
    }

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var formatListeners: [PropertyListener] = []
    private let shared = OSAllocatedUnfairLock(initialState: Accumulator())

    /// Blocks while the System Audio Recording prompt is open, so it must not run on the main thread.
    /// `onFormatChange` is called on the main thread when the sample rate the filters were designed for may have
    /// changed (for example when AirPods switch to the hands-free profile); the tap must then be recreated.
    func start(onFormatChange: @escaping @MainActor () -> Void) throws {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.name = "Headphone Limiter meter"
        description.isPrivate = true
        description.muteBehavior = .unmuted

        var status = AudioHardwareCreateProcessTap(description, &tapID)
        guard status == noErr else { throw StartError.tap(status) }

        guard let format = tapID.read(propertyAddress(kAudioTapPropertyFormat), default: AudioStreamBasicDescription()),
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32
        else {
            stop()
            throw StartError.format
        }

        let aggregateDescription: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Headphone Limiter meter",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true],
            ],
        ]
        status = AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &aggregateID)
        guard status == noErr else {
            stop()
            throw StartError.aggregate(status)
        }

        // The IO runs at the aggregate's rate, which drift compensation may resample the tap to, so the filters
        // are designed for that rate.
        let sampleRate = aggregateID.read(propertyAddress(kAudioDevicePropertyNominalSampleRate), default: Float64(0))
            .flatMap { $0 > 0 ? $0 : nil } ?? format.mSampleRate
        let meter = Meter(channels: Int(format.mChannelsPerFrame), sampleRate: sampleRate)
        let shared = shared

        // Notifications can arrive without a change, so compare with what the meter was designed for.
        let (tap, aggregate) = (tapID, aggregateID)
        let formatChanged: @MainActor () -> Void = {
            let tapFormat = tap.read(propertyAddress(kAudioTapPropertyFormat), default: AudioStreamBasicDescription())
            let rate = aggregate.read(propertyAddress(kAudioDevicePropertyNominalSampleRate), default: Float64(0))
            let tapChanged = tapFormat.map {
                $0.mSampleRate != format.mSampleRate || $0.mChannelsPerFrame != format.mChannelsPerFrame
            } ?? false
            if tapChanged || rate.map({ $0 != sampleRate }) ?? false { onFormatChange() }
        }
        formatListeners = [
            PropertyListener(object: tapID, address: propertyAddress(kAudioTapPropertyFormat), handler: formatChanged),
            PropertyListener(
                object: aggregateID, address: propertyAddress(kAudioDevicePropertyNominalSampleRate),
                handler: formatChanged),
        ]

        // No dispatch queue: the block runs directly on the HAL's real-time IO thread.
        status = AudioDeviceCreateIOProcIDWithBlock(&ioProcID, aggregateID, nil) { _, input, _, _, _ in
            meter.process(input, handingOffTo: shared)
        }
        guard status == noErr else {
            stop()
            throw StartError.ioProc(status)
        }

        status = AudioDeviceStart(aggregateID, ioProcID)
        guard status == noErr else {
            stop()
            throw StartError.start(status)
        }
    }

    func drain() -> Block {
        let state = shared.withLock { state in
            defer { state = Accumulator() }
            return state
        }
        // A sine's mean square is half its peak squared, so ×2 makes a full-scale sine read 0 dBFS.
        let power = state.frames > 0 ? 2 * state.weightedEnergy / Double(state.frames) : 0
        return Block(power: power, hasAudio: state.hasAudio)
    }

    func stop() {
        formatListeners = []
        if let ioProcID {
            AudioDeviceStop(aggregateID, ioProcID)
            AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
            self.ioProcID = nil
        }
        if aggregateID != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(aggregateID)
            aggregateID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
    }

    deinit { stop() }
}

/// The IO thread's state: one A-weighting filter per channel, and energy not yet handed to `drain`.
/// Only the IO block touches it, and the block never runs concurrently with itself.
private final class Meter: @unchecked Sendable {
    private var filters: [AWeightingFilter]
    private var carry = LoudnessTap.Accumulator()

    init(channels: Int, sampleRate: Double) {
        filters = Array(repeating: AWeightingFilter(sampleRate: sampleRate), count: max(channels, 1))
    }

    /// Real-time safe: no allocation, and the shared accumulator is only taken when it is free. When `drain` holds
    /// it, this block's energy is carried over to the next IO cycle instead of waiting.
    func process(_ input: UnsafePointer<AudioBufferList>, handingOffTo shared: OSAllocatedUnfairLock<LoudnessTap.Accumulator>) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        var energy = 0.0
        var frames = 0
        var hasAudio = false
        var firstChannel = 0

        filters.withUnsafeMutableBufferPointer { filters in
            // Interleaved buffers hold several channels each; non-interleaved ones hold one channel per buffer.
            for buffer in buffers {
                let channels = Int(buffer.mNumberChannels)
                defer { firstChannel += channels }
                let usable = min(channels, filters.count - firstChannel)
                guard usable > 0, let data = buffer.mData?.assumingMemoryBound(to: Float32.self) else { continue }

                let bufferFrames = Int(buffer.mDataByteSize) / (MemoryLayout<Float32>.size * channels)
                for frame in 0..<bufferFrames {
                    let samples = data + frame * channels
                    for channel in 0..<usable {
                        let x = samples[channel]
                        if x != 0 { hasAudio = true }
                        let y = filters[firstChannel + channel].process(Double(x))
                        energy += y * y
                    }
                }
                frames = max(frames, bufferFrames)
            }
        }

        carry.add(.init(weightedEnergy: energy / Double(filters.count), frames: frames, hasAudio: hasAudio))
        let pending = carry
        if shared.withLockIfAvailable({ $0.add(pending) }) != nil {
            carry = LoudnessTap.Accumulator()
        }
    }
}
