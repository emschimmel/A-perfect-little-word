import SwiftUI
import AppKit

/// Explicit opt-in: the game never installs or searches for executables.
struct LocalDialogueSettingsView: View {
    @EnvironmentObject private var preferences: Preferences

    private func text(_ nl: String, _ en: String) -> String {
        preferences.language == .nl ? nl : en
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text("Gesprekken", "Conversations")).font(.headline)
            Text(text("Standaard gebruiken gesprekken voorbeeldzinnen. Dat werkt direct en zonder internet.",
                      "Conversations use example phrases by default. They work immediately and offline."))
                .font(.caption).foregroundStyle(.secondary)
            Toggle(text("Optioneel: gebruik een AI-model op deze Mac",
                        "Optional: use an AI model on this Mac"),
                   isOn: $preferences.localDialogueEnabled)
            if preferences.localDialogueEnabled {
            Text(text("Hiervoor heb je twee zelf geïnstalleerde bestanden nodig: een vertrouwd llama-completion-programma en een GGUF-model. Het spel downloadt niets en gebruikt geen online AI.",
                      "This needs two files you install yourself: a trusted llama-completion program and a GGUF model. The game downloads nothing and does not use online AI."))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(text("Kies programma…", "Choose runtime…")) {
                    choose { preferences.localDialogueRuntime = $0 }
                }
                Text(preferences.localDialogueRuntime.isEmpty
                     ? text("Niet gekozen", "Not selected") : preferences.localDialogueRuntime)
                    .lineLimit(1).truncationMode(.middle)
            }
            HStack {
                Button(text("Kies model…", "Choose model…")) {
                    choose { preferences.localDialogueModel = $0 }
                }
                Text(preferences.localDialogueModel.isEmpty
                     ? text("Niet gekozen", "Not selected") : preferences.localDialogueModel)
                    .lineLimit(1).truncationMode(.middle)
            }
            HStack {
                Button(text("Controleer lokaal", "Check locally")) {
                    preferences.checkLocalDialogueConfiguration()
                }
                Button(text("Wis selectie", "Clear selection")) {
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
