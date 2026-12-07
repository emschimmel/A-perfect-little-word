import Foundation
import Combine
import GameCore
import Persistence

@MainActor
final class EngineController: ObservableObject {
    @Published private(set) var snapshot: WorldSnapshot
    @Published private(set) var failure: String?
    @Published private(set) var events: [GameEventView] = []
    @Published private(set) var notification: GameEventView?
    private var knownEventIDs: Set<ID> = []
    private var queuedNotifications: [GameEventView] = []
    let isMock: Bool
    private var engine: GameEngine?
    private let saveRoot: URL?
    private var store: GameStore?
    private var hasSaved = false
    @Published private(set) var persistenceError: String?

    private struct WorldMetadata: Decodable {
        struct RNG: Decodable { let state: UInt64 }
        struct Main: Decodable { let id: ID; let name: String }
        let seed: UInt64
        let rng: RNG
        let day: Int
        let minute: Int
        let events: [GameEventView]
        let main: Main
    }

    // The v7 snapshot omits the main building's ID and name; expose them from
    // the engine's Codable state until the contract provides those fields.
    var mainBuilding: (id: ID, name: String)? {
        guard let engine, let data = try? JSONEncoder().encode(engine.world),
              let metadata = try? JSONDecoder().decode(WorldMetadata.self, from: data) else { return nil }
        return (metadata.main.id, metadata.main.name)
    }
    private var paused = false
    private var speed = 1.0
    private var pendingMinutes = 0.0
    private var lastTick: UInt64?

    init(useMock: Bool = false, seed: UInt64 = 42, saveRoot: URL? = nil) {
        isMock = useMock
        self.saveRoot = useMock ? nil : saveRoot
        if useMock {
            engine = nil
            snapshot = MockWorldSnapshot.make()
        } else {
            let engine = GameEngine(seed: seed)
            self.engine = engine
            snapshot = engine.snapshot
        }
        if let root = self.saveRoot {
            do {
                if let folder = try GameStore.latestGameFolder(in: root) {
                    let savedStore = try GameStore(folder: folder, backupBeforeMigration: true)
                    let saved = try savedStore.load()
                    let world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
                    let metadata = try JSONDecoder().decode(WorldMetadata.self, from: saved.worldJSON)
                    events = Array(metadata.events.reversed())
                    knownEventIDs = Set(metadata.events.map(\.id))
                    guard [1.0, 2.0, 5.0, 60.0].contains(saved.speed),
                          saved.pendingMinutes.isFinite, (0..<1).contains(saved.pendingMinutes) else {
                        throw StoreError.corrupt("Invalid clock settings")
                    }
                    self.engine = GameEngine(world: world)
                    self.snapshot = self.engine!.snapshot
                    self.store = savedStore
                    self.hasSaved = true
                    self.paused = saved.isPaused
                    self.speed = saved.speed
                    self.pendingMinutes = saved.pendingMinutes
                } else {
                    self.store = try GameStore(folder: root.appendingPathComponent(UUID().uuidString))
                    guard saveGame() else { return }
                }
            } catch {
                persistenceError = "Opslaan of laden mislukt: \(error)"
            }
        }
        ingest(snapshot.newEvents)
        publishState()
    }

    func ingest(_ incoming: [GameEventView]) {
        for event in incoming where knownEventIDs.insert(event.id).inserted {
            events.insert(event, at: 0)
            queuedNotifications.append(event)
        }
        showNextNotification()
    }
    func dismissNotification() {
        notification = nil
        showNextNotification()
    }
    private func showNextNotification() {
        if notification == nil && !queuedNotifications.isEmpty {
            notification = queuedNotifications.removeFirst()
        }
    }

    func startClock() { lastTick = DispatchTime.now().uptimeNanoseconds }
    func tick() {
        let now = DispatchTime.now().uptimeNanoseconds
        defer { lastTick = now }
        guard let lastTick, now >= lastTick else { return }
        advanceElapsed(Double(now - lastTick) / 1_000_000_000)
    }
    func advanceElapsed(_ seconds: Double) {
        guard seconds.isFinite, seconds > 0, !paused, !snapshot.isGameOver, failure == nil, persistenceError == nil else { return }
        pendingMinutes += seconds * speed * 1440 / 300
        let minutes = Int(pendingMinutes)
        guard minutes > 0 else { return }
        pendingMinutes -= Double(minutes)
        if let engine {
            var remaining = minutes
            while remaining > 0 {
                let currentMinute = min(1439, Int((snapshot.dayProgress * 1440).rounded()))
                let chunk = min(remaining, 1440 - currentMinute)
                let oldDay = snapshot.day
                snapshot = engine.advance(minutes: chunk)
                failure = engine.world.failure
                ingest(snapshot.newEvents)
                remaining -= chunk
                if snapshot.day != oldDay || snapshot.isGameOver {
                    if !saveGame() { break }
                }
                if snapshot.isGameOver || failure != nil { break }
            }
        } else {
            let total = Int(snapshot.dayProgress * 1440) + minutes
            snapshot.day += total / 1440
            snapshot.dayProgress = Double(total % 1440) / 1440
        }
        publishState()
    }
    func togglePause() {
        tick()
        paused.toggle()
        publishState()
        if paused { _ = saveGame() }
    }
    func setSpeed(_ value: Double) {
        guard [1.0, 2.0, 5.0, 60.0].contains(value) else { return }
        tick()
        speed = value
        publishState()
    }
    @discardableResult
    func saveGame() -> Bool {
        guard saveRoot != nil else { return true }
        guard let engine, let store else { return false }
        do {
            let data = try JSONEncoder().encode(engine.world)
            let metadata = try JSONDecoder().decode(WorldMetadata.self, from: data)
            if hasSaved { try store.makeBackup() }
            try store.save(SavedGame(day: metadata.day, minuteOfDay: metadata.minute,
                                     rngSeed: metadata.seed, rngState: metadata.rng.state,
                                     isPaused: paused, speed: speed, worldJSON: data,
                                     pendingMinutes: pendingMinutes))
            hasSaved = true
            persistenceError = nil
            return true
        } catch {
            persistenceError = "Opslaan mislukt: \(error)"
            return false
        }
    }

    @discardableResult
    func saveForQuit() -> Bool {
        tick()
        return saveGame()
    }

    func newGame(seed: UInt64 = 42) -> Bool {
        tick()
        guard let root = saveRoot, saveGame() else { return false }
        do {
            let nextEngine = GameEngine(seed: seed)
            let nextStore = try GameStore(folder: root.appendingPathComponent(UUID().uuidString))
            let data = try JSONEncoder().encode(nextEngine.world)
            let meta = try JSONDecoder().decode(WorldMetadata.self, from: data)
            try nextStore.save(SavedGame(day: meta.day, minuteOfDay: meta.minute, rngSeed: meta.seed,
                                         rngState: meta.rng.state, isPaused: false, speed: 1, worldJSON: data))
            engine = nextEngine; store = nextStore; hasSaved = true
            paused = false; speed = 1; pendingMinutes = 0; lastTick = nil
            failure = nil; persistenceError = nil
            events = []; knownEventIDs = []; queuedNotifications = []; notification = nil
            snapshot = nextEngine.snapshot
            ingest(snapshot.newEvents); publishState(); startClock()
            return true
        } catch {
            persistenceError = "Nieuw spel mislukt: \(error)"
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
        guard let engine, persistenceError == nil else { return .unavailable }
        let changed = isWorker ? engine.renameWorker(id: id, name: name) : engine.renameBuilding(id: id, name: name)
        guard changed else { return .rejected }
        refreshAfterEdit()
        return .success
    }

    func appearance(id: ID) -> BuildingAppearance? {
        if id == mainBuilding?.id { return snapshot.castle.appearance }
        return snapshot.houses.first(where: { $0.id == id })?.appearance
            ?? snapshot.buildings.first(where: { $0.id == id })?.appearance
    }

    @discardableResult
    func setAppearance(id: ID, wall: String, roof: String?) -> EditResult {
        guard let engine, persistenceError == nil else { return .unavailable }
        guard engine.setBuildingAppearance(id: id, wallColorHex: wall, roofColorHex: roof) else { return .rejected }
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
        snapshot.isPaused = paused
        snapshot.speed = speed
    }
}
