import XCTest
import CoreGraphics
@testable import Glaze

final class ShapeElementTests: XCTestCase {
    private let black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    private let blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    private let rect = CGRect(x: 20, y: 20, width: 60, height: 40)

    /// The element drawn on a 100×100 bitmap. The context is returned (not just its memory) because the
    /// context owns the pixels: they're freed when it goes away.
    private func render(_ element: any Element, size: Int = 100) -> CGContext {
        let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        element.draw(in: ctx)
        return ctx
    }

    private func alpha(_ ctx: CGContext, _ x: Int, _ y: Int) -> UInt8 {
        // CGContext memory is top-down; our y is bottom-up.
        ctx.data!.assumingMemoryBound(to: UInt8.self)[((ctx.height - 1 - y) * ctx.width + x) * 4 + 3]
    }

    func testBoundsCoverTheStrokeWidth() {
        let e = ShapeElement(kind: .rectangle, rect: rect, color: black, width: 10)
        XCTAssertTrue(e.bounds.contains(rect.insetBy(dx: -5, dy: -5)))
    }

    func testEqualityIsByID() {
        let id = UUID()
        XCTAssertEqual(ShapeElement(id: id, kind: .ellipse, rect: rect, color: black, width: 2),
                       ShapeElement(id: id, kind: .rectangle, rect: .zero, color: blue, width: 9))
    }

    func testHollowShapeIsOnlyHitOnItsOutline() {
        let e = ShapeElement(kind: .rectangle, rect: rect, color: black, width: 4)
        XCTAssertTrue(e.hitTest(CGPoint(x: 20, y: 40), tolerance: 2))
        XCTAssertFalse(e.hitTest(CGPoint(x: 50, y: 40), tolerance: 2), "the inside of a hollow shape isn't hit")
    }

    func testFilledShapeIsHitInside() {
        let e = ShapeElement(kind: .rectangle, rect: rect, color: black, fill: blue, width: 4)
        XCTAssertTrue(e.hitTest(CGPoint(x: 50, y: 40), tolerance: 2))
        XCTAssertFalse(e.hitTest(CGPoint(x: 5, y: 5), tolerance: 2))
    }

    func testLineIsHitNearItAndNeverFilled() {
        let e = ShapeElement(kind: .line, start: CGPoint(x: 10, y: 10), end: CGPoint(x: 90, y: 10), color: black, fill: blue, width: 4)
        XCTAssertNil(e.fill)
        XCTAssertTrue(e.hitTest(CGPoint(x: 50, y: 12), tolerance: 2))
        XCTAssertFalse(e.hitTest(CGPoint(x: 50, y: 30), tolerance: 2))
    }

    func testTinyShapesAreNotSignificant() {
        XCTAssertFalse(ShapeElement(kind: .rectangle, rect: CGRect(x: 0, y: 0, width: 1, height: 2), color: black, width: 2).isSignificant)
        XCTAssertTrue(ShapeElement(kind: .rectangle, rect: CGRect(x: 0, y: 0, width: 1, height: 30), color: black, width: 2).isSignificant)
        XCTAssertFalse(ShapeElement(kind: .line, start: .zero, end: CGPoint(x: 1, y: 1), color: black, width: 2).isSignificant)
    }

    func testDrawsTheOutlineAndTheFill() {
        let ctx = render(ShapeElement(kind: .rectangle, rect: rect, color: black, fill: blue, width: 4))
        XCTAssertEqual(alpha(ctx, 50, 40), 255, "filled interior")
        XCTAssertEqual(alpha(ctx, 20, 40), 255, "outline")
        XCTAssertEqual(alpha(ctx, 5, 5), 0, "outside")
    }

    func testHollowShapeLeavesTheInsideClear() {
        let ctx = render(ShapeElement(kind: .ellipse, rect: rect, color: black, width: 3))
        XCTAssertEqual(alpha(ctx, 50, 40), 0)
        XCTAssertGreaterThan(alpha(ctx, 20, 40), 0)
    }
}

final class ArrowElementTests: XCTestCase {
    private let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)

    private func make(style: ArrowStyle = .straight, head: ArrowHead = .filled, double: Bool = false) -> ArrowElement {
        ArrowElement(start: CGPoint(x: 10, y: 50), end: CGPoint(x: 90, y: 50), style: style, head: head,
                     doubleHeaded: double, width: 4, color: red)
    }

    /// The pixels of `element` drawn on a 100×100 bitmap. The context is returned (not just its
    /// memory) so the memory stays alive while the test reads it.
    private func pixels(_ element: ArrowElement) -> CGContext {
        let ctx = CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        element.draw(in: ctx)
        return ctx
    }

    private func alpha(_ ctx: CGContext, _ x: Int, _ y: Int) -> UInt8 {
        ctx.data!.assumingMemoryBound(to: UInt8.self)[((99 - y) * 100 + x) * 4 + 3]
    }

    func testBoundsIncludeBothEndsAndTheHead() {
        let e = make()
        XCTAssertTrue(e.bounds.contains(CGPoint(x: 10, y: 50)))
        XCTAssertTrue(e.bounds.contains(CGPoint(x: 90, y: 50)))
        XCTAssertGreaterThan(e.bounds.height, 20)
    }

    func testHitsTheShaftAndTheHeadButNotEmptySpace() {
        let e = make()
        XCTAssertTrue(e.hitTest(CGPoint(x: 50, y: 51), tolerance: 2))
        XCTAssertTrue(e.hitTest(CGPoint(x: 88, y: 53), tolerance: 2))
        XCTAssertFalse(e.hitTest(CGPoint(x: 50, y: 80), tolerance: 2))
        XCTAssertFalse(e.hitTest(CGPoint(x: 12, y: 53), tolerance: 0), "no head at the start of a single-headed arrow")
        XCTAssertTrue(make(double: true).hitTest(CGPoint(x: 12, y: 53), tolerance: 2))
    }

    func testTinyArrowsAreNotSignificant() {
        XCTAssertFalse(ArrowElement(start: .zero, end: CGPoint(x: 3, y: 0), width: 4, color: red).isSignificant)
        XCTAssertTrue(make().isSignificant)
    }

    func testEqualityIsByID() {
        let id = UUID()
        XCTAssertEqual(ArrowElement(id: id, start: .zero, end: CGPoint(x: 9, y: 9), width: 2, color: red),
                       ArrowElement(id: id, start: CGPoint(x: 5, y: 5), end: CGPoint(x: 50, y: 5), width: 8, color: red))
    }

    func testDrawsTheShaftAndAHeadAtTheEnd() {
        let d = pixels(make())
        XCTAssertEqual(alpha(d, 50, 50), 255, "shaft")
        XCTAssertGreaterThan(alpha(d, 76, 55), 0, "the head is wider than the shaft")
        XCTAssertEqual(alpha(d, 50, 80), 0)
    }

    func testEveryStyleAndHeadDrawsSomething() {
        for style in ArrowStyle.allCases {
            for head in ArrowHead.allCases {
                let e = ArrowElement(start: CGPoint(x: 10, y: 20), end: CGPoint(x: 90, y: 70), style: style, head: head,
                                     width: 4, color: red)
                let d = pixels(e)
                let bytes = d.data!.assumingMemoryBound(to: UInt8.self)
                XCTAssertTrue((0..<(100 * 100)).contains { bytes[$0 * 4 + 3] > 0 }, "\(style) \(head)")
            }
        }
    }

    func testDoubleHeadedArrowDrawsAHeadAtTheStartToo() {
        let single = pixels(make())
        let double = pixels(make(double: true))
        XCTAssertEqual(alpha(single, 24, 54), 0)
        XCTAssertGreaterThan(alpha(double, 24, 54), 0)
    }
}
