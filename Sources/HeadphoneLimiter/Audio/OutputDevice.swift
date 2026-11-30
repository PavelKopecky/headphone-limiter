import CoreAudio
import Foundation

/// The default output device, with the Core Audio facts needed to match and control it, read once per device.
/// The methods read or write the live volume state; each is a round trip to coreaudiod.
struct OutputDevice {
    enum Kind: Equatable {
        case headphoneJack, usb, bluetooth
        /// Built-in speakers, HDMI, DisplayPort, AirPlay, Thunderbolt, virtual and aggregate devices, …
        case notHeadphones
    }

    /// How the output volume is read and written.
    struct VolumeControl {
        /// The elements carrying the volume: the main element, or the individual channels when there is none.
        let elements: [AudioObjectPropertyElement]
        /// Whether the driver has a dB scale (true for the built-in jack; often false for Bluetooth).
        let reportsDecibels: Bool
        let isSettable: Bool
    }

    let id: AudioDeviceID
    let name: String
    let uid: String
    let kind: Kind
    /// Apple Bluetooth product ID, when the device reports one.
    let productID: Int?
    let volumeControl: VolumeControl?
    let hasMute: Bool
    /// Whether the device has selectable output data sources (e.g. speakers and headphones on one device).
    let hasDataSource: Bool

    static func defaultOutput() -> OutputDevice? {
        guard
            let id = AudioObjectID.system.read(
                propertyAddress(kAudioHardwarePropertyDefaultOutputDevice), default: AudioDeviceID(0)),
            id != kAudioObjectUnknown
        else { return nil }

        let uid = id.readString(propertyAddress(kAudioDevicePropertyDeviceUID)) ?? ""
        let transport = id.read(propertyAddress(kAudioDevicePropertyTransportType), default: UInt32(0)) ?? 0
        let dataSourceAddress = propertyAddress(kAudioDevicePropertyDataSource, scope: kAudioObjectPropertyScopeOutput)
        let kind = kind(transport: transport, dataSource: id.read(dataSourceAddress, default: UInt32(0)), uid: uid)

        return OutputDevice(
            id: id,
            name: id.readString(propertyAddress(kAudioObjectPropertyName)) ?? "",
            uid: uid,
            kind: kind,
            productID: kind == .bluetooth
                ? id.readString(propertyAddress(kAudioDevicePropertyModelUID)).flatMap(appleProductID(modelUID:))
                : nil,
            volumeControl: volumeControl(of: id),
            hasMute: id.has(propertyAddress(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput)),
            hasDataSource: id.has(dataSourceAddress))
    }

    private static func kind(transport: UInt32, dataSource: UInt32?, uid: String) -> Kind {
        switch transport {
        case kAudioDeviceTransportTypeBuiltIn:
            let headphones = UInt32(0x6864_706E) // 'hdpn'
            return dataSource == headphones || uid.localizedCaseInsensitiveContains("headphone")
                ? .headphoneJack : .notHeadphones
        case kAudioDeviceTransportTypeUSB:
            return .usb
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE:
            return .bluetooth
        default:
            return .notHeadphones
        }
    }

    /// Core Audio documents no format for a Bluetooth device's model UID. It was observed as
    /// "<product ID hex> <vendor ID hex>" (AirPods Pro 2: "2014 4c"). Anything else, or a vendor other than
    /// Apple (0x4C), yields nil, and matching falls back to the device name.
    private static func appleProductID(modelUID: String) -> Int? {
        let parts = modelUID.split(separator: " ")
        guard parts.count == 2,
              let product = Int(parts[0], radix: 16),
              let vendor = Int(parts[1], radix: 16),
              vendor == 0x4C
        else { return nil }
        return product
    }

    private static func volumeControl(of id: AudioDeviceID) -> VolumeControl? {
        func scalarAddress(_ element: AudioObjectPropertyElement) -> AudioObjectPropertyAddress {
            propertyAddress(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput, element: element)
        }

        let elements: [AudioObjectPropertyElement] = id.has(scalarAddress(kAudioObjectPropertyElementMain))
            ? [kAudioObjectPropertyElementMain]
            : [1, 2].filter { id.has(scalarAddress($0)) }
        guard let first = elements.first else { return nil }

        let range = id.read(
            propertyAddress(kAudioDevicePropertyVolumeRangeDecibels, scope: kAudioObjectPropertyScopeOutput, element: first),
            default: AudioValueRange())
        return VolumeControl(
            elements: elements,
            reportsDecibels: range.map { $0.mMaximum > $0.mMinimum } ?? false,
            isSettable: id.isSettable(scalarAddress(first)))
    }

    // MARK: Live state

    /// Volume gain in dB of the loudest element, or nil without a volume control.
    func gainDecibels() -> Double? {
        volumeControl.flatMap { control in control.elements.compactMap { gain(of: $0, control) }.max() }
    }

    /// Volume slider position, 0…1, of the loudest element.
    func volumeScalar() -> Double? {
        volumeControl.flatMap { control in control.elements.compactMap(scalar(of:)).max() }
    }

    func isMuted() -> Bool {
        hasMute && id.read(
            propertyAddress(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput), default: UInt32(0)) == 1
    }

    /// Whether any process is playing through the device. Assumed true when the device does not say.
    func isRunningSomewhere() -> Bool {
        id.read(propertyAddress(kAudioDevicePropertyDeviceIsRunningSomewhere), default: UInt32(0)).map { $0 != 0 } ?? true
    }

    /// Volume slider position (0…1) that corresponds to a gain in dB. Channels of one device share a volume curve.
    func volumeScalar(forGain gain: Double) -> Double {
        guard let control = volumeControl, control.reportsDecibels, let element = control.elements.first else {
            return Taper.scalar(gain: gain)
        }

        var value = Float32(gain)
        var address = propertyAddress(
            kAudioDevicePropertyVolumeDecibelsToScalar, scope: kAudioObjectPropertyScopeOutput, element: element)
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        return status == noErr ? Double(value) : Taper.scalar(gain: gain)
    }

    /// Sets the gain of the loudest element to `target` dB and moves every other element by the same step, so a
    /// balance set between per-channel volumes survives. Returns whether every write succeeded.
    func setGain(_ target: Double) -> Bool {
        guard let control = volumeControl, control.isSettable, let current = gainDecibels() else { return false }

        let step = target - current
        let written = control.elements.map { element in
            guard let gain = gain(of: element, control) else { return false }
            let address = propertyAddress(
                control.reportsDecibels ? kAudioDevicePropertyVolumeDecibels : kAudioDevicePropertyVolumeScalar,
                scope: kAudioObjectPropertyScopeOutput, element: element)
            let value = control.reportsDecibels ? gain + step : Taper.scalar(gain: gain + step)
            return id.write(address, Float32(value)) == noErr
        }
        return !written.contains(false)
    }

    private func gain(of element: AudioObjectPropertyElement, _ control: VolumeControl) -> Double? {
        guard control.reportsDecibels else { return scalar(of: element).map(Taper.gain(scalar:)) }
        return id.read(
            propertyAddress(kAudioDevicePropertyVolumeDecibels, scope: kAudioObjectPropertyScopeOutput, element: element),
            default: Float32(0)
        ).map(Double.init)
    }

    private func scalar(of element: AudioObjectPropertyElement) -> Double? {
        id.read(
            propertyAddress(kAudioDevicePropertyVolumeScalar, scope: kAudioObjectPropertyScopeOutput, element: element),
            default: Float32(0)
        ).map(Double.init)
    }
}

/// When a driver has no dB scale (typical for Bluetooth), the volume slider is assumed to follow an audio taper
/// of 40·log10(scalar): 50 % ≈ −12 dB, 25 % ≈ −24 dB.
private enum Taper {
    static func gain(scalar: Double) -> Double {
        scalar > 0 ? 40 * log10(scalar) : -.infinity
    }

    static func scalar(gain: Double) -> Double {
        min(1, pow(10, gain / 40))
    }
}
