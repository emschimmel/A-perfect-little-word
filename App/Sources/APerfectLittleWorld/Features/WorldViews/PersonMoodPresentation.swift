import SwiftUI
import GameCore

struct PersonMoodIndicator: View {
    let mood: MoodView
    let preferences: Preferences

    var body: some View {
        Image(systemName: mood.symbol)
            .foregroundStyle(mood.color)
            .help(preferences.text(mood.labelKey))
            .accessibilityLabel(preferences.text(mood.labelKey))
    }
}

private extension MoodView {
    var symbol: String {
        switch self {
        case .angry: "face.angry.fill"
        case .neutral: "face.neutral.fill"
        case .happy: "face.smiling.fill"
        }
    }

    var color: Color {
        switch self {
        case .angry: .red
        case .neutral: .yellow
        case .happy: .green
        }
    }

    var labelKey: String {
        switch self {
        case .angry: "ui.mood.angry"
        case .neutral: "ui.mood.neutral"
        case .happy: "ui.mood.happy"
        }
    }
}
