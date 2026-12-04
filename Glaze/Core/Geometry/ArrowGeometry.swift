import CoreGraphics
import Foundation

/// The parts of an arrow, ready to stroke: the shaft and where each head goes.
struct ArrowLayout {
    /// The shaft, shortened at the head ends so a filled head isn't poked through.
    var shaft: CGPath
    var startTip: CGPoint
    var endTip: CGPoint
    /// Unit vector pointing out of the arrow past the start / the end, i.e. the way a head there points.
    var startDirection: CGVector
    var endDirection: CGVector
}

enum ArrowGeometry {
    /// Head size grows with the line width but never gets too small to read.
    static func headSize(forWidth width: CGFloat) -> CGFloat { max(14, width * 4.5) }

    /// How far to shorten the shaft so it ends inside the head instead of poking out of it.
    static func inset(for head: ArrowHead, size: CGFloat) -> CGFloat {
        switch head {
        case .filled: size * 0.75
        case .dot: size * 0.32
        case .open, .bar: 0
        }
    }

    /// Lays out an arrow from `from` to `to`.
    /// - `bend`: for curved arrows, which way and how far it bows (−1…1; the curve is 25% of the length at 1).
    static func layout(style: ArrowStyle, from: CGPoint, to: CGPoint, bend: CGFloat = 1,
                       startInset: CGFloat = 0, endInset: CGFloat = 0) -> ArrowLayout {
        let dx = to.x - from.x, dy = to.y - from.y
        let length = hypot(dx, dy)
        guard length > 0.001 else {
            return ArrowLayout(shaft: CGMutablePath(), startTip: from, endTip: to,
                               startDirection: CGVector(dx: -1, dy: 0), endDirection: CGVector(dx: 1, dy: 0))
        }
        let startInset = min(startInset, length * 0.4)
        let endInset = min(endInset, length * 0.4)
        let path = CGMutablePath()

        switch style {
        case .straight:
            let d = unit(CGVector(dx: dx, dy: dy))
            let a = move(from, by: d, distance: startInset)
            let b = move(to, by: d, distance: -endInset)
            path.move(to: a)
            path.addLine(to: b)
            return ArrowLayout(shaft: path, startTip: from, endTip: to,
                               startDirection: CGVector(dx: -d.dx, dy: -d.dy), endDirection: d)

        case .curved:
            let mid = CGPoint(x: (from.x + to.x) / 2, y: (from.y + to.y) / 2)
            let normal = CGVector(dx: -dy / length, dy: dx / length)
            let control = CGPoint(x: mid.x + normal.dx * length * 0.25 * bend,
                                  y: mid.y + normal.dy * length * 0.25 * bend)
            let endDir = unit(CGVector(dx: to.x - control.x, dy: to.y - control.y))
            let startDir = unit(CGVector(dx: from.x - control.x, dy: from.y - control.y))
            let a = move(from, by: startDir, distance: -startInset)
            let b = move(to, by: endDir, distance: -endInset)
            path.move(to: a)
            path.addQuadCurve(to: b, control: control)
            return ArrowLayout(shaft: path, startTip: from, endTip: to, startDirection: startDir, endDirection: endDir)

        case .elbow:
            let horizontalFirst = abs(dx) >= abs(dy)
            let corner = horizontalFirst ? CGPoint(x: to.x, y: from.y) : CGPoint(x: from.x, y: to.y)
            guard hypot(corner.x - from.x, corner.y - from.y) > 0.5, hypot(to.x - corner.x, to.y - corner.y) > 0.5 else {
                return layout(style: .straight, from: from, to: to, startInset: startInset, endInset: endInset)
            }
            let endDir = unit(CGVector(dx: to.x - corner.x, dy: to.y - corner.y))
            let startDir = unit(CGVector(dx: from.x - corner.x, dy: from.y - corner.y))
            let a = move(from, by: startDir, distance: -startInset)
            let b = move(to, by: endDir, distance: -endInset)
            path.move(to: a)
            path.addLine(to: corner)
            path.addLine(to: b)
            return ArrowLayout(shaft: path, startTip: from, endTip: to, startDirection: startDir, endDirection: endDir)
        }
    }

    /// A head with its tip at `tip`, pointing along `direction`. `filled` says whether to fill the
    /// path (filled arrowhead, dot) or stroke it (open arrowhead, bar).
    static func headPath(_ head: ArrowHead, tip: CGPoint, direction: CGVector, size: CGFloat)
        -> (path: CGPath, filled: Bool)
    {
        let u = unit(direction)
        let p = CGVector(dx: -u.dy, dy: u.dx)
        let back = CGPoint(x: tip.x - u.dx * size, y: tip.y - u.dy * size)
        let path = CGMutablePath()
        switch head {
        case .filled:
            path.move(to: tip)
            path.addLine(to: CGPoint(x: back.x + p.dx * size * 0.45, y: back.y + p.dy * size * 0.45))
            path.addLine(to: CGPoint(x: back.x - p.dx * size * 0.45, y: back.y - p.dy * size * 0.45))
            path.closeSubpath()
            return (path, true)
        case .open:
            path.move(to: CGPoint(x: back.x + p.dx * size * 0.5, y: back.y + p.dy * size * 0.5))
            path.addLine(to: tip)
            path.addLine(to: CGPoint(x: back.x - p.dx * size * 0.5, y: back.y - p.dy * size * 0.5))
            return (path, false)
        case .dot:
            let r = size * 0.32
            let center = CGPoint(x: tip.x - u.dx * r, y: tip.y - u.dy * r)
            path.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            return (path, true)
        case .bar:
            let half = size * 0.5
            path.move(to: CGPoint(x: tip.x + p.dx * half, y: tip.y + p.dy * half))
            path.addLine(to: CGPoint(x: tip.x - p.dx * half, y: tip.y - p.dy * half))
            return (path, false)
        }
    }

    // MARK: Vector helpers

    static func unit(_ v: CGVector) -> CGVector {
        let length = hypot(v.dx, v.dy)
        return length > 0.000_1 ? CGVector(dx: v.dx / length, dy: v.dy / length) : CGVector(dx: 1, dy: 0)
    }

    private static func move(_ point: CGPoint, by direction: CGVector, distance: CGFloat) -> CGPoint {
        CGPoint(x: point.x + direction.dx * distance, y: point.y + direction.dy * distance)
    }
}
