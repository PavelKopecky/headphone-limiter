/// What the views can ask of the limiter. Views take a `DisplaySnapshot` plus this interface, so they can be
/// rendered from fixtures without the audio engine.
@MainActor
protocol LimiterActions: AnyObject {
    func setEnabled(_ enabled: Bool)
    /// Changes and persists the current profile's limit.
    func setLimit(_ limit: Int)
    /// Changes and persists the current profile's calibration offset.
    func setOffset(_ offset: Int)
    /// Chooses what the current output is; nil means not headphones.
    func assign(_ profile: HeadphoneProfile?)
    /// Adds or replaces a custom profile; a new one is assigned to the current output.
    func saveCustomProfile(_ profile: HeadphoneProfile)
    func deleteCustomProfile(id: String)
    func setShowMenuBarLevel(_ show: Bool)
    func setOpensAtLogin(_ open: Bool)
    func popoverDidAppear()
    func popoverDidDisappear()
}
