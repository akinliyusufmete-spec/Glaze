import XCTest
@testable import Glaze

final class LaunchTrackerTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() {
        suite = "glaze.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() { defaults.removePersistentDomain(forName: suite) }

    func testFirstLaunchIsNotACrash() {
        XCTAssertFalse(LaunchTracker(defaults: defaults).beginSession())
    }

    func testCleanExitIsRemembered() {
        let tracker = LaunchTracker(defaults: defaults)
        tracker.beginSession()
        tracker.endSession()
        XCTAssertFalse(LaunchTracker(defaults: defaults).beginSession())
    }

    func testMissingCleanExitIsReportedNextLaunch() {
        LaunchTracker(defaults: defaults).beginSession()                 // ...then the app dies
        XCTAssertTrue(LaunchTracker(defaults: defaults).beginSession())
    }

    func testTheFlagResetsAfterBeingReported() {
        let tracker = LaunchTracker(defaults: defaults)
        tracker.beginSession()
        XCTAssertTrue(tracker.beginSession())
        tracker.endSession()
        XCTAssertFalse(tracker.beginSession())
    }

    func testRecordsWhenTheSessionStarted() {
        let when = Date(timeIntervalSince1970: 12345)
        LaunchTracker(defaults: defaults).beginSession(now: when)
        XCTAssertEqual(defaults.object(forKey: LaunchTracker.startedKey) as? Date, when)
    }
}

final class DiagnosticsReportTests: XCTestCase {
    func testTextHasATitledBlockPerSection() {
        let report = DiagnosticsReport(sections: [
            .init(title: "App", lines: ["Glaze: 1.0"]),
            .init(title: "Displays", lines: ["#1: 2560×1440 @2x"]),
        ])
        XCTAssertEqual(report.text, "== App ==\nGlaze: 1.0\n\n== Displays ==\n#1: 2560×1440 @2x\n")
    }

    func testEmptySectionsAreLeftOut() {
        let report = DiagnosticsReport(sections: [.init(title: "Crash reports", lines: []), .init(title: "App", lines: ["x"])])
        XCTAssertFalse(report.text.contains("Crash reports"))
    }

    func testKeyValueLines() {
        XCTAssertEqual(DiagnosticsReport.lines([("A", "1"), ("B", "2")]), ["A: 1", "B: 2"])
    }

    func testLongOrMultilineLogLinesAreTrimmed() {
        XCTAssertEqual(DiagnosticsReport.trimmed("a\nb"), "a b")
        let long = String(repeating: "x", count: 500)
        XCTAssertEqual(DiagnosticsReport.trimmed(long, limit: 10), String(repeating: "x", count: 10) + "…")
    }
}

@MainActor
final class WelcomeAndPreferencesTests: XCTestCase {
    func testWelcomeIsShownOnlyOnce() {
        let suite = "glaze.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = Preferences(defaults: defaults)
        XCTAssertFalse(first.hasSeenWelcome)
        first.hasSeenWelcome = true
        XCTAssertTrue(Preferences(defaults: defaults).hasSeenWelcome)
    }

    func testTheWelcomeGuideMentionsOnlyRealShortcuts() {
        for id in ["toggleDraw", "toggleLaser", "toggleNotepad"] {
            XCTAssertNotNil(ShortcutCatalog.action(id), id)
        }
    }
}
