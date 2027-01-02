import SwiftUI
import Persistence
import GameCore

struct GameSelection: View {
    @ObservedObject var controller: EngineController
    var embedded = false
    var startsNewGame = false
    var onFinished: (() -> Void)? = nil
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @Environment(\.confirmationPresenter) private var presentConfirmation
    @State private var newGameSeed: UInt64?
    @State private var newGameName = ""
    @State private var newGameDifficulty = "laag"
    @State private var showNewGame = false
    @State private var finishAfterNewGame = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            savedGamesContent
            if let error = controller.selectionError ?? controller.persistenceError {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            }
        }.padding(embedded ? 0 : 20).frame(minWidth: embedded ? 0 : 720, minHeight: 450)
        .sheet(isPresented: $showNewGame, onDismiss: {
            if startsNewGame || finishAfterNewGame { finish() }
            finishAfterNewGame = false
            newGameSeed = nil
        }) {
            newGameContent
        }
        .onAppear {
            controller.refreshGames()
            if startsNewGame { beginNewGame() }
        }
        .onChange(of: startsNewGame) { _, start in
            if start { beginNewGame() }
        }
        .interactiveDismissDisabled(controller.activeGameID == nil)
    }

    private var savedGamesContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.text("games.list.title")).font(.title2.bold())
                Spacer()
                Button(preferences.text("action.newGame"), action: beginNewGame)
                    .disabled(controller.configurationFailed)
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
        }
    }

    private var newGameContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(preferences.text("games.new.confirm")).font(.title2.bold())
            Text(preferences.text("games.new.saveCurrent")).foregroundStyle(.secondary)
            Text(preferences.text("village.rename.input")).font(.headline)
            TextField(preferences.text("village.rename.input"), text: $newGameName)
                .textFieldStyle(.roundedBorder)
            Text(preferences.text("games.summary.difficulty")).font(.headline)
            Picker(preferences.text("games.summary.difficulty"), selection: $newGameDifficulty) {
                ForEach(["laag", "middel", "hoog"], id: \.self) { difficulty in
                    Text(preferences.text("difficulty.\(difficulty)")).tag(difficulty)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if let error = controller.selectionError ?? controller.persistenceError {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            }
            HStack {
                Spacer()
                Button(preferences.text("action.cancel")) { showNewGame = false }
                    .keyboardShortcut(.cancelAction)
                Button(preferences.text("games.new.start")) {
                    guard let seed = newGameSeed else { return }
                    if controller.createGame(seed: seed, difficulty: newGameDifficulty, villageName: newGameName) {
                        finishAfterNewGame = true
                        showNewGame = false
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(newGameName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          newGameName.count > Balance.nameMaximumLength)
            }
        }
        .padding(24)
        .frame(width: 440)
    }

    private func beginNewGame() {
        guard let suggestion = controller.suggestedNewGame() else { return }
        newGameSeed = suggestion.seed
        newGameName = suggestion.name
        newGameDifficulty = controller.defaultNewGameDifficulty
        finishAfterNewGame = false
        showNewGame = true
    }

    private func finish() {
        if let onFinished { onFinished() } else { dismiss() }
    }
}
