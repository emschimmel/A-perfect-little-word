import Foundation
import Combine
import GameCore
import Persistence
import Shared
import OSLog

enum WalkCommerceFailure: Error {
    case contextChanged
    case unavailable
    case engine(VisitorCommerceError)
    case saveFailed
}

enum RemoteVisitorTransferFailure: Error {
    case contextChanged
    case unavailable
    case engine(RemoteVisitorDeliveryError)
    case saveFailed
}

enum WalkGatheringFailure: Error {
    case contextChanged
    case unavailable
    case engine(VisitorGatheringError)
    case saveFailed
}

enum MultiplayerClockAlignmentFailure: Error {
    case unavailable
    case interrupted
    case simulationStopped
    case saveFailed
}

enum WalkBusFailure: Error {
    case unavailable, contextChanged, saveFailed
    case engine(VisitorBusError)
}

enum RemoteVisitorBusFailure: Error {
    case contextChanged, unavailable, saveFailed
    case engine(RemoteVisitorBusCommandError)
}

enum WalkCraftingFailure: Error {
    case contextChanged
    case unavailable
    case engine(VisitorCraftingError)
    case saveFailed
}

enum WalkHotelFailure: Error {
    case contextChanged
    case unavailable
    case engine(VisitorHotelError)
    case saveFailed
}

enum WalkResidentInstructionFailure: Error {
    case contextChanged
    case unavailable
    case unsupportedSkill
    case home(VisitorOrderError)
    case gathering(ResidentGatheringInstructionError)
    case crafting(ResidentGatheringInstructionError)
    case workInstruction(ResidentWorkInstructionError)
    case saveFailed
}

enum RemoteResidentInstructionFailure: Error {
    case contextChanged
    case unavailable
    case engine(RemoteResidentInstructionDeliveryError)
    case saveFailed
}

enum RemoteScavengerHuntSearchFailure: Error {
    case contextChanged
    case unavailable
    case engine(RemoteScavengerHuntSearchError)
    case saveFailed
}

enum RemoteVillageActionFailure: Error {
    case contextChanged
    case unavailable
    case engine(RemoteVillageActionError)
    case saveFailed
}

enum RemoteFairActionFailure: Error {
    case contextChanged
    case unavailable
    case engine(RemoteFairActionError)
    case saveFailed
}

struct RemoteHouseStorageReactionNotice: Equatable {
    let id = UUID()
    let sourceID: String
    let reaction: RemoteHouseStorageReaction
    let isFood: Bool
}

@MainActor
final class EngineController: ObservableObject {
    @Published private(set) var snapshot: WorldSnapshot
    @Published private(set) var failure: String?
    let configurationFailed: Bool
    private static let fairConfigurationFailure = "Invalid fair configuration"
    @Published private(set) var events: [GameEventView] = []
    @Published private(set) var notifications: [GameEventView] = []
    @Published private(set) var gameGeneration = 0
    @Published private(set) var multiplayerTransferRevision = 0
    // Close before suspending or saving for a game transition, while the
    // session's generation still identifies the old game.
    weak var walkConversation: WalkAroundConversationSession?
    var notification: GameEventView? { notifications.first }
    let preferences: Preferences
    private var knownEventIDs: Set<ID> = []
    private var queuedNotifications: [GameEventView] = []
    private var engine: GameEngine?
    var fairResidentRidesAvailable: () -> Bool = { false }
    private let clockNow: () -> UInt64
    private struct GatheringClock {
        let token: UUID
        let generation: Int
        let objectID: ID
        let kind: GatherableKind
        let remaining: () -> Int
    }
    private var gatheringClock: GatheringClock?
    private struct HotelSleepClock {
        let generation: Int
        var remainingMinutes: Int
        let minutesPerSecond: Double
        let pendingMinutes: Double
        var waitForPeers = false
    }
    private var hotelSleepClock: HotelSleepClock?
    private var hotelSleepBarrierGeneration: Int?
    var isHotelSleeping: Bool {
        hotelSleepClock?.generation == gameGeneration || hotelSleepBarrierGeneration == gameGeneration
    }
    var onHotelSleepCompleted: ((Result<Void, LANHotelSleepFailureReason>) -> Void)?
    // D-827/D-829: visual reaction for residents already home during storage interaction.
    @Published private(set) var walkHouseStorageReaction: MoodView?
    @Published private(set) var remoteHouseStorageReaction: RemoteHouseStorageReactionNotice?
    private var hotelSleepReadyGeneration: Int?
    private var hotelSleepReadyInLocalVillage = false
    private var multiplayerClockSettings: (generation: Int, paused: Bool, speed: Double)?
    private var multiplayerClockAlignment: UUID?
    var isWaitingForMultiplayerHotelSleep: Bool {
        hotelSleepReadyGeneration == gameGeneration && hotelSleepClock == nil
    }
    private let saveRoot: URL?
    private var store: GameStore?
    private var terminalBackupSaved = false
    private var completedDayBackupPending = false
    @Published private(set) var games: [GameSummary] = []
    @Published private(set) var activeGameID: String?
    private var activeDifficulty: String = "moeilijk"
    @Published private(set) var hasMoreEvents = false
    @Published private(set) var recoveryAvailable = false
    private var eventCursor: Persistence.EventCursor?
    private var validHistoryIDs: Set<ID> = []
    private var validHistory: [ID: GameEventView] = [:]
    @Published private var selectionIssue: ControllerIssue?
    var selectionError: String? { selectionIssue?.text(language: preferences.language) }
    @Published private(set) var failedGameID: String?
    private var storedEventIDs: Set<ID> = []
    @Published private var persistenceIssue: ControllerIssue?
    @Published private var visitorProfileIssue: ControllerIssue?
    // A failed new-game operation is visible without stopping the still-valid active game.
    @Published private var creationIssue: ControllerIssue?
    var persistenceError: String? {
        (visitorProfileIssue ?? persistenceIssue ?? creationIssue)?.text(language: preferences.language)
    }

    var canRetrySave: Bool { persistenceIssue != nil && engine != nil && store != nil }
    var hasSaveFailure: Bool { persistenceIssue != nil }

    private enum CreationError: Error { case noDifferentVillageName, missingVillageName }
    private enum GatheringClockError: Error { case invalidProgress }

    private struct WorldMetadata: Decodable {
        struct RNG: Decodable { let state: UInt64 }
        struct BusMetadata: Decodable {}
        let seed: UInt64
        let rng: RNG
        let villageName: String
        let events: [GameEventView]
        let roadWideningVersion: Int?
        let busService: BusMetadata?
    }

    private var paused = false
    private var speed = 1.0
    private var pendingMinutes = 0.0
    private var lastTick: UInt64?
    private struct HuntRecoveryAttempt: Equatable {
        let generation: Int
        let day: Int
        let geometry: Data
        let language: String
    }
    private var lastHuntRecoveryAttempt: HuntRecoveryAttempt?
    @Published private var gameSelectionIsPresented = false
    @Published private var gameConfirmationIsPresented = false
    private var clockSuspended: Bool { gameSelectionIsPresented || gameConfirmationIsPresented }

    init(seed: UInt64? = nil, saveRoot: URL? = nil,
         preferences: Preferences? = nil,
         clockNow: @escaping () -> UInt64 = { DispatchTime.now().uptimeNanoseconds },
         fairCalendarLoader: () throws -> FairCalendarConfig = {
             try GameConfig.loadBundledFairCalendar(minutesPerDay: Balance.minutesPerDay,
                                                     daysPerSeason: Balance.daysPerSeason)
         }) {
        self.preferences = preferences ?? Preferences()
        self.clockNow = clockNow
        self.saveRoot = saveRoot
        let bundledConfig = try? GameConfig.loadBundled()
        do {
            let fairConfig = try fairCalendarLoader()
            try RulesConfigApplier.applyFair(fairConfig)
        } catch {
            Logger(subsystem: "local.aperfectlittleworld", category: "configuration")
                .error("Fair configuration failed: \(String(reflecting: error), privacy: .public)")
            configurationFailed = true
            snapshot = MockWorldSnapshot.make()
            failure = Self.fairConfigurationFailure
            self.preferences.onVisitorProfileChange = nil
            return
        }
        configurationFailed = false
        if let names = bundledConfig?.global.names {
            RulesConfigApplier.applyNames(names)
        }
        let engine = GameEngine(seed: seed ?? UInt64.random(in: .min ... .max), language: self.preferences.nameLanguage, start: Self.loadStartConfiguration(bundledConfig))
        self.engine = engine
        snapshot = engine.snapshot
        failure = engine.visitorHotelMigrationFailure
        if self.saveRoot != nil {
            self.preferences.onVisitorProfileChange = { [weak self] profile in
                self?.persistVisitorProfile(profile) ?? false
            }
        } else {
            self.preferences.onVisitorProfileChange = nil
        }
        if let root = self.saveRoot {
            do {
                refreshGames()
                if let latest = games.first {
                    _ = openGame(id: latest.id, saveCurrent: false)
                } else if try GameStore.latestGameFolder(in: root) != nil {
                    throw StoreError.corrupt("Saved game cannot be listed")
                } else {
                    _ = createGame(seed: seed, saveCurrent: false)
                }
            } catch {
                persistenceIssue = localizedError("storage.saveOrLoadError", error)
            }
        }
        ingest(snapshot.newEvents)
        publishState()
    }

    func ingest(_ incoming: [GameEventView]) {
        for event in incoming where !knownEventIDs.contains(event.id) {
            if let store {
                do {
                    try append(event, to: store)
                } catch {
                    persistenceIssue = localizedError("storage.eventSaveError", error)
                    break
                }
            }
            knownEventIDs.insert(event.id)
            validHistoryIDs.insert(event.id)
            validHistory[event.id] = event
            events.insert(event, at: 0)
            if preferences.subscribed(event.kind) { queuedNotifications.append(event) }
        }
        showNextNotification()
    }
    func dismissNotification(id: ID? = nil) {
        guard let id = id ?? notifications.first?.id else { return }
        notifications.removeAll { $0.id == id }
        showNextNotification()
    }
    func dismissNotificationStack(kind: EventKind) {
        notifications.removeAll { $0.kind == kind }
        queuedNotifications.removeAll { $0.kind == kind }
        showNextNotification()
    }
    func setSubscribed(_ value: Bool, for kind: EventKind) {
        preferences.setSubscribed(value, for: kind)
        if !value {
            notifications.removeAll { $0.kind == kind }
            queuedNotifications.removeAll { $0.kind == kind }
            showNextNotification()
        }
    }
    private func showNextNotification() {
        var activeKinds = Set(notifications.map(\.kind))
        var waiting: [GameEventView] = []
        for event in queuedNotifications {
            if activeKinds.contains(event.kind) || activeKinds.count < 3 {
                notifications.append(event)
                activeKinds.insert(event.kind)
            } else {
                waiting.append(event)
            }
        }
        queuedNotifications = waiting
    }

    func setQueenStrictness(_ level: QueenStrictness) {
        guard canEditGame, let engine else { return }
        tick()
        guard canEditGame else { return }
        engine.setQueenStrictness(level)
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        _ = saveGame()
    }

    func setQueenFocus(_ focus: QueenFocus) {
        guard canEditGame, let engine else { return }
        tick()
        guard canEditGame else { return }
        engine.setQueenFocus(focus)
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        _ = saveGame()
    }

    private var simulationAvailable: Bool {
        engine != nil && (saveRoot == nil || activeGameID != nil) &&
            !snapshot.isGameOver && persistenceIssue == nil && failure == nil
    }

    private var canEditGame: Bool {
        simulationAvailable && multiplayerClockAlignment == nil
    }

    var canEditRisk: Bool { canEditGame }
    var canRenameVillage: Bool { canEditGame }
    var canEditImmigration: Bool { canEditGame }
    var canEditScavengerHunt: Bool { canEditGame }
    var canEditFairPrices: Bool { canEditGame && !clockSuspended }

    enum FairPriceEditResult {
        case success, invalidPrice, unavailable, saveFailed
    }

    func setFairAdmissionPrice(_ price: Int) -> FairPriceEditResult {
        guard canEditFairPrices else { return .unavailable }
        tick()
        guard canEditFairPrices, let engine else { return .unavailable }
        switch commitFairSetting(engine: engine, action: { $0.setFairAdmissionPrice(price) }) {
        case .committed: return .success
        case .rejected(.invalidPrice): return .invalidPrice
        case .rejected, .unavailable: return .unavailable
        case .saveFailed: return .saveFailed
        }
    }

    func setFairSouvenirPrice(_ price: Int, for kind: FairSouvenirKind) -> FairPriceEditResult {
        guard canEditFairPrices else { return .unavailable }
        tick()
        guard canEditFairPrices, let engine else { return .unavailable }
        switch commitFairSetting(engine: engine, action: { $0.setFairSouvenirPrice(price, for: kind) }) {
        case .committed: return .success
        case .rejected(.invalidPrice): return .invalidPrice
        case .rejected, .unavailable: return .unavailable
        case .saveFailed: return .saveFailed
        }
    }

    enum FairProductEditResult {
        case success, unavailable, saveFailed
    }

    func setFairFoodStallProduct(side: FairFoodStallSide, product: FairFoodProduct) -> FairProductEditResult {
        guard canEditFairPrices else { return .unavailable }
        tick()
        guard canEditFairPrices, let engine else { return .unavailable }
        switch commitFairSetting(engine: engine, action: { $0.setFairFoodStallProduct(side: side, product: product) }) {
        case .committed: return .success
        case .rejected, .unavailable: return .unavailable
        case .saveFailed: return .saveFailed
        }
    }

    private enum FairSettingOutcome<Failure: Error> {
        case committed, rejected(Failure), unavailable, saveFailed
    }

    private func commitFairSetting<Failure: Error>(
        engine: GameEngine, action: (GameEngine) -> Result<Void, Failure>
    ) -> FairSettingOutcome<Failure> {
        if case .failure(let error) = action(engine.copyForFairTransaction()) {
            return .rejected(error)
        }
        guard saveGame() else { return .saveFailed }
        guard saveRoot != nil else {
            if case .failure(let error) = action(engine) { return .rejected(error) }
            snapshot = engine.snapshot
            publishState()
            return .committed
        }
        guard let store else { return .unavailable }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let before = try encoder.encode(engine.world)
            let staged = engine.copyForFairTransaction()
            guard try encoder.encode(staged.world) == before else { return .unavailable }
            if case .failure(let error) = action(staged) { return .rejected(error) }
            let data = try encoder.encode(staged.world)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: data)
            let stagedSnapshot = staged.snapshot
            let saved = SavedGame(day: stagedSnapshot.day,
                                  minuteOfDay: min(1439, Int((stagedSnapshot.dayProgress * 1440).rounded())),
                                  rngSeed: metadata.seed, rngState: metadata.rng.state,
                                  isPaused: paused, speed: speed, worldJSON: data,
                                  pendingMinutes: hotelSleepClock?.pendingMinutes ?? pendingMinutes)
            try store.save(saved, summary: summary(for: stagedSnapshot, name: metadata.villageName),
                           visitorProfile: preferences.visitorProfile)
            let liveResult = action(engine)
            let liveData = try? encoder.encode(engine.world)
            if case .failure = liveResult {
                self.engine = staged
            } else if liveData != data {
                self.engine = staged
            }
            snapshot = (self.engine ?? staged).snapshot
            publishState()
            preferences.visitorProfileSaveDidSucceed()
            refreshGames()
            return .committed
        } catch {
            persistenceIssue = localizedError("storage.saveError", error)
            return .saveFailed
        }
    }

    enum FairAdmissionOutcome: Equatable {
        case charged, alreadyPaid, closed, unavailable, saveFailed
        case pending(UUID, sent: Bool)
    }

    /// Validate again after ticking, then commit a staged world before admitting
    /// the visitor. A failed transaction never mutates the live admission state.
    func admitLocalFairVisitor(site: FairSiteView, day: Int, expectedGeneration: Int) -> FairAdmissionOutcome {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended,
              saveRoot != nil, activeGameID != nil,
              store != nil, snapshot.visitorAction == nil else { return .unavailable }
        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended,
              let engine, let store,
              snapshot.visitorAction == nil, snapshot.day == day,
              snapshot.fair?.siteAvailability?.status == .reserved,
              snapshot.fair?.siteAvailability?.site == site else { return .unavailable }
        guard snapshot.fair?.isOpen == true else { return .closed }
        // Flush pending events and backups before the separate admission transaction.
        guard saveGame() else { return .saveFailed }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let before = try encoder.encode(engine.world)
            let staged = engine.copyForFairTransaction()
            guard try encoder.encode(staged.world) == before else { return .unavailable }
            let result: FairVisitorAdmissionResult
            switch staged.recordLocalFairVisitorAdmission() {
            case .success(let value): result = value
            case .failure(.fairClosed): return .closed
            case .failure: return .unavailable
            }
            let data = try encoder.encode(staged.world)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: data)
            let stagedSnapshot = staged.snapshot
            let saved = SavedGame(day: stagedSnapshot.day,
                                  minuteOfDay: min(1439, Int((stagedSnapshot.dayProgress * 1440).rounded())),
                                  rngSeed: metadata.seed, rngState: metadata.rng.state,
                                  isPaused: paused, speed: speed, worldJSON: data,
                                  pendingMinutes: pendingMinutes)
            try store.save(saved, summary: summary(for: stagedSnapshot, name: metadata.villageName),
                           visitorProfile: preferences.visitorProfile)

            // Both calls are synchronous on the main actor. Preserve the live
            // engine's transient caches; if an invariant changes, use the exact
            // already-committed staged engine instead.
            let liveResult = engine.recordLocalFairVisitorAdmission()
            let liveData = try? encoder.encode(engine.world)
            if liveResult != .success(result) || liveData != data {
                self.engine = staged
            }
            snapshot = (self.engine ?? staged).snapshot
            publishState()
            preferences.visitorProfileSaveDidSucceed()
            return result == .charged ? .charged : .alreadyPaid
        } catch {
            persistenceIssue = localizedError("storage.saveError", error)
            return .saveFailed
        }
    }

    enum FairRideStartOutcome {
        case started, closed, unavailable, saveFailed
        case pending(UUID, sent: Bool)
    }

    /// Persist the counted start before the scene is allowed to board a rider.
    func startLocalFairRide(_ attraction: FairWalkAttraction, site: FairSiteView,
                            day: Int, expectedGeneration: Int) -> FairRideStartOutcome {
        switch commitLocalFairAction(site: site, day: day, expectedGeneration: expectedGeneration,
                                     isClosed: { $0 == .fairClosed },
                                     action: { $0.recordLocalFairRideStart(attraction) }) {
        case .committed: .started
        case .closed: .closed
        case .unavailable: .unavailable
        case .saveFailed: .saveFailed
        }
    }

    enum FairFoodOutcome: Equatable {
        case served, closed, unavailable, saveFailed
        case pending(UUID, sent: Bool)
    }

    func serveLocalFairFood(_ side: FairFoodStallSide, site: FairSiteView,
                            day: Int, expectedGeneration: Int) -> FairFoodOutcome {
        switch commitLocalFairAction(site: site, day: day, expectedGeneration: expectedGeneration,
                                     isClosed: { $0 == .fairClosed },
                                     action: { $0.recordLocalFairFoodPortion(side) }) {
        case .committed: .served
        case .closed: .closed
        case .unavailable: .unavailable
        case .saveFailed: .saveFailed
        }
    }

    private enum FairCommitOutcome {
        case committed, closed, unavailable, saveFailed
    }

    private func commitLocalFairAction<Failure: Error>(
        site: FairSiteView, day: Int, expectedGeneration: Int,
        isClosed: (Failure) -> Bool, action: (GameEngine) -> Result<Void, Failure>
    ) -> FairCommitOutcome {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended,
              saveRoot != nil, activeGameID != nil,
              store != nil, snapshot.visitorAction == nil, !snapshot.isPaused else { return .unavailable }
        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended,
              let engine, let store,
              snapshot.visitorAction == nil, !snapshot.isPaused, snapshot.day == day,
              snapshot.fair?.siteAvailability?.status == .reserved,
              snapshot.fair?.siteAvailability?.site == site else { return .unavailable }
        guard snapshot.fair?.isOpen == true else { return .closed }
        guard saveGame() else { return .saveFailed }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let before = try encoder.encode(engine.world)
            let staged = engine.copyForFairTransaction()
            guard try encoder.encode(staged.world) == before else { return .unavailable }
            switch action(staged) {
            case .success: break
            case .failure(let error): return isClosed(error) ? .closed : .unavailable
            }
            let data = try encoder.encode(staged.world)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: data)
            let stagedSnapshot = staged.snapshot
            let saved = SavedGame(day: stagedSnapshot.day,
                                  minuteOfDay: min(1439, Int((stagedSnapshot.dayProgress * 1440).rounded())),
                                  rngSeed: metadata.seed, rngState: metadata.rng.state,
                                  isPaused: paused, speed: speed, worldJSON: data,
                                  pendingMinutes: pendingMinutes)
            try store.save(saved, summary: summary(for: stagedSnapshot, name: metadata.villageName),
                           visitorProfile: preferences.visitorProfile)
            let liveResult = action(engine)
            let liveData = try? encoder.encode(engine.world)
            if case .failure = liveResult {
                self.engine = staged
            } else if liveData != data {
                self.engine = staged
            }
            snapshot = (self.engine ?? staged).snapshot
            publishState()
            preferences.visitorProfileSaveDidSucceed()
            return .committed
        } catch {
            persistenceIssue = localizedError("storage.saveError", error)
            return .saveFailed
        }
    }

    func reportOutdoorPlacement(
        _ projection: Result<(map: OutdoorWalkMap, diagnostics: WalkCollision.PlacementDiagnostics), OutdoorWalkPlacementError>,
        expectedGeneration: Int
    ) {
        // This is a diagnostic projection from the currently displayed scene,
        // not the closed-bridge sunrise projection. In particular it must not
        // discard that projection during an ordinary scene refresh.
        _ = projection
        _ = expectedGeneration
    }

    func completeWalkSearchItem(id: ID, expectedGeneration: Int,
                                buildingID: ID? = nil, floor: Int? = nil)
        -> (ScavengerHuntSearchReward, Bool)? {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended, let engine else { return nil }
        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended,
              snapshot.scavengerHunt?.searchItems.contains(where: {
                  $0.id == id && !$0.isCollected && $0.buildingID == buildingID &&
                      $0.floor == floor && $0.position != nil
              }) == true else { return nil }
        guard case .success(let reward) = engine.completeScavengerHuntSearchItem(id: id) else { return nil }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        return (reward, saveGame())
    }

    @discardableResult
    func settleHuntReward(questID: ID, expectedGeneration: Int) -> Bool {
        guard expectedGeneration == gameGeneration, let engine,
              engine.settleScavengerHuntReward(questID: questID) else { return false }
        snapshot = engine.snapshot
        publishState()
        return saveGame()
    }

    func completeWalkSchoolBell(schoolID: ID, expectedGeneration: Int)
        -> Result<(ScavengerHuntActionReward, Bool)?, ScavengerHuntSearchCompletionError> {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended, let engine else {
            return .failure(.generationUnavailable)
        }

        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended else {
            return .failure(.generationUnavailable)
        }

        switch engine.completeScavengerSchoolBell(schoolID: schoolID) {
        case .failure(let error): return .failure(error)
        case .success(nil): return .success(nil)
        case .success(let reward?):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return .success((reward, saveGame()))
        }
    }

    func completeWalkCall(residentID: ID, expectedGeneration: Int)
        -> Result<(ScavengerHuntActionReward, Bool)?, ScavengerHuntSearchCompletionError> {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended, let engine else {
            return .failure(.generationUnavailable)
        }

        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended else {
            return .failure(.generationUnavailable)
        }
        switch engine.completeScavengerCall(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(nil): return .success(nil)
        case .success(let reward?):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return .success((reward, saveGame()))
        }
    }

    func completeWalkAnimal(animalID: ID, expectedGeneration: Int, expectedPosition: GridPoint? = nil)
        -> Result<(ScavengerHuntActionReward, Bool)?, ScavengerHuntSearchCompletionError> {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended, let engine else {
            return .failure(.generationUnavailable)
        }

        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended else {
            return .failure(.generationUnavailable)
        }
        if let expectedPosition,
           !engine.snapshot.animals.contains(where: { $0.id == animalID && $0.position == expectedPosition }) {
            return .failure(.itemUnavailable)
        }
        switch engine.completeScavengerAnimal(animalID: animalID) {
        case .failure(let error): return .failure(error)
        case .success(nil): return .success(nil)
        case .success(let reward?):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return .success((reward, saveGame()))
        }
    }

    func completeWalkFarmAnimal(buildingID: ID, farmType: FarmType, index: Int, expectedGeneration: Int)
        -> Result<(ScavengerHuntActionReward, Bool)?, ScavengerHuntSearchCompletionError> {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended, let engine else {
            return .failure(.generationUnavailable)
        }
        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended else {
            return .failure(.generationUnavailable)
        }
        switch engine.completeScavengerFarmAnimal(buildingID: buildingID, farmType: farmType, index: index) {
        case .failure(let error): return .failure(error)
        case .success(nil): return .success(nil)
        case .success(let reward?):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return .success((reward, saveGame()))
        }
    }

    @discardableResult
    func setScavengerHuntEnabled(_ enabled: Bool) -> Bool {
        guard canEditScavengerHunt || (!enabled && canEditGame), let engine else { return false }
        if snapshot.scavengerHuntEnabled == enabled { return true }
        tick()
        guard canEditScavengerHunt || (!enabled && canEditGame) else { return false }
        switch engine.setScavengerHuntEnabled(enabled) {
        case .failure:
            return false
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame()
        }
    }

    @discardableResult
    func setImmigrationEnabled(_ enabled: Bool) -> Bool {
        guard canEditGame, let engine else { return false }
        if snapshot.immigrationEnabled == enabled { return true }
        tick()
        guard canEditGame, engine.setImmigrationEnabled(enabled) else { return false }
        snapshot = engine.snapshot
        publishState()
        return saveGame()
    }

    func openCastleBridge(expectedGeneration: Int) -> BridgeOpenResult {
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended, let engine else {
            return .unavailable
        }
        tick()
        guard expectedGeneration == gameGeneration, canEditGame, !clockSuspended,
              engine.openCastleBridge() else { return .unavailable }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? .success : .saveFailed
    }

    enum BridgeOpenResult {
        case success, unavailable, saveFailed
    }

    // Visitor inventory is engine-owned and saved in World, not in preferences.
    // Do not turn a nil legacy inventory into an empty one without explicit consent.
    var visitorInventory: [VisitorItem]? { engine?.visitorInventory }
    var remoteVisitorGatheringDestinationID: String? { engine?.remoteVisitorGatheringDestinationID }
    var visitorCommerceAvailable: Bool {
        canEditGame && !clockSuspended && saveRoot != nil && store != nil && activeGameID != nil
    }

    var visitorTransferRecoveryAvailable: Bool {
        visitorCommerceAvailable ||
            (snapshot.isGameOver && engine != nil && persistenceIssue == nil && failure == nil &&
             !clockSuspended && saveRoot != nil && store != nil && activeGameID != nil)
    }

    func visitorBusPreview(originStopID: ID) -> Result<VisitorBusPreview, VisitorBusError> {
        guard let engine else { return .failure(.serviceUnavailable) }
        return engine.visitorBusPreview(originStopID: originStopID)
    }

    func applyRemoteVisitorBusCommand(_ request: RemoteVisitorBusRequest, sourceID: String,
                                      expectedGeneration: Int)
        -> Result<RemoteVisitorBusReply, RemoteVisitorBusFailure> {
        guard expectedGeneration == gameGeneration, request.destinationID == activeGameID,
              request.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.applyRemoteVisitorBusCommand(request, sourceID: sourceID) {
        case .failure(let error): return .failure(.engine(error))
        case .success(let reply):
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(reply) : .failure(.saveFailed)
        }
    }

    func remoteVisitorBusAction(playerID: String, requestID: UUID, expectedGeneration: Int)
        -> Result<VisitorBusAction?, RemoteVisitorBusFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        return .success(engine.remoteVisitorBusActions.first {
            $0.playerID == playerID && $0.requestID == requestID
        }?.action)
    }

    func beginVisitorBusWait(originStopID: ID, destinationStopID: ID,
                             x: Double, z: Double, expectedGeneration: Int)
        -> Result<Void, WalkBusFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else { return .failure(.contextChanged) }
        if case .failure(let error) = engine.beginVisitorBusWait(originStopID: originStopID,
            destinationStopID: destinationStopID, originX: x, originZ: z) { return .failure(.engine(error)) }
        snapshot = engine.snapshot
        publishState()
        if !saveGame() { return .failure(.saveFailed) }
        return .success(())
    }

    func bookVisitorHotel(expectedGeneration: Int, connectedPlayerCount: Int = 1)
        -> Result<VisitorHotelBooking, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else {
            return .failure(.unavailable)
        }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable,
              hotelSleepClock == nil else { return .failure(.contextChanged) }
        let result = engine.bookVisitorHotel(connectedPlayerCount: connectedPlayerCount)
        snapshot = engine.snapshot
        publishState()
        guard saveGame() else { return .failure(.saveFailed) }
        return result.mapError { .engine($0) }
    }

    var remoteVisitorHotelClaim: VisitorRemoteHotelClaim? { engine?.visitorRemoteHotelClaim }

    func reserveRemoteVisitorHotelBooking(destinationID: String, expectedGeneration: Int)
        -> Result<VisitorRemoteHotelClaim, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard destinationID != activeGameID else { return .failure(.unavailable) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else { return .failure(.contextChanged) }
        let result = engine.reserveRemoteVisitorHotelBooking(requestID: UUID(), destinationID: destinationID)
        snapshot = engine.snapshot
        publishState()
        guard saveGame() else { return .failure(.saveFailed) }
        return result.mapError { .engine($0) }
    }

    func settleRemoteVisitorHotelClaim(requestID: UUID, destinationID: String,
                                       booking: VisitorHotelBooking?, expectedGeneration: Int)
        -> Result<Void, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.settleRemoteVisitorHotelClaim(requestID: requestID, destinationID: destinationID,
                                                    booking: booking) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func moveVisitorInHotel(to location: VisitorHotelLocation, expectedGeneration: Int)
        -> Result<Void, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else {
            return .failure(.unavailable)
        }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable,
              hotelSleepClock == nil else { return .failure(.contextChanged) }
        switch engine.moveVisitorInHotel(to: location) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            guard saveGame() else { return .failure(.saveFailed) }
            return .success(())
        }
    }

    func sleepVisitorHotel(expectedGeneration: Int) -> Result<Void, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else {
            return .failure(.unavailable)
        }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable,
              hotelSleepClock == nil else { return .failure(.contextChanged) }
        switch engine.visitorHotelSleepDuration() {
        case .failure(let error):
            return .failure(.engine(error))
        case .success(let duration):
            let savedPendingMinutes = pendingMinutes
            hotelSleepClock = HotelSleepClock(generation: gameGeneration,
                                              remainingMinutes: duration,
                                              minutesPerSecond: Double(max(Balance.minutesPerDay, duration)) / 5,
                                              pendingMinutes: savedPendingMinutes)
            pendingMinutes = 0
            guard saveGame() else {
                hotelSleepClock = nil
                pendingMinutes = savedPendingMinutes
                return .failure(.saveFailed)
            }
            publishState()
            return .success(())
        }
    }

    func prepareVisitorHotelSleep(expectedGeneration: Int) -> Bool {
        guard expectedGeneration == gameGeneration,
              visitorCommerceAvailable, hotelSleepClock == nil, hotelSleepReadyGeneration == nil,
              let engine else { return false }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable,
              hotelSleepClock == nil, hotelSleepReadyGeneration == nil,
              case .success = engine.visitorHotelSleepDuration() else { return false }
        hotelSleepReadyGeneration = gameGeneration
        hotelSleepReadyInLocalVillage = true
        publishState()
        return true
    }

    func prepareRemoteVisitorHotelSleep(expectedGeneration: Int) -> Bool {
        guard expectedGeneration == gameGeneration,
              visitorCommerceAvailable, hotelSleepClock == nil, hotelSleepReadyGeneration == nil,
              engine != nil else { return false }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable,
              hotelSleepClock == nil, hotelSleepReadyGeneration == nil else { return false }
        guard multiplayerHotelSleepDurationFromCurrentClock() != nil else { return false }
        hotelSleepReadyGeneration = gameGeneration
        hotelSleepReadyInLocalVillage = false
        publishState()
        return true
    }

    func beginHotelSleepAfterLastPlayerDisconnect(expectedGeneration: Int)
        -> Result<Void, LANHotelSleepFailureReason> {
        guard expectedGeneration == gameGeneration,
              hotelSleepReadyGeneration == gameGeneration else { return .failure(.unavailable) }
        guard hotelSleepReadyInLocalVillage, visitorCommerceAvailable,
              hotelSleepClock == nil, let engine else {
            stopMultiplayerHotelSleep(expectedGeneration: expectedGeneration)
            return .failure(persistenceIssue == nil ? .unavailable : .saveFailed)
        }
        tick()
        guard expectedGeneration == gameGeneration,
              hotelSleepReadyGeneration == gameGeneration,
              visitorCommerceAvailable, hotelSleepClock == nil else {
            stopMultiplayerHotelSleep(expectedGeneration: expectedGeneration)
            return .failure(persistenceIssue == nil ? .unavailable : .saveFailed)
        }
        guard case .success = engine.visitorHotelSleepDuration() else {
            stopMultiplayerHotelSleep(expectedGeneration: expectedGeneration)
            return .failure(.unavailable)
        }
        let result = beginMultiplayerHotelSleep(expectedGeneration: expectedGeneration, waitForPeers: false)
        if case .failure = result {
            stopMultiplayerHotelSleep(expectedGeneration: expectedGeneration)
        }
        return result
    }

    private func multiplayerHotelSleepDuration(expectedGeneration: Int, remoteGuestIDs: [String])
        -> Result<Int, LANHotelSleepFailureReason> {
        if persistenceIssue != nil { return .failure(.saveFailed) }
        guard expectedGeneration == gameGeneration,
              hotelSleepReadyGeneration == gameGeneration,
              hotelSleepClock == nil, visitorCommerceAvailable else { return .failure(.unavailable) }
        tick()
        if persistenceIssue != nil { return .failure(.saveFailed) }
        guard expectedGeneration == gameGeneration,
              hotelSleepReadyGeneration == gameGeneration,
              hotelSleepClock == nil, visitorCommerceAvailable else { return .failure(.unavailable) }
        if !remoteGuestIDs.isEmpty {
            guard let engine else { return .failure(.unavailable) }
            for playerID in remoteGuestIDs {
                guard case .success = engine.remoteVisitorHotelSleepDuration(playerID: playerID) else {
                    snapshot = engine.snapshot
                    publishState()
                    return .failure(saveGame() ? .unavailable : .saveFailed)
                }
            }
        }
        let duration: Int?
        if hotelSleepReadyInLocalVillage {
            duration = engine.flatMap { try? $0.visitorHotelSleepDuration().get() }
        } else {
            duration = multiplayerHotelSleepDurationFromCurrentClock()
        }
        guard let duration else {
            publishState()
            return .failure(.unavailable)
        }
        return .success(duration)
    }

    func validateMultiplayerHotelSleep(expectedGeneration: Int, remoteGuestIDs: [String])
        -> Result<Void, LANHotelSleepFailureReason> {
        switch multiplayerHotelSleepDuration(expectedGeneration: expectedGeneration, remoteGuestIDs: remoteGuestIDs) {
        case .failure(let reason): return .failure(reason)
        case .success:
            guard let engine else { return .failure(.unavailable) }
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func beginMultiplayerHotelSleep(expectedGeneration: Int, remoteGuestIDs: [String] = [],
                                    waitForPeers: Bool = true)
        -> Result<Void, LANHotelSleepFailureReason> {
        let duration: Int
        switch multiplayerHotelSleepDuration(expectedGeneration: expectedGeneration, remoteGuestIDs: remoteGuestIDs) {
        case .failure(let reason): return .failure(reason)
        case .success(let value): duration = value
        }
        let savedPendingMinutes = pendingMinutes
        hotelSleepClock = HotelSleepClock(generation: gameGeneration,
                                          remainingMinutes: duration,
                                          minutesPerSecond: Double(max(Balance.minutesPerDay, duration)) / 5,
                                          pendingMinutes: savedPendingMinutes,
                                          waitForPeers: waitForPeers)
        hotelSleepReadyGeneration = nil
        pendingMinutes = 0
        guard saveGame() else {
            hotelSleepClock = nil
            pendingMinutes = savedPendingMinutes
            return .failure(.saveFailed)
        }
        publishState()
        return .success(())
    }

    @discardableResult
    func stopMultiplayerHotelSleep(expectedGeneration: Int) -> Result<Void, LANHotelSleepFailureReason> {
        guard expectedGeneration == gameGeneration else { return .failure(.unavailable) }
        var stoppedSleep = false
        if let clock = hotelSleepClock, clock.generation == gameGeneration {
            hotelSleepClock = nil
            pendingMinutes = clock.pendingMinutes
            stoppedSleep = true
        }
        if stoppedSleep || hotelSleepBarrierGeneration == gameGeneration {
            hotelSleepBarrierGeneration = nil
            lastTick = clockNow()
        }
        hotelSleepReadyGeneration = nil
        hotelSleepReadyInLocalVillage = false
        publishState()
        if persistenceIssue != nil { return .failure(.saveFailed) }
        if stoppedSleep, !saveGame() { return .failure(.saveFailed) }
        return .success(())
    }

    func completeMultiplayerHotelSleep(expectedGeneration: Int) {
        guard expectedGeneration == gameGeneration, hotelSleepBarrierGeneration == gameGeneration else { return }
        hotelSleepBarrierGeneration = nil
        lastTick = clockNow()
        publishState()
    }

    private func multiplayerHotelSleepDurationFromCurrentClock() -> Int? {
        let currentMinute = min(Balance.minutesPerDay - 1,
                                Int((snapshot.dayProgress * Double(Balance.minutesPerDay)).rounded()))
        guard currentMinute >= 0 else { return nil }
        let duration = currentMinute < Balance.hotelWakeMinute
            ? Balance.hotelWakeMinute - currentMinute
            : Balance.minutesPerDay - currentMinute + Balance.hotelWakeMinute
        return duration > 0 ? duration : nil
    }

    func handleRemoteHotelAction(_ request: LANHotelActionRequest, playerID: String,
                                 playerName: String, connectedPlayerCount: Int) -> LANHotelActionResponse {
        let result: Result<VisitorHotelBooking?, WalkHotelFailure>
        switch request.action {
        case .book:
            result = bookRemoteVisitorHotel(
                requestID: request.requestID, playerID: playerID, playerName: playerName,
                connectedPlayerCount: connectedPlayerCount, expectedGeneration: gameGeneration).map { $0 }
        case .bookingStatus(let requestID):
            result = reconcileRemoteVisitorHotelBooking(
                requestID: requestID, playerID: playerID, expectedGeneration: gameGeneration)
        case .move(let location):
            result = moveRemoteVisitorInHotel(
                playerID: playerID, playerName: playerName, to: location,
                expectedGeneration: gameGeneration).map { nil }
        case .sleep:
            result = validateRemoteVisitorHotelSleep(
                playerID: playerID, expectedGeneration: gameGeneration).map { nil }
        }
        switch result {
        case .success(let booking):
            return LANHotelActionResponse(requestID: request.requestID, action: request.action,
                                          succeeded: true, booking: booking)
        case .failure(let error):
            let failure: LANHotelActionResponse.Failure
            if persistenceIssue != nil {
                failure = .saveFailed
            } else if case .saveFailed = error {
                failure = .saveFailed
            } else {
                failure = .rejected
            }
            return LANHotelActionResponse(requestID: request.requestID, action: request.action,
                                          succeeded: false, booking: nil, failure: failure)
        }
    }

    func returnDisconnectedVisitors(_ playerIDs: [String], sessionGameID: String, generation: Int) {
        guard activeGameID == sessionGameID, gameGeneration == generation,
              !snapshot.isGameOver, let engine else { return }
        let hotelChanged = engine.returnDisconnectedHotelGuests(playerIDs: playerIDs)
        var busChanged = false
        for playerID in playerIDs {
            if engine.removeDisconnectedRemoteVisitorBusAction(playerID: playerID) { busChanged = true }
        }
        guard hotelChanged || busChanged else { return }
        snapshot = engine.snapshot
        publishState()
        _ = saveGame()
    }

    private func bookRemoteVisitorHotel(requestID: UUID, playerID: String, playerName: String,
                                        connectedPlayerCount: Int, expectedGeneration: Int)
        -> Result<VisitorHotelBooking, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else {
            return .failure(.unavailable)
        }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        let result = engine.bookRemoteVisitorHotel(requestID: requestID, playerID: playerID,
                                                   playerName: playerName,
                                                   connectedPlayerCount: connectedPlayerCount)
        snapshot = engine.snapshot
        publishState()
        guard saveGame() else { return .failure(.saveFailed) }
        switch result {
        case .failure(let error):
            return .failure(.engine(error))
        case .success(let booking):
            return .success(booking)
        }
    }

    private func reconcileRemoteVisitorHotelBooking(requestID: UUID, playerID: String,
                                                     expectedGeneration: Int)
        -> Result<VisitorHotelBooking?, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, hotelSleepClock == nil, let engine else {
           return .failure(.unavailable)
        }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
           return .failure(.contextChanged)
        }
        let result = engine.reconcileRemoteVisitorHotelBooking(requestID: requestID, playerID: playerID)
        snapshot = engine.snapshot
        publishState()
        guard saveGame() else { return .failure(.saveFailed) }
        return result.mapError { .engine($0) }
    }

    private func moveRemoteVisitorInHotel(playerID: String, playerName: String,
                                          to location: VisitorHotelLocation, expectedGeneration: Int)
        -> Result<Void, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        let result = engine.moveRemoteVisitorInHotel(
            playerID: playerID, playerName: playerName, to: location)
        snapshot = engine.snapshot
        publishState()
        guard saveGame() else { return .failure(.saveFailed) }
        return result.mapError { .engine($0) }
    }

    private func validateRemoteVisitorHotelSleep(playerID: String, expectedGeneration: Int)
        -> Result<Void, WalkHotelFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, hotelSleepClock == nil, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        let result = engine.remoteVisitorHotelSleepDuration(playerID: playerID)
        snapshot = engine.snapshot
        publishState()
        guard saveGame() else { return .failure(.saveFailed) }
        return result.map { _ in () }.mapError { .engine($0) }
    }

    func cancelVisitorBusWait(expectedGeneration: Int) -> Bool {
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable, let engine else { return false }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable,
              case .success = engine.cancelVisitorBusWait() else { return false }
        snapshot = engine.snapshot
        publishState()
        return saveGame()
    }

    func acknowledgeVisitorBusEnd(expectedGeneration: Int) -> VisitorBusAction? {
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable, let engine,
              case .success(let action) = engine.acknowledgeVisitorBusEnd() else { return nil }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? action : nil
    }

    func beginVisitorGathering(objectID: ID, kind: GatherableKind, expectedGeneration: Int,
                               contextIsValid: () -> Bool) -> Result<Void, WalkGatheringFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.beginVisitorGathering(objectID: objectID, expectedKind: kind) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func beginRemoteVisitorGathering(objectID: ID, kind: GatherableKind, destinationID: String,
                                     expectedGeneration: Int, contextIsValid: () -> Bool)
        -> Result<Void, WalkGatheringFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.beginRemoteVisitorGathering(objectID: objectID, expectedKind: kind,
                                                  destinationID: destinationID) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    @discardableResult
    func updateVisitorGathering(remainingMilliseconds: Int, expectedGeneration: Int,
                                contextIsValid: () -> Bool) -> Bool {
        guard expectedGeneration == gameGeneration, contextIsValid(),
              canEditGame, saveRoot != nil, store != nil, let engine,
              engine.updateVisitorGathering(remainingMilliseconds: remainingMilliseconds) else { return false }
        snapshot = engine.snapshot
        publishState()
        return saveGame()
    }

    func registerGatheringClock(token: UUID, generation: Int, object: GatherableView,
                                remaining: @escaping () -> Int) -> Bool {
        guard generation == gameGeneration, visitorCommerceAvailable,
              case .gathering(let action) = snapshot.visitorAction,
              action.objectID == object.id, action.kind == object.kind else { return false }
        gatheringClock = GatheringClock(token: token, generation: generation, objectID: object.id,
                                         kind: object.kind, remaining: remaining)
        return true
    }

    func unregisterGatheringClock(token: UUID) {
        if gatheringClock?.token == token { gatheringClock = nil }
    }

    func cancelVisitorGathering(expectedGeneration: Int) -> Bool {
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable, let engine else { return false }
        engine.cancelVisitorGathering()
        snapshot = engine.snapshot
        publishState()
        return saveGame()
    }

    func visitorGather(objectID: ID, kind: GatherableKind, expectedGeneration: Int,
                       contextIsValid: () -> Bool) -> Result<[VisitorItem], WalkGatheringFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        if let clock = gatheringClock,
           clock.generation == expectedGeneration,
           clock.objectID == objectID,
           clock.kind == kind {
            guard clock.remaining() <= 0,
                  engine.updateVisitorGathering(remainingMilliseconds: 0) else {
                return .failure(.engine(.actionNotReady))
            }
        }
        switch engine.visitorGather(objectID: objectID, expectedKind: kind) {
        case .failure(let error):
            if case .actionNotReady = error { return .failure(.engine(error)) }
            engine.cancelVisitorGathering()
            snapshot = engine.snapshot
            publishState()
            guard saveGame() else { return .failure(.saveFailed) }
            return .failure(.engine(error))
        case .success(let output):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(output) : .failure(.saveFailed)
        }
    }

    var visitorCraftingAvailable: Bool { visitorCommerceAvailable }
    var remoteVisitorCraftingDestinationID: String? { engine?.remoteVisitorCraftingDestinationID }

    func visitorCraftingQuote(buildingID: ID, product: VisitorCraftingProduct) -> VisitorCraftingQuote? {
        guard visitorCraftingAvailable, let engine,
              case .success(let quote) = engine.visitorCraftingQuote(buildingID: buildingID, product: product)
        else { return nil }
        return quote
    }

    func remoteVisitorCraftingQuote(product: VisitorCraftingProduct, buildingLevel: Int,
                                    castleLevel: Int) -> VisitorCraftingQuote? {
        guard visitorCraftingAvailable, let engine,
              case .success(let quote) = engine.remoteVisitorCraftingQuote(
                product: product, buildingLevel: buildingLevel, castleLevel: castleLevel
              ) else { return nil }
        return quote
    }

    func startVisitorCrafting(buildingID: ID, product: VisitorCraftingProduct,
                              expectedGeneration: Int, currentBuildingID: () -> ID?)
        -> Result<Void, WalkCraftingFailure> {
        guard expectedGeneration == gameGeneration, currentBuildingID() == buildingID else {
            return .failure(.contextChanged)
        }
        guard visitorCraftingAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, currentBuildingID() == buildingID,
              visitorCraftingAvailable else { return .failure(.contextChanged) }
        switch engine.startVisitorCrafting(buildingID: buildingID, product: product) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func startRemoteVisitorCrafting(destinationID: String, buildingID: ID,
                                    product: VisitorCraftingProduct, buildingLevel: Int,
                                    castleLevel: Int, expectedGeneration: Int,
                                    contextIsValid: () -> Bool)
        -> Result<Void, WalkCraftingFailure> {
        guard expectedGeneration == gameGeneration, let visitorID = activeGameID,
              visitorID != destinationID, contextIsValid() else {
            return .failure(.contextChanged)
        }
        guard visitorCraftingAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCraftingAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.startRemoteVisitorCrafting(
            destinationID: destinationID, visitorID: visitorID, requestID: UUID(),
            buildingID: buildingID, product: product,
            buildingLevel: buildingLevel, castleLevel: castleLevel
        ) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func stopVisitorCrafting(expectedGeneration: Int)
        -> Result<[VisitorItem], WalkCraftingFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCraftingAvailable, let engine else { return .failure(.unavailable) }
        guard case .crafting(let action) = snapshot.visitorAction else {
            return .failure(.engine(.invalidAction))
        }
        let previousIDs = Set((engine.visitorInventory ?? []).map(\.id))
        tick()
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCraftingAvailable else { return .failure(.unavailable) }
        if snapshot.visitorAction == nil {
            let output = (engine.visitorInventory ?? []).filter {
                !previousIDs.contains($0.id) && $0.kind == action.product.itemKind
            }
            return saveGame() ? .success(output) : .failure(.saveFailed)
        }
        guard case .crafting(let current) = snapshot.visitorAction,
              current.buildingID == action.buildingID, current.product == action.product,
              current.buildingLevel == action.buildingLevel, current.castleLevel == action.castleLevel else {
            return .failure(.contextChanged)
        }
        if engine.remoteVisitorCraftingDestinationID != nil,
           let duration = current.durationMinutes, current.elapsedWorkMinutes == duration {
            return .failure(.unavailable)
        }
        switch engine.stopVisitorCrafting() {
        case .failure(let error): return .failure(.engine(error))
        case .success(let output):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(output) : .failure(.saveFailed)
        }
    }

    func resumeVisitorAction(expectedGeneration: Int, currentBuildingID: () -> ID?) {
        guard expectedGeneration == gameGeneration, visitorCraftingAvailable,
              case .crafting(let action) = snapshot.visitorAction,
              currentBuildingID() == action.buildingID else { return }
        tick()
        guard expectedGeneration == gameGeneration, visitorCraftingAvailable,
              case .crafting(let current) = snapshot.visitorAction,
              current.buildingID == action.buildingID, current.product == action.product,
              current.buildingLevel == action.buildingLevel, current.castleLevel == action.castleLevel,
              currentBuildingID() == action.buildingID else { return }
        engine?.resumeVisitorAction()
    }

    func suspendVisitorAction() {
        tick()
        engine?.suspendVisitorAction()
    }

    func visitorGiftRequests(residentID: ID, expectedGeneration: Int) -> Result<[VisitorGiftRequest], WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        return engine.visitorGiftRequests(residentID: residentID).mapError { .engine($0) }
    }

    func remoteVisitorGiftRequests(residentID: ID, carrying: [VisitorGiftRequest],
                                   expectedGeneration: Int) -> Result<[VisitorGiftRequest], WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        return engine.visitorGiftRequests(residentID: residentID, carrying: carrying).mapError { .engine($0) }
    }


    func visitorTransferHouseStock(houseID: ID, kind: VisitorItemKind, quantity: Int,
                                   foodKind: FoodKind? = nil, craftedSubtype: CraftedProductSubtype? = nil, take: Bool,
                                   expectedGeneration: Int, contextIsValid: () -> Bool) -> Result<Void, WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        let result: Result<Void, VisitorCommerceError>
        if take {
            result = engine.visitorTakeHouseStock(houseID: houseID, kind: kind, quantity: quantity,
                                                  foodKind: foodKind, craftedSubtype: craftedSubtype)
        } else {
            guard quantity > 0, let inventory = engine.visitorInventory else {
                return .failure(.engine(quantity > 0 ? .inventoryUnavailable : .invalidQuantity))
            }
            let items = inventory.filter {
                $0.kind == kind && (kind != .food || foodKind == nil || ($0.foodKind ?? .bread) == foodKind) &&
                    (craftedSubtype == nil || $0.craftedSubtype == craftedSubtype)
            }.prefix(quantity).map(\.id)
            guard items.count == quantity else { return .failure(.engine(.invalidQuantity)) }
            result = engine.visitorDepositHouseStock(houseID: houseID, itemIDs: items)
        }
        switch result {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            walkHouseStorageReaction = engine.registerHouseStorageMoodReaction(houseID: houseID, kind: kind, quantity: quantity, take: take)
            return finishVisitorCommerceMutation()
        }
    }

    func visitorTransferCoopFood(coopID: ID, quantity: Int, take: Bool,
                                 expectedGeneration: Int, contextIsValid: () -> Bool) -> Result<Void, WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        let result: Result<Void, VisitorCommerceError>
        if take {
            result = engine.visitorTakeCoopFood(coopID: coopID, quantity: quantity)
        } else {
            guard quantity > 0, let inventory = engine.visitorInventory else {
                return .failure(.engine(quantity > 0 ? .inventoryUnavailable : .invalidQuantity))
            }
            let items = inventory.filter {
                $0.kind == .food && $0.foodKind == .chickenLegs
            }.prefix(quantity).map(\.id)
            guard items.count == quantity else { return .failure(.engine(.invalidQuantity)) }
            result = engine.visitorDepositCoopFood(coopID: coopID, itemIDs: items)
        }
        switch result {
        case .failure(let error): return .failure(.engine(error))
        case .success: return finishVisitorCommerceMutation()
        }
    }

    func queueRemoteVisitorAcquisition(
        requestID: UUID, destinationID: String, acquisition: RemoteVisitorAcquisition,
        expectedGeneration: Int, contextIsValid: () -> Bool
    ) -> Result<RemoteVisitorAcquisitionRequest, RemoteVisitorTransferFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine, let visitorID = activeGameID else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        if case let .gathering(objectID, kind) = acquisition {
            guard let clock = gatheringClock,
                  clock.generation == expectedGeneration,
                  clock.objectID == objectID, clock.kind == kind,
                  clock.remaining() <= 0,
                  engine.updateVisitorGathering(remainingMilliseconds: 0) else {
                return .failure(.engine(.invalidRequest))
            }
        }
        switch engine.queueRemoteVisitorAcquisition(requestID: requestID, visitorID: visitorID,
                                                    destinationID: destinationID, acquisition: acquisition) {
        case .failure(let error): return .failure(.engine(error))
        case .success(let request):
            snapshot = engine.snapshot
            publishState()
            guard saveGame() else { return .failure(.saveFailed) }
            objectWillChange.send()
            return .success(request)
        }
    }

    func prepareRemoteVisitorDelivery(
        _ request: RemoteVisitorAcquisitionRequest, sourceID: String, expectedGeneration: Int
    ) -> Result<RemoteVisitorDelivery, RemoteVisitorTransferFailure> {
        guard expectedGeneration == gameGeneration, request.visitorID == sourceID,
              request.destinationID == activeGameID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.prepareRemoteVisitorDelivery(requestID: request.requestID, visitorID: sourceID,
                                                   acquisition: request.acquisition) {
        case .failure(let error):
            if case .commerce = error, !saveGame() { return .failure(.saveFailed) }
            return .failure(.engine(error))
        case .success(let delivery):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(delivery) : .failure(.saveFailed)
        }
    }

    func receiveRemoteVisitorHouseDeposit(
        _ request: RemoteVisitorAcquisitionRequest, sourceID: String, expectedGeneration: Int
    ) -> Result<RemoteHouseStorageReaction?, RemoteVisitorTransferFailure> {
        guard expectedGeneration == gameGeneration, request.visitorID == sourceID,
              request.destinationID == activeGameID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.receiveRemoteVisitorHouseDeposit(request, sourceID: sourceID, visitorID: sourceID) {
        case .failure(let error):
            if case .commerce = error, !saveGame() { return .failure(.saveFailed) }
            return .failure(.engine(error))
        case .success(let reaction):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(reaction) : .failure(.saveFailed)
        }
    }

    func showRemoteHouseStorageReaction(_ reaction: RemoteHouseStorageReaction, sourceID: String, isFood: Bool) {
        remoteHouseStorageReaction = RemoteHouseStorageReactionNotice(
            sourceID: sourceID, reaction: reaction, isFood: isFood)
    }

    func receiveRemoteVisitorDelivery(
        _ delivery: RemoteVisitorDelivery, sourceID: String, expectedGeneration: Int
    ) -> Result<Void, RemoteVisitorTransferFailure> {
        guard expectedGeneration == gameGeneration, let visitorID = activeGameID,
              delivery.visitorID == visitorID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.receiveRemoteVisitorDelivery(delivery, sourceID: sourceID, visitorID: visitorID) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func receiveRemoteVisitorRejection(
        _ rejection: RemoteVisitorRejection, sourceID: String, expectedGeneration: Int
    ) -> Result<Void, RemoteVisitorTransferFailure> {
        guard expectedGeneration == gameGeneration, let visitorID = activeGameID,
              rejection.visitorID == visitorID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.receiveRemoteVisitorRejection(rejection, sourceID: sourceID, visitorID: visitorID) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            guard saveGame() else { return .failure(.saveFailed) }
            objectWillChange.send()
            return .success(())
        }
    }

    func pendingRemoteVisitorAcquisitions() -> [RemoteVisitorAcquisitionRequest]? {
        guard visitorTransferRecoveryAvailable, let engine, let visitorID = activeGameID else { return nil }
        let requests = engine.pendingRemoteVisitorAcquisitions
        guard requests.allSatisfy({ $0.visitorID == visitorID }) else { return nil }
        return requests
    }

    func remoteVisitorGiftStatus(requestID: UUID, destinationID: String,
                                 expectedGeneration: Int) -> RemoteVisitorGiftStatus? {
        guard expectedGeneration == gameGeneration, persistenceIssue == nil, let engine else { return nil }
        return engine.remoteVisitorGiftStatus(requestID: requestID, destinationID: destinationID)
    }

    func pendingRemoteVisitorDeliveries(visitorID: String) -> [RemoteVisitorDelivery]? {
        guard visitorTransferRecoveryAvailable, let engine, activeGameID != visitorID else { return nil }
        return engine.pendingRemoteVisitorDeliveries(visitorID: visitorID)
    }

    func acknowledgeRemoteVisitorDelivery(
        requestID: UUID, sourceID: String, expectedGeneration: Int
    ) -> Result<Void, RemoteVisitorTransferFailure> {
        guard expectedGeneration == gameGeneration, let localID = activeGameID else {
            return .failure(.contextChanged)
        }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.acknowledgeRemoteVisitorDelivery(
            requestID: requestID, sourceID: sourceID, localID: localID
        ) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            guard saveGame() else { return .failure(.saveFailed) }
            objectWillChange.send()
            return .success(())
        }
    }

    func visitorMarketOffers(marketID: ID, expectedGeneration: Int,
                             currentMarketID: () -> ID?) -> Result<[VisitorMarketOffer], WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration, currentMarketID() == marketID else {
            return .failure(.contextChanged)
        }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        return engine.visitorMarketOffers(marketID: marketID).mapError { .engine($0) }
    }

    func initializeVisitorInventory(expectedGeneration: Int,
                                    contextIsValid: () -> Bool) -> Result<Void, WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid() else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        switch engine.initializeLegacyVisitorInventory() {
        case .failure(let error): return .failure(.engine(error))
        case .success: return finishVisitorCommerceMutation()
        }
    }

    func visitorBuy(_ offer: VisitorMarketOffer, marketID: ID, expectedGeneration: Int,
                    currentMarketID: () -> ID?, expectedDay: Int? = nil,
                    quantity: Int = 1, foodKind: FoodKind? = nil,
                    craftedSubtype: CraftedProductSubtype? = nil) -> Result<Void, WalkCommerceFailure> {
        guard offer.marketID == marketID, expectedGeneration == gameGeneration,
              currentMarketID() == marketID else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        let offerDay = expectedDay ?? snapshot.day
        tick()
        guard expectedGeneration == gameGeneration, currentMarketID() == marketID else {
            return .failure(.contextChanged)
        }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        guard offerDay == snapshot.day else { return .failure(.engine(.offerUnavailable)) }
        switch engine.visitorMarketOffers(marketID: marketID) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success(let offers):
            guard offers.contains(offer) else { return .failure(.engine(.offerUnavailable)) }
        }
        let selectedFoodKind = foodKind ?? offer.foodKind
        let selectedCraftedSubtype = craftedSubtype ?? offer.craftedSubtype
        switch engine.visitorBuy(marketID: marketID, stall: offer.stall, sellerID: offer.sellerID,
                                 expectedItem: offer.item, expectedPrice: offer.price, quantity: quantity,
                                 expectedSubtype: selectedCraftedSubtype,
                                 expectedFoodKind: selectedFoodKind) {
        case .failure(let error): return .failure(.engine(error))
        case .success: return finishVisitorCommerceMutation()
        }
    }

    /// Gifts take effect immediately during an active conversation (D-618).
    func visitorGive(itemID: ID, residentID: ID, expectedGeneration: Int,
                     currentResidentID: () -> ID?) -> Result<Void, WalkCommerceFailure> {
        visitorGive(itemIDs: [itemID], residentID: residentID, expectedGeneration: expectedGeneration,
                    currentResidentID: currentResidentID)
    }

    func visitorGive(itemIDs: [ID], residentID: ID, expectedGeneration: Int,
                     currentResidentID: () -> ID?) -> Result<Void, WalkCommerceFailure> {
        guard expectedGeneration == gameGeneration, currentResidentID() == residentID else {
            return .failure(.contextChanged)
        }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, currentResidentID() == residentID else {
            return .failure(.contextChanged)
        }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        switch engine.visitorGive(itemIDs: itemIDs, residentID: residentID) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            engine.registerMoodBoost(personID: residentID) // D-824: gift received from user
            return finishVisitorCommerceMutation()
        }
    }

    func visitorSendResidentHomeAvailability(residentID: ID, expectedGeneration: Int)
        -> Result<Void, WalkResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        return engine.visitorSendResidentHomePreview(residentID: residentID)
            .map { _ in () }
            .mapError { .home($0) }
    }

    func remoteResidentInstructionPreview(residentID: ID, expectedGeneration: Int)
        -> RemoteResidentInstructionPreview? {
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable, let engine else { return nil }
        guard engine.snapshot.workers.contains(where: { $0.id == residentID && !$0.isDead }) else {
            return .init(isAvailable: false)
        }
        return engine.remoteResidentInstructionPreview(residentID: residentID)
    }

    func queueRemoteResidentInstruction(
        _ request: RemoteResidentInstructionRequest,
        expectedGeneration: Int,
        contextIsValid: () -> Bool
    ) -> Result<RemoteResidentInstructionRequest, RemoteResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid(),
              request.sourceID == activeGameID else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.queueRemoteResidentInstruction(request) {
        case .failure(let error): return .failure(.engine(error))
        case .success(let queued):
            guard saveGame() else { return .failure(.saveFailed) }
            objectWillChange.send()
            return .success(queued)
        }
    }

    func pendingRemoteResidentInstructions() -> [RemoteResidentInstructionRequest]? {
        guard let engine, persistenceIssue == nil else { return nil }
        return engine.pendingRemoteResidentInstructions
    }

    func pendingDeferredResidentRewards() -> [DeferredRemoteResidentReward]? {
        guard let engine, persistenceIssue == nil else { return nil }
        return engine.pendingDeferredRemoteResidentRewards
    }

    func receiveDeferredResidentReward(
        _ delivery: DeferredRemoteResidentReward, sourceID: String, expectedGeneration: Int
    ) -> Result<Void, RemoteResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration, delivery.reply.sourceID == activeGameID else {
            return .failure(.contextChanged)
        }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.receiveDeferredRemoteResidentReward(delivery, sourceID: sourceID) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func applyRemoteResidentInstruction(
        _ request: RemoteResidentInstructionRequest,
        sourceID: String,
        expectedGeneration: Int
    ) -> Result<RemoteResidentInstructionReply, RemoteResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration, request.destinationID == activeGameID,
              request.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.applyRemoteResidentInstruction(request, sourceID: sourceID) {
        case .failure(let error): return .failure(.engine(error))
        case .success(let reply):
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(reply) : .failure(.saveFailed)
        }
    }

    func receiveRemoteResidentInstructionReply(
        _ reply: RemoteResidentInstructionReply,
        sourceID: String,
        expectedGeneration: Int
    ) -> Result<Void, RemoteResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration, reply.sourceID == activeGameID else {
            return .failure(.contextChanged)
        }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.receiveRemoteResidentInstructionReply(reply, sourceID: sourceID) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func queueRemoteVillageAction(
        destinationID: String, action: RemoteVillageAction, expectedGeneration: Int,
        contextIsValid: () -> Bool
    ) -> Result<RemoteVillageActionRequest, RemoteVillageActionFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid(),
              let sourceID = activeGameID else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        let request = RemoteVillageActionRequest(
            requestID: UUID(), sourceID: sourceID, destinationID: destinationID, action: action)
        switch engine.queueRemoteVillageAction(request) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            guard saveGame() else { return .failure(.saveFailed) }
            return .success(request)
        }
    }

    func pendingRemoteVillageActions() -> [RemoteVillageActionRequest]? {
        guard let engine, persistenceIssue == nil else { return nil }
        return engine.pendingRemoteVillageActions
    }

    func applyRemoteVillageAction(
        _ request: RemoteVillageActionRequest, sourceID: String, expectedGeneration: Int
    ) -> Result<RemoteVillageActionReply, RemoteVillageActionFailure> {
        guard expectedGeneration == gameGeneration, request.destinationID == activeGameID,
              request.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.applyRemoteVillageAction(request, sourceID: sourceID) {
        case .failure(let error): return .failure(.engine(error))
        case .success(let reply):
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(reply) : .failure(.saveFailed)
        }
    }

    func receiveRemoteVillageActionReply(
        _ reply: RemoteVillageActionReply, sourceID: String, expectedGeneration: Int
    ) -> Result<Void, RemoteVillageActionFailure> {
        guard expectedGeneration == gameGeneration, reply.request.sourceID == activeGameID,
              reply.request.destinationID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.receiveRemoteVillageActionReply(reply, sourceID: sourceID) {
        case .failure(let error): return .failure(.engine(error))
        case .success:
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func queueRemoteFairAction(
        destinationID: String, destinationDay: Int, action: RemoteFairAction, expectedGeneration: Int,
        contextIsValid: () -> Bool
    ) -> Result<RemoteFairActionRequest, RemoteFairActionFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid(),
              let sourceID = activeGameID else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        let request = RemoteFairActionRequest(
            requestID: UUID(), sourceID: sourceID, destinationID: destinationID,
            day: destinationDay, action: action
        )
        return commitRemoteFairMutation(engine: engine) { staged in
            staged.queueRemoteFairAction(request)
        }
    }

    func pendingRemoteFairActions() -> [RemoteFairActionRequest]? {
        guard let engine, persistenceIssue == nil else { return nil }
        return engine.pendingRemoteFairActions
    }

    /// Called only when no scene still owns a remote ride reservation.
    /// Persist each finish before the transfer layer can retransmit it.
    func prepareRemoteFairRideRecovery() -> Bool {
        guard visitorTransferRecoveryAvailable, let engine, let sourceID = activeGameID else { return false }
        for start in engine.remoteFairRidesNeedingFinish where start.sourceID == sourceID {
            guard let currentEngine = self.engine else { return false }
            let finish = RemoteFairActionRequest(
                requestID: UUID(), sourceID: sourceID, destinationID: start.destinationID,
                day: start.day, action: .rideFinish(start.requestID)
            )
            switch commitRemoteFairMutation(engine: currentEngine, action: { staged in
                staged.queueRemoteFairAction(finish)
            }) {
            case .success:
                break
            case .failure(let error):
                NSLog("Cannot queue remote fair ride recovery: %@", String(describing: error))
                return false
            }
        }
        return true
    }

    func replayRemoteFairAction(
        _ request: RemoteFairActionRequest, sourceID: String, expectedGeneration: Int
    ) -> Result<RemoteFairActionReply, RemoteFairActionFailure> {
        guard expectedGeneration == gameGeneration, request.destinationID == activeGameID,
              request.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.replayRemoteFairAction(request) {
        case .failure(let error): return .failure(.engine(error))
        case .success(nil): return .failure(.unavailable)
        case .success(let reply?):
            return saveGame() ? .success(currentRemoteFairReply(reply, engine: engine)) : .failure(.saveFailed)
        }
    }

    private func currentRemoteFairReply(_ reply: RemoteFairActionReply, engine: GameEngine)
        -> RemoteFairActionReply {
        guard case .ride = reply.request.action, case .rideStarted = reply.outcome,
              engine.remoteFairRideStatus(playerID: reply.request.sourceID,
                                          requestID: reply.request.requestID) != .active else { return reply }
        return RemoteFairActionReply(request: reply.request, outcome: .rejected(.unavailable))
    }

    func applyRemoteFairAction(
        _ request: RemoteFairActionRequest, sourceID: String, expectedGeneration: Int,
        contextIsValid: () -> Bool
    ) -> Result<RemoteFairActionReply, RemoteFairActionFailure> {
        guard expectedGeneration == gameGeneration, request.destinationID == activeGameID,
              request.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.replayRemoteFairAction(request) {
        case .failure(let error): return .failure(.engine(error))
        case .success(let reply?):
            return saveGame() ? .success(currentRemoteFairReply(reply, engine: engine)) : .failure(.saveFailed)
        case .success(nil): break
        }
        if case .rideFinish = request.action {
            return commitRemoteFairMutation(engine: engine) { staged in
                switch staged.recordRemoteFairRideFinish(request) {
                case .success(let reply): return .success(reply)
                case .failure(.invalidRequest), .failure(.staleRequest):
                    return staged.rejectRemoteFairAction(request, reason: .invalidRequest)
                case .failure(let error): return .failure(error)
                }
            }
        }
        guard visitorCommerceAvailable else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }

        func reject(_ reason: RemoteFairActionOutcome.Rejection)
            -> Result<RemoteFairActionReply, RemoteFairActionFailure> {
            commitRemoteFairMutation(engine: engine) { staged in
                staged.rejectRemoteFairAction(request, reason: reason)
            }
        }
        guard request.day == snapshot.day else { return reject(.invalidRequest) }
        guard snapshot.fair?.isOpen == true else { return reject(.closed) }
        guard snapshot.fair?.siteAvailability?.status == .reserved,
              contextIsValid() else { return reject(.unavailable) }

        switch request.action {
        case .admission:
            return commitRemoteFairMutation(engine: engine) { staged in
                switch staged.recordRemoteFairVisitorAdmission(
                    playerID: sourceID, requestID: request.requestID, day: request.day
                ) {
                case .success(let admission):
                    return .success(RemoteFairActionReply(request: request, outcome: .admitted(admission)))
                case .failure(.fairClosed): return staged.rejectRemoteFairAction(request, reason: .closed)
                case .failure(.walletOverflow): return staged.rejectRemoteFairAction(request, reason: .overflow)
                case .failure(.requestConflict): return .failure(.requestConflict)
                case .failure: return staged.rejectRemoteFairAction(request, reason: .unavailable)
                }
            }
        case .food(let side):
            return commitRemoteFairMutation(engine: engine) { staged in
                switch staged.recordRemoteFairFoodPortion(
                    playerID: sourceID, requestID: request.requestID, day: request.day, side: side
                ) {
                case .success:
                    return .success(RemoteFairActionReply(request: request, outcome: .foodServed))
                case .failure(.fairClosed): return staged.rejectRemoteFairAction(request, reason: .closed)
                case .failure(.admissionRequired): return staged.rejectRemoteFairAction(request, reason: .admissionRequired)
                case .failure(.overflow): return staged.rejectRemoteFairAction(request, reason: .overflow)
                case .failure(.requestConflict): return .failure(.requestConflict)
                case .failure: return staged.rejectRemoteFairAction(request, reason: .unavailable)
                }
            }
        case .ride(let attraction):
            return commitRemoteFairMutation(engine: engine) { staged in
                switch staged.recordRemoteFairRideStart(
                    playerID: sourceID, requestID: request.requestID, day: request.day, attraction: attraction
                ) {
                case .success:
                    return .success(RemoteFairActionReply(request: request, outcome: .rideStarted))
                case .failure(let error):
                    let reason: RemoteFairActionOutcome.Rejection
                    switch error {
                    case .requestConflict: return .failure(.requestConflict)
                    case .admissionRequired: reason = .admissionRequired
                    case .ride(.attractionBusy): reason = .busy
                    case .ride(.fairClosed): reason = .closed
                    case .ride(.countOverflow), .ride(.idExhausted): reason = .overflow
                    default: reason = .unavailable
                    }
                    return staged.rejectRemoteFairAction(request, reason: reason)
                }
            }
        case .rideFinish:
            return reject(.unavailable)
        }
    }

    private func commitRemoteFairMutation<Value: Equatable>(
        engine: GameEngine, action: (GameEngine) -> Result<Value, RemoteFairActionError>
    ) -> Result<Value, RemoteFairActionFailure> {
        guard let store else { return .failure(.unavailable) }
        guard saveGame() else { return .failure(.saveFailed) }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let before = try encoder.encode(engine.world)
            let staged = engine.copyForFairTransaction()
            guard try encoder.encode(staged.world) == before else { return .failure(.unavailable) }
            let reply: Value
            switch action(staged) {
            case .success(let value): reply = value
            case .failure(let error): return .failure(.engine(error))
            }
            let data = try encoder.encode(staged.world)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: data)
            let stagedSnapshot = staged.snapshot
            let saved = SavedGame(day: stagedSnapshot.day,
                                  minuteOfDay: min(1439, Int((stagedSnapshot.dayProgress * 1440).rounded())),
                                  rngSeed: metadata.seed, rngState: metadata.rng.state,
                                  isPaused: paused, speed: speed, worldJSON: data,
                                  pendingMinutes: pendingMinutes)
            try store.save(saved, summary: summary(for: stagedSnapshot, name: metadata.villageName),
                           visitorProfile: preferences.visitorProfile)
            let liveResult = action(engine)
            if case .success(let liveReply) = liveResult,
               liveReply == reply, (try? encoder.encode(engine.world)) == data {
                snapshot = engine.snapshot
            } else {
                self.engine = staged
                snapshot = stagedSnapshot
            }
            publishState()
            preferences.visitorProfileSaveDidSucceed()
            return .success(reply)
        } catch {
            persistenceIssue = localizedError("storage.saveError", error)
            return .failure(.saveFailed)
        }
    }

    func receiveRemoteFairActionReply(
        _ reply: RemoteFairActionReply, sourceID: String, expectedGeneration: Int
    ) -> Result<Void, RemoteFairActionFailure> {
        guard expectedGeneration == gameGeneration, reply.request.sourceID == activeGameID,
              reply.request.destinationID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        return commitRemoteFairMutation(engine: engine) { staged in
            staged.receiveRemoteFairActionReply(reply, sourceID: sourceID).map { true }
        }.map { _ in () }
    }

    func queueRemoteScavengerHuntSearch(
        searchItemID: ID,
        destinationID: String,
        action: RemoteScavengerHuntAction? = nil,
        expectedGeneration: Int,
        contextIsValid: () -> Bool
    ) -> Result<RemoteScavengerHuntSearchRequest, RemoteScavengerHuntSearchFailure> {
        guard expectedGeneration == gameGeneration, contextIsValid(),
              let visitorID = activeGameID else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        tick()
        guard expectedGeneration == gameGeneration, contextIsValid(), visitorCommerceAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.queueRemoteScavengerHuntSearch(
            requestID: UUID(), sourceID: visitorID, destinationID: destinationID,
            searchItemID: searchItemID, action: action
        ) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success(let request):
            guard saveGame() else { return .failure(.saveFailed) }
            objectWillChange.send()
            return .success(request)
        }
    }

    func pendingRemoteScavengerHuntSearches() -> [RemoteScavengerHuntSearchRequest]? {
        guard let engine, persistenceIssue == nil else { return nil }
        return engine.pendingRemoteScavengerHuntSearches
    }

    func pendingRemoteScavengerHuntSearchSettlements() -> [RemoteScavengerHuntSearchSettlement]? {
        guard let engine, persistenceIssue == nil else { return nil }
        return engine.pendingRemoteScavengerHuntSearchSettlements
    }

    func applyRemoteScavengerHuntSearch(
        _ request: RemoteScavengerHuntSearchRequest,
        sourceID: String,
        expectedGeneration: Int
    ) -> Result<RemoteScavengerHuntSearchReply, RemoteScavengerHuntSearchFailure> {
        guard expectedGeneration == gameGeneration, request.destinationID == activeGameID,
              request.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.applyRemoteScavengerHuntSearch(request, sourceID: sourceID) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success(let reply):
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(reply) : .failure(.saveFailed)
        }
    }

    func receiveRemoteScavengerHuntSearchReply(
        _ reply: RemoteScavengerHuntSearchReply,
        sourceID: String,
        expectedGeneration: Int
    ) -> Result<Void, RemoteScavengerHuntSearchFailure> {
        guard expectedGeneration == gameGeneration, reply.sourceID == activeGameID,
              reply.destinationID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        switch engine.receiveRemoteScavengerHuntSearchReply(reply, sourceID: sourceID) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func settleRemoteScavengerHuntSearch(
        _ settlement: RemoteScavengerHuntSearchSettlement,
        sourceID: String,
        expectedGeneration: Int
    ) -> Result<Void, RemoteScavengerHuntSearchFailure> {
        guard expectedGeneration == gameGeneration, settlement.destinationID == activeGameID,
              settlement.sourceID == sourceID else { return .failure(.contextChanged) }
        guard visitorTransferRecoveryAvailable, let engine else { return .failure(.unavailable) }
        if !snapshot.isGameOver { tick() }
        guard expectedGeneration == gameGeneration, visitorTransferRecoveryAvailable else {
            return .failure(.contextChanged)
        }
        switch engine.settleRemoteScavengerHuntSearch(settlement, sourceID: sourceID) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            snapshot = engine.snapshot
            publishState()
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func acknowledgeRemoteScavengerHuntSearchSettlement(
        requestID: UUID,
        questID: ID,
        sourceID: String,
        expectedGeneration: Int
    ) -> Result<Void, RemoteScavengerHuntSearchFailure> {
        guard expectedGeneration == gameGeneration, activeGameID != sourceID else {
            return .failure(.contextChanged)
        }
        guard let engine else { return .failure(.unavailable) }
        switch engine.acknowledgeRemoteScavengerHuntSearchSettlement(
            requestID: requestID, questID: questID, destinationID: sourceID
        ) {
        case .failure(let error):
            return .failure(.engine(error))
        case .success:
            return saveGame() ? .success(()) : .failure(.saveFailed)
        }
    }

    func residentWorkInstructionOptions(
        residentID: ID,
        expectedGeneration: Int
    ) -> Result<[ResidentWorkInstructionOption], WalkResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        return engine.residentWorkInstructionOptions(residentID: residentID)
            .mapError { .workInstruction($0) }
    }

    /// Issues the exact engine-returned option selected in the conversation.
    /// Called only after the conversation has closed and the clock has resumed.
    func issueResidentWorkInstruction(
        residentID: ID,
        option: ResidentWorkInstructionOption,
        expectedGeneration: Int,
        currentResidentID: () -> ID?
    ) -> Result<ResidentWorkInstructionResult, WalkResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration, currentResidentID() == residentID else {
            return .failure(.contextChanged)
        }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        switch engine.issueScavengerResidentWorkInstruction(residentID: residentID, option: option) {
        case .failure(let error):
            return .failure(.workInstruction(error))
        case .success(let result):
            engine.registerMoodPenalty(personID: residentID) // D-823: queen-imposed command
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(result) : .failure(.saveFailed)
        }
    }

    func visitorGatheringWorkSkills(residentID: ID, expectedGeneration: Int) -> Set<Skill> {
        guard expectedGeneration == gameGeneration, visitorCommerceAvailable, let engine else { return [] }
        let options: [(Skill, ResidentGatheringInstruction)] = [
            (.woodGathering, .wood), (.ironGathering, .iron), (.stoneGathering, .stone),
            (.hunting, .hunting), (.farming, .plants)
        ]
        let gatheringSkills = options.compactMap { skill, task in
            if case .success = engine.visitorGatheringWorkPreview(residentID: residentID, task: task) {
                return skill
            }
            return nil
        }
        let craftOptions: [(Skill, ResidentCraftInstruction)] = [
            (.woodWorking, .wood), (.ironWorking, .iron), (.stoneWorking, .stone)
        ]
        let craftSkills = craftOptions.compactMap { skill, task in
            if case .success = engine.visitorCraftInstructionPreview(residentID: residentID, task: task) {
                return skill
            }
            return nil
        }
        return Set(gatheringSkills + craftSkills)
    }

    func visitorSendResidentHome(residentID: ID, expectedGeneration: Int)
        -> Result<VisitorOrderPlan, WalkResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        switch engine.visitorSendResidentHome(residentID: residentID) {
        case .failure(let error):
            return .failure(.home(error))
        case .success(let plan):
            engine.registerMoodPenalty(personID: residentID) // D-823: queen-imposed command
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(plan) : .failure(.saveFailed)
        }
    }

    func visitorGatheringWork(residentID: ID, skill: Skill, expectedGeneration: Int)
        -> Result<ResidentGatheringInstructionPlan, WalkResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        let task: ResidentGatheringInstruction
        switch skill {
        case .woodGathering: task = .wood
        case .ironGathering: task = .iron
        case .stoneGathering: task = .stone
        case .hunting: task = .hunting
        case .farming: task = .plants
        default: return .failure(.unsupportedSkill)
        }
        switch engine.visitorGatheringWork(residentID: residentID, task: task) {
        case .failure(let error):
            return .failure(.gathering(error))
        case .success(let plan):
            engine.registerMoodPenalty(personID: residentID) // D-823: queen-imposed command
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(plan) : .failure(.saveFailed)
        }
    }

    func visitorCraftingWork(residentID: ID, skill: Skill, expectedGeneration: Int)
        -> Result<ResidentCraftInstructionPlan, WalkResidentInstructionFailure> {
        guard expectedGeneration == gameGeneration else { return .failure(.contextChanged) }
        guard visitorCommerceAvailable, let engine else { return .failure(.unavailable) }
        let task: ResidentCraftInstruction
        switch skill {
        case .woodWorking: task = .wood
        case .ironWorking: task = .iron
        case .stoneWorking: task = .stone
        default: return .failure(.unsupportedSkill)
        }
        switch engine.visitorCraftInstruction(residentID: residentID, task: task) {
        case .failure(let error):
            return .failure(.crafting(error))
        case .success(let plan):
            engine.registerMoodPenalty(personID: residentID) // D-823: queen-imposed command
            snapshot = engine.snapshot
            ingest(snapshot.newEvents)
            publishState()
            return saveGame() ? .success(plan) : .failure(.saveFailed)
        }
    }

    private func finishVisitorCommerceMutation() -> Result<Void, WalkCommerceFailure> {
        guard let engine else { return .failure(.unavailable) }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        // A failed save does not undo an already-applied engine mutation. The
        // caller must display this distinctly and must not retry the action.
        return saveGame() ? .success(()) : .failure(.saveFailed)
    }

    func setFarmType(buildingID: ID, type: FarmType) -> EditResult {
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        guard engine.setFarmType(buildingID: buildingID, type: type) else { return .rejected }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? .success : .unavailable
    }

    // D-824: Walk/phone interaction positive mood boost (6 in-game hours).
    func registerMoodBoost(personID: ID) {
        guard canEditGame, let engine else { return }
        engine.registerMoodBoost(personID: personID)
        snapshot = engine.snapshot
        publishState()
    }

    func renameVillage(_ name: String) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        guard engine.renameVillage(name: name) else { return .rejected }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? .success : .unavailable
    }

    func renameQueen(_ name: String) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        guard engine.renameQueen(name: name) else { return .rejected }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? .success : .unavailable
    }

    func renameFairAttraction(_ name: String, attraction: FairWalkAttraction) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canRenameVillage else { return .unavailable }
        tick()
        guard canRenameVillage, let engine else { return .unavailable }
        switch commitFairSetting(engine: engine, action: { $0.setFairAttractionName(name, for: attraction) }) {
        case .committed: return .success
        case .rejected(.invalidName): return .rejected
        case .rejected, .unavailable, .saveFailed: return .unavailable
        }
    }

    func renameFairStall(_ name: String, side: FairFoodStallSide) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canRenameVillage else { return .unavailable }
        tick()
        guard canRenameVillage, let engine else { return .unavailable }
        switch commitFairSetting(engine: engine, action: { $0.setFairStallName(name, for: side) }) {
        case .committed: return .success
        case .rejected(.invalidName): return .rejected
        case .rejected, .unavailable, .saveFailed: return .unavailable
        }
    }

    func renameFairSouvenirStall(_ name: String) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canRenameVillage else { return .unavailable }
        tick()
        guard canRenameVillage, let engine else { return .unavailable }
        switch commitFairSetting(engine: engine, action: { $0.setFairSouvenirStallName(name) }) {
        case .committed: return .success
        case .rejected(.invalidName): return .rejected
        case .rejected, .unavailable, .saveFailed: return .unavailable
        }
    }

    func renameMeadowHorse(id: ID, name: String) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        guard engine.renameMeadowHorse(id: id, name: name) else { return .rejected }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? .success : .unavailable
    }

    enum AddCatResult {
        case success, unavailable, saveFailed
        case rejected(AddCatError)
        case unexpected(String)
    }

    func canAddCat(houseID: ID) -> Bool {
        canEditGame && (engine?.canAddCat(houseID: houseID) ?? false)
    }

    func addCat(houseID: ID) -> AddCatResult {
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        do {
            try engine.addCat(houseID: houseID)
        } catch let error as AddCatError {
            return .rejected(error)
        } catch {
            return .unexpected(error.localizedDescription)
        }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        return saveGame() ? .success : .saveFailed
    }

    enum CatEditResult {
        case success, unavailable, saveFailed
        case rejected(CatActionError)
        case unexpected(String)
    }

    func canRemoveCat(id: ID) -> Bool {
        canEditGame && (engine?.canRemoveCat(id: id) ?? false)
    }

    func removeCat(id: ID) -> CatEditResult {
        editCat { try $0.removeCat(id: id) }
    }

    func renameCat(id: ID, name: String) -> CatEditResult {
        editCat { try $0.renameCat(id: id, name: name) }
    }

    private func editCat(_ action: (GameEngine) throws -> Void) -> CatEditResult {
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        do {
            try action(engine)
        } catch let error as CatActionError {
            return .rejected(error)
        } catch {
            return .unexpected(error.localizedDescription)
        }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        return saveGame() ? .success : .saveFailed
    }

    enum CoopEditResult {
        case success, unavailable, saveFailed
        case rejected(CoopAnimalActionError)
        case unexpected(String)
    }

    enum AddCoopResult {
        case success, unavailable, saveFailed
        case rejected(ChickenCoopActionError)
        case unexpected(String)
    }

    enum RemoveCoopResult {
        case success, unavailable, saveFailed
        case rejected(ChickenCoopActionError)
        case unexpected(String)
    }

    var canAddChickenCoop: Bool { canEditGame && (engine?.canAddChickenCoop() ?? false) }

    func canRemoveChickenCoop(id: ID) -> Bool {
        canEditGame && (engine?.canRemoveChickenCoop(id: id) ?? false)
    }

    func addChickenCoop() -> AddCoopResult {
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        do {
            _ = try engine.addChickenCoop()
        } catch let error as ChickenCoopActionError {
            return .rejected(error)
        } catch {
            return .unexpected(error.localizedDescription)
        }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        return saveGame() ? .success : .saveFailed
    }

    func removeChickenCoop(id: ID) -> RemoveCoopResult {
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        do {
            try engine.removeChickenCoop(id: id)
        } catch let error as ChickenCoopActionError {
            return .rejected(error)
        } catch {
            return .unexpected(error.localizedDescription)
        }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        return saveGame() ? .success : .saveFailed
    }

    func canAddCoopAnimal(coopID: ID, animal: CoopAnimalAddition) -> Bool {
        canEditGame && (engine?.canAddCoopAnimal(coopID: coopID, animal: animal) ?? false)
    }

    func eligibleCoopMotherIDs(coopID: ID) -> [ID] {
        guard canEditGame, let engine else { return [] }
        return engine.eligibleCoopMotherIDs(coopID: coopID)
    }

    func canRemoveCoopAnimal(coopID: ID, animalID: ID) -> Bool {
        canEditGame && (engine?.canRemoveCoopAnimal(coopID: coopID, animalID: animalID) ?? false)
    }

    func addCoopAnimal(coopID: ID, animal: CoopAnimalAddition) -> CoopEditResult {
        editCoop { _ = try $0.addCoopAnimal(coopID: coopID, animal: animal) }
    }

    func removeCoopAnimal(coopID: ID, animalID: ID) -> CoopEditResult {
        editCoop { try $0.removeCoopAnimal(coopID: coopID, animalID: animalID) }
    }

    func renameCoopAnimal(coopID: ID, animalID: ID, name: String) -> CoopEditResult {
        editCoop { try $0.renameCoopAnimal(coopID: coopID, animalID: animalID, name: name) }
    }

    private func editCoop(_ action: (GameEngine) throws -> Void) -> CoopEditResult {
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        do {
            try action(engine)
        } catch let error as CoopAnimalActionError {
            return .rejected(error)
        } catch {
            return .unexpected(error.localizedDescription)
        }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        return saveGame() ? .success : .saveFailed
    }

    @discardableResult
    func setGeneralRisk(_ level: Int) -> Bool {
        guard (0...6).contains(level), canEditRisk, let engine else { return false }
        if snapshot.generalRiskLevel == level { return true }
        tick()
        guard canEditRisk, engine.setGeneralRisk(level) else { return false }
        refreshAfterEdit()
        return true
    }

    @discardableResult
    func setHouseholdRisk(houseID: ID, _ level: Int) -> Bool {
        guard (0...6).contains(level), canEditRisk, let engine,
              let house = snapshot.houses.first(where: { $0.id == houseID }) else { return false }
        if house.riskLevel == level { return true }
        tick()
        guard canEditRisk, engine.setHouseholdRisk(houseID: houseID, level) else { return false }
        refreshAfterEdit()
        return true
    }

    func startClock() {
        guard !configurationFailed else { return }
        lastTick = clockNow()
    }
    func beginGameSelection() {
        guard !configurationFailed, !gameSelectionIsPresented, hotelSleepClock == nil,
              hotelSleepReadyGeneration == nil, multiplayerClockSettings == nil else { return }
        walkConversation?.finish()
        tick()
        gameSelectionIsPresented = true
    }
    func endGameSelection() {
        guard gameSelectionIsPresented else { return }
        gameSelectionIsPresented = false
        startClock()
    }
    func beginGameConfirmation() {
        guard !configurationFailed, !gameConfirmationIsPresented, hotelSleepClock == nil,
              hotelSleepReadyGeneration == nil, multiplayerClockSettings == nil else { return }
        walkConversation?.finish()
        tick()
        gameConfirmationIsPresented = true
    }
    func endGameConfirmation() {
        guard gameConfirmationIsPresented else { return }
        gameConfirmationIsPresented = false
        startClock()
    }
    private func installHuntProjection(on engine: GameEngine) {
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly,
                                 language: preferences.language).build()
        let collision = WalkCollision(root: scene.rootNode, bridgeOpen: false)
        switch collision.placementProjection(snapshot: snapshot) {
        case .success(let projection):
            let telephoneAvailable = TelephoneBoothLayout.positions(in: snapshot).contains { booth in
                projection.diagnostics.possibleStarts.contains {
                    abs(Double($0.x) - Double(booth.road.x)) <= 1 &&
                    abs(Double($0.y) - Double(booth.road.y)) <= 1
                }
            }
            _ = engine.installScavengerHuntWalkProjection(
                projection.map, starts: projection.diagnostics.possibleStarts,
                presentations: ScavengerSearchPresentationCatalog.presentations,
                clearance: 0.3, maximumCells: 100_000,
                telephoneAvailable: telephoneAvailable,
                fallbackClearance: ScavengerSearchPresentationCatalog.footprintRadius)
        case .failure:
            engine.invalidateOutdoorWalkMapForPlacement()
        }
    }

    private func recoverBlockedHuntIfNeeded() {
        guard !clockSuspended, hotelSleepBarrierGeneration != gameGeneration, simulationAvailable, let engine,
              let geometry = engine.scavengerHuntRecoveryGeometryKey else { return }
        let attempt = HuntRecoveryAttempt(generation: gameGeneration, day: snapshot.day,
                                          geometry: geometry, language: preferences.language.rawValue)
        guard attempt != lastHuntRecoveryAttempt else { return }
        lastHuntRecoveryAttempt = attempt
        installHuntProjection(on: engine)
        guard engine.scavengerHuntRecoveryGeometryKey == nil else { return }
        snapshot = engine.snapshot
        ingest(snapshot.newEvents)
        publishState()
        _ = saveGame()
    }

    func tick() {
        let now = clockNow()
        defer { lastTick = now }
        recoverBlockedHuntIfNeeded()
        guard !clockSuspended, multiplayerClockAlignment == nil,
              let lastTick, now >= lastTick else { return }
        advanceElapsed(Double(now - lastTick) / 1_000_000_000)
    }
    func advanceElapsed(_ seconds: Double) {
        recoverBlockedHuntIfNeeded()
        let hotelSleep = hotelSleepClock.flatMap { $0.generation == gameGeneration ? $0 : nil }
        guard seconds.isFinite, seconds > 0, !clockSuspended, multiplayerClockAlignment == nil,
              hotelSleepBarrierGeneration != gameGeneration,
              (!paused || hotelSleep != nil),
              (saveRoot == nil || activeGameID != nil),
              !snapshot.isGameOver, failure == nil, persistenceIssue == nil else { return }
        if let engine,
           !engine.setImmigrationLanguageOptions(
                available: Preferences.Language.allCases.map(\.rawValue),
                selected: preferences.language.rawValue
           ) {
            failure = "Immigration could not be completed: language options unavailable."
            publishState()
            return
        }
        let minutesPerSecond = hotelSleep?.minutesPerSecond
            ?? speed * Double(Balance.minutesPerDay) / Balance.realSecondsPerDay
        pendingMinutes += seconds * minutesPerSecond
        let elapsedMinutes = Int(pendingMinutes)
        guard elapsedMinutes > 0 else { return }
        pendingMinutes -= Double(elapsedMinutes)
        let minutes = min(elapsedMinutes, hotelSleep?.remainingMinutes ?? elapsedMinutes)
        if hotelSleep != nil, minutes < elapsedMinutes { pendingMinutes = 0 }
        let unadvancedMinutes = advanceSimulation(minutes: minutes)
        if let hotelSleep, var updatedSleep = hotelSleepClock,
           updatedSleep.generation == hotelSleep.generation {
            updatedSleep.remainingMinutes -= minutes - unadvancedMinutes
            if updatedSleep.remainingMinutes <= 0 || snapshot.isGameOver || failure != nil ||
                persistenceIssue != nil {
                hotelSleepClock = nil
                pendingMinutes = updatedSleep.pendingMinutes
                let result: Result<Void, LANHotelSleepFailureReason>
                if persistenceIssue != nil {
                    result = .failure(.saveFailed)
                } else if snapshot.isGameOver || failure != nil {
                    result = .failure(.unavailable)
                } else {
                    result = saveGame() ? .success(()) : .failure(.saveFailed)
                }
                if case .success = result, updatedSleep.waitForPeers {
                    hotelSleepBarrierGeneration = gameGeneration
                }
                onHotelSleepCompleted?(result)
            } else {
                hotelSleepClock = updatedSleep
            }
        }
        publishState()
    }

    private func advanceSimulation(minutes: Int) -> Int {
        guard let engine else { return minutes }
        engine.setFairResidentSoloEnabled(true)
        engine.setFairResidentRidesEnabled(fairResidentRidesAvailable())
        var remaining = minutes
        while remaining > 0 {
            let currentMinute = min(1439, Int((snapshot.dayProgress * 1440).rounded()))
            var chunk = min(remaining, 1440 - currentMinute)
            if snapshot.scavengerHuntEnabled && currentMinute < Balance.sunriseMinute {
                if currentMinute < Balance.sunriseMinute - 1 {
                    chunk = min(chunk, Balance.sunriseMinute - 1 - currentMinute)
                } else {
                    installHuntProjection(on: engine)
                    chunk = 1
                }

            }
            let oldDay = snapshot.day
            let previousSnapshot = snapshot
            let previousDeferredRewards = engine.pendingDeferredRemoteResidentRewards
            let previousVisitorRequests = engine.pendingRemoteVisitorAcquisitions
            let previousRemoteBusActions = engine.remoteVisitorBusActions
            snapshot = engine.advance(minutes: chunk)
            if hotelSleepReadyGeneration == gameGeneration, hotelSleepReadyInLocalVillage,
               case .failure = engine.visitorHotelSleepDuration() {
                hotelSleepReadyGeneration = nil
                hotelSleepReadyInLocalVillage = false
            }
            let craftWasRunning = previousSnapshot.visitorAction.map { action in
                if case .crafting = action { return true }
                return false
            } ?? false
            let craftCompleted = craftWasRunning && snapshot.visitorAction == nil
            let oldBusPhase: VisitorBusAction.Phase? = {
                if case .bus(let action) = previousSnapshot.visitorAction { return action.phase }
                return nil
            }()
            let newBusPhase: VisitorBusAction.Phase? = {
                if case .bus(let action) = snapshot.visitorAction { return action.phase }
                return nil
            }()
            for _ in SchoolBellSchedule.crossings(from: previousSnapshot, to: snapshot) {
                preferences.audio.play(.schoolBell)
            }
            if CarriageArrivalCue.occurred(from: previousSnapshot.castle, to: snapshot.castle) {
                preferences.audio.play(.carriageArrival)
            }
            failure = engine.world.failure
            ingest(snapshot.newEvents)
            recoverBlockedHuntIfNeeded()
            remaining -= chunk
            if persistenceIssue != nil { break }
            let deferredRewardsChanged = previousDeferredRewards != engine.pendingDeferredRemoteResidentRewards
            let visitorRequestsChanged = previousVisitorRequests != engine.pendingRemoteVisitorAcquisitions
            let fairRideRecoveryDue = snapshot.day != oldDay &&
                (!engine.remoteFairRidesNeedingFinish.isEmpty ||
                 engine.pendingRemoteFairActions.contains {
                     if case .rideFinish = $0.action { return true }
                     return false
                 })
            if snapshot.day != oldDay || snapshot.isGameOver || craftCompleted || oldBusPhase != newBusPhase ||
                deferredRewardsChanged || visitorRequestsChanged ||
                previousRemoteBusActions != engine.remoteVisitorBusActions {
                if !saveGame(completedDay: snapshot.day != oldDay) { break }
                if deferredRewardsChanged || visitorRequestsChanged || fairRideRecoveryDue {
                    multiplayerTransferRevision &+= 1
                }
            }
            if snapshot.isGameOver || failure != nil { break }
        }
        return remaining
    }

    func multiplayerClockReading() -> LANClockReading? {
        tick()
        guard simulationAvailable else { return nil }
        let minute = snapshot.dayProgress * Double(Balance.minutesPerDay) + pendingMinutes
        let rate: Double
        if clockSuspended || multiplayerClockAlignment != nil || hotelSleepBarrierGeneration == gameGeneration {
            rate = 0
        } else if let hotelSleepClock {
            rate = hotelSleepClock.minutesPerSecond
        } else if paused {
            rate = 0
        } else {
            rate = speed * Double(Balance.minutesPerDay) / Balance.realSecondsPerDay
        }
        let reading = LANClockReading(day: snapshot.day, minuteOfDay: minute,
                                      minutesPerSecond: rate,
                                      isAligning: multiplayerClockAlignment != nil ||
                                        hotelSleepClock?.waitForPeers == true ||
                                        hotelSleepBarrierGeneration == gameGeneration)
        return reading.isValid ? reading : nil
    }

    func alignMultiplayerClock(to target: LANClockAlignmentTarget, expectedGeneration: Int) async
        -> Result<Void, MultiplayerClockAlignmentFailure> {
        while multiplayerClockAlignment != nil {
            guard !Task.isCancelled, expectedGeneration == gameGeneration,
                  multiplayerClockSettings != nil else { return .failure(.interrupted) }
            await Task.yield()
        }
        guard expectedGeneration == gameGeneration,
              multiplayerClockSettings != nil, multiplayerClockAlignment == nil,
              hotelSleepClock == nil, !clockSuspended, canEditGame, let engine else {
            return .failure(.unavailable)
        }
        tick()
        guard expectedGeneration == gameGeneration, multiplayerClockSettings != nil, canEditGame,
              engine.setImmigrationLanguageOptions(
                available: Preferences.Language.allCases.map(\.rawValue),
                selected: preferences.language.rawValue
              ) else {
            return .failure(.unavailable)
        }

        let currentMinute = min(Balance.minutesPerDay - 1,
                                Int((snapshot.dayProgress * Double(Balance.minutesPerDay)).rounded()))
        guard currentMinute >= 0 else { return .failure(.unavailable) }
        var remaining: Int
        switch target {
        case .timeOfDay(let minute):
            guard (0..<Balance.minutesPerDay).contains(minute) else { return .failure(.unavailable) }
            remaining = (minute - currentMinute + Balance.minutesPerDay) % Balance.minutesPerDay
        case .absolute(let day, let minute):
            guard day > 0, (0..<Balance.minutesPerDay).contains(minute) else {
                return .failure(.unavailable)
            }
            if day < snapshot.day || (day == snapshot.day && minute <= currentMinute) {
                remaining = 0
            } else {
                let (days, dayOverflow) = day.subtractingReportingOverflow(snapshot.day)
                let (dayMinutes, multiplicationOverflow) =
                    days.multipliedReportingOverflow(by: Balance.minutesPerDay)
                let (withTarget, additionOverflow) = dayMinutes.addingReportingOverflow(minute)
                let (difference, subtractionOverflow) = withTarget.subtractingReportingOverflow(currentMinute)
                guard !dayOverflow, !multiplicationOverflow, !additionOverflow, !subtractionOverflow,
                      difference >= 0 else { return .failure(.unavailable) }
                remaining = difference
            }
        }
        let token = UUID()
        multiplayerClockAlignment = token
        defer {
            if multiplayerClockAlignment == token {
                multiplayerClockAlignment = nil
                startClock()
                publishState()
            }
        }

        var advanced = false
        var outcome: Result<Void, MultiplayerClockAlignmentFailure> = .success(())
        while remaining > 0 {
            guard !Task.isCancelled, expectedGeneration == gameGeneration,
                  multiplayerClockSettings != nil else {
                outcome = .failure(.interrupted)
                break
            }
            guard simulationAvailable else {
                outcome = .failure(persistenceIssue == nil ? .simulationStopped : .saveFailed)
                break
            }
            let chunk = min(remaining, 15)
            let unadvanced = advanceSimulation(minutes: chunk)
            let completed = chunk - unadvanced
            advanced = advanced || completed > 0
            remaining -= completed
            publishState()
            guard completed == chunk, simulationAvailable else {
                outcome = .failure(persistenceIssue == nil ? .simulationStopped : .saveFailed)
                break
            }
            await Task.yield()
        }
        if Task.isCancelled || expectedGeneration != gameGeneration || multiplayerClockSettings == nil {
            outcome = .failure(.interrupted)
        }
        if advanced, expectedGeneration == gameGeneration, persistenceIssue == nil, !saveGame() {
            return .failure(.saveFailed)
        }
        return outcome
    }

    func togglePause() {
        guard hotelSleepClock == nil, multiplayerClockSettings == nil else { return }
        tick()
        paused.toggle()
        publishState()
        if paused { _ = saveGame() }
    }
    func setSpeed(_ value: Double) {
        guard hotelSleepClock == nil, multiplayerClockSettings == nil,
              value.isFinite, (1...60).contains(value),
              value.rounded() == value else { return }
        tick()
        speed = value
        publishState()
    }

    func restoreMultiplayerPauseBeforeWalkInteraction(_ wasPaused: Bool, expectedGeneration: Int) {
        guard expectedGeneration == gameGeneration, var settings = multiplayerClockSettings,
              settings.generation == expectedGeneration else { return }
        settings.paused = wasPaused
        multiplayerClockSettings = settings
    }

    func setMultiplayerSessionActive(_ active: Bool) {
        guard active != (multiplayerClockSettings != nil) else { return }
        tick()
        if active {
            multiplayerClockSettings = (gameGeneration, paused, speed)
            gameSelectionIsPresented = false
            gameConfirmationIsPresented = false
            paused = false
            speed = 1
        } else if let settings = multiplayerClockSettings {
            if settings.generation == gameGeneration {
                paused = settings.paused
                speed = settings.speed
            }
            multiplayerClockSettings = nil
            hotelSleepReadyGeneration = nil
        }
        publishState()
    }
    private struct ControllerIssue {
        let key: String
        let error: Error?

        func text(language: Preferences.Language) -> String {
            let prefix = AppLocalization.string(key, language: language)
            guard let error else { return prefix }
            let detail: String
            if let store = error as? StoreError {
                switch store {
                case .corrupt:
                    detail = AppLocalization.string("storage.corrupt", language: language)
                case .newerSchema(let version):
                    detail = AppLocalization.format("storage.newerSchema",
                                                    language: language, version)
                case .noSave:
                    detail = AppLocalization.string("storage.noSave", language: language)
                case .invalidGameID(let id):
                    detail = AppLocalization.format("storage.invalidGameID",
                                                    language: language, id)
                case .gameNotFound(let id):
                    detail = AppLocalization.format("storage.gameNotFound",
                                                    language: language, id)
                }
            } else if error is CreationError {
                detail = AppLocalization.string("storage.noUniqueGeneratedName", language: language)
            } else if error is DecodingError {
                detail = AppLocalization.string("storage.unreadable", language: language)
            } else {
                detail = AppLocalization.string("storage.checkLocation", language: language)
            }
            return "\(prefix): \(detail)"
        }
    }
    private func localizedError(_ key: String, _ error: Error? = nil) -> ControllerIssue {
        ControllerIssue(key: key, error: error)
    }

    @discardableResult
    private func persistVisitorProfile(_ profile: Persistence.VisitorProfile) -> Bool {
        guard let store else { return saveRoot == nil }
        do {
            try store.saveVisitorProfile(profile)
            visitorProfileIssue = nil
            preferences.visitorProfileSaveDidSucceed()
            return true
        } catch {
            visitorProfileIssue = localizedError("storage.profileSaveError", error)
            return false
        }
    }

    var localizedFailure: String? {
        guard let failure else { return nil }
        if failure == Self.fairConfigurationFailure {
            return AppLocalization.string("config.fairError", language: preferences.language)
        }
        if engine?.visitorHotelMigrationFailure == failure {
            return AppLocalization.string("hotel.placement.error", language: preferences.language)
        }
        if failure == "No unique generated name available" {
            return AppLocalization.string("Geen unieke gegenereerde naam beschikbaar.", language: preferences.language)
        }
        if failure.hasPrefix("Immigration could not be completed:") {
            return AppLocalization.string("Immigratie kon niet worden voltooid; de simulatie is gepauzeerd.", language: preferences.language)
        }
        return AppLocalization.format("sim.error.details", language: preferences.language, failure)
    }

    private func summary(for snapshot: WorldSnapshot, name: String, difficulty: String? = nil) -> GameSummaryData {
        GameSummaryData(villageName: name, population: snapshot.workers.filter { !$0.isDead }.count,
                        season: snapshot.season.season.rawValue, isGameOver: snapshot.isGameOver,
                        difficulty: difficulty ?? activeDifficulty)
    }

    @discardableResult
    func saveGame(completedDay: Bool = false) -> Bool {
        guard !configurationFailed else { return false }
        guard saveRoot != nil else { return true }
        guard let engine, let store else { return activeGameID == nil && persistenceIssue == nil }
        completedDayBackupPending = completedDayBackupPending || completedDay
        do {
            if let clock = gatheringClock, clock.generation == gameGeneration,
               case .gathering(let action) = engine.snapshot.visitorAction,
               action.objectID == clock.objectID, action.kind == clock.kind {
                guard engine.updateVisitorGathering(remainingMilliseconds: clock.remaining()) else {
                    throw GatheringClockError.invalidProgress
                }
            }
            let data = try JSONEncoder().encode(engine.world)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: data)
            for event in metadata.events where !storedEventIDs.contains(event.id) {
                try append(event, to: store)
                validHistoryIDs.insert(event.id); validHistory[event.id] = event
                if knownEventIDs.insert(event.id).inserted {
                    events.insert(event, at: 0)
                    if preferences.subscribed(event.kind) { queuedNotifications.append(event) }
                }
            }
            showNextNotification()
            let saved = SavedGame(day: snapshot.day, minuteOfDay: min(1439, Int((snapshot.dayProgress * 1440).rounded())),
                                  rngSeed: metadata.seed, rngState: metadata.rng.state,
                                  isPaused: paused, speed: speed, worldJSON: data,
                                  pendingMinutes: hotelSleepClock?.pendingMinutes ?? pendingMinutes)
            let details = summary(for: snapshot, name: metadata.villageName)
            if snapshot.isGameOver && !terminalBackupSaved {
                _ = try store.saveGameOver(saved, summary: details,
                                           visitorProfile: preferences.visitorProfile)
                terminalBackupSaved = true
            } else {
                try store.save(saved, summary: details, visitorProfile: preferences.visitorProfile)
            }
            if completedDayBackupPending {
                try store.makeBackup(for: saved, summary: details)
                completedDayBackupPending = false
            }
            persistenceIssue = nil
            visitorProfileIssue = nil
            preferences.visitorProfileSaveDidSucceed()
            refreshGames()
            return true
        } catch {
            persistenceIssue = localizedError("storage.saveError", error)
            return false
        }
    }

    @discardableResult
    func saveForQuit() -> Bool {
        guard !configurationFailed else { return true }
        walkConversation?.finish()
        tick()
        return saveGame()
    }

    private func append(_ event: GameEventView, to store: GameStore) throws {
        guard !storedEventIDs.contains(event.id) else { return }
        let data = try JSONEncoder().encode(event)
        _ = try store.append(event: StoredEvent(day: event.day, minuteOfDay: event.minuteOfDay,
                                                type: event.kind.rawValue, severity: event.defaultSeverity.rawValue,
                                                subjectIDs: event.facts.compactMap(\.entityID), facts: data))
        storedEventIDs.insert(event.id)
    }

    private func scanStoredIDs(_ store: GameStore, authoritative: [ID: GameEventView]) throws -> Set<ID> {
        var cursor: Persistence.EventCursor?
        var ids: Set<ID> = []
        repeat {
            let page = try store.events(matching: Persistence.EventQuery(pageSize: 200, cursor: cursor))
            for record in page.events {
                if let event = try? JSONDecoder().decode(GameEventView.self, from: record.facts), authoritative[event.id] == event { ids.insert(event.id) }
            }
            cursor = page.nextCursor
        } while cursor != nil
        return ids
    }

    func loadMoreEvents() {
        guard let store else { return }
        do {
            let page = try store.events(matching: Persistence.EventQuery(pageSize: 50, cursor: eventCursor))
            let existing = Set(events.map(\.id))
            var pageIDs = existing
            let loaded = page.events.compactMap { try? JSONDecoder().decode(GameEventView.self, from: $0.facts) }
                .filter { validHistory[$0.id] == $0 && pageIDs.insert($0.id).inserted }
            events.append(contentsOf: loaded)
            eventCursor = page.nextCursor
            hasMoreEvents = eventCursor != nil
        } catch { persistenceIssue = localizedError("storage.loadEventsFailed", error) }
    }

    func refreshGames() {
        guard !configurationFailed, let root = saveRoot else { return }
        do {
            var listed = try GameStore.listGames(in: root)
            if FileManager.default.fileExists(atPath: root.path) {
                let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
                let ids = Set(listed.map(\.id))
                var invalidFolders: [String] = []
                for folder in folders where FileManager.default.fileExists(atPath: folder.appendingPathComponent("game.sqlite").path) {
                    do {
                        let legacy = try GameStore(folder: folder, backupBeforeMigration: true)
                        let saved = try legacy.load()
                        let world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
                        let metadata = try JSONDecoder().decode(WorldMetadata.self, from: saved.worldJSON)
                        let details = summary(for: world.snapshot(), name: metadata.villageName)
                        let existing = listed.first { $0.id == folder.lastPathComponent }
                        if existing?.villageName != details.villageName || existing?.population != details.population ||
                            existing?.season != details.season || existing?.isGameOver != details.isGameOver || existing?.day != saved.day {
                            try legacy.refreshSummary(for: saved, summary: details)
                        }
                    } catch {
                        invalidFolders.append(folder.lastPathComponent)
                        if !ids.contains(folder.lastPathComponent) {
                            listed.append(GameSummary(id: folder.lastPathComponent, name: folder.lastPathComponent, createdAt: .distantPast, lastPlayedAt: .distantPast, day: 1))
                        }
                    }
                }
                let refreshed = try GameStore.listGames(in: root)
                let placeholders = listed.filter { !ids.contains($0.id) && invalidFolders.contains($0.id) }
                listed = refreshed + placeholders
                if !invalidFolders.isEmpty {
                    selectionIssue = localizedError("storage.loadGamesFailed",
                                                    StoreError.corrupt(invalidFolders.sorted().joined(separator: ", ")))
                }
            }
            games = listed.sorted { $0.lastPlayedAt > $1.lastPlayedAt }
        } catch { selectionIssue = localizedError("storage.loadGamesFailed", error) }
    }

    @discardableResult
    func openGame(id: String, saveCurrent: Bool = true) -> Bool {
        guard !configurationFailed, let root = saveRoot, let entry = games.first(where: { $0.id == id }),
              !entry.id.contains("/"), !entry.id.contains("\\"), entry.id != ".", entry.id != ".." else { return false }
        walkConversation?.finish()
        if saveCurrent && activeGameID != nil { tick(); guard saveGame() else { return false } }
        let folder = root.appendingPathComponent(entry.id, isDirectory: true)
        do {
            let nextStore = try GameStore(folder: folder, backupBeforeMigration: true)
            let saved = try nextStore.load()
            let visitorProfile: Persistence.VisitorProfile
            if preferences.visitorProfileMigrationComplete(forGameID: id) {
                visitorProfile = try nextStore.visitorProfile()
            } else {
                // The per-Mac import marker can be missing for a game that already
                // owns a SQLite profile (folder copied from another Mac, restored
                // saves, reset UserDefaults). Only the migration-seeded default may
                // be replaced by a UserDefaults profile; an explicitly saved
                // SQLite profile is authoritative and must not be overwritten by
                // another game's or the machine-global legacy profile.
                let storedProfile = try nextStore.visitorProfile()
                if storedProfile == Preferences.newGameVisitorProfile,
                   let legacyProfile = preferences.legacyVisitorProfile(forGameID: id) {
                    try nextStore.saveVisitorProfile(legacyProfile)
                    visitorProfile = legacyProfile
                } else {
                    visitorProfile = storedProfile
                }
                // Keep legacy defaults intact. The marker is written only after
                // SQLite has accepted the profile (or confirmed the DB default).
                preferences.markVisitorProfileMigrationComplete(forGameID: id)
            }
            let world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: saved.worldJSON)
            let nextEngine = GameEngine(world: world)
            let staleHotelGuests = nextEngine.snapshot.hotel?.remoteGuests.map(\.playerID) ?? []
            let resetHotelGuests = !nextEngine.snapshot.isGameOver &&
                nextEngine.returnDisconnectedHotelGuests(playerIDs: staleHotelGuests)
            let staleBusGuests = nextEngine.snapshot.isGameOver
                ? [] : nextEngine.remoteVisitorBusActions.map(\.playerID)
            var resetBusGuests = false
            for playerID in staleBusGuests {
                if nextEngine.removeDisconnectedRemoteVisitorBusAction(playerID: playerID) {
                    resetBusGuests = true
                }
            }
            if let error = nextEngine.skillMigrationFailure ?? nextEngine.constructionMigrationFailure {
                throw StoreError.corrupt(error)
            }
            if nextEngine.visitorHotelMigrationFailure != nil {
                selectionIssue = localizedError("hotel.placement.error")
                failedGameID = nil
                recoveryAvailable = false
                return false
            }
            if nextEngine.world.failure?.hasPrefix("Road widening migration") == true {
                throw StoreError.corrupt("Road widening migration could not preserve this village.")
            }
            if let error = nextEngine.world.failure, error.hasPrefix("Bus ") {
                throw StoreError.corrupt(error)
            }
            guard saved.speed.isFinite, (1...60).contains(saved.speed), saved.speed.rounded() == saved.speed,
                  saved.pendingMinutes.isFinite,
                  (0..<1).contains(saved.pendingMinutes) else { throw StoreError.corrupt("Invalid clock settings") }
            let authoritative = Dictionary(uniqueKeysWithValues: metadata.events.map { ($0.id, $0) })
            var stored = try scanStoredIDs(nextStore, authoritative: authoritative)
            for event in metadata.events where !stored.contains(event.id) {
                let data = try JSONEncoder().encode(event)
                _ = try nextStore.append(event: StoredEvent(day: event.day, minuteOfDay: event.minuteOfDay,
                    type: event.kind.rawValue, severity: event.defaultSeverity.rawValue,
                    subjectIDs: event.facts.compactMap(\.entityID), facts: data))
                stored.insert(event.id)
            }
            let firstPage = try nextStore.events(matching: Persistence.EventQuery(pageSize: 50))
            var firstIDs: Set<ID> = []
            let firstEvents = firstPage.events.compactMap { try? JSONDecoder().decode(GameEventView.self, from: $0.facts) }
                .filter { authoritative[$0.id] == $0 && firstIDs.insert($0.id).inserted }
            let existingDifficulty = games.first(where: { $0.id == id })?.difficulty ?? "moeilijk"
            let details = summary(for: world.snapshot(), name: metadata.villageName, difficulty: existingDifficulty)
            if metadata.roadWideningVersion == nil || metadata.busService == nil {
                _ = try nextStore.makeBackup(for: saved, summary: details)
            }
            try nextStore.refreshSummary(for: saved, summary: details)
            var terminalBackupExists = false
            if details.isGameOver {
                terminalBackupExists = try nextStore.hasGameOverBackup(for: saved, summary: details)
                if !terminalBackupExists {
                    try nextStore.makeGameOverBackup(for: saved, summary: details)
                    terminalBackupExists = true
                }
            }
            engine = nextEngine; store = nextStore; activeGameID = id; activeDifficulty = existingDifficulty
            preferences.applyVisitorProfile(visitorProfile, gameID: id)
            completedDayBackupPending = false
            snapshot = engine!.snapshot
            terminalBackupSaved = terminalBackupExists
            paused = saved.isPaused; speed = saved.speed; pendingMinutes = saved.pendingMinutes
            storedEventIDs = stored; validHistoryIDs = Set(metadata.events.map(\.id)); validHistory = authoritative; knownEventIDs = validHistoryIDs
            events = firstEvents; eventCursor = firstPage.nextCursor; hasMoreEvents = eventCursor != nil
            queuedNotifications = []; notifications = []
            persistenceIssue = nil; creationIssue = nil; selectionIssue = nil; failedGameID = nil; recoveryAvailable = false; failure = engine?.world.failure
            publishState(); gameGeneration += 1; startClock(); refreshGames()
            if (resetHotelGuests || resetBusGuests), !saveGame() { return false }
            return persistenceIssue == nil
        } catch {
            selectionIssue = localizedError("storage.loadGameFailed", error)
            failedGameID = id; recoveryAvailable = true
            return false
        }
    }

    @discardableResult
    private static func loadStartConfiguration(_ config: GameConfig? = nil, difficulty: String? = nil) -> GameStartConfiguration {
        guard let config = config ?? (try? GameConfig.loadBundled()) else { return .standard }
        let values = config.resolvedDifficulty(difficulty)
        let occupations = values.extraHouseRandomOccupations.compactMap { Skill(rawValue: $0) }
        let farmType = FarmType(rawValue: values.startFarmType) ?? .grain
        return GameStartConfiguration(
            startHouses: values.startHouses,
            startAdultsPerHouse: values.startAdultsPerHouse,
            extraHouseRandomOccupations: occupations.isEmpty ? GameStartConfiguration.standard.extraHouseRandomOccupations : occupations,
            startHouseLevel: values.startHouseLevel,
            startBuildingLevel: values.startBuildingLevel,
            startMainLevel: values.startMainLevel,
            startTradeSkill: values.startTradeSkill,
            startBuildingSkill: values.startBuildingSkill,
            startFoodPerHouse: values.startFoodPerHouse,
            startMainFood: values.startMainFood,
            startHouseBudget: values.startHouseBudget,
            startWoodPerHouse: values.startWoodPerHouse,
            startStonePerHouse: values.startStonePerHouse,
            startIronPerHouse: values.startIronPerHouse,
            startGoodsPerHouse: values.startGoodsPerHouse,
            startNailsPerHouse: values.startNailsPerHouse,
            startBricksPerHouse: values.startBricksPerHouse,
            startWoolPerHouse: values.startWoolPerHouse,
            startFarms: values.startFarms,
            startFarmType: farmType,
            startMarkets: values.startMarkets,
            startObjectsPerKind: values.startObjectsPerKind,
            startCoopHens: values.startCoopHens,
            startCollapseAfterDays: values.startCollapseAfterDays
        )
    }

    var defaultNewGameDifficulty: String {
        (try? GameConfig.loadBundled())?.global.defaultDifficulty ?? "laag"
    }

    func suggestedNewGame() -> (seed: UInt64, name: String)? {
        guard !configurationFailed else { return nil }
        for _ in 0..<32 {
            let seed = UInt64.random(in: .min ... .max)
            let preview = GameEngine(seed: seed, language: preferences.nameLanguage,
                                     start: Self.loadStartConfiguration())
            guard let name = preview.snapshot.villageName else { continue }
            if name.caseInsensitiveCompare(snapshot.villageName ?? "") != .orderedSame {
                return (seed, name)
            }
        }
        selectionIssue = localizedError("storage.noUniqueName")
        return nil
    }

    func createGame(seed: UInt64? = nil, saveCurrent: Bool = true, difficulty: String? = nil,
                    villageName: String? = nil) -> Bool {
        guard !configurationFailed, let root = saveRoot else { return false }
        if let villageName,
           (villageName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
            villageName.count > Balance.nameMaximumLength) {
            selectionIssue = localizedError("rename.error.invalid")
            return false
        }
        walkConversation?.finish()
        if creationIssue != nil { selectionIssue = nil; creationIssue = nil }
        if saveCurrent && activeGameID != nil { tick(); guard saveGame() else { return false } }
        var created: GameSummary?
        do {
            let selectedDifficulty = difficulty ?? defaultNewGameDifficulty
            let startConfig = Self.loadStartConfiguration(nil, difficulty: selectedDifficulty)
            var nextEngine = GameEngine(seed: seed ?? UInt64.random(in: .min ... .max), language: preferences.nameLanguage, start: startConfig)
            if villageName == nil, seed == nil, activeGameID != nil, let currentName = snapshot.villageName {
                var attempts = 1
                while nextEngine.snapshot.villageName?.caseInsensitiveCompare(currentName) == .orderedSame {
                    guard attempts < 32 else { throw CreationError.noDifferentVillageName }
                    nextEngine = GameEngine(seed: UInt64.random(in: .min ... .max), language: preferences.nameLanguage, start: startConfig)
                    attempts += 1
                }
            }
            if nextEngine.visitorHotelMigrationFailure != nil {
                let issue = localizedError("hotel.placement.error")
                selectionIssue = issue
                creationIssue = issue
                return false
            }
            if let failure = nextEngine.world.failure {
                throw NSError(domain: "GameCreation", code: 1,
                              userInfo: [NSLocalizedDescriptionKey: failure])
            }
            if let villageName, !nextEngine.renameVillage(name: villageName) {
                selectionIssue = localizedError("rename.error.invalid")
                return false
            }
            guard let initialName = nextEngine.snapshot.villageName else { throw CreationError.missingVillageName }
            let summary = try GameStore.createGame(in: root, name: initialName, difficulty: selectedDifficulty)
            created = summary
            let nextStore = try GameStore(folder: root.appendingPathComponent(summary.id))
            let data = try JSONEncoder().encode(nextEngine.world)
            let meta = try JSONDecoder().decode(WorldMetadata.self, from: data)
            try nextStore.save(SavedGame(day: nextEngine.snapshot.day, minuteOfDay: min(1439, Int((nextEngine.snapshot.dayProgress * 1440).rounded())), rngSeed: meta.seed,
                                         rngState: meta.rng.state, isPaused: false, speed: 1, worldJSON: data),
                               summary: self.summary(for: nextEngine.snapshot, name: meta.villageName, difficulty: selectedDifficulty),
                               visitorProfile: Preferences.newGameVisitorProfile)
            engine = nextEngine; store = nextStore; terminalBackupSaved = false; activeGameID = summary.id; activeDifficulty = summary.difficulty
            preferences.applyVisitorProfile(Preferences.newGameVisitorProfile, gameID: summary.id)
            preferences.markVisitorProfileMigrationComplete(forGameID: summary.id)
            completedDayBackupPending = false
            paused = false; speed = 1; pendingMinutes = 0; lastTick = nil
            failure = nil; persistenceIssue = nil; creationIssue = nil; selectionIssue = nil; failedGameID = nil; recoveryAvailable = false
            events = []; knownEventIDs = []; storedEventIDs = []; validHistoryIDs = []; validHistory = [:]; eventCursor = nil
            hasMoreEvents = false; queuedNotifications = []; notifications = []
            preferences.resetGameSettings(resetVisitorProfile: false); gameGeneration += 1
            snapshot = nextEngine.snapshot
            ingest(snapshot.newEvents); publishState(); startClock(); refreshGames()
            return true
        } catch {
            if let created { try? GameStore.deleteGame(id: created.id, from: root) }
            let issue = localizedError("storage.createGameFailed", error)
            selectionIssue = issue
            creationIssue = issue
            return false
        }
    }
    func newGame(seed: UInt64? = nil) -> Bool { createGame(seed: seed) }

    func deleteGame(id: String) -> Bool {
        guard !configurationFailed, let root = saveRoot, games.contains(where: { $0.id == id }) else { return false }
        let deletingActive = activeGameID == id
        if deletingActive { tick(); guard saveGame() else { return false } }
        do {
            try GameStore.deleteGame(id: id, from: root)
            preferences.removeFavoriteHorse(forGameID: id)
            if deletingActive { store = nil; engine = nil; activeGameID = nil; events = []; notifications = []; queuedNotifications = []; hasMoreEvents = false }
            refreshGames(); return true
        }
        catch { selectionIssue = localizedError("storage.deleteGameFailed", error); return false }
    }

    func recoverGame(id: String) -> Bool {
        guard !configurationFailed, let root = saveRoot, games.contains(where: { $0.id == id }), id != activeGameID,
              !id.contains("/"), !id.contains("\\"), id != ".", id != ".." else { return false }
        var staging: GameSummary?
        var destination: GameSummary?
        do {
            let stage = try GameStore.createGame(in: root, name: "Recovery staging")
            staging = stage
            let folder = root.appendingPathComponent(stage.id)
            let sourceBackups = root.appendingPathComponent(id).appendingPathComponent("backups")
            try FileManager.default.copyItem(at: sourceBackups, to: folder.appendingPathComponent("backups"))
            let result = try GameStore.recoverCorruptGame(in: folder)
            guard result.didRestore else { throw StoreError.corrupt(result.failureReason ?? "No backup") }
            let recovered = try GameStore(folder: folder)
            let saved = try recovered.load()
            let recoveredVisitorProfile = try recovered.visitorProfile()
            let recoveredWorld = try JSONDecoder().decode(World.self, from: saved.worldJSON)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: saved.worldJSON)
            let new = try GameStore.createGame(in: root, name: "Recovered game")
            destination = new
            let target = try GameStore(folder: root.appendingPathComponent(new.id))
            var cursor: Persistence.EventCursor?
            repeat {
                let page = try recovered.events(matching: Persistence.EventQuery(pageSize: 200, cursor: cursor))
                for event in page.events.reversed() { _ = try target.append(event: event) }
                cursor = page.nextCursor
            } while cursor != nil
            let details = summary(for: recoveredWorld.snapshot(), name: metadata.villageName)
            if details.isGameOver {
                try target.saveGameOver(saved, summary: details, visitorProfile: recoveredVisitorProfile)
            } else {
                try target.save(saved, summary: details, visitorProfile: recoveredVisitorProfile)
            }
            preferences.markVisitorProfileMigrationComplete(forGameID: new.id)
            try GameStore.deleteGame(id: stage.id, from: root); staging = nil
            refreshGames()
            return openGame(id: new.id)
        } catch {
            if let staging { try? GameStore.deleteGame(id: staging.id, from: root) }
            if let destination { try? GameStore.deleteGame(id: destination.id, from: root) }
            selectionIssue = localizedError("storage.recoverGameFailed", error)
            return false
        }
    }

    enum EditResult: Equatable {
        case success, emptyName, nameTooLong, unavailable, rejected

        var message: String? {
            switch self {
            case .success: return nil
            case .emptyName: return "De naam mag niet leeg zijn."
            case .nameTooLong: return "De naam mag maximaal 20 tekens bevatten."
            case .unavailable: return "Aanpassen is niet beschikbaar."
            case .rejected: return "De wijziging is niet geaccepteerd."
            }
        }
    }

    @discardableResult
    func rename(id: ID, name: String, isWorker: Bool) -> EditResult {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .emptyName }
        guard name.count <= 20 else { return .nameTooLong }
        guard canEditGame, let engine else { return .unavailable }
        tick()
        guard canEditGame else { return .unavailable }
        let changed = isWorker ? engine.renameWorker(id: id, name: name) : engine.renameBuilding(id: id, name: name)
        guard changed else { return .rejected }
        snapshot = engine.snapshot
        publishState()
        return saveGame() ? .success : .unavailable
    }

    func appearance(id: ID) -> BuildingAppearance? {
        if id == snapshot.castle.id { return snapshot.castle.appearance }
        return snapshot.houses.first(where: { $0.id == id })?.appearance
            ?? snapshot.buildings.first(where: { $0.id == id })?.appearance
    }

    @discardableResult
    func setAppearance(id: ID, wall: String, roof: String?, layout: Int? = nil, houseSkin: Int? = nil) -> EditResult {
        guard let engine, persistenceIssue == nil else { return .unavailable }
        guard engine.setBuildingAppearance(id: id, wallColorHex: wall, roofColorHex: roof,
                                           layoutIndex: layout, houseSkinIndex: houseSkin) else { return .rejected }
        refreshAfterEdit()
        return .success
    }

    private func refreshAfterEdit() {
        guard let engine else { return }
        snapshot = engine.snapshot
        publishState()
        _ = saveGame()
    }

    private func publishState() {
        let hotelSleep = hotelSleepClock?.generation == gameGeneration
        snapshot.isPaused = paused && !hotelSleep
        snapshot.speed = hotelSleep ? 60 : speed
    }
}
