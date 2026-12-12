// Standalone regression harness; see roles/shared/local-llama-dialogue.md.
import Foundation

enum Preferences { enum Language { case nl, en } }
struct WorkerView { let name: String }
enum WalkAroundDialogue {
    struct Exchange { let visitor: String; let villager: String }
}
struct WalkAroundDialogueContext {
    let resident: WorkerView
    let visitorName: String
    let language: Preferences.Language
    let previousExchanges: [WalkAroundDialogue.Exchange]
}
typealias WalkAroundDialogueProvider =
    @MainActor (WalkAroundDialogueContext) async throws -> WalkAroundDialogue.Exchange?

@main
struct VerifyLocalLlamaDialogue {
    @MainActor
    static func main() async throws {
        let manager = FileManager.default
        let directory = URL(fileURLWithPath: manager.currentDirectoryPath)
            .appendingPathComponent(".llama-dialogue-test-\(UUID().uuidString)")
        try manager.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: directory) }
        let model = directory.appendingPathComponent("model.gguf")
        try Data("GGUFfixture".utf8).write(to: model)
        let executable = directory.appendingPathComponent("completion")
        var messages: [String] = []
        func install(_ body: String) throws {
            try ("#!/bin/sh\n" + body + "\n").write(to: executable, atomically: true, encoding: .utf8)
            try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: executable.path)
        }
        let backend = LocalLlamaDialogue(configuration: .init(executable: executable, model: model)) {
            messages.append($0)
        }
        let context = WalkAroundDialogueContext(resident: .init(name: "Mia"), visitorName: "Visitor",
                                                language: .en, previousExchanges: [])
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            if !condition() { fatalError(message) }
        }

        try install("""
        offline=0
        for arg in "$@"; do
          if [ "$arg" = "--offline" ]; then offline=1; fi
        done
        [ "$offline" = 1 ] || exit 9
        printf '%s' '{"visitor":"Hello","villager":"Welcome"}'
        """)
        let success = try await backend.provider(context)
        check(success?.villager == "Welcome", "Expected valid generated dialogue: \(messages)")

        try install("printf '%s' 'not JSON'")
        let malformed = try await backend.provider(context)
        check(malformed == nil && messages.last?.contains("invalid dialogue") == true,
              "Malformed output must fall back with a diagnostic")

        try install("exit 7")
        let failed = try await backend.provider(context)
        check(failed == nil && messages.last?.contains("exit 7") == true,
              "A failed runtime must fall back with a diagnostic")

        try install("while :; do printf 'xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx'; done")
        let excessive = try await backend.provider(context)
        check(excessive == nil && messages.last?.contains("exceeded") == true,
              "Excessive output must be stopped")

        try install("while :; do :; done")
        let task = Task { try await backend.provider(context) }
        try await Task.sleep(nanoseconds: 200_000_000)
        let busy = try await backend.provider(context)
        check(busy == nil && messages.last?.contains("already running") == true,
              "Only one inference may run")
        task.cancel()
        let cancelled = try await task.value
        check(cancelled == nil, "Cancellation must fall back")

        let start = Date()
        let timedOut = try await backend.provider(context)
        check(timedOut == nil && messages.last?.contains("timed out") == true,
              "A hung runtime must time out")
        check(Date().timeIntervalSince(start) < 35, "Timeout took too long")

        try Data("invalid".utf8).write(to: model)
        let invalidModel = try await backend.provider(context)
        check(invalidModel == nil && messages.last?.contains("not a GGUF") == true,
              "Invalid model must fall back")
        print("Local llama dialogue regression checks passed")
    }
}
