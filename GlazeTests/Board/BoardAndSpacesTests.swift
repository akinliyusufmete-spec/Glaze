import XCTest
import AppKit
@testable import Glaze

final class BoardStyleTests: XCTestCase {
    func testGuideMarksStartOneSpacingInAndStopBeforeTheEdge() {
        XCTAssertEqual(BoardStyle.marks(length: 100, spacing: 32), [32, 64, 96])
        XCTAssertEqual(BoardStyle.marks(length: 32, spacing: 32), [])
        XCTAssertEqual(BoardStyle.marks(length: 0), [])
        XCTAssertEqual(BoardStyle.marks(length: 100, spacing: 0), [])
    }

    func testOpacityIsClampedSoTheBoardNeverVanishes() {
        XCTAssertEqual(BoardStyle(opacity: 0.0).background.a, 0.3, accuracy: 1e-9)
        XCTAssertEqual(BoardStyle(opacity: 1.0).background.a, 1, accuracy: 1e-9)
        XCTAssertEqual(BoardStyle(opacity: 5).background.a, 1, accuracy: 1e-9)
    }

    func testDarkBoardsGetLightGuides() {
        XCTAssertGreaterThan(BoardStyle(surface: .black).patternColor.r, 0.5)
        XCTAssertLessThan(BoardStyle(surface: .white).patternColor.r, 0.5)
        XCTAssertTrue(BoardSurface.chalkboard.isDark)
        XCTAssertFalse(BoardSurface.cream.isDark)
    }

    func testSurfacesAreOpaqueAndDistinct() {
        let colors = BoardSurface.allCases.map { $0.color }
        XCTAssertTrue(colors.allSatisfy { $0.a == 1 })
        XCTAssertEqual(Set(colors.map { $0.hexString() }).count, colors.count)
    }
}

final class BoardLayerTests: XCTestCase {
    private func render(_ style: BoardStyle) -> (alpha: (Int, Int) -> UInt8, red: (Int, Int) -> UInt8) {
        let layer = BoardLayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 100, height: 100)
        layer.apply(style)
        let ctx = CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        layer.draw(in: ctx)
        // Each closure holds `ctx`, which owns the pixel memory.
        func byte(_ x: Int, _ y: Int, _ channel: Int) -> UInt8 {
            ctx.data!.assumingMemoryBound(to: UInt8.self)[((99 - y) * 100 + x) * 4 + channel]
        }
        return ({ x, y in byte(x, y, 3) }, { x, y in byte(x, y, 0) })
    }

    func testStartsHiddenAndAppliesAndHides() {
        let layer = BoardLayer()
        XCTAssertTrue(layer.isHidden)
        layer.apply(BoardStyle())
        XCTAssertFalse(layer.isHidden)
        layer.apply(nil)
        XCTAssertTrue(layer.isHidden)
    }

    func testPaintsTheSurfaceColor() {
        let board = render(BoardStyle(surface: .white))
        XCTAssertEqual(board.alpha(50, 50), 255)
        XCTAssertEqual(board.red(50, 50), 255)
        let black = render(BoardStyle(surface: .black))
        XCTAssertLessThan(black.red(50, 50), 40)
    }

    func testAGridDrawsLinesAndAPlainBoardDoesNot() {
        let plain = render(BoardStyle(surface: .white, pattern: .none))
        let grid = render(BoardStyle(surface: .white, pattern: .grid))
        XCTAssertEqual(plain.red(10, 32), 255)
        XCTAssertLessThan(grid.red(10, 32), 255, "a horizontal rule at y = 32")
        XCTAssertLessThan(grid.red(32, 10), 255, "a vertical rule at x = 32")
        XCTAssertEqual(grid.red(10, 10), 255, "between the rules")
    }

    func testLinesOnlyRuleHorizontally() {
        let lines = render(BoardStyle(surface: .white, pattern: .lines))
        XCTAssertLessThan(lines.red(10, 32), 255)
        XCTAssertEqual(lines.red(32, 10), 255)
    }

    func testTranslucentBoardLetsTheScreenShowThrough() {
        XCTAssertLessThan(render(BoardStyle(surface: .white, opacity: 0.5)).alpha(50, 50), 200)
    }
}

@MainActor
final class CanvasStoreRegistryTests: XCTestCase {
    private func stroke() -> StrokeElement {
        StrokeElement(points: [.zero, CGPoint(x: 20, y: 20)], color: RGBAColor.black.cgColor, width: 3)
    }

    func testStartsOnTheSharedStore() {
        let registry = CanvasStoreRegistry()
        XCTAssertEqual(registry.activeKey, CanvasStoreRegistry.sharedKey)
        XCTAssertTrue(registry.activeStore === registry.store(for: CanvasStoreRegistry.sharedKey))
    }

    func testEachSpaceHasItsOwnDrawingsAndTheyComeBack() {
        let registry = CanvasStoreRegistry()
        registry.activeStore.perform(AddElement(element: stroke()), on: 1)

        let other = registry.activate(key: 42)
        XCTAssertTrue(other.canvas(for: 1).isEmpty, "a new Space starts empty")
        other.perform(AddElement(element: stroke()), on: 1)
        other.perform(AddElement(element: stroke()), on: 1)

        let back = registry.activate(key: CanvasStoreRegistry.sharedKey)
        XCTAssertEqual(back.canvas(for: 1).elements.count, 1)
        XCTAssertEqual(registry.activate(key: 42).canvas(for: 1).elements.count, 2)
        XCTAssertEqual(registry.storeCount, 2)
    }

    func testUndoHistoryIsPerSpaceToo() {
        let registry = CanvasStoreRegistry()
        registry.activate(key: 7).perform(AddElement(element: stroke()), on: 1)
        XCTAssertFalse(registry.activate(key: 8).canUndo(on: 1))
        XCTAssertTrue(registry.activate(key: 7).canUndo(on: 1))
    }

    func testAskingForAKeyTwiceGivesTheSameStore() {
        let registry = CanvasStoreRegistry()
        XCTAssertTrue(registry.store(for: 5) === registry.store(for: 5))
    }
}

@MainActor
final class SpaceTrackerAndCanvasViewTests: XCTestCase {
    func testSpaceLookupNeverCrashesAndIsNonZeroWhenPresent() {
        if let id = SpaceTracker.currentSpaceID() { XCTAssertNotEqual(id, 0) }
        XCTAssertEqual(SpaceTracker.isSupported, SpaceTracker.currentSpaceID() != nil)
    }

    func testCanvasViewShowsWhicheverStoreItIsGiven() {
        let first = CanvasStore(), second = CanvasStore()
        let stroke = StrokeElement(points: [.zero, CGPoint(x: 9, y: 9)], color: RGBAColor.black.cgColor, width: 2)
        second.perform(AddElement(element: stroke), on: 1)

        let view = CanvasView(frame: NSRect(x: 0, y: 0, width: 200, height: 200), displayID: 1, store: first,
                              registry: ToolRegistry())
        XCTAssertTrue(view.canvas.isEmpty)
        view.store = second
        XCTAssertEqual(view.canvas.elements.count, 1)
        view.store = first
        XCTAssertTrue(view.canvas.isEmpty)
    }

    func testCanvasViewBoardCanBeSetAndCleared() {
        let view = CanvasView(frame: NSRect(x: 0, y: 0, width: 200, height: 200), displayID: 1, store: CanvasStore(),
                              registry: ToolRegistry())
        XCTAssertNil(view.board)
        view.board = BoardStyle(surface: .black, pattern: .dots)
        XCTAssertEqual(view.board?.surface, .black)
        view.board = nil
        XCTAssertNil(view.board)
    }
}

@MainActor
final class BoardPreferencesTests: XCTestCase {
    func testBoardAndSpacePreferencesDefaultAndPersist() {
        let suite = "glaze.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let a = Preferences(defaults: defaults)
        XCTAssertEqual(a.boardSurface, .white)
        XCTAssertEqual(a.boardPattern, .none)
        XCTAssertEqual(a.boardOpacity, 1)
        XCTAssertFalse(a.perSpaceCanvases)

        a.boardSurface = .chalkboard
        a.boardPattern = .grid
        a.boardOpacity = 0.6
        a.perSpaceCanvases = true
        let b = Preferences(defaults: defaults)
        XCTAssertEqual(b.boardSurface, .chalkboard)
        XCTAssertEqual(b.boardPattern, .grid)
        XCTAssertEqual(b.boardOpacity, 0.6, accuracy: 1e-9)
        XCTAssertTrue(b.perSpaceCanvases)
    }

    func testBadSavedBoardValuesAreRepaired() {
        let suite = "glaze.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("neon", forKey: "boardSurface")
        defaults.set(0.0, forKey: "boardOpacity")
        let p = Preferences(defaults: defaults)
        XCTAssertEqual(p.boardSurface, .white)
        XCTAssertEqual(p.boardOpacity, BoardStyle.opacityRange.lowerBound)
    }
}
