/// What the catalogue knows about an output device.
enum CatalogMatch {
    /// A Bluetooth product ID names exactly one model: applied without asking.
    case identified(HeadphoneProfile)
    /// A likely model, offered as a one-click choice.
    case suggested(HeadphoneProfile)
    case none
}

extension HeadphoneProfile {
    /// Matches an output against `profiles`: by Apple Bluetooth product ID first, then by device name. Among several
    /// candidates the most specific name pattern wins, then the newest model.
    static func match(productID: Int?, deviceName: String, in profiles: [HeadphoneProfile]) -> CatalogMatch {
        if let productID {
            let models = profiles.filter { $0.productIDs.contains(productID) }
            if models.count == 1 { return .identified(models[0]) }
            if let newest = models.max(by: { $0.releaseOrder < $1.releaseOrder }) { return .suggested(newest) }
        }

        let named = profiles.compactMap { profile -> (profile: HeadphoneProfile, specificity: Int)? in
            let longest = profile.namePatterns.filter { deviceName.localizedCaseInsensitiveContains($0) }.map(\.count).max()
            return longest.map { (profile, $0) }
        }
        let best = named.max { ($0.specificity, $0.profile.releaseOrder) < ($1.specificity, $1.profile.releaseOrder) }
        return best.map { .suggested($0.profile) } ?? .none
    }
}
