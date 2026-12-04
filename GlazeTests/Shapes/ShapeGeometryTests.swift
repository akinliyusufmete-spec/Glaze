import XCTest
import CoreGraphics
@testable import Glaze

final class ShapeGeometryTests: XCTestCase {
    private func vertexCount(_ path: CGPath) -> Int {
        var count = 0
        path.applyWithBlock { element in
            if element.pointee.type == .moveToPoint || element.pointee.type == .addLineToPoint { count += 1 }
        }
        return count
    }

    // MARK: box

    func testFreeDragNormalisesAnyDirection() {
        XCTAssertEqual(ShapeGeometry.box(anchor: CGPoint(x: 10, y: 10), current: CGPoint(x: 40, y: 5), square: false, fromCenter: false),
                       CGRect(x: 10, y: 5, width: 30, height: 5))
        XCTAssertEqual(ShapeGeometry.box(anchor: CGPoint(x: 40, y: 5), current: CGPoint(x: 10, y: 10), square: false, fromCenter: false),
                       CGRect(x: 10, y: 5, width: 30, height: 5))
    }

    func testSquareUsesTheLongerSideAndFollowsTheDrag() {
        XCTAssertEqual(ShapeGeometry.box(anchor: .zero, current: CGPoint(x: 30, y: -10), square: true, fromCenter: false),
                       CGRect(x: 0, y: -30, width: 30, height: 30))
        XCTAssertEqual(ShapeGeometry.box(anchor: .zero, current: CGPoint(x: -5, y: 20), square: true, fromCenter: false),
                       CGRect(x: -20, y: 0, width: 20, height: 20))
    }

    func testFromCenterGrowsBothWays() {
        XCTAssertEqual(ShapeGeometry.box(anchor: CGPoint(x: 50, y: 50), current: CGPoint(x: 60, y: 45), square: false, fromCenter: true),
                       CGRect(x: 40, y: 45, width: 20, height: 10))
        XCTAssertEqual(ShapeGeometry.box(anchor: .zero, current: CGPoint(x: 10, y: 4), square: true, fromCenter: true),
                       CGRect(x: -10, y: -10, width: 20, height: 20))
    }

    func testNoDragMakesAnEmptyBox() {
        let r = ShapeGeometry.box(anchor: CGPoint(x: 5, y: 5), current: CGPoint(x: 5, y: 5), square: true, fromCenter: false)
        XCTAssertEqual(r.size, .zero)
    }

    // MARK: paths

    func testCornerRadiusIsProportionalAndNeverMoreThanHalfTheShortSide() {
        XCTAssertEqual(ShapeGeometry.cornerRadius(for: CGRect(x: 0, y: 0, width: 100, height: 50)), 9, accuracy: 1e-9)
        XCTAssertEqual(ShapeGeometry.cornerRadius(for: CGRect(x: 0, y: 0, width: 10, height: 10)), 5, accuracy: 1e-9)
        XCTAssertEqual(ShapeGeometry.cornerRadius(for: .zero), 0)
    }

    func testEveryClosedShapeFitsItsBox() {
        let rect = CGRect(x: 10, y: 20, width: 80, height: 60)
        for kind in [ShapeKind.rectangle, .ellipse, .triangle] {
            let box = ShapeGeometry.path(for: kind, in: rect).boundingBoxOfPath
            XCTAssertEqual(box.minX, rect.minX, accuracy: 0.01, "\(kind)")
            XCTAssertEqual(box.maxX, rect.maxX, accuracy: 0.01, "\(kind)")
            XCTAssertEqual(box.minY, rect.minY, accuracy: 0.01, "\(kind)")
            XCTAssertEqual(box.maxY, rect.maxY, accuracy: 0.01, "\(kind)")
        }
        let star = ShapeGeometry.path(for: .star, in: rect).boundingBoxOfPath
        XCTAssertTrue(rect.insetBy(dx: -0.01, dy: -0.01).contains(star))
        XCTAssertEqual(star.maxY, rect.maxY, accuracy: 0.01, "the star points up")
    }

    func testStarHasFivePoints() {
        XCTAssertEqual(vertexCount(ShapeGeometry.path(for: .star, in: CGRect(x: 0, y: 0, width: 100, height: 100))), 10)
        XCTAssertEqual(vertexCount(ShapeGeometry.starPath(in: CGRect(x: 0, y: 0, width: 100, height: 100), points: 6)), 12)
    }

    func testTriangleApexIsAtTheTop() {
        let tri = ShapeGeometry.path(for: .triangle, in: CGRect(x: 0, y: 0, width: 100, height: 80))
        XCTAssertTrue(tri.contains(CGPoint(x: 50, y: 70)))
        XCTAssertFalse(tri.contains(CGPoint(x: 5, y: 70)), "the top corners are cut off")
    }

    func testRoundedRectangleCutsItsCorners() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 60)
        XCTAssertTrue(ShapeGeometry.path(for: .rectangle, in: rect).contains(CGPoint(x: 1, y: 1)))
        XCTAssertFalse(ShapeGeometry.path(for: .rectangle, in: rect, rounded: true).contains(CGPoint(x: 1, y: 1)))
    }

    func testLineHasNoBoxOutline() {
        XCTAssertTrue(ShapeGeometry.path(for: .line, in: CGRect(x: 0, y: 0, width: 10, height: 10)).isEmpty)
    }

    // MARK: snapping

    func testSnapsToTheNearestFortyFiveDegrees() {
        let flat = ShapeGeometry.snapped(from: .zero, to: CGPoint(x: 10, y: 3))
        XCTAssertEqual(flat.y, 0, accuracy: 1e-9)
        XCTAssertEqual(flat.x, hypot(10, 3), accuracy: 1e-9, "length is kept")

        let diagonal = ShapeGeometry.snapped(from: .zero, to: CGPoint(x: 10, y: 9))
        XCTAssertEqual(diagonal.x, diagonal.y, accuracy: 1e-9)

        let up = ShapeGeometry.snapped(from: CGPoint(x: 5, y: 5), to: CGPoint(x: 6, y: 50))
        XCTAssertEqual(up.x, 5, accuracy: 1e-9)
    }

    func testSnappingNothingReturnsTheSamePoint() {
        XCTAssertEqual(ShapeGeometry.snapped(from: CGPoint(x: 3, y: 3), to: CGPoint(x: 3, y: 3)), CGPoint(x: 3, y: 3))
    }
}
