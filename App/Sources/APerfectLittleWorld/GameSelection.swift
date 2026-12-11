import SwiftUI
import Persistence

struct GameSelection: View {
    @ObservedObject var controller: EngineController
    var embedded = false
    var onFinished: (() -> Void)? = nil
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @Environment(\.confirmationPresenter) private var presentConfirmation

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.text("Saved games")).font(.title2.bold())
                Spacer()
                Button(preferences.text("Nieuw spel")) {
                    presentConfirmation?(InWindowConfirmation(
                        title: preferences.text("Nieuw spel beginnen?"),
                        message: preferences.text("Het huidige spel wordt bewaard als een apart spel."),
                        actionTitle: preferences.text("Nieuw spel"),
                        action: { if controller.newGame() { finish() } }))
                }
                .disabled(presentConfirmation == nil)
                if !embedded {
                    PopupCloseButton { finish() }.disabled(controller.activeGameID == nil)
                }
            }
            if controller.games.isEmpty { Text(preferences.text("No saved games")).foregroundStyle(.secondary) }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(controller.games.sorted { $0.lastPlayedAt == $1.lastPlayedAt ? $0.id < $1.id : $0.lastPlayedAt > $1.lastPlayedAt }, id: \.id) { game in
                        HStack {
                            VStack(alignment: .leading) {
                                HStack {
                                    Text(game.villageName.isEmpty ? "0" : game.villageName).bold()
                                    if game.id == controller.activeGameID { Text(preferences.text("Active game")).font(.caption).foregroundStyle(.secondary) }
                                }
                                Text(GameSummaryPresentation.overview(game, preferences: preferences))
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(GameSummaryPresentation.dates(game, preferences: preferences))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(preferences.text(game.isGameOver ? "View village" : "Continue")) { if controller.openGame(id: game.id) { finish() } }
                            Button(preferences.text("Recover")) {
                                presentConfirmation?(InWindowConfirmation(
                                    title: preferences.text("Recover game?"),
                                    message: "\(game.name): \(preferences.text("Recovery makes a new game from the latest valid backup; the original is preserved."))",
                                    actionTitle: preferences.text("Recover"),
                                    action: { if controller.recoverGame(id: game.id) { finish() } }))
                            }
                            .disabled(presentConfirmation == nil)
                            Button(preferences.text("Delete"), role: .destructive) {
                                presentConfirmation?(InWindowConfirmation(
                                    title: preferences.text("Delete game?"),
                                    message: "\(game.name) — \(game.id)",
                                    actionTitle: preferences.text("Delete"), destructive: true,
                                    action: { _ = controller.deleteGame(id: game.id) }))
                            }
                            .disabled(presentConfirmation == nil)
                        }.padding(8)
                    }
                }
            }
            if let error = controller.selectionError ?? controller.persistenceError {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            }
        }.padding(embedded ? 0 : 20).frame(minWidth: embedded ? 0 : 720, minHeight: 450)
        .onAppear { controller.refreshGames() }
        .interactiveDismissDisabled(controller.activeGameID == nil)
    }

    private func finish() {
        if let onFinished { onFinished() } else { dismiss() }
    }
}
