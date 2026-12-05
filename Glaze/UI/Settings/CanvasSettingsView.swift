import SwiftUI

struct CanvasSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        Form {
            Section("Whiteboard") {
                Picker("Board", selection: $preferences.boardSurface) {
                    ForEach(BoardSurface.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Guides", selection: $preferences.boardPattern) {
                    ForEach(BoardPattern.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                LabeledSlider(title: "Opacity", value: $preferences.boardOpacity,
                              range: BoardStyle.opacityRange, step: 0.05, unit: "")
                HStack {
                    Text("Shortcut")
                    Spacer()
                    KeyboardShortcutRecorder(name: .toggleWhiteboard)
                }
                Text("Turn the whiteboard on from the toolbar, the menu or the shortcut. It covers the screen while you draw and goes away when you leave Draw mode. Lower the opacity to let the screen show through.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Drawings") {
                Text("Each display has its own drawings and its own undo history.")
                    .foregroundStyle(.secondary)
                Toggle("Keep separate drawings for each Space (desktop)", isOn: $preferences.perSpaceCanvases)
                    .disabled(!SpaceTracker.isSupported)
                Text(SpaceTracker.isSupported
                     ? "Drawings stay with the Space you made them on and come back when you return to it. With several displays, all of them follow the Space of the display that has the menu bar."
                     : "This version of macOS doesn't let Glaze tell Spaces apart, so one set of drawings is used everywhere.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
