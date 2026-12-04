import AppKit

/// Rectangle, ellipse, triangle, star and line. Drag to size; Shift keeps it square (or snaps a line
/// to 45°); Option draws from the centre. The shape shows live while dragging and is committed with
/// one `AddElement` on release, so a shape is one undo step.
@MainActor
final class ShapeTool: Tool {
    let id: ToolID
    let kind: ShapeKind
    private let settings: ToolSettings?

    private var anchor: CGPoint?
    private var shapeID = UUID()
    private var lastBounds: CGRect = .null

    var cursor: NSCursor { .crosshair }

    init(id: ToolID, kind: ShapeKind, settings: ToolSettings? = nil) {
        self.id = id
        self.kind = kind
        self.settings = settings
    }

    /// The shape a tool id draws, or `nil` for tools that aren't shapes.
    static func kind(for id: ToolID) -> ShapeKind? {
        switch id {
        case .rectangle: .rectangle
        case .ellipse: .ellipse
        case .triangle: .triangle
        case .star: .star
        case .line: .line
        default: nil
        }
    }

    // MARK: Tool

    func begin(_ point: InputPoint, context: any ToolContext) {
        anchor = point.location
        shapeID = UUID()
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

    // MARK: Building

    /// The shape from the anchor to `current`, using the modifier keys held right now.
    // DECISION: modifiers are read from `NSEvent.modifierFlags` (the live keyboard state), because
    // the overlay never becomes the key window and so never receives `flagsChanged` events.
    func makeElement(to current: CGPoint, modifiers: NSEvent.ModifierFlags = NSEvent.modifierFlags) -> ShapeElement? {
        guard let anchor else { return nil }
        let shift = modifiers.contains(.shift)
        let option = modifiers.contains(.option)
        let options = settings?.shapeOptions ?? ShapeOptions()
        let width = settings?.effectiveWidth(for: id) ?? 4
        let color = settings?.strokeColor.cgColor ?? NSColor.systemRed.cgColor

        if kind == .line {
            var end = shift ? ShapeGeometry.snapped(from: anchor, to: current) : current
            var start = anchor
            if option {   // from the centre: the anchor is the middle of the line
                start = CGPoint(x: 2 * anchor.x - end.x, y: 2 * anchor.y - end.y)
                end = shift ? ShapeGeometry.snapped(from: anchor, to: current) : current
            }
            return ShapeElement(id: shapeID, kind: .line, start: start, end: end, color: color, width: width)
        }
        let rect = ShapeGeometry.box(anchor: anchor, current: current, square: shift, fromCenter: option)
        let fill = options.filled ? settings?.fillColor.cgColor ?? NSColor.systemBlue.cgColor : nil
        return ShapeElement(id: shapeID, kind: kind, rect: rect, color: color, fill: fill, width: width,
                            rounded: options.rounded && kind == .rectangle)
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
