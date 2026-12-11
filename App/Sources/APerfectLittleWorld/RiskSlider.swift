import SwiftUI

struct RiskSlider: View {
    let value: Int
    let label: String
    let enabled: Bool
    let onChange: (Int) -> Void
    @State private var position: Double
    @State private var editing = false

    init(value: Int, label: String, enabled: Bool, onChange: @escaping (Int) -> Void) {
        self.value = value
        self.label = label
        self.enabled = enabled
        self.onChange = onChange
        _position = State(initialValue: Double(value))
    }

    var body: some View {
        Slider(value: Binding(get: { position }, set: { newValue in
            position = newValue
            // Keyboard and accessibility changes may happen without a drag.
            if !editing { onChange(Int(newValue.rounded())) }
        }), in: 0...6, onEditingChanged: { isEditing in
            editing = isEditing
            if !isEditing {
                let selected = Int(position.rounded())
                position = Double(selected)
                onChange(selected)
            }
        }) { Text(label) }
        .labelsHidden()
        .accessibilityValue("\(value)")
        .disabled(!enabled)
        .onChange(of: value) { _, newValue in
            if !editing { position = Double(newValue) }
        }
    }
}
