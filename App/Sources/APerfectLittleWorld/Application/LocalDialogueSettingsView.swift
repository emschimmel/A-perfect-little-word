import SwiftUI
import AppKit

/// Explicit opt-in: the game never installs or searches for executables.
struct LocalDialogueSettingsView: View {
    @EnvironmentObject private var preferences: Preferences

    private func text(_ key: String) -> String { preferences.text(key) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text("chat.settings.title")).font(.headline)
            Toggle(preferences.language.rawValue == "nl" ? "Slimme praatjes (AI)" : "Smart chat (AI)", isOn: $preferences.localDialogueEnabled)
            Text(preferences.simpleLocalDialogueStatus)
                .font(.caption).foregroundStyle(.secondary)
            if preferences.localDialogueEnabled {
                HStack {
                    Button(preferences.language.rawValue == "nl" ? "Kies AI-bestand" : "Choose AI file") {
                        choose { preferences.localDialogueModel = $0; if preferences.localDialogueRuntime.isEmpty { preferences.autoDetectLocalDialogueRuntime() } }
                    }
                    if !preferences.localDialogueModel.isEmpty {
                        Text(URL(fileURLWithPath: preferences.localDialogueModel).lastPathComponent)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
                if preferences.localDialogueRuntime.isEmpty && !preferences.localDialogueModel.isEmpty {
                    Button(preferences.language.rawValue == "nl" ? "Kies AI-programma" : "Choose AI program") {
                        choose { preferences.localDialogueRuntime = $0 }
                    }
                }
                Button(preferences.language.rawValue == "nl" ? "Zet slimme praatjes uit" : "Turn smart chat off") {
                    preferences.localDialogueEnabled = false
                    preferences.localDialogueRuntime = ""
                    preferences.localDialogueModel = ""
                    preferences.localDialogueDiagnostic = "Local model disabled; using examples."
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
