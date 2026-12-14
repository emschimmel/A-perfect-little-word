import SwiftUI
import GameCore

/// Integration boundary for a separate visitor; no visitor is represented by a WorkerView.
/// The host must keep both callbacks offline and provide authoritative engine results.
struct WalkAroundConversationBackend {
    enum Order {
        case goHome
        case work(skill: Skill)
        case giveItem(itemID: ID)
    }

    struct Capabilities {
        var canGoHome: @MainActor (ID) -> Bool = { _ in false }
        var availableWorkSkills: @MainActor (ID) -> Set<Skill> = { _ in [] }
    }

    enum OrderResult {
        case notRequested
        case applied
        case deferredUntilTomorrow
        case alternative(reason: String, alternative: String)
        case rejected(reason: String)
        case notSaved(reason: String)
        case unavailable
    }

    struct FinishResult {
        /// True only when the host actually resumed the clock.
        var clockResumed: Bool
        var order: OrderResult

        /// The host can keep this visible after the conversation dismisses.
        func feedback(language: Preferences.Language) -> String? {
            switch order {
            case .notRequested: return nil
            case .applied: return AppLocalization.string("walk.order.applied", language: language)
            case .deferredUntilTomorrow:
                return AppLocalization.string("walk.order.deferred", language: language)
            case let .alternative(reason, alternative): return "\(reason) · \(alternative)"
            case .rejected(let reason), .notSaved(let reason): return reason
            case .unavailable:
                return AppLocalization.string("walk.order.unavailable", language: language)
            }
        }
    }

    var capabilities = Capabilities()
    /// Real, currently selectable items. Reading inventory does not transfer it.
    var giftItems: @MainActor () -> [VisitorItem] = { [] }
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
    let replyLanguage: Preferences.Language
    let previousExchanges: [WalkAroundDialogue.Exchange]
}

typealias WalkAroundDialogueProvider =
    @MainActor (WalkAroundDialogueContext) async throws -> WalkAroundDialogue.Exchange?

@MainActor
final class WalkAroundConversationSession: ObservableObject {
    enum Phase { case ready, active, finished, unavailable }

    let resident: WorkerView?
    let visitorName: String
    let language: Preferences.Language
    let replyLanguage: Preferences.Language
    let backend: WalkAroundConversationBackend
    let provider: WalkAroundDialogueProvider?
    let onFinished: (WalkAroundConversationBackend.FinishResult) -> Void
    private let examples: [WalkAroundDialogue.Exchange]

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var exchanges: [WalkAroundDialogue.Exchange] = []
    @Published private(set) var loading = false
    @Published var order: WalkAroundConversationBackend.Order?
    @Published private(set) var result: WalkAroundConversationBackend.FinishResult?
    private var generationTask: Task<Void, Never>?

    init(snapshot: WorldSnapshot, residentID: ID, visitorName: String,
         language: Preferences.Language, backend: WalkAroundConversationBackend,
         provider: WalkAroundDialogueProvider?,
         onFinished: @escaping (WalkAroundConversationBackend.FinishResult) -> Void) {
        resident = snapshot.workers.first { $0.id == residentID }
        self.visitorName = visitorName
        self.language = language
        replyLanguage = resident?.conversationLanguage.map(Preferences.Language.init) ?? language
        self.backend = backend
        self.provider = provider
        self.onFinished = onFinished
        let index = Int.random(in: 0..<WalkAroundDialogue.exampleCount)
        examples = WalkAroundDialogue.exchanges(at: index, visitorLanguage: language,
                                                 villagerLanguage: replyLanguage) ?? []
    }

    func begin() {
        guard phase == .ready else { return }
        guard let resident, backend.begin(resident.id) else {
            phase = .unavailable
            return
        }
        phase = .active
    }

    func requestNext() {
        guard phase == .active, !loading else { return }
        loading = true
        generationTask = Task { await next() }
    }

    private func next() async {
        guard phase == .active, let resident, exchanges.count < 5 else { loading = false; return }
        let context = WalkAroundDialogueContext(resident: resident, visitorName: visitorName,
                                                language: language, replyLanguage: replyLanguage,
                                                previousExchanges: exchanges)
        let generated: WalkAroundDialogue.Exchange?
        if let provider {
            generated = try? await provider(context)
        } else {
            generated = nil
        }
        // A delayed local model must not add messages after Bye or dismissal.
        guard phase == .active else { loading = false; return }
        let index = exchanges.count
        let example = examples.indices.contains(index) ? examples[index] : nil
        let exchange: WalkAroundDialogue.Exchange?
        if resident.conversationLanguage != nil, let generated, let example {
            exchange = .init(visitor: generated.visitor, villager: example.villager)
        } else {
            exchange = generated ?? example
        }
        if let exchange {
            exchanges.append(exchange)
        }
        loading = false
        if exchanges.count == 5 { finish() }
    }

    func finish() {
        guard phase == .active, let resident else { return }
        // Change phase before invoking the host, which may dismiss the view.
        phase = .finished
        generationTask?.cancel()
        generationTask = nil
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
    @EnvironmentObject private var preferences: Preferences
    private let dismiss: () -> Void
    private let snapshot: WorldSnapshot
    private let isTelephone: Bool

    init(snapshot: WorldSnapshot, residentID: ID, visitorName: String,
         language: Preferences.Language,
         isTelephone: Bool = false,
         backend: WalkAroundConversationBackend = .unavailable,
         dialogueProvider: WalkAroundDialogueProvider? = nil,
         onFinished: @escaping (WalkAroundConversationBackend.FinishResult) -> Void = { _ in },
         dismiss: @escaping () -> Void) {
        _session = StateObject(wrappedValue: WalkAroundConversationSession(
            snapshot: snapshot, residentID: residentID, visitorName: visitorName,
            language: language, backend: backend, provider: dialogueProvider,
            onFinished: onFinished))
        self.dismiss = dismiss
        self.snapshot = snapshot
        self.isTelephone = isTelephone
    }

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: session.language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(text("Gesprek"))
                .font(.title2.bold())
            if let resident = session.resident {
                Text("\(session.visitorName) · \(resident.name)")
                    .font(.headline)
                Text("\(text("Activiteit")): \(resident.activityText)")
                    .foregroundStyle(.secondary)
            }

            if isTelephone, session.phase == .active,
               let resident = session.resident,
               let current = snapshot.workers.first(where: { $0.id == resident.id }),
               !current.isDead, current.kind == .adult,
               current.position == nil, current.insideBuildingID != nil,
               current.dinnerLocation != .garden {
                HStack {
                    TelephoneIndoorPortrait(worker: current)
                        .frame(width: 92, height: 110)
                    Text(text("Inwoner aan de telefoon (illustratie; kamer onbekend)."))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            switch session.phase {
            case .ready:
                ProgressView()
            case .unavailable:
                Text(text("Gesprek niet beschikbaar: de inwoner ontbreekt of de tijd kon niet worden gepauzeerd."))
                Button(text("Sluit"), action: dismiss)
            case .active, .finished:
                transcript
                Text(text("Gesprekstekst voert geen acties uit; alleen gekozen instructies tellen."))
                    .font(.caption).foregroundStyle(.secondary)
                Text(preferences.localDialogueStatus)
                    .font(.caption).foregroundStyle(.secondary)
                if session.phase == .active {
                    instructionControls
                    HStack {
                        Button(WalkAroundDialogue.byeLabel(language: session.language)) {
                            session.finish()
                        }
                        Spacer()
                        Button(text("Verder praten")) {
                            session.requestNext()
                        }
                        .disabled(session.loading)
                    }
                } else {
                    finishSummary
                    Button(text("Sluit"), action: dismiss)
                }
            }
        }
        .padding(20)
        .frame(minWidth: 420, idealWidth: 520, minHeight: 320)
        .onAppear { session.begin() }
        .onChange(of: session.phase) { _, phase in
            if phase == .finished { dismiss() }
        }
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
        .accessibilityLabel(text("Gesprek"))
    }

    private var instructionControls: some View {
        let giftChoices = Dictionary(grouping: session.backend.giftItems(), by: \.kind)
        let residentID = session.resident?.id ?? 0
        let availableWorkSkills = session.backend.capabilities.availableWorkSkills(residentID)
        return VStack(alignment: .leading, spacing: 8) {
            Text(text("Instructies")).font(.headline)
            Text(text("Een gekozen instructie wordt pas bij het sluiten doorgegeven."))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Button(text("Ga naar huis")) { session.order = .goHome }
                    .disabled(!session.backend.capabilities.canGoHome(session.resident?.id ?? 0))
                Menu(text("Ga werken als…")) {
                    ForEach(Skill.allCases.filter { availableWorkSkills.contains($0) }, id: \.self) { skill in
                        Button("\(skillLabel(skill)) · \(skillLevelLabel(skill))") {
                            session.order = .work(skill: skill)
                        }
                    }
                }
                .disabled(session.resident == nil || availableWorkSkills.isEmpty)
                Menu(text("Geef een voorwerp")) {
                    ForEach(VisitorItemKind.allCases, id: \.self) { kind in
                        if let items = giftChoices[kind], let item = items.first {
                            Button("\(WalkCommerceText.item(kind, language: session.language)) × \(items.count)") {
                                session.order = .giveItem(itemID: item.id)
                            }
                        }
                    }
                }
                .disabled(giftChoices.isEmpty)
            }
            if session.resident.map({ !session.backend.capabilities.canGoHome($0.id) }) ?? true {
                Text(text("Alleen instructies die nu uitvoerbaar zijn, kunnen worden gekozen."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if giftChoices.isEmpty {
                Text(text("Geen voorwerpen beschikbaar om te geven."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let order = session.order {
                HStack {
                    Text("\(text("Geselecteerd")): \(orderLabel(order))")
                    Button(text("Wis")) { session.order = nil }
                }
                .font(.caption)
            }
        }
    }

    private var finishSummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let result = session.result {
                Text(result.clockResumed
                     ? text("Gesprek beëindigd; de tijd loopt weer.")
                     : text("Gesprek beëindigd; hervatten van de tijd is niet bevestigd."))
                switch result.order {
                case .notRequested:
                    EmptyView()
                case .applied:
                    Text(text("Instructie uitgevoerd."))
                case .deferredUntilTomorrow:
                    Text(text("De werkopdracht is uitgesteld tot morgen om 07:00."))
                case let .alternative(reason, alternative):
                    Text("\(text("Reden")): \(reason)")
                    Text("\(text("Alternatief")): \(alternative)")
                case let .rejected(reason):
                    Text("\(text("Instructie geweigerd")): \(reason)")
                case let .notSaved(reason):
                    Text(reason).foregroundStyle(.red)
                case .unavailable:
                    Text(text("Instructie niet beschikbaar."))
                }
            }
        }
    }

    private func orderLabel(_ order: WalkAroundConversationBackend.Order) -> String {
        switch order {
        case .goHome: return text("Ga naar huis")
        case let .work(skill):
            return "\(text("Werk")): \(skillLabel(skill)) · \(skillLevelLabel(skill))"
        case .giveItem(let itemID):
            let label = text("Geef een voorwerp")
            guard let item = session.backend.giftItems().first(where: { $0.id == itemID }) else { return label }
            return "\(label): \(WalkCommerceText.item(item.kind, language: session.language))"
        }
    }

    private func skillLabel(_ skill: Skill) -> String {
        AppLocalization.string(skill.rawValue, language: session.language)
    }

    private func skillLevelLabel(_ skill: Skill) -> String {
        let level = session.resident?.skills.first(where: { $0.skill == skill })?.level ?? 0
        return AppLocalization.format("walk.skillLevel", language: session.language, level)
    }
}
