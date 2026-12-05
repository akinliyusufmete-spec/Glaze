import Foundation

/// Notices when the previous run of Glaze didn't end cleanly (a crash, a force quit, a power cut).
/// `beginSession` sets a flag at launch; `endSession` clears it when the app quits normally.
/// If the flag is still set next launch, the last session ended unexpectedly.
struct LaunchTracker {
    static let activeKey = "sessionActive"
    static let startedKey = "sessionStarted"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// Marks a new session as running. Returns `true` if the previous session never ended cleanly.
    @discardableResult
    func beginSession(now: Date = Date()) -> Bool {
        let previousEndedUnexpectedly = defaults.bool(forKey: Self.activeKey)
        defaults.set(true, forKey: Self.activeKey)
        defaults.set(now, forKey: Self.startedKey)
        return previousEndedUnexpectedly
    }

    /// Marks the session as ended cleanly. Call when the app quits.
    func endSession() {
        defaults.set(false, forKey: Self.activeKey)
    }
}
