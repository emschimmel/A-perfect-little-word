import SwiftUI
import AppKit

/// Explicit opt-in: the game never installs or searches for executables.
struct LocalDialogueSettingsView: View {
    @EnvironmentObject private var preferences: Preferences

    private func text(_ key: String) -> String { preferences.text(key) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text("Gesprekken")).font(.headline)
            Text(text("Standaard gebruiken gesprekken voorbeeldzinnen. Dat werkt direct en zonder internet."))
                .font(.caption).foregroundStyle(.secondary)
            Toggle(text("Optioneel: gebruik een AI-model op deze Mac"),
                   isOn: $preferences.localDialogueEnabled)
            if preferences.localDialogueEnabled {
            Text(text("Hiervoor heb je twee zelf geïnstalleerde bestanden nodig: een vertrouwd llama-completion-programma en een GGUF-model. Het spel downloadt niets en gebruikt geen online AI."))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(text("Kies programma…")) {
                    choose { preferences.localDialogueRuntime = $0 }
                }
                Text(preferences.localDialogueRuntime.isEmpty
                     ? text("Niet gekozen") : preferences.localDialogueRuntime)
                    .lineLimit(1).truncationMode(.middle)
            }
            HStack {
                Button(text("Kies model…")) {
                    choose { preferences.localDialogueModel = $0 }
                }
                Text(preferences.localDialogueModel.isEmpty
                     ? text("Niet gekozen") : preferences.localDialogueModel)
                    .lineLimit(1).truncationMode(.middle)
            }
            HStack {
                Button(text("Controleer lokaal")) {
                    preferences.checkLocalDialogueConfiguration()
                }
                Button(text("Wis selectie")) {
                    preferences.localDialogueEnabled = false
                    preferences.localDialogueRuntime = ""
                    preferences.localDialogueModel = ""
                    preferences.localDialogueDiagnostic = "Local model disabled; using examples."
                }
            }
            if !preferences.localDialogueDiagnostic.isEmpty {
                Text(preferences.localDialogueDiagnostic)
                    .font(.caption).foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            }
        }
    }

    private func choose(_ accept: (String) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            accept(url.path)
            preferences.localDialogueDiagnostic = "Selection changed; check locally before use."
        }
    }
}
