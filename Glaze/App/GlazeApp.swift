import SwiftUI

@main
struct GlazeApp: App {
    @State private var environment = AppEnvironment()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(environment: environment)
        } label: {
            Image(systemName: environment.modeController.mode.capturesInput ? "pencil.tip" : "cursorarrow")
        }
    }
}

private struct MenuContent: View {
    @Bindable var environment: AppEnvironment

    private var mode: AppMode { environment.modeController.mode }

    var body: some View {
        Text("Mode: \(mode.displayName)")
        Button(mode.capturesInput ? "Switch to Pointer" : "Switch to Draw") {
            environment.modeController.toggle()
        }
        Divider()
        Toggle("Show Mode HUD", isOn: Bindable(environment.preferences).showModeHUD)
        Button(menuTitle("Show or Hide Toolbar", "toggleToolbar")) { environment.toggleToolbar() }
        Button(menuTitle("Laser Pointer", "toggleLaser")) { environment.toggleLaser() }
        Button(menuTitle(environment.whiteboardOn ? "Remove Whiteboard" : "Whiteboard", "toggleWhiteboard")) { environment.toggleWhiteboard() }
        Button(menuTitle("Notepad", "toggleNotepad")) { environment.toggleNotepad() }
        Button(menuTitle("Color Panel", "toggleColorPanel")) { environment.toggleColorPanel() }
        Button("Pick Color from Screen") { environment.pickColorFromScreen() }
        Button("Brush Smaller") { environment.stepBrushSize(up: false) }
        Button("Brush Larger") { environment.stepBrushSize(up: true) }
        Divider()
        Button("Undo") { environment.undo() }
        Button("Redo") { environment.redo() }
        Button("Clear This Display") { environment.clearCurrentDisplay() }
        Button("Clear All Displays") { environment.clearAllDisplays() }
        Divider()
        updateItems
        Divider()
        Button("Welcome Guide…") { environment.showWelcome() }
        Button("Copy Diagnostics") { environment.copyDiagnostics() }
        Button("Settings…") { environment.openSettings() }
            .keyboardShortcut(",")
        Button("Quit Glaze") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    @ViewBuilder private var updateItems: some View {
        let checker = environment.updateChecker
        Text("Glaze \(checker.currentVersion.description)")
        switch checker.state {
        case let .available(release):
            Button("Download Glaze \(release.version.description)…") {
                NSWorkspace.shared.open(release.downloadURL ?? release.pageURL)
            }
            Button("What's New…") { NSWorkspace.shared.open(release.pageURL) }
        case .checking:
            Text("Checking for updates…")
        case .upToDate:
            Text("You're up to date")
        case let .failed(message):
            Text("Update check failed: \(message)")
        case .idle:
            EmptyView()
        }
        Button("Check for Updates…") { Task { await checker.check() } }
        Toggle("Check for Updates Automatically", isOn: Bindable(environment.preferences).automaticUpdateChecks)
        Toggle("Draw Over Full-Screen Games (experimental)", isOn: Binding(
            get: { environment.preferences.drawOverFullScreenGames },
            set: { environment.setDrawOverFullScreenGames($0) }
        ))
    }

    /// A menu title with the action's current keyboard shortcut, e.g. "Notepad (⌥⌘N)".
    private func menuTitle(_ title: String, _ actionID: String) -> String {
        guard let text = ShortcutCatalog.action(actionID)?.shortcutText else { return title }
        return "\(title) (\(text))"
    }
}
