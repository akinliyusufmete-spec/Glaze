import CoreGraphics
import Foundation

/// A rectangle, ellipse, triangle, star or line on the canvas. Immutable, like every element.
struct ShapeElement: Element {
    let id: UUID
    let kind: ShapeKind
    /// The bounding box (all kinds except `.line`).
    let rect: CGRect
    /// The endpoints (`.line` only).
    let start: CGPoint
    let end: CGPoint
    let color: CGColor
    /// Interior color; `nil` leaves the shape hollow. Lines are never filled.
    let fill: CGColor?
    let width: CGFloat
    let rounded: Bool

    var transform: CGAffineTransform { .identity }

    init(id: UUID = UUID(), kind: ShapeKind, rect: CGRect = .zero, start: CGPoint = .zero, end: CGPoint = .zero,
         color: CGColor, fill: CGColor? = nil, width: CGFloat, rounded: Bool = false) {
        self.id = id
        self.kind = kind
        self.rect = rect
        self.start = start
        self.end = end
        self.color = color
        self.fill = kind == .line ? nil : fill
        self.width = width
        self.rounded = rounded
    }

    static func == (lhs: ShapeElement, rhs: ShapeElement) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var path: CGPath {
        if kind == .line {
            let p = CGMutablePath()
            p.move(to: start)
            p.addLine(to: end)
            return p
        }
        return ShapeGeometry.path(for: kind, in: rect, rounded: rounded)
    }

    /// Big enough to be worth keeping (a click without a drag shouldn't leave a speck).
    var isSignificant: Bool {
        kind == .line ? hypot(end.x - start.x, end.y - start.y) >= 3 : max(rect.width, rect.height) >= 3
    }

    var bounds: CGRect {
        let box = kind == .line ? CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
                                         width: abs(end.x - start.x), height: abs(end.y - start.y)) : rect
        return box.insetBy(dx: -(width / 2 + 2), dy: -(width / 2 + 2))
    }

    func draw(in context: CGContext) {
        let path = self.path
        context.saveGState()
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        if let fill {
            context.addPath(path)
            context.setFillColor(fill)
            context.fillPath()
        }
        context.addPath(path)
        context.setStrokeColor(color)
        context.strokePath()
        context.restoreGState()
    }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        let path = self.path
        if fill != nil, path.contains(point) { return true }
        return path.copy(strokingWithWidth: width + tolerance * 2, lineCap: .round, lineJoin: .round, miterLimit: 10)
            .contains(point)
    }
}
