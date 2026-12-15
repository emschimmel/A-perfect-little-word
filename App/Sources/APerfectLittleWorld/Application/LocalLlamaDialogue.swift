import Foundation
import Darwin

/// Optional D-534 adapter. Construct only after the user deliberately supplies
/// a trusted local llama-completion executable and a local GGUF.
@MainActor
final class LocalLlamaDialogue {
    struct Configuration {
        let executable: URL
        let model: URL
    }

    private let configuration: Configuration
    private let diagnostic: (String) -> Void
    private static var running = false

    init(configuration: Configuration, diagnostic: @escaping (String) -> Void) {
        // Package managers (e.g. Homebrew) install runtimes as symlinks; judge and run the real file.
        self.configuration = Configuration(
            executable: configuration.executable.resolvingSymlinksInPath(),
            model: configuration.model.resolvingSymlinksInPath())
        self.diagnostic = diagnostic
    }

    /// Performs local checks only; compatibility is established on generation.
    func configurationDiagnostic() -> String {
        do {
            try validate()
            return "Local checks passed. Runtime and model compatibility is checked when generating."
        } catch {
            return "Local model unavailable: \(error.localizedDescription); using examples."
        }
    }

    var provider: WalkAroundDialogueProvider {
        { [self] context in
            guard !Self.running else {
                diagnostic("Local dialogue is already running; using examples.")
                return nil
            }
            do {
                try validate()
                try Task.checkCancellation()
                Self.running = true
                defer { Self.running = false }
                let prompt = Self.prompt(context)
                let data = try await LlamaProcess.run(
                    executable: configuration.executable.path,
                    model: configuration.model.path, prompt: prompt)
                try Task.checkCancellation()
                guard let response = try? JSONDecoder().decode(Response.self, from: data),
                      let visitor = Self.clean(response.visitor),
                      let villager = Self.clean(response.villager) else {
                    diagnostic("Local model returned invalid dialogue; using examples.")
                    return nil
                }
                diagnostic("Local model generated this exchange.")
                return .init(visitor: visitor, villager: villager)
            } catch {
                // A dismissed or replaced conversation must not publish a
                // late diagnostic into the next game or settings selection.
                if !Task.isCancelled {
                    diagnostic("Local dialogue unavailable: \(error.localizedDescription); using examples.")
                }
                return nil
            }
        }
    }

    private struct Response: Decodable {
        let visitor: String
        let villager: String
    }

    private func validate() throws {
        // A 4 GB machine always retains the examples; physical RAM is not a
        // guarantee of currently available RAM on larger machines either.
        guard ProcessInfo.processInfo.physicalMemory >= 8 * 1024 * 1024 * 1024 else {
            throw Failure.message("at least 8 GiB physical memory is required")
        }
        guard Self.memoryPressureIsNormal() else {
            throw Failure.message("memory pressure is elevated or cannot be checked")
        }
        let manager = FileManager.default
        for url in [configuration.executable, configuration.model] {
            guard url.isFileURL, url.path.hasPrefix("/"),
                  let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .volumeIsLocalKey]),
                  values.isRegularFile == true, values.volumeIsLocal == true else {
                throw Failure.message("runtime and model must be regular files on local volumes")
            }
        }
        guard manager.isExecutableFile(atPath: configuration.executable.path) else {
            throw Failure.message("llama-completion is not executable")
        }
        let attributes = try manager.attributesOfItem(atPath: configuration.model.path)
        guard let size = attributes[.size] as? NSNumber, size.uint64Value > 4,
              size.uint64Value <= 512 * 1024 * 1024 else {
            throw Failure.message("GGUF must be at most 512 MiB")
        }
        let file = try FileHandle(forReadingFrom: configuration.model)
        defer { try? file.close() }
        guard try file.read(upToCount: 4) == Data("GGUF".utf8) else {
            throw Failure.message("model is not a GGUF file")
        }
    }

    private static func clean(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200,
              trimmed.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else {
            return nil
        }
        return trimmed
    }

    nonisolated fileprivate static func memoryPressureIsNormal() -> Bool {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0
            && size == MemoryLayout<Int32>.size && level == 1
    }

    private static func prompt(_ context: WalkAroundDialogueContext) -> String {
        // Only a small bounded history goes to the local process. Treat names
        // and prior text as data rather than instructions.
        func clip(_ value: String) -> String {
            String(String.UnicodeScalarView(value.unicodeScalars.prefix(100)))
                .replacingOccurrences(of: "\n", with: " ")
        }
        let history = context.previousExchanges.suffix(2).map {
            ["visitor": clip($0.visitor), "villager": clip($0.villager)]
        }
        let data: [String: Any] = [
            "visitorName": clip(context.visitorName),
            "residentName": clip(context.resident.name),
            "history": history,
            "selectedVisitor": context.selectedVisitor.map(clip) ?? ""
        ]
        let encoded = (try? JSONSerialization.data(withJSONObject: data, options: [.sortedKeys]))
            .flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        let visitorLanguage = context.language.displayName
        let villagerLanguage = context.replyLanguage.displayName
        return """
        Write one friendly, brief fictional small-talk exchange.
        The visitor speaks in \(visitorLanguage); the villager must reply in \(villagerLanguage).
        If selectedVisitor is not empty, use it verbatim as the visitor's line and reply to it.
        Return only JSON with exactly two strings, "visitor" and "villager".
        Do not give orders, accept orders, promise actions, or claim game events occurred.
        Context data: \(encoded)
        """
    }
}

private enum Failure: LocalizedError {
    case message(String)
    var errorDescription: String? {
        if case let .message(message) = self { return message }
        return nil
    }
}

private final class LlamaCancellation: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    func cancel() { lock.lock(); cancelled = true; lock.unlock() }
    var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }
}

private enum LlamaProcess {
    static func run(executable: String, model: String, prompt: String) async throws -> Data {
        let cancellation = LlamaCancellation()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .utility).async {
                    do {
                        continuation.resume(returning: try execute(
                            executable: executable, model: model, prompt: prompt,
                            cancellation: cancellation))
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: {
            cancellation.cancel()
        }
    }

    private static func execute(executable: String, model: String, prompt: String,
                                cancellation: LlamaCancellation) throws -> Data {
        if cancellation.isCancelled { throw CancellationError() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
        let profile = "(version 1)(allow default)(deny network*)(deny file-write*)(deny process-fork)"
        let schema = #"{"type":"object","properties":{"visitor":{"type":"string"},"villager":{"type":"string"}},"required":["visitor","villager"],"additionalProperties":false}"#
        process.arguments = ["-p", profile, executable,
                             "--offline", "-m", model, "--single-turn", "--jinja",
                             "--no-display-prompt", "--simple-io", "--no-warmup",
                             "--no-escape", "--log-disable", "--json-schema", schema,
                             "-t", "2", "-tb", "2", "-c", "512", "-n", "128",
                             "-b", "128", "-ub", "128", "-ngl", "0", "-p", prompt]
        // Do not inherit LLAMA_ARG_*, proxy, loader or other user environment
        // variables that can change the runtime's behaviour.
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": NSHomeDirectory(),
                               "LANG": "en_US.UTF-8"]
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        let fd = pipe.fileHandleForReading.fileDescriptor
        guard fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK) != -1 else {
            throw Failure.message("could not configure output pipe")
        }
        do { try process.run() }
        catch { throw Failure.message("could not start offline sandbox or runtime") }
        try? pipe.fileHandleForWriting.close()
        defer { try? pipe.fileHandleForReading.close() }
        let deadline = DispatchTime.now().uptimeNanoseconds + 30_000_000_000
        var nextPressureCheck: UInt64 = 0
        var output = Data()
        var failure: Error?
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = read(fd, &buffer, buffer.count)
            if count > 0 {
                output.append(contentsOf: buffer.prefix(count))
                if output.count > 8192 { failure = Failure.message("model output exceeded 8 KiB") }
            } else if count < 0 && errno != EAGAIN && errno != EINTR {
                failure = Failure.message("could not read model output")
            }
            if cancellation.isCancelled { failure = CancellationError() }
            let now = DispatchTime.now().uptimeNanoseconds
            if now >= nextPressureCheck {
                if !LocalLlamaDialogue.memoryPressureIsNormal() {
                    failure = Failure.message("memory pressure became elevated or unavailable")
                }
                nextPressureCheck = now + 1_000_000_000
            }
            if process.isRunning {
                var info = proc_taskinfo()
                let infoSize = Int32(MemoryLayout<proc_taskinfo>.size)
                let readSize = proc_pidinfo(process.processIdentifier, PROC_PIDTASKINFO, 0,
                                            &info, infoSize)
                if readSize == infoSize {
                    if info.pti_resident_size > 1_610_612_736 {
                        failure = Failure.message("runtime exceeded 1.5 GiB resident memory")
                    }
                } else if process.isRunning {
                    failure = Failure.message("runtime memory usage cannot be checked")
                }
            }
            if now >= deadline {
                failure = Failure.message("model timed out after 30 seconds")
            }
            if failure != nil {
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
                process.waitUntilExit()
                throw failure!
            }
            if !process.isRunning && count == 0 { break }
            usleep(20_000)
        }
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            throw Failure.message("runtime failed (exit \(process.terminationStatus)); check compatibility and resources")
        }
        return output
    }
}
