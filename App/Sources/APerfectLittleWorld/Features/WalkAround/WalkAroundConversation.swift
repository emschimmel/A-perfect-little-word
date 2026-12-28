import SwiftUI
import GameCore

enum WalkResidentInstructionText {
    static func homeFailure(_ error: VisitorOrderError, language: Preferences.Language) -> String {
        func text(_ key: String) -> String { AppLocalization.string(key, language: language) }
        return switch error {
        case .gameOver: text("Het spel is afgelopen.")
        case .simulationFailed: text("De simulatie is gestopt door een fout.")
        case .residentNotFound, .residentDead: text("De inwoner is niet beschikbaar.")
        case .householdNotFound: text("Het huishouden ontbreekt.")
        case .alreadyHome: text("De inwoner is al thuis.")
        case .alreadyReturningHome: text("De inwoner is al onderweg naar huis.")
        case .outsideSupportedTime: text("Deze opdracht kan op dit tijdstip niet worden uitgevoerd.")
        case .unsupportedActivity: text("De huidige activiteit kan niet worden onderbroken.")
        case .locationUnavailable: text("De huidige locatie is niet beschikbaar.")
        case .homeUnreachable: text("De woning is niet bereikbaar.")
        case .cannotReachHomeBeforeMidnight: text("De inwoner kan voor middernacht niet thuiskomen.")
        case .interruptionFailed: text("De huidige opdracht kon niet veilig worden onderbroken.")
        case .invalidCraftReservation: text("De gereserveerde grondstoffen voor het ambacht kloppen niet.")
        case .scavengerRewardUnavailable: text("visitorOrder.scavengerRewardUnavailable")
        }
    }
}

/// Integration boundary for a separate visitor; no visitor is represented by a WorkerView.
/// The host must keep both callbacks offline and provide authoritative engine results.
struct WalkAroundConversationBackend {
    enum Order {
        case goHome
        case work(option: ResidentWorkInstructionOption)
    }

    struct Capabilities {
        var homeAvailability: @MainActor (ID) -> Result<Void, WalkResidentInstructionFailure> = {
            _ in .failure(.unavailable)
        }
        var availableWorkOptions: @MainActor
            (ID) -> Result<[ResidentWorkInstructionOption], WalkResidentInstructionFailure> = {
                _ in .failure(.unavailable)
            }
    }

    enum OrderResult {
        case notRequested
        case applied
        case awaitingRemoteResult
        case workOrdered
        case queuedUntilBusStop
        case residentDied
        case materialShortage(ResidentWorkInstructionHomeState)
        case deferredUntilTomorrow
        case alternative(reason: String, alternative: String)
        case rejected(reason: String)
        case notSaved(reason: String)
        case unavailable
    }

    struct FinishResult {
        /// True when the clock is running after the conversation.
        var clockResumed: Bool
        var order: OrderResult
        var clockWasPaused = true

        /// The host can keep this visible after the conversation dismisses.
        func feedback(language: Preferences.Language) -> String? {
            switch order {
            case .notRequested: return nil
            case .applied: return AppLocalization.string("walk.order.applied", language: language)
            case .awaitingRemoteResult: return AppLocalization.string("walk.stock.pending", language: language)
            case .workOrdered: return AppLocalization.string("walk.work.issued", language: language)
            case .queuedUntilBusStop: return AppLocalization.string("walk.order.busQueued", language: language)
            case .residentDied: return AppLocalization.string("walk.work.residentDied", language: language)
            case .materialShortage(let homeState):
                let stateKey: String
                switch homeState {
                case .notReturning: stateKey = "walk.work.homeState.unknown"
                case .travellingHome: stateKey = "walk.work.homeState.travelling"
                case .sleepingAtHome: stateKey = "walk.work.homeState.sleeping"
                }
                return AppLocalization.format(
                    "walk.work.materialShortage",
                    language: language,
                    AppLocalization.string(stateKey, language: language)
                )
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
    var giftRequests: @MainActor (ID) async -> Result<[VisitorGiftRequest], WalkCommerceFailure> = {
        _ in .failure(.unavailable)
    }
    enum GiftResult {
        case delivered
        case pending
    }

    var give: @MainActor (ID, [ID]) async -> Result<GiftResult, WalkCommerceFailure> = {
        _, _ in .failure(.unavailable)
    }
    /// Begin a validated conversation, pausing only outside multiplayer.
    var begin: (_ residentID: ID) -> Bool
    /// Called once after a successful begin, including dismissal by the host.
    /// Resume a locally paused clock, then apply the optional order
    /// (D-531/D-532); multiplayer keeps the clock running (D-835).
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
    var selectedVisitor: String? = nil
}

typealias WalkAroundDialogueProvider =
    @MainActor (WalkAroundDialogueContext) async throws -> WalkAroundDialogue.Exchange?

@MainActor
final class WalkAroundConversationSession: ObservableObject {
    enum Phase { case ready, active, finished, unavailable }
    enum TranscriptEntry {
        case exchange(WalkAroundDialogue.Exchange)
        case residentMessage(String)

        var spokenText: String {
            switch self {
            case .exchange(let exchange): return exchange.villager
            case .residentMessage(let message): return message
            }
        }
    }

    let resident: WorkerView?
    let visitorName: String
    let language: Preferences.Language
    let replyLanguage: Preferences.Language
    let backend: WalkAroundConversationBackend
    let provider: WalkAroundDialogueProvider?
    let onFinished: (WalkAroundConversationBackend.FinishResult) -> Void
    private let close: () -> Void
    private let examples: [WalkAroundDialogue.Exchange]
    private let allSuggestions: [WalkAroundDialogue.Suggestion]
    private static var previousExampleIndex: Int?

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var exchanges: [WalkAroundDialogue.Exchange] = []
    @Published private(set) var transcript: [TranscriptEntry] = []
    @Published private(set) var suggestions: [WalkAroundDialogue.Suggestion] = []
    @Published private(set) var loading = false
    @Published var order: WalkAroundConversationBackend.Order?
    @Published private(set) var result: WalkAroundConversationBackend.FinishResult?
    private var generationTask: Task<Void, Never>?
    private var usedSuggestionIDs: Set<Int> = []
    private var providerAvailable = true
    private var isClosed = false
    private var isBeginning = false
    private var didBegin = false
    private var didFinish = false
    private var closingOrder: WalkAroundConversationBackend.Order?

    init(snapshot: WorldSnapshot, residentID: ID, visitorName: String,
         language: Preferences.Language, backend: WalkAroundConversationBackend,
         provider: WalkAroundDialogueProvider?,
         onFinished: @escaping (WalkAroundConversationBackend.FinishResult) -> Void,
         close: @escaping () -> Void = {}) {
        resident = snapshot.workers.first { $0.id == residentID }
        self.visitorName = visitorName
        self.language = language
        replyLanguage = resident?.conversationLanguage.map(Preferences.Language.init) ?? language
        self.backend = backend
        self.provider = provider
        self.onFinished = onFinished
        self.close = close
        let choices = (0..<WalkAroundDialogue.exampleCount).filter {
            WalkAroundDialogue.exampleCount == 1 || $0 != Self.previousExampleIndex
        }
        let index = choices.randomElement() ?? 0
        Self.previousExampleIndex = index
        examples = WalkAroundDialogue.exchanges(at: index, visitorLanguage: language,
                                                 villagerLanguage: replyLanguage) ?? []
        allSuggestions = WalkAroundDialogue.suggestions(visitorLanguage: language, villagerLanguage: replyLanguage)
    }

    func begin() {
        guard phase == .ready, !isClosed, !isBeginning else { return }
        guard let resident else {
            phase = .unavailable
            return
        }
        isBeginning = true
        let started = backend.begin(resident.id)
        isBeginning = false
        guard started else {
            if !isClosed { phase = .unavailable }
            return
        }
        didBegin = true
        // The host can remove the view synchronously while begin is in flight.
        if isClosed {
            finishStartedConversation()
            return
        }
        phase = .active
    }

    func requestNext(_ selection: WalkAroundDialogue.Suggestion? = nil) {
        guard phase == .active, !loading else { return }
        let selected: WalkAroundDialogue.Suggestion?
        if exchanges.isEmpty {
            guard selection == nil else { return }
            selected = nil
        } else {
            guard let selection, let current = suggestions.first(where: { $0.id == selection.id }),
                  !usedSuggestionIDs.contains(current.id) else { return }
            selected = current
            usedSuggestionIDs.insert(current.id)
            suggestions = []
        }
        loading = true
        generationTask = Task { await next(selected) }
    }

    private func next(_ selection: WalkAroundDialogue.Suggestion?) async {
        guard phase == .active, !Task.isCancelled,
              let resident, exchanges.count < 5 else { return }
        let context = WalkAroundDialogueContext(resident: resident, visitorName: visitorName,
                                                language: language, replyLanguage: replyLanguage,
                                                previousExchanges: exchanges,
                                                selectedVisitor: selection?.exchange.visitor)
        let generated: WalkAroundDialogue.Exchange?
        // The curated bilingual exchanges guarantee D-589's reply language.
        // Mixing a generated question with an unrelated translated answer is
        // incoherent, and a model's language cannot be verified from its text.
        if !exchanges.isEmpty, providerAvailable, resident.conversationLanguage == nil, let provider {
            generated = try? await provider(context)
        } else {
            generated = nil
        }
        // A delayed local model must not add messages after Bye or dismissal.
        guard phase == .active, !Task.isCancelled else { return }
        let exchange: WalkAroundDialogue.Exchange?
        if let generated {
            exchange = selection.map { .init(visitor: $0.exchange.visitor, villager: generated.villager) } ?? generated
        } else {
            // Once generation fails, do not repeat a potentially 30-second
            // failure on every click. Use the paired example response.
            if !exchanges.isEmpty { providerAvailable = false }
            exchange = selection?.exchange ?? examples.first
        }
        if let exchange {
            exchanges.append(exchange)
            transcript.append(.exchange(exchange))
            if exchanges.count == 1 {
                let giftRequests = await backend.giftRequests(resident.id)
                guard phase == .active, !Task.isCancelled else { return }
                switch giftRequests {
                case .success(let candidates):
                    if let request = candidates.randomElement() {
                        let name: String
                        switch request {
                        case .item(let kind): name = WalkCommerceText.item(kind, language: replyLanguage)
                        case .food(let kind): name = WalkCommerceText.food(kind, language: replyLanguage)
                        case .crafted(let subtype): name = WalkCommerceText.crafted(subtype, language: replyLanguage)
                        }
                        transcript.append(.residentMessage(AppLocalization.format(
                            "walk.gift.request", language: replyLanguage, resident.name, name)))
                    }
                case .failure(let failure):
                    transcript.append(.residentMessage(
                        WalkCommerceText.message(failure, language: replyLanguage)))
                }
            }
        }
        loading = false
        generationTask = nil
        if exchanges.count == 5 {
            finish()
        } else {
            let usedLines = Set(exchanges.map(\.visitor))
            suggestions = Array(allSuggestions.filter {
                !usedSuggestionIDs.contains($0.id) && !usedLines.contains($0.exchange.visitor)
            }.shuffled().prefix(3))
        }
    }

    func recordGiftThanks() {
        guard phase == .active, let resident else { return }
        transcript.append(.residentMessage(
            AppLocalization.format("walk.gift.thanks", language: replyLanguage, resident.name)
        ))
    }

    func finish(dismissView: Bool = true) {
        guard !isClosed else { return }
        isClosed = true
        closingOrder = order
        phase = .finished
        generationTask?.cancel()
        generationTask = nil
        loading = false
        // Close before handing the frozen, typed selection to the host. A
        // reentrant onDisappear must not finish the conversation a second time.
        if dismissView { close() }
        finishStartedConversation()
    }

    private func finishStartedConversation() {
        guard didBegin, !didFinish, let resident else { return }
        didFinish = true
        let outcome = backend.finish(resident.id, closingOrder)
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
    @State private var speaking = false
    @State private var speechTask: Task<Void, Never>?
    @State private var giftKind: VisitorItemKind?
    @State private var giftFood: FoodKind?
    @State private var giftSubtype: CraftedProductSubtype?
    @State private var giftQuantity = "1"
    @State private var giftError: String?
    @State private var givingGift = false
    private let dismiss: () -> Void
    private let snapshot: WorldSnapshot
    private let isTelephone: Bool
    private let onSessionAppear: (WalkAroundConversationSession) -> Void
    private let onSessionDisappear: (WalkAroundConversationSession) -> Void

    init(snapshot: WorldSnapshot, residentID: ID, visitorName: String,
         language: Preferences.Language,
         isTelephone: Bool = false,
         backend: WalkAroundConversationBackend = .unavailable,
         dialogueProvider: WalkAroundDialogueProvider? = nil,
         onFinished: @escaping (WalkAroundConversationBackend.FinishResult) -> Void = { _ in },
         onSessionAppear: @escaping (WalkAroundConversationSession) -> Void = { _ in },
         onSessionDisappear: @escaping (WalkAroundConversationSession) -> Void = { _ in },
         dismiss: @escaping () -> Void) {
        _session = StateObject(wrappedValue: WalkAroundConversationSession(
            snapshot: snapshot, residentID: residentID, visitorName: visitorName,
            language: language, backend: backend, provider: dialogueProvider,
            onFinished: onFinished, close: dismiss))
        self.dismiss = dismiss
        self.snapshot = snapshot
        self.isTelephone = isTelephone
        self.onSessionAppear = onSessionAppear
        self.onSessionDisappear = onSessionDisappear
    }

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: session.language)
    }

    private var residentIsAvailable: Bool {
        guard let id = session.resident?.id else { return false }
        return snapshot.workers.contains { $0.id == id && !$0.isDead }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(text("Gesprek"))
                .font(.title2.bold())
            switch session.phase {
            case .ready:
                ProgressView()
            case .unavailable:
                Text(text("walk.chat.unavailable"))
                Button(text("Sluit"), action: dismiss)
            case .active, .finished:
                HStack(alignment: .top, spacing: 20) {
                    partnerColumn
                        .frame(width: 280, alignment: .topLeading)
                    Divider()
                    conversationColumn
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }
        }
        .padding(20)
        .frame(minWidth: 420, idealWidth: 760, minHeight: 320)
        .onAppear {
            onSessionAppear(session)
            session.begin()
            // The greeting is already exchanged when the conversation opens.
            if session.phase == .active, session.exchanges.isEmpty { session.requestNext() }
        }
        .onChange(of: session.transcript.count) { _, _ in startSpeaking() }
        .onChange(of: residentIsAvailable) { _, available in
            if !available { session.finish() }
        }
        .onDisappear {
            speechTask?.cancel()
            session.finish(dismissView: false)
            onSessionDisappear(session)
        }
    }

    /// Left: the conversation partner with a face, then activity and instructions.
    private var partnerColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let resident = session.resident {
                let current = snapshot.workers.first(where: { $0.id == resident.id }) ?? resident
                VStack(alignment: .leading, spacing: 6) {
                    Text(current.name).font(.headline)
                    SpeakingFacePortrait(
                        skin: Color(nsColor: Palette.color(WorkerFigureAppearance.skinHex(for: current))),
                        hair: Color(nsColor: Palette.color(WorkerFigureAppearance.hairHex)),
                        clothes: Color(nsColor: Palette.color(WorkerFigureAppearance.clothingHex(for: current))),
                        longHair: current.sex == .female, speaking: speaking, width: 120)
                    Text("\(text("chat.activity.label")): \(text(AppLocalization.PresentationKeys.activity(current.activity)))")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if isTelephone, current.position == nil, current.dinnerLocation != .garden {
                        Text(text("Inwoner aan de telefoon (illustratie; kamer onbekend)."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if session.phase == .active {
                ScrollView {
                    instructionControls
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    /// Right: the conversation itself and its controls.
    private var conversationColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let resident = session.resident {
                Text("\(session.visitorName) · \(resident.name)").font(.headline)
            }
            transcript
            if let giftError {
                Text(giftError)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }
            Text(text("Gesprekstekst voert geen acties uit; alleen gekozen instructies tellen."))
                .font(.caption).foregroundStyle(.secondary)
            Text(dialogueStatus)
                .font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if session.phase == .active {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(session.suggestions) { suggestion in
                        Button {
                            session.requestNext(suggestion)
                        } label: {
                            Text(suggestion.exchange.visitor)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .disabled(session.loading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Button(WalkAroundDialogue.byeLabel(language: session.language)) {
                        session.finish()
                    }
                }
            } else {
                finishSummary
                Button(text("Sluit"), action: dismiss)
            }
        }
    }

    private func startSpeaking() {
        guard let line = session.transcript.last?.spokenText else { return }
        speechTask?.cancel()
        speaking = true
        let seconds = min(6.0, max(1.5, Double(line.count) * 0.06))
        speechTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { speaking = false }
        }
    }

    private var dialogueStatus: String {
        if session.resident?.conversationLanguage != nil {
            return text("Voorbeeldgesprek: het antwoord gebruikt de taal van de inwoner.")
        }
        return preferences.localizedLocalDialogueStatus
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(session.transcript.enumerated()), id: \.offset) { index, entry in
                        switch entry {
                        case .exchange(let exchange):
                            VStack(alignment: .leading, spacing: 10) {
                                Text("\(session.visitorName): \(exchange.visitor)")
                                Text("\(session.resident?.name ?? ""): \(exchange.villager)")
                            }
                            .id(index)
                        case .residentMessage(let message):
                            Text(message).id(index)
                        }
                    }
                    if session.loading { ProgressView() }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: session.transcript.count) { _, count in
                if count > 0 { proxy.scrollTo(count - 1, anchor: .bottom) }
            }
        }
        .frame(minHeight: 100, maxHeight: 300)
        .accessibilityLabel(text("Gesprek"))
    }

    private var instructionControls: some View {
        let giftChoices = Dictionary(grouping: session.backend.giftItems(), by: \.kind)
        let residentID = session.resident?.id ?? 0
        let homeAvailability = session.backend.capabilities.homeAvailability(residentID)
        let workOptionsResult = session.backend.capabilities.availableWorkOptions(residentID)
        let availableWorkOptions: [ResidentWorkInstructionOption]
        let workOptionsFailure: WalkResidentInstructionFailure?
        switch workOptionsResult {
        case .success(let options):
            availableWorkOptions = options
            workOptionsFailure = nil
        case .failure(let failure):
            availableWorkOptions = []
            workOptionsFailure = failure
        }
        return VStack(alignment: .leading, spacing: 8) {
            Text(text("Instructies")).font(.headline)
            Text(text("Een gekozen instructie wordt pas bij het sluiten doorgegeven."))
                .font(.caption).foregroundStyle(.secondary)
            VStack(spacing: 8) {
                Button {
                    giftKind = nil
                    session.order = .goHome
                } label: {
                    instructionLabel("Ga naar huis", symbol: "house.fill")
                }
                .buttonStyle(.plain)
                .disabled((try? homeAvailability.get()) == nil)
                Menu {
                    ForEach(Array(availableWorkOptions.enumerated()), id: \.offset) { _, option in
                        Button {
                            giftKind = nil
                            session.order = .work(option: option)
                        } label: {
                            Label(workOptionLabel(option), systemImage: workOptionSymbol(option.task))
                        }
                    }
                } label: {
                    instructionLabel("Ga werken als…", symbol: "hammer.fill", menu: true)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(session.resident == nil || availableWorkOptions.isEmpty)
                Menu {
                    ForEach(VisitorItemKind.allCases, id: \.self) { kind in
                        if let items = giftChoices[kind], !items.isEmpty {
                            if kind == .food {
                                ForEach(FoodKind.allCases, id: \.self) { food in
                                    let count = items.filter { ($0.foodKind ?? .bread) == food }.count
                                    if count > 0 {
                                        Button {
                                            giftKind = kind
                                            giftFood = food
                                            giftSubtype = nil
                                            giftQuantity = "1"
                                        } label: {
                                            Label("\(WalkCommerceText.food(food, language: session.language)) × \(count)",
                                                  systemImage: giftSymbol(kind))
                                        }
                                    }
                                }
                            } else if items.contains(where: { $0.craftedSubtype != nil }) {
                                ForEach(CraftedProductSubtype.allCases.filter { $0.itemKind == kind }, id: \.self) { subtype in
                                    let count = items.filter { $0.craftedSubtype == subtype }.count
                                    if count > 0 {
                                        Button {
                                            giftKind = kind
                                            giftFood = nil
                                            giftSubtype = subtype
                                            giftQuantity = "1"
                                        } label: {
                                            Label("\(WalkCommerceText.crafted(subtype, language: session.language)) × \(count)",
                                                  systemImage: giftSymbol(kind))
                                        }
                                    }
                                }
                            } else {
                                Button {
                                    giftKind = kind
                                    giftFood = nil
                                    giftSubtype = nil
                                    giftQuantity = "1"
                                } label: {
                                    Label("\(WalkCommerceText.item(kind, language: session.language)) × \(items.count)",
                                          systemImage: giftSymbol(kind))
                                }
                            }
                        }
                    }
                } label: {
                    instructionLabel("Geef een voorwerp", symbol: "gift.fill", menu: true)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled(giftChoices.isEmpty || givingGift)
            }

            if let giftKind, let choices = giftChoices[giftKind] {
                let items = choices.filter {
                    (giftKind != .food || ($0.foodKind ?? .bread) == giftFood) &&
                        (giftSubtype == nil || $0.craftedSubtype == giftSubtype)
                }
                if !items.isEmpty {
                    Text(giftFood.map { WalkCommerceText.food($0, language: session.language) }
                         ?? giftSubtype.map { WalkCommerceText.crafted($0, language: session.language) }
                         ?? WalkCommerceText.item(giftKind, language: session.language))
                        .font(.subheadline)
                    WalkQuantityPicker(value: $giftQuantity, maximum: items.count, language: session.language)
                    if Int(giftQuantity).map({ $0 > 0 && $0 <= items.count }) != true {
                        Text(text("walk.quantity.invalid")).font(.caption).foregroundStyle(.red)
                    }
                    Button(text("walk.gift.give")) {
                        guard !givingGift, session.phase == .active, let resident = session.resident,
                              let count = Int(giftQuantity), count > 0, count <= items.count else { return }
                        let itemIDs = Array(items.prefix(count).map(\.id))
                        givingGift = true
                        giftError = text("walk.stock.pending")
                        Task { @MainActor in
                            let result = await session.backend.give(resident.id, itemIDs)
                            givingGift = false
                            guard session.phase == .active, session.resident?.id == resident.id else { return }
                            switch result {
                            case .success(.delivered):
                                giftError = nil
                                session.recordGiftThanks()
                                self.giftKind = nil
                                giftQuantity = "1"
                            case .success(.pending):
                                giftError = text("walk.stock.pending")
                                self.giftKind = nil
                                giftQuantity = "1"
                            case .failure(let failure):
                                giftError = WalkCommerceText.message(failure, language: session.language)
                            }
                        }
                    }
                    .disabled(givingGift || Int(giftQuantity).map { $0 > 0 && $0 <= items.count } != true)
                }
            }
            if case .failure(let failure) = homeAvailability {
                Text(homeInstructionFailureText(failure))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let workOptionsFailure {
                Text(workInstructionFailureText(workOptionsFailure))
                    .font(.caption).foregroundStyle(.secondary)
            } else if availableWorkOptions.isEmpty {
                Text(text("walk.work.noOptionsAvailable"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if giftChoices.isEmpty {
                Text(text("Geen voorwerpen beschikbaar om te geven."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let order = session.order {
                HStack {
                    Text("\(text("Geselecteerd")): \(orderLabel(order))")
                    Button {
                        session.order = nil
                        giftKind = nil
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(.plain)
                    .help(text("Wis"))
                    .accessibilityLabel(text("Wis"))
                }
                .font(.caption)
            }
        }
    }

    private func instructionLabel(_ key: String, symbol: String, menu: Bool = false) -> some View {
        HStack {
            Label(text(key), systemImage: symbol)
            Spacer(minLength: 4)
            if menu { Image(systemName: "chevron.up.chevron.down").font(.caption) }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlColor), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.35)))
        .contentShape(Rectangle())
    }

    private func workOptionSymbol(_ task: ResidentWorkInstructionTask) -> String {
        switch task {
        case .wood, .plants: "leaf.fill"
        case .iron: "gearshape.fill"
        case .stone: "mountain.2.fill"
        case .hunting: "pawprint.fill"
        case .craftWood, .craftIron, .craftStone, .builder: "hammer.fill"
        case .farm: "building.2.fill"
        case .market: "cart.fill"
        case .teacher, .student: "book.fill"
        }
    }

    private func giftSymbol(_ kind: VisitorItemKind) -> String {
        switch kind {
        case .food: "fork.knife"
        case .wood: "leaf.fill"
        case .iron: "gearshape.fill"
        case .stone: "mountain.2.fill"
        case .bricks, .fence: "square.stack.3d.up.fill"
        case .nails, .shovel, .pickaxe: "hammer.fill"
        case .pencil: "pencil"
        case .gun: "target"
        case .grindingStone: "circle.grid.cross.fill"
        case .furniture: "chair.lounge.fill"
        case .woodDecoration: "leaf.fill"
        case .ironDecoration: "gearshape.fill"
        case .stoneDecoration: "mountain.2.fill"
        case .wool: "circle.grid.3x3.fill"
        }
    }

    private var finishSummary: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let result = session.result {
                if result.clockWasPaused {
                    Text(result.clockResumed
                         ? text("Gesprek beëindigd; de tijd loopt weer.")
                         : text("Gesprek beëindigd; hervatten van de tijd is niet bevestigd."))
                } else if result.clockResumed {
                    Text(text("walk.chat.timeRunning"))
                }
                switch result.order {
                case .notRequested:
                    EmptyView()
                case .applied:
                    Text(text("Instructie uitgevoerd."))
                case .awaitingRemoteResult:
                    Text(text("walk.stock.pending"))
                case .workOrdered:
                    Text(text("walk.work.issued"))
                case .queuedUntilBusStop:
                    Text(text("walk.order.busQueued"))
                case .residentDied:
                    Text(text("walk.work.residentDied"))
                case .materialShortage(let homeState):
                    Text(materialShortageText(homeState))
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
        case let .work(option):
            return "\(text("Werk")): \(workOptionLabel(option))"
        }
    }

    private func workOptionLabel(_ option: ResidentWorkInstructionOption) -> String {
        let taskKey: String
        switch option.task {
        case .wood: taskKey = "walk.workTask.wood"
        case .iron: taskKey = "walk.workTask.iron"
        case .stone: taskKey = "walk.workTask.stone"
        case .hunting: taskKey = "walk.workTask.hunting"
        case .plants: taskKey = "walk.workTask.plants"
        case .craftWood: taskKey = "walk.workTask.craftWood"
        case .craftIron: taskKey = "walk.workTask.craftIron"
        case .craftStone: taskKey = "walk.workTask.craftStone"
        case .farm: taskKey = "walk.workTask.farm"
        case .market: taskKey = "walk.workTask.market"
        case .builder: taskKey = "walk.workTask.builder"
        case .teacher: taskKey = "walk.workTask.teacher"
        case .student: taskKey = "walk.workTask.student"
        }
        let workplace: String
        if option.task == .builder, option.workplaceID != nil {
            var details: [String] = []
            if let name = option.workplaceName, !name.isEmpty {
                details.append(name)
            }
            if let type = option.workplaceType {
                details.append(text(AppLocalization.PresentationKeys.buildingType(type)))
            }
            if let position = option.workplacePosition {
                details.append("(\(position.x), \(position.y))")
            }
            if details.isEmpty, let id = option.workplaceID {
                workplace = AppLocalization.format("walk.work.projectID", language: session.language, id)
            } else {
                workplace = details.joined(separator: " · ")
            }
        } else if let workplaceID = option.workplaceID,
           let building = snapshot.buildings.first(where: { $0.id == workplaceID }) {
            let name = building.name.flatMap { $0.isEmpty ? nil : $0 } ?? text(AppLocalization.PresentationKeys.buildingType(building.type))
            workplace = [.market, .teacher, .student].contains(option.task)
                ? "\(name) (\(building.position.x), \(building.position.y))"
                : name
        } else if option.workplaceID == nil {
            workplace = text("walk.work.noWorkplace")
        } else {
            workplace = text("walk.work.workplaceUnavailable")
        }
        let skill = option.studySkill ?? option.task.skill
        let skillName: String
        switch skill {
        case .trading: skillName = text("walk.skill.trading")
        case .teaching: skillName = text("walk.skill.teaching")
        default: skillName = text(AppLocalization.PresentationKeys.skill(skill))
        }
        return AppLocalization.format(
            "walk.work.optionFormat",
            language: session.language,
            AppLocalization.string(taskKey, language: session.language),
            "\(skillName) \(AppLocalization.format("walk.skillLevel", language: session.language, option.skillLevel))",
            workplace
        )
    }

    private func workInstructionFailureText(_ failure: WalkResidentInstructionFailure) -> String {
        switch failure {
        case .contextChanged:
            return text("Het gesprek of spel is veranderd.")
        case .unavailable, .unsupportedSkill, .saveFailed:
            return text("walk.work.optionsUnavailable")
        case .home, .gathering, .crafting:
            return text("walk.work.optionsUnavailable")
        case .workInstruction(let error):
            let key: String
            switch error {
            case .scavengerRewardUnavailable: key = "visitorOrder.scavengerRewardUnavailable"
            case .gameOver: key = "Het spel is afgelopen."
            case .simulationFailed: key = "De simulatie is gestopt door een fout."
            case .residentNotFound, .residentDead: key = "De inwoner is niet beschikbaar."
            case .householdNotFound: key = "Het huishouden ontbreekt."
            case .noWorkplace: key = "walk.work.noMatchingWorkplace"
            case .workplaceFull: key = "walk.work.workplaceFull"
            case .routeUnavailable: key = "walk.work.routeUnavailable"
            case .unsupportedInterruption: key = "De huidige activiteit kan niet worden onderbroken."
            case .invalidReservation: key = "De gereserveerde grondstoffen voor het ambacht kloppen niet."
            case .unsupportedTask, .invalidOption:
                key = "walk.work.instructionUnavailable"
            case .staleOption: key = "walk.work.staleOption"
            }
            return text(key)
        }
    }

    private func homeInstructionFailureText(_ failure: WalkResidentInstructionFailure) -> String {
        switch failure {
        case .home(let error):
            return WalkResidentInstructionText.homeFailure(error, language: session.language)
        case .contextChanged:
            return text("Het gesprek of spel is veranderd.")
        case .unavailable, .unsupportedSkill, .saveFailed, .gathering, .crafting, .workInstruction:
            return text("De opdracht kan nu niet worden opgeslagen.")
        }
    }

    private func materialShortageText(_ homeState: ResidentWorkInstructionHomeState) -> String {
        let stateKey: String
        switch homeState {
        case .notReturning: stateKey = "walk.work.homeState.unknown"
        case .travellingHome: stateKey = "walk.work.homeState.travelling"
        case .sleepingAtHome: stateKey = "walk.work.homeState.sleeping"
        }
        return AppLocalization.format(
            "walk.work.materialShortage",
            language: session.language,
            AppLocalization.string(stateKey, language: session.language)
        )
    }
}
