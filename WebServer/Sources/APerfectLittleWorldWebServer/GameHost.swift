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
}

struct SnapshotResponse: Codable, Sendable {
    var gameID: String
    var sessionID: String
    var snapshot: WorldSnapshot
}

struct WebEvent: Codable, Sendable {
    var id: Int64
    var day: Int
    var minuteOfDay: Int
    var type: String
    var severity: String
    var text: String
    var subjectIDs: [Int64]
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

    func createGame(name: String, difficulty: String = "moeilijk", now: Date = Date()) throws -> WebGameSummary {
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
                                          difficulty: currentDifficulty(id: id) ?? "moeilijk")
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
            let sessionID = requestedSessionID ?? UUID().uuidString.lowercased()
            sessions[sessionID] = ActiveSession(sessionID: sessionID, gameID: id, lastSeen: now,
                                                engine: engine, store: store,
                                                isPaused: saved.isPaused, speed: saved.speed,
                                                pendingMinutes: saved.pendingMinutes)
            sessionByGame[id] = sessionID
            let summary = try currentSummary(id: id)
            return OpenGameResponse(game: summary, sessionID: sessionID, snapshot: engine.snapshot, lockTimeoutSeconds: lockTimeoutSeconds)
        }
    }

    func snapshot(gameID: String, sessionID: String, now: Date = Date()) throws -> SnapshotResponse {
        try queue.sync {
            try sweepExpiredLocks(now: now)
            let session = try requireSession(gameID: gameID, sessionID: sessionID, now: now)
            return SnapshotResponse(gameID: gameID, sessionID: session.sessionID, snapshot: session.engine.snapshot)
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
                             severity: $0.severity, text: $0.text, subjectIDs: $0.subjectIDs)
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
            if let speed { session.speed = max(0.1, min(speed, 20.0)) }
            session.lastSeen = now
            sessions[sessionID] = session
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, snapshot: session.engine.snapshot)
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
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, snapshot: session.engine.snapshot)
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
            return SnapshotResponse(gameID: gameID, sessionID: sessionID, snapshot: session.engine.snapshot)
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
                                snapshot: session.engine.snapshot, lockTimeoutSeconds: lockTimeoutSeconds)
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

    private func persist(session: ActiveSession, now: Date) throws {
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
                                      difficulty: currentDifficulty(id: session.gameID) ?? "moeilijk")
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
