import XCTest
import AppKit
@testable import Glaze

@MainActor
final class ShapeToolTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""
    private var context: FakeToolContext!
    private var settings: ToolSettings!

    override func setUp() async throws {
        suite = "glaze.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        context = FakeToolContext()
        settings = ToolSettings(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func p(_ x: CGFloat, _ y: CGFloat) -> InputPoint { InputPoint(location: CGPoint(x: x, y: y)) }

    private func rectangleTool() -> ShapeTool { ShapeTool(id: .rectangle, kind: .rectangle, settings: settings) }

    // MARK: Gestures

    func testADragCommitsOneShapeAsOneUndoStep() throws {
        let tool = rectangleTool()
        tool.begin(p(10, 10), context: context)
        tool.move(p(40, 30), context: context)
        tool.end(p(60, 50), context: context)

        XCTAssertEqual(context.performed.count, 1)
        let shape = try XCTUnwrap(context.canvas.elements.first as? ShapeElement)
        XCTAssertEqual(shape.kind, .rectangle)
        XCTAssertGreaterThan(shape.rect.width, 40)
        context.undo()
        XCTAssertTrue(context.canvas.isEmpty)
    }

    func testTheShapeIsShownLiveWhileDraggingThenCleared() {
        let tool = rectangleTool()
        tool.begin(p(10, 10), context: context)
        tool.move(p(50, 50), context: context)
        XCTAssertTrue(context.lastLive is ShapeElement)
        tool.end(p(50, 50), context: context)
        XCTAssertNil(context.lastLive)
    }

    func testAClickWithoutADragLeavesNothing() {
        let tool = rectangleTool()
        tool.begin(p(10, 10), context: context)
        tool.end(p(10.5, 10.5), context: context)
        XCTAssertTrue(context.performed.isEmpty)
    }

    func testCancelCommitsNothing() {
        let tool = rectangleTool()
        tool.begin(p(10, 10), context: context)
        tool.move(p(80, 80), context: context)
        tool.cancel(context: context)
        XCTAssertTrue(context.performed.isEmpty)
        XCTAssertNil(context.lastLive)
        tool.end(p(90, 90), context: context)     // a stray release after cancel does nothing
        XCTAssertTrue(context.performed.isEmpty)
    }

    func testDeactivateDropsAGestureInProgress() {
        let tool = rectangleTool()
        tool.begin(p(0, 0), context: context)
        tool.deactivate(context: context)
        XCTAssertNil(context.lastLive)
    }

    // MARK: Options and modifiers

    func testEveryToolIDMapsToItsShape() {
        XCTAssertEqual(ShapeTool.kind(for: .rectangle), .rectangle)
        XCTAssertEqual(ShapeTool.kind(for: .ellipse), .ellipse)
        XCTAssertEqual(ShapeTool.kind(for: .triangle), .triangle)
        XCTAssertEqual(ShapeTool.kind(for: .star), .star)
        XCTAssertEqual(ShapeTool.kind(for: .line), .line)
        XCTAssertNil(ShapeTool.kind(for: .pen))
        XCTAssertNil(ShapeTool.kind(for: .arrow))
    }

    func testShiftMakesASquareAndOptionDrawsFromTheCentre() throws {
        let tool = rectangleTool()
        tool.begin(p(0, 0), context: context)
        let square = try XCTUnwrap(tool.makeElement(to: CGPoint(x: 30, y: 10), modifiers: [.shift]))
        XCTAssertEqual(square.rect.width, square.rect.height)
        let centred = try XCTUnwrap(tool.makeElement(to: CGPoint(x: 30, y: 10), modifiers: [.option]))
        XCTAssertEqual(centred.rect.midX, 0, accuracy: 1e-9)
        XCTAssertEqual(centred.rect.midY, 0, accuracy: 1e-9)
        tool.cancel(context: context)
    }

    func testShiftSnapsALineToFortyFiveDegrees() throws {
        let tool = ShapeTool(id: .line, kind: .line, settings: settings)
        tool.begin(p(0, 0), context: context)
        let line = try XCTUnwrap(tool.makeElement(to: CGPoint(x: 50, y: 4), modifiers: [.shift]))
        XCTAssertEqual(line.end.y, 0, accuracy: 1e-9)
        tool.cancel(context: context)
    }

    func testFillFollowsTheOptionAndNeverAppliesToLines() throws {
        let tool = rectangleTool()
        tool.begin(p(0, 0), context: context)
        XCTAssertNil(try XCTUnwrap(tool.makeElement(to: CGPoint(x: 40, y: 40), modifiers: [])).fill)
        settings.toggleFill()
        XCTAssertNotNil(try XCTUnwrap(tool.makeElement(to: CGPoint(x: 40, y: 40), modifiers: [])).fill)
        tool.cancel(context: context)

        let line = ShapeTool(id: .line, kind: .line, settings: settings)
        line.begin(p(0, 0), context: context)
        XCTAssertNil(try XCTUnwrap(line.makeElement(to: CGPoint(x: 40, y: 40), modifiers: [])).fill)
        line.cancel(context: context)
    }

    func testRoundedCornersOnlyApplyToRectangles() throws {
        var options = ShapeOptions()
        options.rounded = true
        settings.setShapeOptions(options)

        let rect = rectangleTool()
        rect.begin(p(0, 0), context: context)
        XCTAssertTrue(try XCTUnwrap(rect.makeElement(to: CGPoint(x: 40, y: 40), modifiers: [])).rounded)
        rect.cancel(context: context)

        let ellipse = ShapeTool(id: .ellipse, kind: .ellipse, settings: settings)
        ellipse.begin(p(0, 0), context: context)
        XCTAssertFalse(try XCTUnwrap(ellipse.makeElement(to: CGPoint(x: 40, y: 40), modifiers: [])).rounded)
        ellipse.cancel(context: context)
    }

    func testOutlineWidthComesFromTheSizeSlider() throws {
        settings.setWidth(12, for: .rectangle)
        let tool = rectangleTool()
        tool.begin(p(0, 0), context: context)
        XCTAssertEqual(try XCTUnwrap(tool.makeElement(to: CGPoint(x: 40, y: 40), modifiers: [])).width, 12)
        tool.cancel(context: context)
    }

    func testUsesTheStrokeColorFromTheSettings() throws {
        settings.pickStroke(RGBAColor(hex: "#00FF00")!)
        let tool = rectangleTool()
        tool.begin(p(0, 0), context: context)
        let shape = try XCTUnwrap(tool.makeElement(to: CGPoint(x: 40, y: 40), modifiers: []))
        XCTAssertEqual(RGBAColor(shape.color).hexString(), "#00FF00")
        tool.cancel(context: context)
    }
}

@MainActor
final class ArrowToolTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""
    private var context: FakeToolContext!
    private var settings: ToolSettings!

    override func setUp() async throws {
        suite = "glaze.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        context = FakeToolContext()
        settings = ToolSettings(defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
    }

    private func p(_ x: CGFloat, _ y: CGFloat) -> InputPoint { InputPoint(location: CGPoint(x: x, y: y)) }

    func testADragCommitsOneArrow() throws {
        let tool = ArrowTool(settings: settings)
        tool.begin(p(10, 10), context: context)
        tool.move(p(50, 30), context: context)
        XCTAssertTrue(context.lastLive is ArrowElement)
        tool.end(p(90, 60), context: context)
        XCTAssertEqual(context.performed.count, 1)
        XCTAssertTrue(context.canvas.elements.first is ArrowElement)
        XCTAssertNil(context.lastLive)
    }

    func testTinyDragIsDiscarded() {
        let tool = ArrowTool(settings: settings)
        tool.begin(p(10, 10), context: context)
        tool.end(p(12, 11), context: context)
        XCTAssertTrue(context.performed.isEmpty)
    }

    func testTheArrowFollowsTheShapeOptions() throws {
        var options = ShapeOptions()
        options.arrowStyle = .elbow
        options.arrowHead = .dot
        options.doubleHeaded = true
        settings.setShapeOptions(options)

        let tool = ArrowTool(settings: settings)
        tool.begin(p(0, 0), context: context)
        let arrow = try XCTUnwrap(tool.makeElement(to: CGPoint(x: 80, y: 40), modifiers: []))
        XCTAssertEqual(arrow.style, .elbow)
        XCTAssertEqual(arrow.head, .dot)
        XCTAssertTrue(arrow.doubleHeaded)
        tool.cancel(context: context)
    }

    func testShiftSnapsAndOptionFlipsTheBend() throws {
        let tool = ArrowTool(settings: settings)
        tool.begin(p(0, 0), context: context)
        XCTAssertEqual(try XCTUnwrap(tool.makeElement(to: CGPoint(x: 60, y: 5), modifiers: [.shift])).end.y, 0, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(tool.makeElement(to: CGPoint(x: 60, y: 5), modifiers: [])).bend, 1)
        XCTAssertEqual(try XCTUnwrap(tool.makeElement(to: CGPoint(x: 60, y: 5), modifiers: [.option])).bend, -1)
        tool.cancel(context: context)
    }

    func testRegistryBuildsEveryShapeTool() {
        let registry = ToolRegistry(settings: settings)
        for id in [ToolID.rectangle, .ellipse, .triangle, .star, .line] {
            XCTAssertTrue(registry.isImplemented(id), "\(id)")
            XCTAssertTrue(registry.makeTool(id) is ShapeTool, "\(id)")
            XCTAssertEqual(registry.makeTool(id).id, id)
        }
        XCTAssertTrue(registry.makeTool(.arrow) is ArrowTool)
    }

    func testShapeOptionsPersistAndFillToggles() {
        settings.toggleFill()
        var options = settings.shapeOptions
        options.arrowHead = .bar
        options.arrowStyle = .curved
        settings.setShapeOptions(options)

        let reloaded = ToolSettings(defaults: defaults)
        XCTAssertTrue(reloaded.shapeOptions.filled)
        XCTAssertEqual(reloaded.shapeOptions.arrowHead, .bar)
        XCTAssertEqual(reloaded.shapeOptions.arrowStyle, .curved)
        reloaded.toggleFill()
        XCTAssertFalse(reloaded.shapeOptions.filled)
    }

    func testToolbarOffersEveryShapeAndTheFillButton() {
        let ids = Set(ToolbarEntry.defaults.map(\.id))
        for id in ["rectangle", "ellipse", "triangle", "star", "line", "arrow", ToolbarActionID.fill, ToolbarActionID.whiteboard] {
            XCTAssertTrue(ids.contains(id), id)
        }
    }
}
