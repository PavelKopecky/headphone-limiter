import Foundation
import os

private let log = Logger(subsystem: "local.headphonelimiter", category: "settings")

/// Owns every persisted setting. The keys and value formats predate this type and must stay compatible:
/// `enabled`, `limit.<profile id>`, `offset.<profile id>`, `assignments` (device UID → profile id or "none") and
/// `customProfiles` (JSON). `showMenuBarLevel`, `recentProfiles` and `captureConfirmedRequirement` were added later.
@MainActor
final class Settings {
    /// What the user chose for an output device.
    enum Assignment {
        case profile(id: String)
        case notLimited
    }

    private enum Key {
        static let enabled = "enabled"
        static let showMenuBarLevel = "showMenuBarLevel"
        static let assignments = "assignments"
        static let customProfiles = "customProfiles"
        static let recentProfiles = "recentProfiles"
        static let captureConfirmedRequirement = "captureConfirmedRequirement"
        static func limit(_ id: String) -> String { "limit.\(id)" }
        static func offset(_ id: String) -> String { "offset.\(id)" }
    }

    private static let notLimitedValue = "none"
    /// The recents the dropdown shows, plus the current profile, which it leaves out.
    private static let recentCount = DisplaySnapshot.maxRecentProfiles + 1

    /// The persisted form of a custom profile; the other profile fields are derived from the spec.
    private struct StoredProfile: Codable {
        let id: String
        let name: String
        let spec: HeadphoneSpec
    }

    private let defaults: UserDefaults

    var isEnabled: Bool { didSet { defaults.set(isEnabled, forKey: Key.enabled) } }
    var showMenuBarLevel: Bool { didSet { defaults.set(showMenuBarLevel, forKey: Key.showMenuBarLevel) } }
    /// Profile ids the user chose most recently, newest first.
    private(set) var recentProfileIDs: [String] { didSet { defaults.set(recentProfileIDs, forKey: Key.recentProfiles) } }
    /// Designated requirement of the code that last captured audio, so a later session of code that satisfies the
    /// same requirement knows it is allowed.
    var captureConfirmedRequirement: String? {
        get { defaults.string(forKey: Key.captureConfirmedRequirement) }
        set { defaults.set(newValue, forKey: Key.captureConfirmedRequirement) }
    }
    private(set) var customProfiles: [HeadphoneProfile]
    /// Stored custom profiles this version cannot read, written back unchanged so that no data is lost.
    private var unreadableProfiles: [Any]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Key.enabled: true, Key.showMenuBarLevel: true])
        isEnabled = defaults.bool(forKey: Key.enabled)
        showMenuBarLevel = defaults.bool(forKey: Key.showMenuBarLevel)
        recentProfileIDs = defaults.stringArray(forKey: Key.recentProfiles) ?? []
        (customProfiles, unreadableProfiles) = Self.loadCustomProfiles(from: defaults)
    }

    // MARK: Levels

    /// Maximum level in whole dB; stored as a Double.
    func limit(for profileID: String) -> Int {
        (defaults.object(forKey: Key.limit(profileID)) as? Double).map { Int($0.rounded()) } ?? LimitPolicy.defaultLimit
    }

    /// Writes only this profile's key, and only when the value changed, so the default stays a default.
    func setLimit(_ limit: Int, for profileID: String) {
        guard limit != self.limit(for: profileID) else { return }
        defaults.set(Double(limit), forKey: Key.limit(profileID))
    }

    /// Calibration offset in whole dB; stored as a Double, absent meaning 0.
    func offset(for profileID: String) -> Int {
        Int(defaults.double(forKey: Key.offset(profileID)).rounded())
    }

    func setOffset(_ offset: Int, for profileID: String) {
        guard offset != self.offset(for: profileID) else { return }
        if offset == 0 {
            defaults.removeObject(forKey: Key.offset(profileID))
        } else {
            defaults.set(Double(offset), forKey: Key.offset(profileID))
        }
    }

    // MARK: Assignments

    func assignment(forDevice uid: String) -> Assignment? {
        switch assignments[uid] {
        case nil: nil
        case Self.notLimitedValue: .notLimited
        case let id?: .profile(id: id)
        }
    }

    /// Stores the choice for a device; nil removes it, so the device is matched automatically again.
    func setAssignment(_ assignment: Assignment?, forDevice uid: String) {
        var stored = assignments
        switch assignment {
        case nil: stored[uid] = nil
        case .notLimited: stored[uid] = Self.notLimitedValue
        case .profile(let id): stored[uid] = id
        }
        defaults.set(stored, forKey: Key.assignments)
    }

    private var assignments: [String: String] {
        defaults.dictionary(forKey: Key.assignments) as? [String: String] ?? [:]
    }

    // MARK: Recents

    func noteRecent(_ profileID: String) {
        guard recentProfileIDs.first != profileID else { return }
        recentProfileIDs = Array(([profileID] + recentProfileIDs.filter { $0 != profileID }).prefix(Self.recentCount))
    }

    // MARK: Custom profiles

    /// Adds a custom profile or replaces the one with the same id.
    func saveCustomProfile(_ profile: HeadphoneProfile) {
        if let index = customProfiles.firstIndex(where: { $0.id == profile.id }) {
            customProfiles[index] = profile
        } else {
            customProfiles.append(profile)
        }
        storeCustomProfiles()
    }

    /// Removes a custom profile with everything stored for it.
    func deleteCustomProfile(id: String) {
        customProfiles.removeAll { $0.id == id }
        storeCustomProfiles()
        defaults.removeObject(forKey: Key.limit(id))
        defaults.removeObject(forKey: Key.offset(id))
        defaults.set(assignments.filter { $0.value != id }, forKey: Key.assignments)
        recentProfileIDs.removeAll { $0 == id }
    }

    /// Decodes element by element, so that one unreadable entry does not drop the others.
    private static func loadCustomProfiles(from defaults: UserDefaults) -> ([HeadphoneProfile], [Any]) {
        guard let data = defaults.data(forKey: Key.customProfiles) else { return ([], []) }
        guard let elements = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else {
            log.error("Ignoring unreadable custom profiles")
            return ([], [])
        }

        var profiles: [HeadphoneProfile] = []
        var unreadable: [Any] = []
        for element in elements {
            do {
                let stored = try JSONDecoder().decode(
                    StoredProfile.self, from: JSONSerialization.data(withJSONObject: element))
                profiles.append(try HeadphoneProfile(customID: stored.id, name: stored.name, spec: stored.spec))
            } catch {
                log.error("Keeping an unreadable custom profile: \(String(describing: error), privacy: .public)")
                unreadable.append(element)
            }
        }
        return (profiles, unreadable)
    }

    private func storeCustomProfiles() {
        do {
            let encoder = JSONEncoder()
            let elements = try customProfiles.map {
                try JSONSerialization.jsonObject(
                    with: encoder.encode(StoredProfile(id: $0.id, name: $0.name, spec: $0.spec)))
            }
            defaults.set(try JSONSerialization.data(withJSONObject: elements + unreadableProfiles), forKey: Key.customProfiles)
        } catch {
            log.error("Could not store custom profiles: \(String(describing: error), privacy: .public)")
        }
    }
}
