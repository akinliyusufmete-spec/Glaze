import AppKit

/// Arrows: straight, curved or elbow, with an open, filled, dot or bar head and optionally a head
/// at both ends (chosen in Settings → Shapes). Shift snaps to 45°; Option flips which way a
/// curved arrow bows. One arrow is one undo step.
@MainActor
final class ArrowTool: Tool {
    let id: ToolID = .arrow
    private let settings: ToolSettings?

    private var anchor: CGPoint?
    private var arrowID = UUID()
    private var lastBounds: CGRect = .null

    var cursor: NSCursor { .crosshair }

    init(settings: ToolSettings? = nil) {
        self.settings = settings
    }

    func begin(_ point: InputPoint, context: any ToolContext) {
        anchor = point.location
        arrowID = UUID()
        lastBounds = .null
        publish(to: point.location, context: context)
    }

    func move(_ point: InputPoint, context: any ToolContext) {
        guard anchor != nil else { return }
        publish(to: point.location, context: context)
    }

    func end(_ point: InputPoint, context: any ToolContext) {
        guard anchor != nil else { return }
        let element = makeElement(to: point.location)
        reset()
        context.showLive(nil, dirty: nil)
        if let element, element.isSignificant {
            context.perform(AddElement(element: element))
        }
    }

    func cancel(context: any ToolContext) {
        reset()
        context.showLive(nil, dirty: nil)
    }

    func deactivate(context: any ToolContext) { cancel(context: context) }

    func makeElement(to current: CGPoint, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) -> ArrowElement? {
        guard let anchor else { return nil }
        let options = settings?.shapeOptions ?? ShapeOptions()
        let end = modifiers.contains(.shift) ? ShapeGeometry.snapped(from: anchor, to: current) : current
        return ArrowElement(
            id: arrowID, start: anchor, end: end, style: options.arrowStyle, head: options.arrowHead,
            doubleHeaded: options.doubleHeaded, width: settings?.effectiveWidth(for: .arrow) ?? 4,
            color: settings?.strokeColor.cgColor ?? NSColor.systemRed.cgColor,
            bend: modifiers.contains(.option) ? -1 : 1
        )
    }

    private func publish(to current: CGPoint, context: any ToolContext) {
        guard let element = makeElement(to: current) else { return }
        let dirty = element.bounds.union(lastBounds)
        lastBounds = element.bounds
        context.showLive(element, dirty: dirty)
    }

    private func reset() {
        anchor = nil
        lastBounds = .null
    }
}
