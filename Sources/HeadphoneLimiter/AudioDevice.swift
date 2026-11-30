import CoreAudio
import Foundation

func propertyAddress(
    _ selector: AudioObjectPropertySelector,
    scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
    element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain
) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
}

extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    func has(_ address: AudioObjectPropertyAddress) -> Bool {
        var address = address
        return AudioObjectHasProperty(self, &address)
    }

    func read<T>(_ address: AudioObjectPropertyAddress, default value: T) -> T? {
        var address = address
        var value = value
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(self, &address, 0, nil, &size, $0)
        }
        return status == noErr ? value : nil
    }

    func readString(_ address: AudioObjectPropertyAddress) -> String? {
        var address = address
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value)
        guard status == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    @discardableResult
    func write<T>(_ address: AudioObjectPropertyAddress, _ value: T) -> OSStatus {
        var address = address
        var value = value
        return withUnsafePointer(to: &value) {
            AudioObjectSetPropertyData(self, &address, 0, nil, UInt32(MemoryLayout<T>.size), $0)
        }
    }
}

/// Snapshot of an output device and the Core Audio facts needed to match and control it.
struct OutputDevice: Equatable {
    let id: AudioDeviceID
    let name: String
    let uid: String
    let modelUID: String
    let transport: UInt32
    /// Selected output data source (e.g. 'hdpn' for the headphone jack), if the device has one.
    let dataSource: UInt32?

    static func defaultOutput() -> OutputDevice? {
        guard
            let id = AudioObjectID.system.read(
                propertyAddress(kAudioHardwarePropertyDefaultOutputDevice), default: AudioDeviceID(0)),
            id != kAudioObjectUnknown
        else { return nil }

        return OutputDevice(
            id: id,
            name: id.readString(propertyAddress(kAudioObjectPropertyName)) ?? "Unknown",
            uid: id.readString(propertyAddress(kAudioDevicePropertyDeviceUID)) ?? "",
            modelUID: id.readString(propertyAddress(kAudioDevicePropertyModelUID)) ?? "",
            transport: id.read(propertyAddress(kAudioDevicePropertyTransportType), default: UInt32(0)) ?? 0,
            dataSource: id.read(
                propertyAddress(kAudioDevicePropertyDataSource, scope: kAudioObjectPropertyScopeOutput),
                default: UInt32(0))
        )
    }

    var isBluetooth: Bool {
        transport == kAudioDeviceTransportTypeBluetooth || transport == kAudioDeviceTransportTypeBluetoothLE
    }

    /// Output elements that carry the volume control: the main element if it has one, else the channels.
    private var volumeElements: [AudioObjectPropertyElement] {
        if id.has(propertyAddress(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput)) {
            return [kAudioObjectPropertyElementMain]
        }

        return (1...2).filter {
            id.has(propertyAddress(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput, element: $0))
        }
    }

    var hasVolumeControl: Bool { !volumeElements.isEmpty }

    /// Whether the driver reports volume as a dB gain (true for the built-in jack; often false for Bluetooth).
    var reportsDecibels: Bool {
        guard let element = volumeElements.first else { return false }
        guard let range = id.read(
            propertyAddress(kAudioDevicePropertyVolumeRangeDecibels, scope: kAudioObjectPropertyScopeOutput, element: element),
            default: AudioValueRange())
        else { return false }

        return range.mMaximum > range.mMinimum
    }

    var volumeScalar: Float? {
        let values = volumeElements.compactMap {
            id.read(propertyAddress(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput, element: $0), default: Float32(0))
        }
        return values.max()
    }

    var volumeDecibels: Float? {
        let values = volumeElements.compactMap {
            id.read(propertyAddress(kAudioDevicePropertyVolumeDecibels, scope: kAudioObjectPropertyScopeOutput, element: $0), default: Float32(0))
        }
        return values.max()
    }

    var isMuted: Bool {
        id.read(propertyAddress(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput), default: UInt32(0)) == 1
    }

    /// Volume gain in dB. When the driver has no dB scale (typical for Bluetooth), the volume slider is assumed
    /// to follow an audio taper of 40·log10(scalar): 50 % ≈ −12 dB, 25 % ≈ −24 dB.
    var gainDecibels: Double? {
        if reportsDecibels {
            return volumeDecibels.map(Double.init)
        }
        guard let scalar = volumeScalar else { return nil }
        return scalar > 0 ? 40 * log10(Double(scalar)) : -.infinity
    }

    /// Volume slider position (0…1) that corresponds to a gain in dB.
    func volumeScalar(forGain gain: Double) -> Double {
        guard reportsDecibels, let element = volumeElements.first else { return min(1, pow(10, gain / 40)) }

        var value = Float32(gain)
        var address = propertyAddress(
            kAudioDevicePropertyVolumeDecibelsToScalar, scope: kAudioObjectPropertyScopeOutput, element: element)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        return status == noErr ? Double(value) : min(1, pow(10, gain / 40))
    }

    func setGainDecibels(_ gain: Double) {
        if reportsDecibels {
            setVolumeDecibels(Float(gain))
        } else {
            setVolumeScalar(Float(min(1, pow(10, gain / 40))))
        }
    }

    private func setVolumeScalar(_ value: Float) {
        for element in volumeElements {
            id.write(propertyAddress(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput, element: element), Float32(value))
        }
    }

    private func setVolumeDecibels(_ value: Float) {
        for element in volumeElements {
            id.write(propertyAddress(kAudioDevicePropertyVolumeDecibels, scope: kAudioObjectPropertyScopeOutput, element: element), Float32(value))
        }
    }
}

/// Registers a Core Audio property listener on the main queue and removes it on deinit.
final class PropertyListener {
    private let object: AudioObjectID
    private var address: AudioObjectPropertyAddress
    private let block: AudioObjectPropertyListenerBlock

    init(object: AudioObjectID, address: AudioObjectPropertyAddress, handler: @escaping () -> Void) {
        self.object = object
        self.address = address
        self.block = { _, _ in handler() }
        AudioObjectAddPropertyListenerBlock(object, &self.address, .main, block)
    }

    deinit {
        AudioObjectRemovePropertyListenerBlock(object, &address, .main, block)
    }
}
