import SwiftUI
import GameCore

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
                                Text("\(preferences.text(first.kind.rawValue)) (\(events.count))")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .font(.caption.bold())
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppLocalization.format(
                            "notifications.stack.accessibility", language: preferences.language,
                            preferences.text(first.kind.rawValue), events.count,
                            AppLocalization.pair(expanded ? "inklappen" : "uitklappen",
                                                 englishFallback: expanded ? "collapse" : "expand",
                                                 language: preferences.language)))
                    } else {
                        Text(preferences.text(first.kind.rawValue))
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button("×", action: dismissStack)
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppLocalization.string("Sluit alle meldingen van dit type", language: preferences.language))
                }
                if expanded {
                    ForEach(events) { event in
                        HStack(alignment: .top, spacing: 6) {
                            Text(eventSummary(event, preferences: preferences))
                                .font(.caption)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button("×") { dismissEvent(event.id) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(AppLocalization.string("Sluit melding", language: preferences.language))
                        }
                    }
                } else {
                    Text(eventSummary(first, preferences: preferences))
                        .font(.caption).lineLimit(3)
                }
                Text(preferences.text(severity.rawValue))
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
