import SwiftUI
import GameCore

struct MultiplayerJoinNotification: View {
    let villageName: String
    @ObservedObject var preferences: Preferences
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(AppLocalization.format("multi.join.notice", language: preferences.language, villageName))
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("×", action: dismiss)
                .buttonStyle(.plain)
                .accessibilityLabel(preferences.text("notifications.dismissOne"))
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.blue.opacity(0.8), lineWidth: 1.5))
        .task {
            do {
                try await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                dismiss()
            } catch is CancellationError {
                return
            } catch {
                assertionFailure("Notification timer failed: \(error)")
            }
        }
    }
}

struct NotificationStack: View {
    let events: [GameEventView]
    @ObservedObject var preferences: Preferences
    let dismissEvent: (ID) -> Void
    let dismissStack: () -> Void
    @State private var expanded = false

    private struct TimerKey: Equatable {
        let ids: [ID]
        let expanded: Bool
    }

    var body: some View {
        if let first = events.first {
            let severity = preferences.severity(first)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    if events.count > 1 || expanded {
                        Button {
                            expanded.toggle()
                        } label: {
                            HStack(alignment: .top, spacing: 4) {
                                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                Text("\(preferences.text(EventPresentation.key(first.kind))) (\(events.count))")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .font(.caption.bold())
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppLocalization.format(
                            "notifications.stack.label", language: preferences.language,
                            preferences.text(EventPresentation.key(first.kind)), events.count,
                            preferences.text(expanded ? "ui.collapse" : "ui.expand")))
                    } else {
                        Text(preferences.text(EventPresentation.key(first.kind)))
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button("×", action: dismissStack)
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppLocalization.string("notifications.dismissAll", language: preferences.language))
                }
                if expanded {
                    ForEach(events) { event in
                        HStack(alignment: .top, spacing: 6) {
                            Text(eventSummary(event, preferences: preferences))
                                .font(.caption)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("×") { dismissEvent(event.id) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(AppLocalization.string("notifications.dismissOne", language: preferences.language))
                        }
                    }
                } else {
                    Text(eventSummary(first, preferences: preferences))
                        .font(.caption).lineLimit(3)
                }
                Text(preferences.text(EventPresentation.severityKey(severity)))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(9)
            .padding(.leading, 3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).fill(color(severity).opacity(0.28)).allowsHitTesting(false))
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(color(severity))
                    .frame(width: 5)
                    .padding(.vertical, 5)
                    .padding(.leading, 3)
                    .allowsHitTesting(false)
            }
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(color(severity).opacity(0.8), lineWidth: 1.5).allowsHitTesting(false))
            .task(id: TimerKey(ids: events.map(\.id), expanded: expanded)) {
                guard !expanded else { return }
                do {
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                    guard !Task.isCancelled else { return }
                    dismissStack()
                } catch is CancellationError {
                    return
                } catch {
                    assertionFailure("Notification timer failed: \(error)")
                }
            }
        }
    }

    private func color(_ severity: EventSeverity) -> Color {
        switch severity {
        case .low: return .blue
        case .normal: return .green
        case .high: return .orange
        case .critical: return .red
        }
    }
}
