import SwiftUI
import Persistence

struct GameSelection: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @State private var deleteTarget: GameSummary?
    @State private var recoveryTarget: GameSummary?
    @State private var confirmNew = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(preferences.text("Saved games")).font(.title2.bold())
                Spacer()
                Button(preferences.text("Nieuw spel")) { confirmNew = true }
                Button(preferences.text("Sluit")) { dismiss() }.disabled(controller.activeGameID == nil)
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
                            Button(preferences.text(game.isGameOver ? "View village" : "Continue")) { if controller.openGame(id: game.id) { dismiss() } }
                            Button(preferences.text("Recover")) { recoveryTarget = game }
                            Button(preferences.text("Delete"), role: .destructive) { deleteTarget = game }
                        }.padding(8)
                    }
                }
            }
            if let error = controller.selectionError ?? controller.persistenceError {
                Text(error).foregroundStyle(.red).textSelection(.enabled)
            }
        }.padding(20).frame(minWidth: 720, minHeight: 450)
        .onAppear { controller.refreshGames() }
        .interactiveDismissDisabled(controller.activeGameID == nil)
        .confirmationDialog(preferences.text("Nieuw spel beginnen?"), isPresented: $confirmNew) {
            Button(preferences.text("Nieuw spel")) { if controller.newGame() { dismiss() } }
        } message: { Text(preferences.text("Het huidige spel wordt bewaard als een apart spel.")) }
        .confirmationDialog(preferences.text("Delete game?"), isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }), presenting: deleteTarget) { game in
            Button(preferences.text("Delete"), role: .destructive) { _ = controller.deleteGame(id: game.id); deleteTarget = nil }
        } message: { game in Text("\(game.name) — \(game.id)") }
        .confirmationDialog(preferences.text("Recover game?"), isPresented: Binding(get: { recoveryTarget != nil }, set: { if !$0 { recoveryTarget = nil } }), presenting: recoveryTarget) { game in
            Button(preferences.text("Recover")) { if controller.recoverGame(id: game.id) { dismiss() }; recoveryTarget = nil }
        } message: { game in Text("\(game.name): \(preferences.text("Recovery makes a new game from the latest valid backup; the original is preserved."))") }
    }
}
