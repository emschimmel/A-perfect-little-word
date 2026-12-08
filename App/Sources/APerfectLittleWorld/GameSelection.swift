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
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(controller.games, id: \.id) { game in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(game.villageName).bold()
                                Text("\(preferences.text("Dag")) \(game.day) · \(preferences.text("Population")): \(game.population) · \(preferences.text(game.season))\(game.isGameOver ? " · \(preferences.text("Spel afgelopen"))" : "") · \(preferences.text("Last played")): \(game.lastPlayedAt.formatted())")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(preferences.text("Open")) { if controller.openGame(id: game.id) { dismiss() } }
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
