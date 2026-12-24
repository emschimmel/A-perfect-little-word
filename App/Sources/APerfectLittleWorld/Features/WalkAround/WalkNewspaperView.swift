import SwiftUI
import GameCore

struct WalkNewspaperButton: View {
    let issue: NewspaperIssueView
    let snapshot: WorldSnapshot
    let restoreInputFocus: () -> Void
    @EnvironmentObject private var preferences: Preferences
    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            Label(preferences.text("news.button"), systemImage: "envelope")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
        .modifier(WalkSidebarControl())
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            WalkNewspaperView(issue: issue, snapshot: snapshot) {
                isOpen = false
            }
        }
        .onChange(of: isOpen) { _, open in
            if !open { restoreInputFocus() }
        }
    }
}

struct WalkNewspaperView: View {
    let issue: NewspaperIssueView
    let snapshot: WorldSnapshot
    let onClose: () -> Void
    @EnvironmentObject private var preferences: Preferences

    private func storyComment(for kind: EventKind) -> String {
        switch kind {
        case .catCatchesMouse: "news.story.cat"
        case .gatheringChest: "news.story.chest"
        case .marketOpened: "news.story.market"
        case .buildingCompleted, .buildingUpgradeCompleted: "news.story.building"
        case .skillLevelUp: "news.story.skill"
        case .feastStarted: "news.story.feast"
        case .birth: "news.story.birth"
        default: "news.intro"
        }
    }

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
                        .font(.system(size: 48))
                        .frame(width: 76, height: 76)
                        .background(.yellow.opacity(0.18), in: RoundedRectangle(cornerRadius: 16))
                        .rotationEffect(.degrees(-5))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(preferences.text(EventPresentation.key(event.kind)))
                            .fontWeight(.semibold)
                        Text(EventPresentation.summary(event, preferences: preferences, snapshot: snapshot))
                            .font(.caption)
                        Text(preferences.text(storyComment(for: event.kind)))
                            .font(.callout)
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
