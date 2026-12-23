import SwiftUI
import AppKit

/// Explicit opt-in: the game never installs or searches for executables.
struct LocalDialogueSettingsView: View {
    @EnvironmentObject private var preferences: Preferences

    private func text(_ key: String) -> String { preferences.text(key) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text("chat.settings.title")).font(.headline)
            Text(text("chat.settings.offlineInfo"))
                .font(.caption).foregroundStyle(.secondary)
            Toggle(text("settings.localAi"),
                   isOn: $preferences.localDialogueEnabled)
            if preferences.localDialogueEnabled {
            Text(text("chat.settings.setupInfo"))
                .font(.caption).foregroundStyle(.secondary)
            Text(text("chat.settings.limitsInfo"))
                .font(.caption).foregroundStyle(.secondary)
            Text(text("chat.settings.checkInfo"))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(text("chat.settings.runtime")) {
                    choose { preferences.localDialogueRuntime = $0 }
                }
                Text(preferences.localDialogueRuntime.isEmpty
                     ? text("chat.settings.notSelected") : preferences.localDialogueRuntime)
                    .lineLimit(1).truncationMode(.middle)
            }
            HStack {
                Button(text("chat.settings.model")) {
                    choose { preferences.localDialogueModel = $0 }
                }
                Text(preferences.localDialogueModel.isEmpty
                     ? text("chat.settings.notSelected") : preferences.localDialogueModel)
                    .lineLimit(1).truncationMode(.middle)
            }
            HStack {
                Button(text("chat.settings.check")) {
                    preferences.checkLocalDialogueConfiguration()
                }
                Button(text("chat.settings.clear")) {
                    preferences.localDialogueEnabled = false
                    preferences.localDialogueRuntime = ""
                    preferences.localDialogueModel = ""
                    preferences.localDialogueDiagnostic = "Local model disabled; using examples."
                }
            }
            if !preferences.localDialogueDiagnostic.isEmpty {
                Text(preferences.localizedDialogueDiagnostic(preferences.localDialogueDiagnostic))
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
