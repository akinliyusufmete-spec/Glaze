import QuartzCore

/// Paints the whiteboard: a flat color with optional dots, rules or a grid. It sits below the
/// committed drawings, so strokes are drawn on top of it.
final class BoardLayer: CALayer {
    private var style = BoardStyle()

    override init() {
        super.init()
        isOpaque = false
        isHidden = true
        needsDisplayOnBoundsChange = true
        actions = ["contents": NSNull(), "hidden": NSNull(), "bounds": NSNull(), "position": NSNull(), "frame": NSNull()]
    }

    override init(layer: Any) { super.init(layer: layer) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Shows the board in `style`, or hides it for `nil`.
    func apply(_ style: BoardStyle?) {
        guard let style else {
            isHidden = true
            return
        }
        self.style = style
        isHidden = false
        setNeedsDisplay()
    }

    override func draw(in context: CGContext) {
        let size = bounds.size
        context.setFillColor(style.background.cgColor)
        context.fill(bounds)

        guard style.pattern != .none else { return }
        context.setStrokeColor(style.patternColor.cgColor)
        context.setFillColor(style.patternColor.cgColor)
        context.setLineWidth(1)
        let xs = BoardStyle.marks(length: size.width)
        let ys = BoardStyle.marks(length: size.height)

        switch style.pattern {
        case .none:
            break
        case .dots:
            for x in xs { for y in ys { context.fillEllipse(in: CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)) } }
        case .lines:
            for y in ys { context.move(to: CGPoint(x: 0, y: y)); context.addLine(to: CGPoint(x: size.width, y: y)) }
            context.strokePath()
        case .grid:
            for y in ys { context.move(to: CGPoint(x: 0, y: y)); context.addLine(to: CGPoint(x: size.width, y: y)) }
            for x in xs { context.move(to: CGPoint(x: x, y: 0)); context.addLine(to: CGPoint(x: x, y: size.height)) }
            context.strokePath()
        }
    }
}
