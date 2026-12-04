import XCTest
import CoreGraphics
@testable import Glaze

final class ArrowGeometryTests: XCTestCase {
    func testHeadSizeHasAMinimumAndGrowsWithWidth() {
        XCTAssertEqual(ArrowGeometry.headSize(forWidth: 2), 14)
        XCTAssertEqual(ArrowGeometry.headSize(forWidth: 10), 45)
    }

    func testOnlyFilledAndDotHeadsShortenTheShaft() {
        XCTAssertEqual(ArrowGeometry.inset(for: .filled, size: 20), 15)
        XCTAssertEqual(ArrowGeometry.inset(for: .dot, size: 20), 6.4, accuracy: 1e-9)
        XCTAssertEqual(ArrowGeometry.inset(for: .open, size: 20), 0)
        XCTAssertEqual(ArrowGeometry.inset(for: .bar, size: 20), 0)
    }

    func testStraightArrowPointsAlongItsLength() {
        let l = ArrowGeometry.layout(style: .straight, from: .zero, to: CGPoint(x: 100, y: 0), endInset: 20)
        XCTAssertEqual(l.endDirection.dx, 1, accuracy: 1e-9)
        XCTAssertEqual(l.startDirection.dx, -1, accuracy: 1e-9)
        XCTAssertEqual(l.shaft.boundingBoxOfPath.maxX, 80, accuracy: 1e-9, "the shaft stops short of the head")
        XCTAssertEqual(l.endTip, CGPoint(x: 100, y: 0))
    }

    func testStartInsetShortensTheTailForDoubleHeadedArrows() {
        let l = ArrowGeometry.layout(style: .straight, from: .zero, to: CGPoint(x: 100, y: 0), startInset: 15, endInset: 15)
        XCTAssertEqual(l.shaft.boundingBoxOfPath.minX, 15, accuracy: 1e-9)
        XCTAssertEqual(l.shaft.boundingBoxOfPath.maxX, 85, accuracy: 1e-9)
    }

    func testInsetNeverReversesAShortArrow() {
        let l = ArrowGeometry.layout(style: .straight, from: .zero, to: CGPoint(x: 10, y: 0), startInset: 50, endInset: 50)
        let box = l.shaft.boundingBoxOfPath
        XCTAssertLessThanOrEqual(box.minX, box.maxX)
    }

    func testCurvedArrowBowsToTheChosenSide() {
        // The control point sits 25 off the line; a quadratic curve only reaches half of that.
        let up = ArrowGeometry.layout(style: .curved, from: .zero, to: CGPoint(x: 100, y: 0), bend: 1)
        XCTAssertEqual(up.shaft.boundingBoxOfPath.maxY, 12.5, accuracy: 1e-6)
        let down = ArrowGeometry.layout(style: .curved, from: .zero, to: CGPoint(x: 100, y: 0), bend: -1)
        XCTAssertEqual(down.shaft.boundingBoxOfPath.minY, -12.5, accuracy: 1e-6)
        XCTAssertGreaterThan(up.endDirection.dx, 0)
        XCTAssertLessThan(up.endDirection.dy, 0, "it comes down into the end point")
    }

    func testElbowTurnsOnceAndEntersAlongTheSecondLeg() {
        let wide = ArrowGeometry.layout(style: .elbow, from: .zero, to: CGPoint(x: 100, y: 40))
        XCTAssertEqual(wide.endDirection.dy, 1, accuracy: 1e-9)       // goes along x first, then up
        XCTAssertEqual(wide.startDirection.dx, -1, accuracy: 1e-9)
        let tall = ArrowGeometry.layout(style: .elbow, from: .zero, to: CGPoint(x: 30, y: 100))
        XCTAssertEqual(tall.endDirection.dx, 1, accuracy: 1e-9)       // goes up first, then along x
    }

    func testAxisAlignedElbowIsJustAStraightArrow() {
        let l = ArrowGeometry.layout(style: .elbow, from: .zero, to: CGPoint(x: 100, y: 0))
        XCTAssertEqual(l.endDirection.dx, 1, accuracy: 1e-9)
        XCTAssertEqual(l.shaft.boundingBoxOfPath.height, 0, accuracy: 1e-9)
    }

    func testZeroLengthArrowHasNoShaft() {
        let l = ArrowGeometry.layout(style: .straight, from: CGPoint(x: 5, y: 5), to: CGPoint(x: 5, y: 5))
        XCTAssertTrue(l.shaft.isEmpty)
    }

    func testHeadsFillOrStrokeAsExpected() {
        let tip = CGPoint(x: 100, y: 0), dir = CGVector(dx: 1, dy: 0)
        XCTAssertTrue(ArrowGeometry.headPath(.filled, tip: tip, direction: dir, size: 20).filled)
        XCTAssertFalse(ArrowGeometry.headPath(.open, tip: tip, direction: dir, size: 20).filled)
        XCTAssertTrue(ArrowGeometry.headPath(.dot, tip: tip, direction: dir, size: 20).filled)
        XCTAssertFalse(ArrowGeometry.headPath(.bar, tip: tip, direction: dir, size: 20).filled)
    }

    func testEveryHeadEndsAtTheTipAndStaysBehindIt() {
        let tip = CGPoint(x: 100, y: 0), dir = CGVector(dx: 1, dy: 0)
        for head in ArrowHead.allCases {
            let box = ArrowGeometry.headPath(head, tip: tip, direction: dir, size: 20).path.boundingBoxOfPath
            XCTAssertEqual(box.maxX, 100, accuracy: 0.01, "\(head)")
        }
    }

    func testBarIsPerpendicularToTheArrow() {
        let box = ArrowGeometry.headPath(.bar, tip: CGPoint(x: 100, y: 0), direction: CGVector(dx: 1, dy: 0), size: 20)
            .path.boundingBoxOfPath
        XCTAssertEqual(box.width, 0, accuracy: 1e-9)
        XCTAssertEqual(box.height, 20, accuracy: 1e-9)
    }

    func testHeadsRotateWithTheArrow() {
        let box = ArrowGeometry.headPath(.filled, tip: CGPoint(x: 0, y: 100), direction: CGVector(dx: 0, dy: 1), size: 20)
            .path.boundingBoxOfPath
        XCTAssertEqual(box.maxY, 100, accuracy: 0.01)
        XCTAssertEqual(box.minY, 80, accuracy: 0.01)
    }

    func testUnitOfZeroFallsBackToRight() {
        XCTAssertEqual(ArrowGeometry.unit(.zero), CGVector(dx: 1, dy: 0))
        XCTAssertEqual(ArrowGeometry.unit(CGVector(dx: 0, dy: -4)).dy, -1, accuracy: 1e-9)
    }
}
