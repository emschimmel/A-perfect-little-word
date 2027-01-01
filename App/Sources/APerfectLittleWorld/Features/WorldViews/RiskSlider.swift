import SwiftUI

struct RiskSlider: View {
    let value: Int
    let label: String
    let enabled: Bool
    let onChange: (Int) -> Void
    @State private var position: Double
    @State private var editing = false
    @State private var committed: Int

    init(value: Int, label: String, enabled: Bool, onChange: @escaping (Int) -> Void) {
        self.value = value
        self.label = label
        self.enabled = enabled
        self.onChange = onChange
        _position = State(initialValue: Double(value))
        _committed = State(initialValue: value)
    }

    var body: some View {
        Slider(value: Binding(get: { position }, set: { newValue in
            position = newValue
            // Commit every whole step immediately; relying only on the drag-end callback lost
            // changes when the view was rebuilt mid-drag (ViewThatFits, live snapshot ticks).
            let selected = Int(newValue.rounded())
            if selected != committed { committed = selected; onChange(selected) }
        }), in: 0...6, step: 1, onEditingChanged: { isEditing in
            editing = isEditing
            if !isEditing {
                let selected = Int(position.rounded())
                position = Double(selected)
                if selected != value { committed = selected; onChange(selected) }
            }
        }) { Text(label) }
        .labelsHidden()
        .accessibilityValue("\(value)")
        .disabled(!enabled)
        .onChange(of: value) { _, newValue in
            committed = newValue
            if !editing { position = Double(newValue) }
        }
    }
}
