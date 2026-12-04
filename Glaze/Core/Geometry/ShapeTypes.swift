import Foundation

/// The outline shapes the shape tools draw. `line` is a straight segment with no fill.
enum ShapeKind: String, Codable, CaseIterable, Sendable {
    case rectangle, ellipse, triangle, star, line
}

enum ArrowStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case straight, curved, elbow

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum ArrowHead: String, Codable, CaseIterable, Identifiable, Sendable {
    case open, filled, dot, bar

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// The user's choices for shapes and arrows, kept in `ToolSettings`.
struct ShapeOptions: Codable, Equatable, Sendable {
    /// Fill closed shapes with the fill color.
    var filled = false
    /// Round the corners of rectangles.
    var rounded = false
    var arrowStyle: ArrowStyle = .straight
    var arrowHead: ArrowHead = .filled
    /// Put a head on both ends of an arrow.
    var doubleHeaded = false
}
