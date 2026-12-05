import AppKit
import Observation
import SwiftUI

/// Composition root. The only shared object in the app; everything else is
/// created here and handed its dependencies explicitly.
@MainActor
@Observable
final class AppEnvironment {
    let preferences = Preferences()
    let modeController = ModeController()
    @ObservationIgnored let canvasStore = CanvasStore()
    @ObservationIgnored let toolSettings: ToolSettings
    @ObservationIgnored let toolRegistry: ToolRegistry
    let updateChecker = UpdateChecker(currentVersion: UpdateChecker.bundleVersion())

    @ObservationIgnored private(set) var overlays: OverlayManager?
    @ObservationIgnored private var hud: HUDController?
    @ObservationIgnored private var hotkeys: Hotkeys?
    @ObservationIgnored private var toolbar: ToolbarController?
    @ObservationIgnored private var colorPanel: ColorPanelController?
    @ObservationIgnored private var notepad: NotepadController?
    /// Which window the color panel is currently attached to (it follows that window).
    @ObservationIgnored private var colorPanelAnchor: ColorPanelAnchor = .toolbar
    @ObservationIgnored private var hints: HintCenter?
    @ObservationIgnored private var dock: DockCoordinator?
    @ObservationIgnored private var settingsWindow: SettingsWindowController?
    @ObservationIgnored private var welcomeWindow: SettingsWindowController?
    @ObservationIgnored private let launchTracker = LaunchTracker()
    @ObservationIgnored private var previousSessionEndedUnexpectedly = false
    @ObservationIgnored private var terminateObserver: NSObjectProtocol?
    @ObservationIgnored private var focusRestorer: FocusRestorer?
    @ObservationIgnored private var launchObserver: NSObjectProtocol?
    #if DEBUG
    @ObservationIgnored private var debugCommands: DebugCommands?
    #endif

    private enum ColorPanelAnchor { case toolbar, notepad }

    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    init() {
        let settings = ToolSettings()
        toolSettings = settings
        toolRegistry = ToolRegistry(settings: settings)
        // DECISION: under XCTest the host app stays inert — no overlay windows or
        // global hotkeys — so unit tests don't cover the screen or grab ⌥⌘D.
        guard !Self.isRunningTests else { return }
        launchObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didFinishLaunchingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.start() }
        }
    }

    private func start() {
        guard overlays == nil else { return }
        let overlays = OverlayManager(store: canvasStore, registry: toolRegistry)
        overlays.onEscape = { [weak self] in self?.modeController.exitToPointer() }
        let focusRestorer = FocusRestorer()
        let hud = HUDController(preferences: preferences)
        let hotkeys = Hotkeys(modeController: modeController, environment: self)

        let hints = HintCenter(preferences: preferences)
        hints.dockEdge = { [weak self] in self?.preferences.toolbarPlacement.edge }

        let toolbarState = ToolbarState()
        let colorPanel = ColorPanelController(model: ColorPanelModel(settings: toolSettings),
                                              preferences: preferences, hints: hints)
        let toolbar = ToolbarController(
            entries: ToolbarEntry.defaults,
            actions: makeToolbarActions(),
            state: toolbarState,
            settings: toolSettings,
            preferences: preferences,
            hints: hints
        )
        let handle = EdgeHandleController(preferences: preferences, hints: hints)
        let dock = DockCoordinator(toolbar: toolbar, handle: handle, state: toolbarState, preferences: preferences)
        dock.keepOpenRegions = { [weak self] in
            guard let self, self.colorPanelAnchor == .toolbar, let panel = self.colorPanel, panel.isVisible else { return [] }
            return [panel.frame.insetBy(dx: -10, dy: -10)]
        }
        dock.onToolbarHidden = { [weak self] in
            // The color panel hangs off the toolbar; when the toolbar goes, it goes too.
            if self?.colorPanelAnchor == .toolbar { self?.colorPanel?.hide() }
        }
        colorPanel.onVisibilityChange = { toolbarState.isColorPanelVisible = $0 }
        colorPanel.onKeyStatusChange = { [weak hotkeys] in hotkeys?.setSuspended($0, by: "colorPanel") }
        toolbar.onMove = { [weak self] in
            guard let self, self.colorPanelAnchor == .toolbar,
                  let toolbar = self.toolbar, let panel = self.colorPanel, panel.isVisible else { return }
            panel.place(anchor: toolbar.frame, preferred: self.toolbarSide)
        }

        let notepad = NotepadController(
            model: NotepadModel(storage: NotebookStorage(url: NotebookStorage.defaultURL), registry: toolRegistry),
            settings: toolSettings, preferences: preferences, hints: hints
        )
        notepad.onKeyStatusChange = { [weak hotkeys] in hotkeys?.setSuspended($0, by: "notepad") }
        notepad.onColorRequest = { [weak self] in self?.toggleColorPanel(from: .notepad) }
        notepad.onMove = { [weak self] in
            guard let self, self.colorPanelAnchor == .notepad,
                  let notepad = self.notepad, let panel = self.colorPanel, panel.isVisible else { return }
            panel.place(anchor: notepad.frame, preferred: .right)
        }
        notepad.onVisibilityChange = { [weak self] visible in
            // The color panel hangs off the notepad while it is open; closing the pad closes it.
            if !visible, self?.colorPanelAnchor == .notepad { self?.colorPanel?.hide() }
        }

        // Order matters on exit: overlays go click-through before focus is handed back.
        modeController.attach(overlays)
        modeController.attach(focusRestorer)
        modeController.attach(hotkeys)
        modeController.attach(hud)
        modeController.attach(dock)

        self.overlays = overlays
        self.focusRestorer = focusRestorer
        self.hud = hud
        self.hotkeys = hotkeys
        self.hints = hints
        self.toolbar = toolbar
        self.colorPanel = colorPanel
        self.notepad = notepad
        self.dock = dock
        self.settingsWindow = SettingsWindowController(
            level: { [weak self] in self?.currentLevels.panel ?? .glazePanel },
            content: { [weak self] in
                guard let self else { return AnyView(EmptyView()) }
                return AnyView(SettingsView(
                    preferences: self.preferences, toolSettings: self.toolSettings,
                    resetToolbarPosition: { [weak self] in self?.resetToolbarPosition() },
                    previewAnimation: { [weak self] in self?.dock?.preview() },
                    copyDiagnostics: { [weak self] in self?.copyDiagnostics() },
                    showCrashReports: { [weak self] in self?.showCrashReports() },
                    showWelcome: { [weak self] in self?.showWelcome() }
                ))
            }
        )
        self.welcomeWindow = SettingsWindowController(
            title: "Welcome to Glaze", size: NSSize(width: 480, height: 440),
            level: { [weak self] in self?.currentLevels.panel ?? .glazePanel },
            content: { [weak self] in
                AnyView(WelcomeView(
                    startDrawing: { [weak self] in
                        self?.welcomeWindow?.close()
                        self?.modeController.select(tool: .pen)
                    },
                    openSettings: { [weak self] in self?.openSettings() },
                    close: { [weak self] in self?.welcomeWindow?.close() }
                ))
            }
        )
        preferences.onChange = { [weak self] in self?.preferencesChanged() }
        applyWindowLevels()
        #if DEBUG
        debugCommands = DebugCommands(environment: self)
        #endif
        if preferences.automaticUpdateChecks {
            Task { await updateChecker.checkIfDue() }
        }

        // Launch bookkeeping. The GLAZE-READY line is what the CI smoke test waits for.
        previousSessionEndedUnexpectedly = launchTracker.beginSession()
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.launchTracker.endSession() }
        }
        let info = Bundle.main.infoDictionary ?? [:]
        let ready = "GLAZE-READY version=\(info["CFBundleShortVersionString"] as? String ?? "?")"
            + " build=\(info["CFBundleVersion"] as? String ?? "?") displays=\(NSScreen.screens.count)"
            + " macOS=\(ProcessInfo.processInfo.operatingSystemVersionString)"
            + " previousSessionEndedUnexpectedly=\(previousSessionEndedUnexpectedly) (press ⌥⌘D to draw)"
        NSLog("%@", ready)

        // First launch: show the guide once the app has finished starting.
        if !preferences.hasSeenWelcome {
            preferences.hasSeenWelcome = true
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.showWelcome() }
            }
        }
    }

    // MARK: Help

    func showWelcome() { welcomeWindow?.show() }

    /// Copies a plain-text report of versions, settings and recent log lines to the clipboard.
    func copyDiagnostics() {
        let report = DiagnosticsCollector.collect(self, previousSessionEndedUnexpectedly: previousSessionEndedUnexpectedly)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report.text, forType: .string)
        hints?.flash("Diagnostics copied to the clipboard")
    }

    func showCrashReports() {
        NSWorkspace.shared.open(DiagnosticsCollector.crashReportsFolder)
    }

    // DECISION: undo, redo and clear act on the display under the pointer —
    // that's the drawing the user is looking at, and F10 makes history per display.
    func undo() {
        guard let id = overlays?.displayUnderMouse() else { return }
        canvasStore.undo(on: id)
    }

    func redo() {
        guard let id = overlays?.displayUnderMouse() else { return }
        canvasStore.redo(on: id)
    }

    /// Clears the display under the pointer as one undoable step.
    func clearCurrentDisplay() {
        guard let id = overlays?.displayUnderMouse() else { return }
        clear(id)
    }

    /// Clears every display; each clear is its own undo step on its display.
    func clearAllDisplays() {
        canvasStore.displayIDs.forEach(clear)
    }

    private func clear(_ id: CanvasStore.DisplayID) {
        let canvas = canvasStore.canvas(for: id)
        guard !canvas.isEmpty else { return }
        canvasStore.perform(ClearCanvas(canvas: canvas), on: id)
    }

    // MARK: Brush size, color, toolbar

    var isToolbarVisible: Bool { toolbar?.isVisible ?? false }
    var isColorPanelVisible: Bool { colorPanel?.isVisible ?? false }

    /// `[` / `]`: moves the active brush one rung along `SizeStepper.ladder`.
    // DECISION: sizes are per tool (a wide highlighter shouldn't make the pen wide). The laser has
    // no size, so the keys do nothing while it is selected.
    func stepBrushSize(up: Bool) {
        let tool = modeController.mode.tool ?? modeController.lastTool
        guard let preset = ToolSettings.presetWidth(for: tool) else { return }
        toolSettings.stepWidth(for: tool, presetWidth: preset, up: up)
    }

    /// Keys 1–9 (0-based index here).
    func selectColorSlot(_ index: Int) {
        toolSettings.selectSlot(index)
        colorPanel?.model.syncFromSettings()
    }

    /// Eyedropper (C, the toolbar button's panel, or the menu).
    func pickColorFromScreen() {
        colorPanel?.pickFromScreen()
    }

    func toggleColorPanel() { toggleColorPanel(from: .toolbar) }

    private func toggleColorPanel(from anchor: ColorPanelAnchor) {
        guard let colorPanel else { return }
        // Pressing the same button again closes the panel; the other window's button moves it.
        if colorPanel.isVisible, colorPanelAnchor == anchor { return colorPanel.hide() }
        colorPanelAnchor = anchor
        switch anchor {
        case .toolbar:
            guard let toolbar else { return }
            // The panel hangs off the toolbar, so make sure the toolbar is up first.
            if !toolbar.isVisible { dock?.reveal() }
            colorPanel.show(anchor: toolbar.frame, preferred: toolbarSide)
        case .notepad:
            guard let notepad else { return }
            colorPanel.show(anchor: notepad.frame, preferred: .right)
        }
    }

    /// ⌥⌘N, the toolbar button or the menu. Works in Pointer mode: the notepad never needs Draw mode.
    func toggleNotepad() { notepad?.toggle() }

    var isNotepadVisible: Bool { notepad?.isVisible ?? false }

    /// Experimental toggle: raise every Glaze window above exclusive-full-screen games.
    func setDrawOverFullScreenGames(_ enabled: Bool) {
        preferences.drawOverFullScreenGames = enabled     // `onChange` re-applies the window levels
    }

    private func applyWindowLevels() {
        let levels = currentLevels
        overlays?.setLevel(levels.overlay)
        hud?.setLevel(levels.panel)
        toolbar?.setLevel(levels.panel)
        colorPanel?.setLevel(levels.panel)
        notepad?.setLevel(levels.panel)
        hints?.setLevel(levels.hint)
        settingsWindow?.setLevel(levels.panel)
    }

    /// ⌥⌘T and the menu item. What it does depends on how the toolbar is set to appear.
    func toggleToolbar() { dock?.toggle() }

    /// ⌥⌘L: the laser pointer on, or back to Pointer mode when it is already the active tool.
    func toggleLaser() {
        if modeController.mode.tool == .laser {
            modeController.exitToPointer()
        } else {
            modeController.select(tool: .laser)
        }
    }

    func openSettings() { settingsWindow?.show() }

    func resetToolbarPosition() {
        UserDefaults.standard.removeObject(forKey: "Glaze.toolbarOrigin")
        dock?.reconfigure()
    }

    // MARK: Preferences

    private var currentLevels: WindowLevels {
        WindowLevels(coverFullScreenGames: preferences.drawOverFullScreenGames)
    }

    /// Which side of the toolbar the color panel opens on, from where the toolbar is docked.
    private var toolbarSide: PanelPlacement.Side { DockGeometry.attachedSide(for: preferences.toolbarPlacement) }

    private func preferencesChanged() {
        applyWindowLevels()
        dock?.reconfigure()
    }

    private func makeToolbarActions() -> ToolbarActions {
        ToolbarActions(
            selectTool: { [weak self] id in
                guard let tool = ToolID(rawValue: id) else { return }
                self?.modeController.select(tool: tool)
            },
            perform: { [weak self] id in self?.performToolbarAction(id) },
            toggleColorPanel: { [weak self] in self?.toggleColorPanel() }
        )
    }

    private func performToolbarAction(_ id: String) {
        switch id {
        case ToolbarActionID.undo: undo()
        case ToolbarActionID.redo: redo()
        case ToolbarActionID.clear: clearCurrentDisplay()
        case ToolbarActionID.sizeDown: stepBrushSize(up: false)
        case ToolbarActionID.sizeUp: stepBrushSize(up: true)
        case ToolbarActionID.notepad: toggleNotepad()
        default: break
        }
    }
}
