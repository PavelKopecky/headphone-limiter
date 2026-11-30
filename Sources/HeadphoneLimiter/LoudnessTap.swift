import AudioToolbox
import CoreAudio
import Foundation
import os

/// Measures the A-weighted power of the system output mix through a global Core Audio process tap.
/// The tap only reads audio (it is not in the playback path), so playback latency and quality are untouched.
/// The tapped mix is taken before the device volume is applied, so measurements are in dBFS of the signal.
/// `start`/`stop` run on one serial queue owned by the caller; `drain` only touches the locked accumulator.
final class LoudnessTap: @unchecked Sendable {
    enum StartError: Error {
        case tap(OSStatus), format(OSStatus), aggregate(OSStatus), ioProc(OSStatus), start(OSStatus)
    }

    private struct Accumulator {
        var weightedEnergy = 0.0
        var frames = 0
        var callbacks = 0
        var hasAudio = false
    }

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private let accumulator = OSAllocatedUnfairLock(initialState: Accumulator())
    private let queue = DispatchQueue(label: "HeadphoneLimiter.tap", qos: .userInteractive)

    func start() throws {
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
            throw StartError.format(kAudioHardwareUnsupportedOperationError)
        }

        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Headphone Limiter meter",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true],
            ],
        ]
        status = AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID)
        guard status == noErr else {
            stop()
            throw StartError.aggregate(status)
        }

        let channels = Int(format.mChannelsPerFrame)
        let interleaved = format.mFormatFlags & kAudioFormatFlagIsNonInterleaved == 0
        var filters = (0..<max(channels, 1)).map { _ in AWeightingFilter(sampleRate: format.mSampleRate) }
        let accumulator = accumulator

        status = AudioDeviceCreateIOProcIDWithBlock(&ioProcID, aggregateID, queue) { _, input, _, _, _ in
            let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
            var energy = 0.0
            var frames = 0
            var hasAudio = false

            for (index, buffer) in buffers.enumerated() {
                guard let data = buffer.mData?.assumingMemoryBound(to: Float32.self) else { continue }
                let bufferChannels = Int(buffer.mNumberChannels)
                let samples = Int(buffer.mDataByteSize) / MemoryLayout<Float32>.size
                let firstFilter = interleaved ? 0 : index

                for sample in 0..<samples {
                    if data[sample] != 0 { hasAudio = true }
                    let filter = firstFilter + sample % bufferChannels
                    guard filter < filters.count else { continue }
                    let y = filters[filter].process(Double(data[sample]))
                    energy += y * y
                }
                frames = max(frames, samples / max(bufferChannels, 1))
            }

            let blockEnergy = energy / Double(max(channels, 1))
            let blockFrames = frames
            let blockHasAudio = hasAudio
            accumulator.withLock {
                $0.weightedEnergy += blockEnergy
                $0.frames += blockFrames
                $0.callbacks += 1
                $0.hasAudio = $0.hasAudio || blockHasAudio
            }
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

    /// Mean A-weighted power since the last call (sine-referenced: a full-scale 1 kHz sine reads 0 dBFS),
    /// or nil if no audio arrived; whether any sample was non-zero (a tap without capture permission
    /// delivers exact digital silence); and how many IO callbacks ran.
    func drain() -> (dBFS: Double?, hasAudio: Bool, callbacks: Int) {
        let state = accumulator.withLock { state -> Accumulator in
            defer { state = Accumulator() }
            return state
        }
        guard state.frames > 0 else { return (nil, false, state.callbacks) }

        let meanSquare = state.weightedEnergy / Double(state.frames)
        return (10 * log10(max(meanSquare * 2, 1e-12)), state.hasAudio, state.callbacks)
    }

    func stop() {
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

/// Audio-capture permission as reported by the TCC preflight SPI (read-only; it never changes the setting).
/// macOS has no public query API, and on macOS 27 the preflight was observed to keep answering "not determined"
/// after the user allowed access, so only `.denied` is trusted; otherwise the tap's audio is the evidence.
enum CapturePermission: Equatable {
    case granted, denied, unknown

    static var current: CapturePermission {
        typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int
        guard
            let handle = dlopen("/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW),
            let symbol = dlsym(handle, "TCCAccessPreflight")
        else { return .unknown }

        switch unsafeBitCast(symbol, to: Preflight.self)("kTCCServiceAudioCapture" as CFString, nil) {
        case 0: return .granted
        case 1: return .denied
        default: return .unknown
        }
    }
}
