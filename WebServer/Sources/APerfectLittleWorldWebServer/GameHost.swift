import Foundation
import GameCore
import Persistence

struct WebGameSummary: Codable, Sendable {
    var id: String
    var name: String
    var createdAt: String
    var lastPlayedAt: String
    var day: Int
    var population: Int
    var season: String
    var isGameOver: Bool
    var difficulty: String
    var locked: Bool
}

struct OpenGameResponse: Codable, Sendable {
    var game: WebGameSummary
    var sessionID: String
    var snapshot: WorldSnapshot
    var lockTimeoutSeconds: Int
    var fairPresentation: FairWebPresentation
    var visitorInventory: [VisitorItem]?
    var foodItemPoints: [String: Int]
    var craftedItemKinds: [String: String]
    /// Web-session clock settings; the engine snapshot has no per-session pause/speed.
    var isPaused: Bool?
    var speed: Double?

    init(game: WebGameSummary, sessionID: String, engine: GameEngine, lockTimeoutSeconds: Int,
         isPaused: Bool? = nil, speed: Double? = nil) {
        self.isPaused = isPaused
        self.speed = speed
        self.game = game
        self.sessionID = sessionID
        self.snapshot = engine.snapshot
        self.lockTimeoutSeconds = lockTimeoutSeconds
        self.fairPresentation = FairWebPresentation(day: snapshot.day, engine: engine)
        self.visitorInventory = engine.visitorInventory
        self.foodItemPoints = Dictionary(uniqueKeysWithValues: FoodKind.allCases.map { ($0.rawValue, $0.pointsPerItem) })
        self.craftedItemKinds = Dictionary(uniqueKeysWithValues: CraftedProductSubtype.allCases.map { ($0.rawValue, $0.itemKind.rawValue) })
    }
}

struct SnapshotResponse: Codable, Sendable {
    var gameID: String
    var sessionID: String
    var snapshot: WorldSnapshot
    var fairPresentation: FairWebPresentation
    var visitorInventory: [VisitorItem]?
    var foodItemPoints: [String: Int]
    var craftedItemKinds: [String: String]
    /// Web-session clock settings; the engine snapshot has no per-session pause/speed.
    var isPaused: Bool?
    var speed: Double?

    init(gameID: String, sessionID: String, engine: GameEngine, isPaused: Bool? = nil, speed: Double? = nil) {
        self.isPaused = isPaused
        self.speed = speed
        self.gameID = gameID
        self.sessionID = sessionID
        self.snapshot = engine.snapshot
        self.fairPresentation = FairWebPresentation(day: snapshot.day, engine: engine)
        self.visitorInventory = engine.visitorInventory
        self.foodItemPoints = Dictionary(uniqueKeysWithValues: FoodKind.allCases.map { ($0.rawValue, $0.pointsPerItem) })
        self.craftedItemKinds = Dictionary(uniqueKeysWithValues: CraftedProductSubtype.allCases.map { ($0.rawValue, $0.itemKind.rawValue) })
    }
}

struct FairWebPresentation: Codable, Sendable {
    var daysUntilFair: Int?
    var beforeFirstFair: Bool?
    var admissionPrice: Int
    var souvenirPriceMinimum: Int
    var souvenirPriceMaximum: Int

    init(day: Int, engine: GameEngine) {
        daysUntilFair = engine.snapshot.fair?.daysUntilNextEdition
        beforeFirstFair = WorldCalendar.daysUntilFair(day: 1).map { day > 0 && day <= $0 }
        admissionPrice = engine.fairAdmissionPrice
        souvenirPriceMinimum = engine.fairSouvenirPriceRange.lowerBound
        souvenirPriceMaximum = engine.fairSouvenirPriceRange.upperBound
    }
}

struct WebEvent: Codable, Sendable {
    var id: Int64
    var day: Int
    var minuteOfDay: Int
    var type: String
    var severity: String
    var text: String
    var subjectIDs: [Int64]
    var facts: [EventFact] = []
}

struct WebEventPage: Codable, Sendable {
    var events: [WebEvent]
    var nextCursorDay: Int?
    var nextCursorMinuteOfDay: Int?
    var nextCursorID: Int64?
}

struct ErrorResponse: Codable, Sendable {
    var error: String
}

enum WebCommand: Codable, Sendable {
    case setGeneralRisk(level: Int)
    case setHouseRisk(houseID: Int64, level: Int)
    case renameVillage(name: String)
    case renameQueen(name: String)
    case renameWorker(id: Int64, name: String)
    case renameBuilding(id: Int64, name: String)
    case renameMeadowHorse(id: Int64, name: String)
    case renameCoopAnimal(coopID: Int64, animalID: Int64, name: String)
    case addCoop
    case removeCoop(coopID: Int64)
    case addCoopAnimal(coopID: Int64, kind: String, motherID: Int64?)
    case removeCoopAnimal(coopID: Int64, animalID: Int64)
    case setImmigrationEnabled(enabled: Bool)
    case setScavengerHuntEnabled(enabled: Bool)
    case setFairSouvenirPrice(kind: String, price: Int)
    case setFairFoodStallProduct(side: String, product: String)
    case initializeVisitorInventory
    case setQueenFocus(focus: String)
    case visitorTakeHouseStock(houseID: Int64, kind: String, quantity: Int, foodKind: String?, craftedSubtype: String?)
    case visitorDepositHouseStock(houseID: Int64, kind: String, quantity: Int, foodKind: String?, craftedSubtype: String?)
    case renameFairAttraction(attraction: String, name: String)
    case renameFairStall(side: String, name: String)
    case openCastleBridge
    case setFarmType(buildingID: Int64, farmType: String)
    case addCat(houseID: Int64)
    case removeCat(catID: Int64)
    case renameCat(catID: Int64, name: String)
    case setBuildingAppearance(id: Int64, wall: String, roof: String?, layout: Int?, houseSkin: Int?)

    private enum CodingKeys: String, CodingKey {
        case type, level, houseID, id, name, coopID, animalID, motherID, enabled, kind, price, farmType, wall, roof, layout, houseSkin, side, product, focus, quantity, foodKind, craftedSubtype
    }
    private enum Kind: String, Codable {
        case setGeneralRisk, setHouseRisk, renameVillage, renameQueen, renameWorker, renameBuilding,
             renameMeadowHorse, renameCoopAnimal, addCoop, removeCoop, addCoopAnimal, removeCoopAnimal,
             setImmigrationEnabled, setScavengerHuntEnabled, setFairSouvenirPrice, setFairFoodStallProduct, initializeVisitorInventory, setQueenFocus, visitorTakeHouseStock, visitorDepositHouseStock, renameFairAttraction, renameFairStall, openCastleBridge,
             setFarmType, addCat, removeCat, renameCat, setBuildingAppearance
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(Kind.self, forKey: .type) {
        case .setGeneralRisk: self = .setGeneralRisk(level: try c.decode(Int.self, forKey: .level))
        case .setHouseRisk: self = .setHouseRisk(houseID: try c.decode(Int64.self, forKey: .houseID), level: try c.decode(Int.self, forKey: .level))
        case .renameVillage: self = .renameVillage(name: try c.decode(String.self, forKey: .name))
        case .renameQueen: self = .renameQueen(name: try c.decode(String.self, forKey: .name))
        case .renameWorker: self = .renameWorker(id: try c.decode(Int64.self, forKey: .id), name: try c.decode(String.self, forKey: .name))
        case .renameBuilding: self = .renameBuilding(id: try c.decode(Int64.self, forKey: .id), name: try c.decode(String.self, forKey: .name))
        case .renameMeadowHorse: self = .renameMeadowHorse(id: try c.decode(Int64.self, forKey: .id), name: try c.decode(String.self, forKey: .name))
        case .renameCoopAnimal: self = .renameCoopAnimal(coopID: try c.decode(Int64.self, forKey: .coopID), animalID: try c.decode(Int64.self, forKey: .animalID), name: try c.decode(String.self, forKey: .name))
        case .addCoop: self = .addCoop
        case .removeCoop: self = .removeCoop(coopID: try c.decode(Int64.self, forKey: .coopID))
        case .addCoopAnimal: self = .addCoopAnimal(coopID: try c.decode(Int64.self, forKey: .coopID), kind: try c.decode(String.self, forKey: .kind), motherID: try c.decodeIfPresent(Int64.self, forKey: .motherID))
        case .removeCoopAnimal: self = .removeCoopAnimal(coopID: try c.decode(Int64.self, forKey: .coopID), animalID: try c.decode(Int64.self, forKey: .animalID))
        case .setImmigrationEnabled: self = .setImmigrationEnabled(enabled: try c.decode(Bool.self, forKey: .enabled))
        case .setScavengerHuntEnabled: self = .setScavengerHuntEnabled(enabled: try c.decode(Bool.self, forKey: .enabled))
        case .setFairSouvenirPrice: self = .setFairSouvenirPrice(kind: try c.decode(String.self, forKey: .kind), price: try c.decode(Int.self, forKey: .price))
        case .setFairFoodStallProduct: self = .setFairFoodStallProduct(side: try c.decode(String.self, forKey: .side), product: try c.decode(String.self, forKey: .product))
        case .initializeVisitorInventory: self = .initializeVisitorInventory
        case .setQueenFocus: self = .setQueenFocus(focus: try c.decode(String.self, forKey: .focus))
        case .visitorTakeHouseStock, .visitorDepositHouseStock:
            let houseID = try c.decode(Int64.self, forKey: .houseID)
            let kind = try c.decode(String.self, forKey: .kind)
            let quantity = try c.decode(Int.self, forKey: .quantity)
            let food = try c.decodeIfPresent(String.self, forKey: .foodKind)
            let subtype = try c.decodeIfPresent(String.self, forKey: .craftedSubtype)
            self = try c.decode(Kind.self, forKey: .type) == .visitorTakeHouseStock
                ? .visitorTakeHouseStock(houseID: houseID, kind: kind, quantity: quantity, foodKind: food, craftedSubtype: subtype)
                : .visitorDepositHouseStock(houseID: houseID, kind: kind, quantity: quantity, foodKind: food, craftedSubtype: subtype)
        case .renameFairAttraction: self = .renameFairAttraction(attraction: try c.decode(String.self, forKey: .kind), name: try c.decode(String.self, forKey: .name))
        case .renameFairStall: self = .renameFairStall(side: try c.decode(String.self, forKey: .kind), name: try c.decode(String.self, forKey: .name))
        case .openCastleBridge: self = .openCastleBridge
        case .setFarmType: self = .setFarmType(buildingID: try c.decode(Int64.self, forKey: .id), farmType: try c.decode(String.self, forKey: .farmType))
        case .addCat: self = .addCat(houseID: try c.decode(Int64.self, forKey: .houseID))
        case .removeCat: self = .removeCat(catID: try c.decode(Int64.self, forKey: .id))
        case .renameCat: self = .renameCat(catID: try c.decode(Int64.self, forKey: .id), name: try c.decode(String.self, forKey: .name))
        case .setBuildingAppearance:
            self = .setBuildingAppearance(
                id: try c.decode(Int64.self, forKey: .id),
                wall: try c.decode(String.self, forKey: .wall),
                roof: try c.decodeIfPresent(String.self, forKey: .roof),
                layout: try c.decodeIfPresent(Int.self, forKey: .layout),
                houseSkin: try c.decodeIfPresent(Int.self, forKey: .houseSkin)
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .setGeneralRisk(let level): try c.encode(Kind.setGeneralRisk, forKey: .type); try c.encode(level, forKey: .level)
        case .setHouseRisk(let houseID, let level): try c.encode(Kind.setHouseRisk, forKey: .type); try c.encode(houseID, forKey: .houseID); try c.encode(level, forKey: .level)
        case .renameVillage(let name): try c.encode(Kind.renameVillage, forKey: .type); try c.encode(name, forKey: .name)
        case .renameQueen(let name): try c.encode(Kind.renameQueen, forKey: .type); try c.encode(name, forKey: .name)
        case .renameWorker(let id, let name): try c.encode(Kind.renameWorker, forKey: .type); try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        case .renameBuilding(let id, let name): try c.encode(Kind.renameBuilding, forKey: .type); try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        case .renameMeadowHorse(let id, let name): try c.encode(Kind.renameMeadowHorse, forKey: .type); try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        case .renameCoopAnimal(let coopID, let animalID, let name): try c.encode(Kind.renameCoopAnimal, forKey: .type); try c.encode(coopID, forKey: .coopID); try c.encode(animalID, forKey: .animalID); try c.encode(name, forKey: .name)
        case .addCoop: try c.encode(Kind.addCoop, forKey: .type)
        case .removeCoop(let coopID): try c.encode(Kind.removeCoop, forKey: .type); try c.encode(coopID, forKey: .coopID)
        case .addCoopAnimal(let coopID, let kind, let motherID): try c.encode(Kind.addCoopAnimal, forKey: .type); try c.encode(coopID, forKey: .coopID); try c.encode(kind, forKey: .kind); try c.encodeIfPresent(motherID, forKey: .motherID)
        case .removeCoopAnimal(let coopID, let animalID): try c.encode(Kind.removeCoopAnimal, forKey: .type); try c.encode(coopID, forKey: .coopID); try c.encode(animalID, forKey: .animalID)
        case .setImmigrationEnabled(let enabled): try c.encode(Kind.setImmigrationEnabled, forKey: .type); try c.encode(enabled, forKey: .enabled)
        case .setScavengerHuntEnabled(let enabled): try c.encode(Kind.setScavengerHuntEnabled, forKey: .type); try c.encode(enabled, forKey: .enabled)
        case .setFairSouvenirPrice(let kind, let price): try c.encode(Kind.setFairSouvenirPrice, forKey: .type); try c.encode(kind, forKey: .kind); try c.encode(price, forKey: .price)
        case .setFairFoodStallProduct(let side, let product): try c.encode(Kind.setFairFoodStallProduct, forKey: .type); try c.encode(side, forKey: .side); try c.encode(product, forKey: .product)
        case .initializeVisitorInventory: try c.encode(Kind.initializeVisitorInventory, forKey: .type)
        case .setQueenFocus(let focus): try c.encode(Kind.setQueenFocus, forKey: .type); try c.encode(focus, forKey: .focus)
        case .visitorTakeHouseStock(let houseID, let kind, let quantity, let food, let subtype), .visitorDepositHouseStock(let houseID, let kind, let quantity, let food, let subtype):
            if case .visitorTakeHouseStock = self { try c.encode(Kind.visitorTakeHouseStock, forKey: .type) } else { try c.encode(Kind.visitorDepositHouseStock, forKey: .type) }
            try c.encode(houseID, forKey: .houseID); try c.encode(kind, forKey: .kind); try c.encode(quantity, forKey: .quantity)
            try c.encodeIfPresent(food, forKey: .foodKind); try c.encodeIfPresent(subtype, forKey: .craftedSubtype)
        case .renameFairAttraction(let attraction, let name): try c.encode(Kind.renameFairAttraction, forKey: .type); try c.encode(attraction, forKey: .kind); try c.encode(name, forKey: .name)
        case .renameFairStall(let side, let name): try c.encode(Kind.renameFairStall, forKey: .type); try c.encode(side, forKey: .kind); try c.encode(name, forKey: .name)
        case .openCastleBridge: try c.encode(Kind.openCastleBridge, forKey: .type)
        case .setFarmType(let buildingID, let farmType): try c.encode(Kind.setFarmType, forKey: .type); try c.encode(buildingID, forKey: .id); try c.encode(farmType, forKey: .farmType)
        case .addCat(let houseID): try c.encode(Kind.addCat, forKey: .type); try c.encode(houseID, forKey: .houseID)
        case .removeCat(let catID): try c.encode(Kind.removeCat, forKey: .type); try c.encode(catID, forKey: .id)
        case .renameCat(let catID, let name): try c.encode(Kind.renameCat, forKey: .type); try c.encode(catID, forKey: .id); try c.encode(name, forKey: .name)
        case .setBuildingAppearance(let id, let wall, let roof, let layout, let houseSkin):
            try c.encode(Kind.setBuildingAppearance, forKey: .type)
            try c.encode(id, forKey: .id)
            try c.encode(wall, forKey: .wall)
            try c.encodeIfPresent(roof, forKey: .roof)
            try c.encodeIfPresent(layout, forKey: .layout)
            try c.encodeIfPresent(houseSkin, forKey: .houseSkin)
        }
    }
}

private struct ActiveSession {
    let sessionID: String
    let gameID: String
    var lastSeen: Date
    var engine: GameEngine
    var store: GameStore
    var isPaused: Bool
    var speed: Double
    var pendingMinutes: Double
}

final class GameHost: @unchecked Sendable {
    private let root: URL
    private let queue = DispatchQueue(label: "local.aplw.webhost")
    private var sessions: [String: ActiveSession] = [:] // sessionID -> session
    private var sessionByGame: [String: String] = [:] // gameID -> sessionID
    private var storedEventIDs: [String: Set<Int64>] = [:] // gameID -> engine event IDs already in the store
    let lockTimeoutSeconds: Int

    init(root: URL = GameStore.defaultRoot(), lockTimeoutSeconds: Int = 300) {
        self.root = root
        self.lockTimeoutSeconds = lockTimeoutSeconds
    }

    func listGames(now: Date = Date()) throws -> [WebGameSummary] {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            return try GameStore.listGames(in: root).map { summary in
                webSummary(summary, locked: sessionByGame[summary.id] != nil)
            }
        }
    }

    func createGame(name: String, difficulty: String = "laag", now: Date = Date()) throws -> WebGameSummary {
        try queue.sync {
            let summary = try GameStore.createGame(in: root, name: name, difficulty: difficulty, now: now)
            do {
                let folder = root.appendingPathComponent(summary.id, isDirectory: true)
                let store = try GameStore(folder: folder)
                let engine = GameEngine(seed: UInt64.random(in: .min ... .max), language: .english)
                let state = try engine.world.webSaveState()
                let saved = SavedGame(day: state.day, minuteOfDay: state.minuteOfDay,
                                      rngSeed: state.rngSeed, rngState: state.rngState,
                                      isPaused: true, speed: 1, worldJSON: state.worldJSON, pendingMinutes: 0)
                let gameSummary = GameSummaryData(villageName: name.isEmpty ? state.villageName : name,
                                                  population: state.population,
                                                  season: state.season, isGameOver: state.isGameOver,
                                                  difficulty: difficulty)
                try store.save(saved, summary: gameSummary, visitorProfile: .defaults, now: now)
                guard let updated = try GameStore.listGames(in: root).first(where: { $0.id == summary.id }) else {
                    throw StoreError.gameNotFound(summary.id)
                }
                return webSummary(updated, locked: false)
            } catch {
                try? GameStore.deleteGame(id: summary.id, from: root)
                throw error
            }
        }
    }

    func deleteGame(id: String, now: Date = Date()) throws {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            if sessionByGame[id] != nil { throw HostError.gameLocked }
            try GameStore.deleteGame(id: id, from: root)
        }
    }

    func renameGame(id: String, name: String, now: Date = Date()) throws -> WebGameSummary {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            if sessionByGame[id] != nil { throw HostError.gameLocked }
            let folder = root.appendingPathComponent(id, isDirectory: true)
            let store = try GameStore(folder: folder)
            let saved = try store.load()
            let world = try World.decodedForWebHost(from: saved.worldJSON)
            let state = try world.webSaveState()
            let summary = GameSummaryData(villageName: name, population: state.population,
                                          season: state.season, isGameOver: state.isGameOver,
                                          difficulty: currentDifficulty(id: id) ?? "laag")
            try store.save(saved, summary: summary, now: now)
            guard let updated = try GameStore.listGames(in: root).first(where: { $0.id == id }) else {
                throw StoreError.gameNotFound(id)
            }
            // name/villageName are set by save(summary:). Keep them identical.
            return webSummary(updated, locked: false)
        }
    }

    func openGame(id: String, requestedSessionID: String?, now: Date = Date()) throws -> OpenGameResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            if let existingSessionID = sessionByGame[id] {
                guard let requestedSessionID, requestedSessionID == existingSessionID else {
                    throw HostError.gameLocked
                }
                return try snapshotResponseLocked(sessionID: existingSessionID, now: now)
            }
            let folder = root.appendingPathComponent(id, isDirectory: true)
            let store = try GameStore(folder: folder)
            let saved = try store.load()
            let world = try World.decodedForWebHost(from: saved.worldJSON)
            let engine = GameEngine(world: world)
            engine.setFairResidentSoloEnabled(true)
            engine.setFairResidentRidesEnabled(true)
            let sessionID = requestedSessionID ?? UUID().uuidString.lowercased()
            sessions[sessionID] = ActiveSession(sessionID: sessionID, gameID: id, lastSeen: now,
                                                engine: engine, store: store,
                                                isPaused: saved.isPaused, speed: saved.speed,
                                                pendingMinutes: saved.pendingMinutes)
            sessionByGame[id] = sessionID
            storedEventIDs[id] = try Self.scanStoredEventIDs(store)
            let summary = try currentSummary(id: id)
            return OpenGameResponse(game: summary, sessionID: sessionID, engine: engine, lockTimeoutSeconds: lockTimeoutSeconds,
                                    isPaused: saved.isPaused, speed: saved.speed)
        }
    }

    func snapshot(gameID: String, sessionID: String, now: Date = Date()) throws -> SnapshotResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            let session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            return SnapshotResponse(gameID: gameID, sessionID: session.sessionID, engine: session.engine,
                                    isPaused: session.isPaused, speed: session.speed)
        }
    }

    func closeGame(gameID: String, sessionID: String, now: Date = Date()) throws {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            let session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            try persist(session: session, now: now)
            sessions.removeValue(forKey: sessionID)
            sessionByGame.removeValue(forKey: gameID)
        }
    }

    func heartbeat(gameID: String, sessionID: String, now: Date = Date()) throws -> WebGameSummary {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            _ = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            return try currentSummary(id: gameID)
        }
    }

    func events(gameID: String, sessionID: String, limit: Int = 50, cursorDay: Int? = nil, cursorMinuteOfDay: Int? = nil, cursorID: Int64? = nil, now: Date = Date()) throws -> WebEventPage {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            let session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            let cursor: EventCursor?
            if let cursorDay, let cursorMinuteOfDay, let cursorID {
                cursor = EventCursor(day: cursorDay, minuteOfDay: cursorMinuteOfDay, id: cursorID)
            } else {
                cursor = nil
            }
            let page = try session.store.events(matching: EventQuery(pageSize: max(1, min(limit, 200)), cursor: cursor))
            return WebEventPage(
                events: page.events.map {
                    WebEvent(id: $0.id, day: $0.day, minuteOfDay: $0.minuteOfDay, type: $0.type,
                             severity: $0.severity, text: $0.text, subjectIDs: $0.subjectIDs,
                             facts: Self.decodeFacts($0.facts))
                },
                nextCursorDay: page.nextCursor?.day,
                nextCursorMinuteOfDay: page.nextCursor?.minuteOfDay,
                nextCursorID: page.nextCursor?.id
            )
        }
    }

    func updateSessionSettings(gameID: String, sessionID: String, isPaused: Bool?, speed: Double?, now: Date = Date()) throws -> SnapshotResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            var session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            if let isPaused { session.isPaused = isPaused }
            if let speed { session.speed = max(0.1, min(speed, 60.0)) }
            session.lastSeen = now
            sessions[sessionID] = session
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, engine: session.engine,
                                    isPaused: session.isPaused, speed: session.speed)
        }
    }

    func setStrictness(gameID: String, sessionID: String, level: String, now: Date = Date()) throws -> SnapshotResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            var session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            guard let strictness = QueenStrictness(rawValue: level) else {
                throw HostError.badRequest("invalid strictness: \(level)")
            }
            session.engine.setQueenStrictness(strictness)
            session.lastSeen = now
            sessions[sessionID] = session
            try persist(session: session, now: now)
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, engine: session.engine,
                                    isPaused: session.isPaused, speed: session.speed)
        }
    }

    func command(gameID: String, sessionID: String, command: WebCommand, now: Date = Date()) throws -> SnapshotResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            var session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            let liveFairEngine: GameEngine?
            switch command {
            case .setFairSouvenirPrice, .setFairFoodStallProduct, .renameFairAttraction, .renameFairStall, .visitorTakeHouseStock, .visitorDepositHouseStock, .initializeVisitorInventory, .setQueenFocus:
                liveFairEngine = session.engine
                session.engine = session.engine.copyForFairTransaction()
            default:
                liveFairEngine = nil
                break
            }
            try apply(command: command, to: &session)
            session.lastSeen = now
            try persist(session: session, now: now)
            if let liveFairEngine {
                var liveSession = session
                liveSession.engine = liveFairEngine
                do {
                    try apply(command: command, to: &liveSession)
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = [.sortedKeys]
                    if try encoder.encode(liveFairEngine.world) == encoder.encode(session.engine.world) {
                        session.engine = liveFairEngine
                    } else {
                        print("Fair command differed from the saved transaction; using the saved engine.")
                    }
                } catch {
                    print("Fair command could not be applied to the live engine; using the saved engine: \(error)")
                }
            }
            sessions[sessionID] = session
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, engine: session.engine,
                                    isPaused: session.isPaused, speed: session.speed)
        }
    }

    private func apply(command: WebCommand, to session: inout ActiveSession) throws {
        switch command {
        case .setGeneralRisk(let level):
            guard session.engine.setGeneralRisk(level) else { throw HostError.badRequest("invalid general risk") }
        case .setHouseRisk(let houseID, let level):
            guard session.engine.setHouseholdRisk(houseID: houseID, level) else { throw HostError.badRequest("invalid house risk") }
        case .renameVillage(let name):
            guard session.engine.renameVillage(name: name) else { throw HostError.badRequest("invalid village name") }
        case .renameQueen(let name):
            guard session.engine.renameQueen(name: name) else { throw HostError.badRequest("invalid queen name") }
        case .renameWorker(let id, let name):
            guard session.engine.renameWorker(id: id, name: name) else { throw HostError.badRequest("invalid worker rename") }
        case .renameBuilding(let id, let name):
            guard session.engine.renameBuilding(id: id, name: name) else { throw HostError.badRequest("invalid building rename") }
        case .renameMeadowHorse(let id, let name):
            guard session.engine.renameMeadowHorse(id: id, name: name) else { throw HostError.badRequest("invalid horse rename") }
        case .renameCoopAnimal(let coopID, let animalID, let name):
            do { try session.engine.renameCoopAnimal(coopID: coopID, animalID: animalID, name: name) }
            catch { throw HostError.badRequest(String(describing: error)) }
        case .addCoop:
            do { _ = try session.engine.addChickenCoop() } catch { throw HostError.badRequest(String(describing: error)) }
        case .removeCoop(let coopID):
            do { try session.engine.removeChickenCoop(id: coopID) } catch { throw HostError.badRequest(String(describing: error)) }
        case .addCoopAnimal(let coopID, let kind, let motherID):
            let addition: CoopAnimalAddition
            switch kind {
            case "rooster": addition = .rooster
            case "hen": addition = .hen
            case "chick":
                guard let motherID else { throw HostError.badRequest("motherID required for chick") }
                addition = .chick(motherID: motherID)
            default:
                throw HostError.badRequest("invalid coop animal kind")
            }
            do { _ = try session.engine.addCoopAnimal(coopID: coopID, animal: addition) }
            catch { throw HostError.badRequest(String(describing: error)) }
        case .removeCoopAnimal(let coopID, let animalID):
            do { try session.engine.removeCoopAnimal(coopID: coopID, animalID: animalID) }
            catch { throw HostError.badRequest(String(describing: error)) }
        case .setImmigrationEnabled(let enabled):
            _ = session.engine.setImmigrationEnabled(enabled)
        case .setScavengerHuntEnabled(let enabled):
            if case .failure(let err) = session.engine.setScavengerHuntEnabled(enabled) {
                throw HostError.badRequest(String(describing: err))
            }
        case .setFairSouvenirPrice(let kind, let price):
            guard let souvenir = FairSouvenirKind(rawValue: kind) else { throw HostError.badRequest("invalid souvenir kind") }
            if case .failure(let err) = session.engine.setFairSouvenirPrice(price, for: souvenir) {
                throw HostError.badRequest(String(describing: err))
            }
        case .setFairFoodStallProduct(let side, let product):
            guard let side = FairFoodStallSide(rawValue: side), let product = FairFoodProduct(rawValue: product) else { throw HostError.badRequest("invalid fair stall product") }
            if case .failure(let err) = session.engine.setFairFoodStallProduct(side: side, product: product) { throw HostError.badRequest(String(describing: err)) }
        case .initializeVisitorInventory:
            if case .failure(let err) = session.engine.initializeLegacyVisitorInventory() { throw HostError.badRequest(String(describing: err)) }
        case .setQueenFocus(let focus):
            guard let focus = QueenFocus(rawValue: focus), !session.engine.snapshot.isGameOver, session.engine.world.failure == nil else { throw HostError.badRequest("invalid or unavailable queen focus") }
            session.engine.setQueenFocus(focus)
        case .visitorTakeHouseStock(let houseID, let rawKind, let quantity, let rawFood, let rawSubtype),
             .visitorDepositHouseStock(let houseID, let rawKind, let quantity, let rawFood, let rawSubtype):
            guard let kind = VisitorItemKind(rawValue: rawKind), quantity > 0 else { throw HostError.badRequest("invalid item or quantity") }
            let food = rawFood.flatMap(FoodKind.init(rawValue:))
            let subtype = rawSubtype.flatMap(CraftedProductSubtype.init(rawValue:))
            guard (rawFood == nil || food != nil), (rawSubtype == nil || subtype != nil) else { throw HostError.badRequest("invalid item subtype") }
            let take: Bool
            if case .visitorTakeHouseStock = command { take = true } else { take = false }
            let result: Result<Void, VisitorCommerceError>
            var reactionQuantity = quantity
            if take {
                if kind == .food, let food {
                    let (points, overflow) = quantity.multipliedReportingOverflow(by: food.pointsPerItem)
                    guard !overflow else { throw HostError.badRequest("invalid quantity") }
                    reactionQuantity = points
                }
                result = session.engine.visitorTakeHouseStock(houseID: houseID, kind: kind, quantity: reactionQuantity, foodKind: food, craftedSubtype: subtype)
            } else {
                guard let inventory = session.engine.visitorInventory else { throw HostError.badRequest("inventory unavailable") }
                let items = inventory.filter { $0.kind == kind && (kind != .food || food == nil || ($0.foodKind ?? .bread) == food) && (subtype == nil || $0.craftedSubtype == subtype) }.prefix(quantity).map(\.id)
                guard items.count == quantity else { throw HostError.badRequest("invalid quantity") }
                result = session.engine.visitorDepositHouseStock(houseID: houseID, itemIDs: items)
            }
            if case .failure(let err) = result { throw HostError.badRequest(String(describing: err)) }
            session.engine.registerHouseStorageMoodReaction(houseID: houseID, kind: kind, quantity: reactionQuantity, take: take)
        case .renameFairAttraction(let attraction, let name):
            guard let attraction = FairWalkAttraction(rawValue: attraction) else { throw HostError.badRequest("invalid fair attraction") }
            if case .failure(let err) = session.engine.setFairAttractionName(name, for: attraction) {
                throw HostError.badRequest(String(describing: err))
            }
        case .renameFairStall(let side, let name):
            guard let side = FairFoodStallSide(rawValue: side) else { throw HostError.badRequest("invalid fair stall side") }
            if case .failure(let err) = session.engine.setFairStallName(name, for: side) {
                throw HostError.badRequest(String(describing: err))
            }
        case .openCastleBridge:
            guard session.engine.openCastleBridge() else { throw HostError.badRequest("bridge cannot be opened") }
        case .setFarmType(let buildingID, let farmType):
            guard let type = FarmType(rawValue: farmType) else { throw HostError.badRequest("invalid farm type") }
            guard session.engine.setFarmType(buildingID: buildingID, type: type) else { throw HostError.badRequest("cannot set farm type") }
        case .addCat(let houseID):
            do { _ = try session.engine.addCat(houseID: houseID) } catch { throw HostError.badRequest(String(describing: error)) }
        case .removeCat(let catID):
            do { try session.engine.removeCat(id: catID) } catch { throw HostError.badRequest(String(describing: error)) }
        case .renameCat(let catID, let name):
            do { try session.engine.renameCat(id: catID, name: name) } catch { throw HostError.badRequest(String(describing: error)) }
        case .setBuildingAppearance(let id, let wall, let roof, let layout, let houseSkin):
            guard session.engine.setBuildingAppearance(id: id, wallColorHex: wall, roofColorHex: roof, layoutIndex: layout, houseSkinIndex: houseSkin) else {
                throw HostError.badRequest("invalid building appearance")
            }
        }
    }

    func advance(gameID: String, sessionID: String, minutes: Int, now: Date = Date()) throws -> SnapshotResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            var session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            let clamped = max(0, min(minutes, 24 * 60))
            if clamped > 0 {
                _ = session.engine.advance(minutes: clamped)
            }
            session.lastSeen = now
            sessions[sessionID] = session
            try persist(session: session, now: now)
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, engine: session.engine,
                                    isPaused: session.isPaused, speed: session.speed)
        }
    }

    func closeAll(now: Date = Date()) {
        queue.sync {
            for session in sessions.values {
                try? persist(session: session, now: now)
            }
            sessions.removeAll()
            sessionByGame.removeAll()
        }
    }

    struct HostStatus: Codable, Sendable {
        var activeSessions: Int
        var lockedGames: Int
        var lockTimeoutSeconds: Int
        var root: String
    }

    func status(now: Date = Date()) -> HostStatus {
        queue.sync {
            HostStatus(activeSessions: sessions.count, lockedGames: sessionByGame.count,
                       lockTimeoutSeconds: lockTimeoutSeconds, root: root.path)
        }
    }

    private func snapshotResponseLocked(sessionID: String, now: Date) throws -> OpenGameResponse {
        guard var session = sessions[sessionID] else { throw HostError.sessionNotFound }
        session.lastSeen = now
        sessions[sessionID] = session
        return OpenGameResponse(game: try currentSummary(id: session.gameID), sessionID: sessionID,
                                engine: session.engine, lockTimeoutSeconds: lockTimeoutSeconds,
                                isPaused: session.isPaused, speed: session.speed)
    }

    private func requireSession(gameID: String, sessionID: String, now: Date) throws -> ActiveSession {
        guard let existing = sessions[sessionID], existing.gameID == gameID else {
            if sessionByGame[gameID] != nil { throw HostError.gameLocked }
            throw HostError.sessionNotFound
        }
        var session = existing
        session.lastSeen = now
        sessions[sessionID] = session
        return session
    }

    /// Stores events emitted since the previous advance, in the App's format (D-204).
    private func recordNewEvents(session: ActiveSession) throws {
        var known = storedEventIDs[session.gameID] ?? []
        defer { storedEventIDs[session.gameID] = known }
        for event in session.engine.snapshot.newEvents where !known.contains(event.id) {
            let data = try JSONEncoder().encode(event)
            _ = try session.store.append(event: StoredEvent(day: event.day, minuteOfDay: event.minuteOfDay,
                                                            type: event.kind.rawValue,
                                                            severity: event.defaultSeverity.rawValue,
                                                            subjectIDs: event.facts.compactMap(\.entityID),
                                                            facts: data))
            known.insert(event.id)
        }
    }

    private static func scanStoredEventIDs(_ store: GameStore) throws -> Set<Int64> {
        var ids: Set<Int64> = []
        var cursor: EventCursor?
        repeat {
            let page = try store.events(matching: EventQuery(pageSize: 200, cursor: cursor))
            for record in page.events {
                if let event = try? JSONDecoder().decode(GameEventView.self, from: record.facts) { ids.insert(event.id) }
            }
            cursor = page.nextCursor
        } while cursor != nil
        return ids
    }

    static func decodeFacts(_ data: Data) -> [EventFact] {
        if let event = try? JSONDecoder().decode(GameEventView.self, from: data) { return event.facts }
        return (try? JSONDecoder().decode([EventFact].self, from: data)) ?? []
    }

    private func persist(session: ActiveSession, now: Date) throws {
        try recordNewEvents(session: session)
        let state = try session.engine.world.webSaveState()
        let saved = SavedGame(
            day: state.day,
            minuteOfDay: state.minuteOfDay,
            rngSeed: state.rngSeed,
            rngState: state.rngState,
            isPaused: session.isPaused,
            speed: session.speed,
            worldJSON: state.worldJSON,
            pendingMinutes: session.pendingMinutes
        )
        let summary = GameSummaryData(villageName: state.villageName, population: state.population,
                                      season: state.season, isGameOver: state.isGameOver,
                                      difficulty: currentDifficulty(id: session.gameID) ?? "laag")
        try session.store.save(saved, summary: summary, now: now)
    }

    private func currentSummary(id: String) throws -> WebGameSummary {
        guard let summary = try GameStore.listGames(in: root).first(where: { $0.id == id }) else {
            throw StoreError.gameNotFound(id)
        }
        return webSummary(summary, locked: sessionByGame[id] != nil)
    }

    private func currentDifficulty(id: String) -> String? {
        (try? GameStore.listGames(in: root))?.first(where: { $0.id == id })?.difficulty
    }

    private func webSummary(_ summary: GameSummary, locked: Bool) -> WebGameSummary {
        WebGameSummary(
            id: summary.id, name: summary.name,
            createdAt: iso(summary.createdAt),
            lastPlayedAt: iso(summary.lastPlayedAt),
            day: summary.day, population: summary.population, season: summary.season,
            isGameOver: summary.isGameOver, difficulty: summary.difficulty,
            locked: locked
        )
    }

    private func sweepExpiredLocks(now: Date) throws {
        let expired = sessions.values.filter { now.timeIntervalSince($0.lastSeen) > Double(lockTimeoutSeconds) }
        for session in expired {
            try? persist(session: session, now: now)
            sessions.removeValue(forKey: session.sessionID)
            sessionByGame.removeValue(forKey: session.gameID)
        }
    }

    private func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}

enum HostError: Error, CustomStringConvertible {
    case gameLocked
    case sessionNotFound
    case badRequest(String)

    var description: String {
        switch self {
        case .gameLocked: return "game locked"
        case .sessionNotFound: return "session not found"
        case .badRequest(let message): return message
        }
    }
}
