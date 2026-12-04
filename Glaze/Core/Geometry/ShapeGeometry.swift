import CoreGraphics
import Foundation

/// Geometry for the shape tools. Pure functions in canvas coordinates (y up).
enum ShapeGeometry {
    /// The box dragged out from `anchor` to `current`.
    /// - `square`: equal sides (Shift), growing in the direction of the drag.
    /// - `fromCenter`: `anchor` is the middle and the drag sets the half-size (Option).
    static func box(anchor: CGPoint, current: CGPoint, square: Bool, fromCenter: Bool) -> CGRect {
        var dx = current.x - anchor.x
        var dy = current.y - anchor.y
        if square {
            let side = max(abs(dx), abs(dy))
            dx = dx < 0 ? -side : side
            dy = dy < 0 ? -side : side
        }
        if fromCenter {
            return CGRect(x: anchor.x - abs(dx), y: anchor.y - abs(dy), width: abs(dx) * 2, height: abs(dy) * 2)
        }
        return CGRect(x: min(anchor.x, anchor.x + dx), y: min(anchor.y, anchor.y + dy), width: abs(dx), height: abs(dy))
    }

    /// Corner radius for a rounded rectangle: proportional, never more than half the short side.
    static func cornerRadius(for rect: CGRect) -> CGFloat {
        let short = min(rect.width, rect.height)
        return min(short / 2, max(6, short * 0.18))
    }

    /// The outline of `kind` inside `rect`. `.line` has no box outline, so it returns an empty path.
    static func path(for kind: ShapeKind, in rect: CGRect, rounded: Bool = false) -> CGPath {
        switch kind {
        case .rectangle:
            guard rounded else { return CGPath(rect: rect, transform: nil) }
            let r = cornerRadius(for: rect)
            return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        case .ellipse:
            return CGPath(ellipseIn: rect, transform: nil)
        case .triangle:
            let path = CGMutablePath()
            path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.closeSubpath()
            return path
        case .star:
            return starPath(in: rect)
        case .line:
            return CGMutablePath()
        }
    }

    /// A five-point star stretched to fill `rect`, point up.
    static func starPath(in rect: CGRect, points: Int = 5, innerRatio: CGFloat = 0.4) -> CGPath {
        let path = CGMutablePath()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let count = points * 2
        for i in 0..<count {
            let angle = Double.pi / 2 + Double(i) * Double.pi / Double(points)
            let radius = i % 2 == 0 ? 1 : innerRatio
            let point = CGPoint(x: center.x + CGFloat(cos(angle)) * radius * rect.width / 2,
                                y: center.y + CGFloat(sin(angle)) * radius * rect.height / 2)
            i == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }

    /// `point` pulled onto the nearest `stepDegrees` direction from `origin`, keeping its distance
    /// (Shift on lines and arrows: horizontal, vertical or 45°).
    static func snapped(from origin: CGPoint, to point: CGPoint, stepDegrees: CGFloat = 45) -> CGPoint {
        let dx = point.x - origin.x, dy = point.y - origin.y
        let length = hypot(dx, dy)
        guard length > 0 else { return point }
        let step = stepDegrees * .pi / 180
        let angle = (atan2(dy, dx) / step).rounded() * step
        return CGPoint(x: origin.x + cos(angle) * length, y: origin.y + sin(angle) * length)
    }
}
