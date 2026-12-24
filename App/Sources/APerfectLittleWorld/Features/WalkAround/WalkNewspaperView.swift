import SwiftUI
import GameCore

struct WalkNewspaperView: View {
    let issue: NewspaperIssueView
    let snapshot: WorldSnapshot
    let onClose: () -> Void
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text(AppLocalization.format("news.title", language: preferences.language,
                                            snapshot.villageName ?? ""))
                    .font(.headline)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(.red, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(preferences.text("news.close"))
            }
            if let event = issue.storyEvent {
                HStack(alignment: .top, spacing: 12) {
                    Text(EventPresentation.icon(event.kind))
                        .font(.system(size: 42))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(preferences.text("news.intro"))
                        Text(preferences.text(EventPresentation.key(event.kind)))
                            .fontWeight(.semibold)
                        Text(EventPresentation.summary(event, preferences: preferences, snapshot: snapshot))
                            .font(.caption)
                    }
                }
            } else {
                Text(preferences.text("news.empty"))
            }
            Divider()
            Text(preferences.text("news.adverts")).font(.headline)
            Text(preferences.text("news.adsPending"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 380, alignment: .leading)
    }
}
