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
                Text(preferences.text("games.list.title")).font(.title2.bold())
                Spacer()
                Menu(preferences.text("action.newGame")) {
                    ForEach(["laag", "middel", "hoog"], id: \.self) { difficulty in
                        Button(preferences.text("difficulty.\(difficulty)")) {
                            presentConfirmation?(InWindowConfirmation(
                                title: preferences.text("games.new.confirm"),
                                message: "\(preferences.text("games.new.saveCurrent"))\n\n\(preferences.text("games.summary.difficulty")): \(preferences.text("difficulty.\(difficulty)"))",
                                actionTitle: preferences.text("action.newGame"),
                                action: { if controller.createGame(difficulty: difficulty) { finish() } }))
                        }
                    }
                }
                .disabled(presentConfirmation == nil)
                if !embedded {
                    PopupCloseButton { finish() }.disabled(controller.activeGameID == nil)
                }
            }
            if controller.games.isEmpty { Text(preferences.text("games.list.empty")).foregroundStyle(.secondary) }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(controller.games.sorted { $0.lastPlayedAt == $1.lastPlayedAt ? $0.id < $1.id : $0.lastPlayedAt > $1.lastPlayedAt }, id: \.id) { game in
                        HStack {
                            VStack(alignment: .leading) {
                                HStack {
                                    Text(game.villageName.isEmpty ? "0" : game.villageName).bold()
                                    if game.id == controller.activeGameID { Text(preferences.text("games.list.active")).font(.caption).foregroundStyle(.secondary) }
                                }
                                Text(GameSummaryPresentation.overview(game, preferences: preferences))
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(GameSummaryPresentation.dates(game, preferences: preferences))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(preferences.text(game.isGameOver ? "games.action.viewVillage" : "games.action.continue")) { if controller.openGame(id: game.id) { finish() } }
                            Button(preferences.text("games.action.recover")) {
                                presentConfirmation?(InWindowConfirmation(
                                    title: preferences.text("games.recover.confirm"),
                                    message: "\(game.name): \(preferences.text("games.recover.explanation"))",
                                    actionTitle: preferences.text("games.action.recover"),
                                    action: { if controller.recoverGame(id: game.id) { finish() } }))
                            }
                            .disabled(presentConfirmation == nil)
                            Button(preferences.text("action.delete"), role: .destructive) {
                                presentConfirmation?(InWindowConfirmation(
                                    title: preferences.text("games.delete.confirm"),
                                    message: "\(game.name) — \(game.id)",
                                    actionTitle: preferences.text("action.delete"), destructive: true,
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
