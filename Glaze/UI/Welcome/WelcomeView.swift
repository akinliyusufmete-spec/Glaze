import SwiftUI

/// The first-run guide: where Glaze lives and the few keys that matter.
struct WelcomeView: View {
    var startDrawing: () -> Void = {}
    var openSettings: () -> Void = {}
    var close: () -> Void = {}

    private func key(_ id: String) -> String { ShortcutCatalog.action(id)?.shortcutText ?? "(not set)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Welcome to Glaze").font(.system(size: 22, weight: .bold))
                Text("Draw, point and take notes on top of anything on your screen.")
                    .foregroundStyle(.secondary)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Glaze lives in the menu bar", systemImage: "menubar.rectangle")
                        .font(.headline)
                    Text("Look for the cursor icon at the top right of your screen. There is no window and no Dock icon. "
                         + "On a MacBook with a notch, the icon can hide when the menu bar is crowded.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }

            VStack(alignment: .leading, spacing: 10) {
                row(key("toggleDraw"), "Start or stop drawing", "The toolbar appears; press it again or Esc to go back.")
                row(key("toggleLaser"), "Laser pointer", "A red dot with a trail that fades.")
                row(key("toggleNotepad"), "Notepad", "Type or draw notes; they're saved for you.")
                row("⌘,", "Settings", "Toolbar position, animations and every shortcut.")
            }

            Text("Tip: rest the pointer on any button to see what it does and its shortcut.")
                .font(.callout).foregroundStyle(.secondary)

            Spacer(minLength: 0)

            HStack {
                Button("Settings…", action: openSettings)
                Spacer()
                Button("Got it", action: close)
                Button("Start Drawing", action: startDrawing).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480, height: 440)
    }

    private func row(_ shortcut: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(shortcut)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.12)))
                .frame(minWidth: 70, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}
