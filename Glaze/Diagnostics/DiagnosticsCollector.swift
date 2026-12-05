import AppKit
import KeyboardShortcuts
import OSLog

/// Gathers the live state of the app into a `DiagnosticsReport`.
@MainActor
enum DiagnosticsCollector {
    static var crashReportsFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/DiagnosticReports")
    }

    static func collect(_ env: AppEnvironment, previousSessionEndedUnexpectedly: Bool) -> DiagnosticsReport {
        let info = Bundle.main.infoDictionary ?? [:]
        let prefs = env.preferences
        let settings = env.toolSettings

        var sections: [DiagnosticsReport.Section] = []

        sections.append(.init(title: "App", lines: DiagnosticsReport.lines([
            ("Glaze", "\(info["CFBundleShortVersionString"] as? String ?? "?") (build \(info["CFBundleVersion"] as? String ?? "?"))"),
            ("macOS", ProcessInfo.processInfo.operatingSystemVersionString),
            ("Mac", [sysctl("hw.model"), sysctl("machdep.cpu.brand_string")].compactMap { $0 }.joined(separator: ", ")),
            ("Uptime", String(format: "%.0f s", ProcessInfo.processInfo.systemUptime)),
            ("Previous session ended unexpectedly", previousSessionEndedUnexpectedly ? "yes" : "no"),
            ("Mode", env.modeController.mode.displayName),
            ("Update check", String(describing: env.updateChecker.state)),
        ])))

        sections.append(.init(title: "Displays", lines: NSScreen.screens.enumerated().map { index, screen in
            let size = screen.frame.size
            return "#\(index + 1): \(Int(size.width))×\(Int(size.height)) @\(Int(screen.backingScaleFactor))x"
                + (screen == NSScreen.main ? " (main)" : "")
        }))

        sections.append(.init(title: "Drawings", lines: env.canvasStore.displayIDs.map { id in
            "display \(id): \(env.canvasStore.canvas(for: id).elements.count) elements, "
                + "undo \(env.canvasStore.undoCount(on: id)), redo \(env.canvasStore.redoCount(on: id))"
        }))

        sections.append(.init(title: "Preferences", lines: DiagnosticsReport.lines([
            ("Toolbar placement", prefs.toolbarPlacement.rawValue),
            ("Toolbar reveal", prefs.toolbarReveal.rawValue),
            ("Auto-hide delay", String(prefs.autoHideDelay)),
            ("Animation", "\(prefs.animationStyle.rawValue), \(prefs.animationDuration) s"),
            ("Hints", prefs.hintsEnabled ? "on, \(prefs.hintDelay) s" : "off"),
            ("Mode pill", String(prefs.showModeHUD)),
            ("Draw over full-screen games", String(prefs.drawOverFullScreenGames)),
            ("Automatic update checks", String(prefs.automaticUpdateChecks)),
        ])))

        sections.append(.init(title: "Tools", lines: DiagnosticsReport.lines([
            ("Color slot", String(settings.slots.selectedIndex + 1)),
            ("Recent colors", String(settings.recents.colors.count)),
            ("Laser fade", "\(settings.laserFadeDuration) s"),
            ("Custom sizes", settings.widths.map { "\($0.key.rawValue)=\($0.value)" }.sorted().joined(separator: ", ")),
        ])))

        let changed = ShortcutCatalog.all.filter { KeyboardShortcuts.getShortcut(for: $0.name) != $0.name.defaultShortcut }
        sections.append(.init(title: "Shortcuts changed from default", lines: changed.map {
            "\($0.id): \($0.shortcutText ?? "none")"
        }))

        sections.append(.init(title: "Crash reports", lines: crashReports().map { "\($0.name)  (\($0.date))" }))
        sections.append(.init(title: "Recent log", lines: recentLog().map { DiagnosticsReport.trimmed($0) }))
        return DiagnosticsReport(sections: sections)
    }

    /// Glaze crash report files, newest first.
    static func crashReports(limit: Int = 5) -> [(name: String, date: String)] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: crashReportsFolder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let formatter = ISO8601DateFormatter()
        return files
            .filter { $0.lastPathComponent.hasPrefix("Glaze") }
            .compactMap { url -> (String, Date)? in
                guard let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                else { return nil }
                return (url.lastPathComponent, date)
            }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map { ($0.0, formatter.string(from: $0.1)) }
    }

    /// The last few log lines this process wrote.
    private static func recentLog(limit: Int = 40) -> [String] {
        guard let store = try? OSLogStore(scope: .currentProcessIdentifier) else { return [] }
        let position = store.position(date: Date().addingTimeInterval(-900))
        let entries = (try? store.getEntries(at: position)) ?? AnySequence([])
        return entries.compactMap { ($0 as? OSLogEntryLog)?.composedMessage }.suffix(limit).map { $0 }
    }

    private static func sysctl(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }
}
