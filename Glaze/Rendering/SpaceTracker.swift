import AppKit

/// Tells which Space (desktop) is showing, and when it changes.
///
/// macOS has no public API for a Space's identity. This looks up the long-standing `CGSGetActiveSpace`
/// function at run time (the way many window managers do). If it's missing in some future macOS,
/// `currentSpaceID()` returns `nil` and Glaze falls back to one shared set of drawings.
// DECISION: with "Displays have separate Spaces" and several displays, this follows the Space of the
// display that has the menu bar focus, and all displays switch together.
@MainActor
final class SpaceTracker {
    /// Called with the new Space id after the user switches Spaces.
    var onChange: ((UInt64) -> Void)?
    private var observer: NSObjectProtocol?

    init() {
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // The new Space id is only readable once the switch has settled.
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self, let id = Self.currentSpaceID() else { return }
                    self.onChange?(id)
                }
            }
        }
    }

    static var isSupported: Bool { currentSpaceID() != nil }

    static func currentSpaceID() -> UInt64? {
        typealias MainConnection = @convention(c) () -> Int32
        typealias ActiveSpace = @convention(c) (Int32) -> UInt64
        guard let handle = dlopen(nil, RTLD_NOW),
              let connectionSymbol = dlsym(handle, "CGSMainConnectionID"),
              let spaceSymbol = dlsym(handle, "CGSGetActiveSpace") else { return nil }
        let connection = unsafeBitCast(connectionSymbol, to: MainConnection.self)()
        let space = unsafeBitCast(spaceSymbol, to: ActiveSpace.self)(connection)
        return space == 0 ? nil : space
    }
}
