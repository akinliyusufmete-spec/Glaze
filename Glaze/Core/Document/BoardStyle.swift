import CoreGraphics
import Foundation

/// The color of the whiteboard that sits under the drawings.
enum BoardSurface: String, CaseIterable, Identifiable, Sendable {
    case white, cream, black, chalkboard

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var isDark: Bool { self == .black || self == .chalkboard }

    var color: RGBAColor {
        switch self {
        case .white: RGBAColor(r: 1, g: 1, b: 1)
        case .cream: RGBAColor(r: 0.99, g: 0.97, b: 0.90)
        case .black: RGBAColor(r: 0.07, g: 0.07, b: 0.08)
        case .chalkboard: RGBAColor(r: 0.12, g: 0.26, b: 0.21)
        }
    }
}

/// Faint guide marks on the board.
enum BoardPattern: String, CaseIterable, Identifiable, Sendable {
    case none, dots, lines, grid

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct BoardStyle: Equatable, Sendable {
    static let opacityRange: ClosedRange<Double> = 0.3...1
    /// Distance between guide marks, in points.
    static let spacing: CGFloat = 32

    var surface: BoardSurface = .white
    var pattern: BoardPattern = .none
    /// 1 hides the screen completely; lower values let it show through.
    var opacity: Double = 1

    var background: RGBAColor { surface.color.withAlpha(CGFloat(Self.opacityRange.clamp(opacity))) }

    /// Guide marks are dark on a light board and light on a dark one.
    var patternColor: RGBAColor {
        surface.isDark ? RGBAColor(r: 1, g: 1, b: 1, a: 0.20) : RGBAColor(r: 0, g: 0, b: 0, a: 0.14)
    }

    /// Positions of guide lines along an axis of `length`, starting one `spacing` in.
    static func marks(length: CGFloat, spacing: CGFloat = BoardStyle.spacing) -> [CGFloat] {
        guard length > 0, spacing > 0 else { return [] }
        return Array(stride(from: spacing, to: length, by: spacing))
    }
}
