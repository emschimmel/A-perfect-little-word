import SwiftUI
import GameCore

/// Integration boundary for a separate visitor; no visitor is represented by a WorkerView.
/// The host must keep both callbacks offline and provide authoritative engine results.
struct WalkAroundConversationBackend {
    enum Order {
        case goHome
        case work(skill: Skill)
        // Reserved for a future visitor inventory contract; the UI cannot select an item yet.
        case giveItem(itemID: String)
    }

    struct Capabilities {
        var goHome = false
        var work = false
    }

    enum OrderResult {
        case notRequested
        case applied
        case alternative(reason: String, alternative: String)
        case rejected(reason: String)
        case unavailable
    }

    struct FinishResult {
        /// True only when the host actually resumed the clock.
        var clockResumed: Bool
        var order: OrderResult
    }

    var capabilities = Capabilities()
    /// Return true only if the clock is actually paused. Called at most once.
    var begin: (_ residentID: ID) -> Bool
    /// Called once after a successful begin, including dismissal by the host.
    /// Apply the optional order only now, then resume time even if it was paused
    /// before begin (D-531/D-532). The engine, not the UI, chooses alternatives.
    var finish: (_ residentID: ID, _ order: Order?) -> FinishResult

    static var unavailable: Self {
        .init(begin: { _ in false },
              finish: { _, _ in .init(clockResumed: false, order: .unavailable) })
    }
}

/// An optional local text generator. It must not issue orders, change state or use
/// the network. Returning nil or throwing falls back to WalkAroundDialogue.
struct WalkAroundDialogueContext {
    let resident: WorkerView
    let visitorName: String
    let language: Preferences.Language
    let previousExchanges: [WalkAroundDialogue.Exchange]
}

typealias WalkAroundDialogueProvider =
    @MainActor (WalkAroundDialogueContext) async throws -> WalkAroundDialogue.Exchange?

@MainActor
private final class WalkAroundConversationSession: ObservableObject {
    enum Phase { case ready, active, finished, unavailable }

    let resident: WorkerView?
    let visitorName: String
    let language: Preferences.Language
    let backend: WalkAroundConversationBackend
    let provider: WalkAroundDialogueProvider?
    let onFinished: (WalkAroundConversationBackend.FinishResult) -> Void
    private let examples: [WalkAroundDialogue.Exchange]

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var exchanges: [WalkAroundDialogue.Exchange] = []
    @Published private(set) var loading = false
    @Published var order: WalkAroundConversationBackend.Order?
    @Published private(set) var result: WalkAroundConversationBackend.FinishResult?

    init(snapshot: WorldSnapshot, residentID: ID, visitorName: String,
         language: Preferences.Language, backend: WalkAroundConversationBackend,
         provider: WalkAroundDialogueProvider?,
         onFinished: @escaping (WalkAroundConversationBackend.FinishResult) -> Void) {
        resident = snapshot.workers.first { $0.id == residentID }
        self.visitorName = visitorName
        self.language = language
        self.backend = backend
        self.provider = provider
        self.onFinished = onFinished
        let index = Int.random(in: 0..<WalkAroundDialogue.exampleCount)
        examples = WalkAroundDialogue.exchanges(at: index, language: language) ?? []
    }

    func begin() {
        guard phase == .ready else { return }
        guard let resident, backend.begin(resident.id) else {
            phase = .unavailable
            return
        }
        phase = .active
    }

    func next() async {
        guard phase == .active, !loading, let resident, exchanges.count < 5 else { return }
        loading = true
        let context = WalkAroundDialogueContext(resident: resident, visitorName: visitorName,
                                                language: language, previousExchanges: exchanges)
        let generated: WalkAroundDialogue.Exchange?
        if let provider {
            generated = try? await provider(context)
        } else {
            generated = nil
        }
        // A delayed local model must not add messages after Bye or dismissal.
        guard phase == .active else { loading = false; return }
        let index = exchanges.count
        if let exchange = generated ?? (examples.indices.contains(index) ? examples[index] : nil) {
            exchanges.append(exchange)
        }
        loading = false
        if exchanges.count == 5 { finish() }
    }

    func finish() {
        guard phase == .active, let resident else { return }
        // Change phase before invoking the host, which may dismiss the view.
        phase = .finished
        let outcome = backend.finish(resident.id, order)
        result = outcome
        onFinished(outcome)
    }
}

/// Self-contained presentation. The host supplies a snapshot, a distinct visitor
/// name (normally `preferences.visitorName`), a clock/order backend and a
/// dismiss callback. A new session requires a new view identity. Inspect
/// onFinished even on host-initiated dismissal.
struct WalkAroundConversationView: View {
    @StateObject private var session: WalkAroundConversationSession
    private let dismiss: () -> Void

    init(snapshot: WorldSnapshot, residentID: ID, visitorName: String,
         language: Preferences.Language,
         backend: WalkAroundConversationBackend = .unavailable,
         dialogueProvider: WalkAroundDialogueProvider? = nil,
         onFinished: @escaping (WalkAroundConversationBackend.FinishResult) -> Void = { _ in },
         dismiss: @escaping () -> Void) {
        _session = StateObject(wrappedValue: WalkAroundConversationSession(
            snapshot: snapshot, residentID: residentID, visitorName: visitorName,
            language: language, backend: backend, provider: dialogueProvider,
            onFinished: onFinished))
        self.dismiss = dismiss
    }

    private func text(_ dutch: String, _ english: String) -> String {
        session.language == .nl ? dutch : english
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(text("Gesprek", "Conversation"))
                .font(.title2.bold())
            if let resident = session.resident {
                Text("\(session.visitorName) · \(resident.name)")
                    .font(.headline)
                Text("\(text("Activiteit", "Activity")): \(resident.activityText)")
                    .foregroundStyle(.secondary)
            }

            switch session.phase {
            case .ready:
                ProgressView()
            case .unavailable:
                Text(text("Gesprek niet beschikbaar: de inwoner ontbreekt of de tijd kon niet worden gepauzeerd.",
                          "Conversation unavailable: the resident is missing or time could not be paused."))
                Button(text("Sluit", "Close"), action: dismiss)
            case .active, .finished:
                transcript
                if session.phase == .active {
                    instructionControls
                    HStack {
                        Button(WalkAroundDialogue.byeLabel(language: session.language)) {
                            session.finish()
                        }
                        Spacer()
                        Button(text("Verder praten", "Continue talking")) {
                            Task { await session.next() }
                        }
                        .disabled(session.loading)
                    }
                } else {
                    finishSummary
                    Button(text("Sluit", "Close"), action: dismiss)
                }
            }
        }
        .padding(20)
        .frame(minWidth: 420, idealWidth: 520, minHeight: 320)
        .onAppear { session.begin() }
        .onDisappear { session.finish() }
    }

    private var transcript: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(session.exchanges.enumerated()), id: \.offset) { _, exchange in
                    Text("\(session.visitorName): \(exchange.visitor)")
                    Text("\(session.resident?.name ?? ""): \(exchange.villager)")
                }
                if session.loading { ProgressView() }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 100, maxHeight: 260)
        .accessibilityLabel(text("Gesprek", "Conversation"))
    }

    private var instructionControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(text("Instructies", "Instructions")).font(.headline)
            Text(text("Een gekozen instructie wordt pas bij het sluiten doorgegeven.",
                      "A selected instruction is submitted only when the conversation ends."))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(text("Ga naar huis", "Go home")) { session.order = .goHome }
                    .disabled(!session.backend.capabilities.goHome)
                Menu(text("Ga werken als…", "Work as…")) {
                    ForEach(Skill.allCases, id: \.self) { skill in
                        Button(skillLabel(skill)) { session.order = .work(skill: skill) }
                    }
                }
                .disabled(!session.backend.capabilities.work)
                Button(text("Geef een voorwerp", "Give an item")) {}
                    .disabled(true)
            }
            if !session.backend.capabilities.goHome || !session.backend.capabilities.work {
                Text(text("Niet beschikbare instructies zijn nog niet aangesloten.",
                          "Unavailable instructions are not connected yet."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text(text("Voorwerpen geven is nog niet beschikbaar: bezoekersinventaris ontbreekt.",
                      "Giving items is unavailable: visitor inventory is not connected."))
                .font(.caption).foregroundStyle(.secondary)
            if let order = session.order {
                HStack {
                    Text("\(text("Geselecteerd", "Selected")): \(orderLabel(order))")
                    Button(text("Wis", "Clear")) { session.order = nil }
                }
                .font(.caption)
            }
        }
    }

    private var finishSummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let result = session.result {
                Text(result.clockResumed
                     ? text("Gesprek beëindigd; de tijd loopt weer.", "Conversation ended; time has resumed.")
                     : text("Gesprek beëindigd; hervatten van de tijd is niet bevestigd.",
                            "Conversation ended; resuming time was not confirmed."))
                switch result.order {
                case .notRequested:
                    EmptyView()
                case .applied:
                    Text(text("Instructie uitgevoerd.", "Instruction applied."))
                case let .alternative(reason, alternative):
                    Text("\(text("Reden", "Reason")): \(reason)")
                    Text("\(text("Alternatief", "Alternative")): \(alternative)")
                case let .rejected(reason):
                    Text("\(text("Instructie geweigerd", "Instruction rejected")): \(reason)")
                case .unavailable:
                    Text(text("Instructie niet beschikbaar.", "Instruction unavailable."))
                }
            }
        }
    }

    private func orderLabel(_ order: WalkAroundConversationBackend.Order) -> String {
        switch order {
        case .goHome: return text("Ga naar huis", "Go home")
        case let .work(skill): return "\(text("Werk", "Work")): \(skillLabel(skill))"
        case .giveItem: return text("Geef een voorwerp", "Give an item")
        }
    }

    private func skillLabel(_ skill: Skill) -> String {
        // Reuse the app's local translations without constructing Preferences,
        // which would read and write the user's defaults.
        switch (skill, session.language) {
        case (.woodWorking, .nl): return "Houtbewerking"
        case (.ironWorking, .nl): return "IJzerbewerking"
        case (.stoneWorking, .nl): return "Steenbewerking"
        case (.buildingEfficiency, .nl): return "Bouwen"
        case (.woodGathering, .nl): return "Hout verzamelen"
        case (.ironGathering, .nl): return "IJzer verzamelen"
        case (.stoneGathering, .nl): return "Steen verzamelen"
        case (.hunting, .nl): return "Jagen"
        case (.farming, .nl): return "Boeren"
        case (.trading, .nl): return "Handelen"
        case (.teaching, .nl): return "Lesgeven"
        case (.woodWorking, .en): return "Woodworking"
        case (.ironWorking, .en): return "Ironworking"
        case (.stoneWorking, .en): return "Stoneworking"
        case (.buildingEfficiency, .en): return "Building"
        case (.woodGathering, .en): return "Wood gathering"
        case (.ironGathering, .en): return "Iron gathering"
        case (.stoneGathering, .en): return "Stone gathering"
        case (.hunting, .en): return "Hunting"
        case (.farming, .en): return "Farming"
        case (.trading, .en): return "Trading"
        case (.teaching, .en): return "Teaching"
        }
    }
}
