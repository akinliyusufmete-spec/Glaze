import SwiftUI

struct ShapesSettingsView: View {
    let toolSettings: ToolSettings

    private var options: Binding<ShapeOptions> {
        Binding(get: { toolSettings.shapeOptions }, set: { toolSettings.setShapeOptions($0) })
    }

    var body: some View {
        Form {
            Section("Shapes") {
                Toggle("Fill shapes with the fill color", isOn: options.filled)
                Toggle("Round the corners of rectangles", isOn: options.rounded)
                Text("The stroke color and the fill color are set in the color panel; ⇄ swaps them. The brush size slider sets the outline thickness. Hold Shift for a square, circle or 45° line, and Option to draw from the center.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("Arrows") {
                Picker("Shaft", selection: options.arrowStyle) {
                    ForEach(ArrowStyle.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Head", selection: options.arrowHead) {
                    ForEach(ArrowHead.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Toggle("Head on both ends", isOn: options.doubleHeaded)
                Text("Hold Shift to snap an arrow to 45°. Hold Option while dragging a curved arrow to bow it the other way.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
