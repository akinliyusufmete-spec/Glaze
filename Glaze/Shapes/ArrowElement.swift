import CoreGraphics
import Foundation

/// An arrow from `start` to `end`: a straight, curved or elbow shaft with a head at the end and,
/// optionally, at the start.
struct ArrowElement: Element {
    let id: UUID
    let start: CGPoint
    let end: CGPoint
    let style: ArrowStyle
    let head: ArrowHead
    let doubleHeaded: Bool
    let width: CGFloat
    let color: CGColor
    /// Which way a curved arrow bows: 1 or −1.
    let bend: CGFloat

    private let layout: ArrowLayout
    private let headSize: CGFloat

    var transform: CGAffineTransform { .identity }

    init(id: UUID = UUID(), start: CGPoint, end: CGPoint, style: ArrowStyle = .straight, head: ArrowHead = .filled,
         doubleHeaded: Bool = false, width: CGFloat, color: CGColor, bend: CGFloat = 1) {
        self.id = id
        self.start = start
        self.end = end
        self.style = style
        self.head = head
        self.doubleHeaded = doubleHeaded
        self.width = width
        self.color = color
        self.bend = bend
        let size = ArrowGeometry.headSize(forWidth: width)
        headSize = size
        let inset = ArrowGeometry.inset(for: head, size: size)
        layout = ArrowGeometry.layout(style: style, from: start, to: end, bend: bend,
                                      startInset: doubleHeaded ? inset : 0, endInset: inset)
    }

    static func == (lhs: ArrowElement, rhs: ArrowElement) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var isSignificant: Bool { hypot(end.x - start.x, end.y - start.y) >= 6 }

    var bounds: CGRect {
        let box = layout.shaft.boundingBoxOfPath
            .union(CGRect(origin: start, size: .zero)).union(CGRect(origin: end, size: .zero))
        return box.insetBy(dx: -(headSize + width), dy: -(headSize + width))
    }

    func draw(in context: CGContext) {
        context.saveGState()
        context.setLineWidth(width)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setStrokeColor(color)
        context.setFillColor(color)
        context.addPath(layout.shaft)
        context.strokePath()
        drawHead(at: layout.endTip, direction: layout.endDirection, in: context)
        if doubleHeaded { drawHead(at: layout.startTip, direction: layout.startDirection, in: context) }
        context.restoreGState()
    }

    private func drawHead(at tip: CGPoint, direction: CGVector, in context: CGContext) {
        let (path, filled) = ArrowGeometry.headPath(head, tip: tip, direction: direction, size: headSize)
        context.addPath(path)
        filled ? context.fillPath() : context.strokePath()
    }

    func hitTest(_ point: CGPoint, tolerance: CGFloat) -> Bool {
        if layout.shaft.copy(strokingWithWidth: width + tolerance * 2, lineCap: .round, lineJoin: .round, miterLimit: 10)
            .contains(point) { return true }
        let reach = headSize * 0.6 + tolerance
        return hypot(point.x - end.x, point.y - end.y) <= reach
            || (doubleHeaded && hypot(point.x - start.x, point.y - start.y) <= reach)
    }
}
