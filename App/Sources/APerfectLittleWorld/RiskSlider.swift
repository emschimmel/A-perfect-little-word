import SwiftUI

struct RiskSlider: View {
    let value: Int
    let label: String
    let enabled: Bool
    let onChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            Slider(value: Binding(get: { Double(value) }, set: { onChange(Int($0.rounded())) }),
                   in: 0...6, step: 1) { Text(label) }
                .labelsHidden()
                .accessibilityValue("\(value) / 6")
            Text("\(value) / 6").monospacedDigit().fixedSize()
        }.disabled(!enabled)
    }
}
