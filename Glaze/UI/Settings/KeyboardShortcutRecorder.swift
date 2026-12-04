import KeyboardShortcuts
import SwiftUI

/// A shortcut recorder for one name, so settings tabs that don't import KeyboardShortcuts can show one.
struct KeyboardShortcutRecorder: View {
    let name: KeyboardShortcuts.Name

    var body: some View { KeyboardShortcuts.Recorder(for: name) }
}
