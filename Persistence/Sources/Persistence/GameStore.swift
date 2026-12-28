import Foundation

/// What one save holds. `worldJSON` carries the engine's Codable world state until the
/// engine exists (TODO: normalized tables per roles/03-persistence-developer.md).
public struct SavedGame: Equatable {
    public var day: Int
    public var minuteOfDay: Int
    public var rngSeed: UInt64
    public var rngState: UInt64
    public var isPaused: Bool
    public var speed: Double
    public var pendingMinutes: Double
    public var worldJSON: Data
    public init(day: Int, minuteOfDay: Int, rngSeed: UInt64, rngState: UInt64,
                isPaused: Bool, speed: Double, worldJSON: Data, pendingMinutes: Double = 0) {
        self.day = day; self.minuteOfDay = minuteOfDay; self.rngSeed = rngSeed
        self.rngState = rngState; self.isPaused = isPaused; self.speed = speed
        self.worldJSON = worldJSON; self.pendingMinutes = pendingMinutes
    }
}

public enum StoreError: Error { case corrupt(String), newerSchema(Int), noSave, invalidGameID(String), gameNotFound(String) }

/// One game = one folder with `game.sqlite` and `backups/` (D-210–D-217).
public final class GameStore {
    public static let schemaVersion = 5
    public static let maxBackups = 5          // D-217

    public let folder: URL
    var db: SQLiteDatabase
    var databaseURL: URL { GameStorePaths.databaseURL(in: folder) }
    var backupsURL: URL { GameStorePaths.backupsURL(in: folder) }

    /// Default root: `~/Library/Application Support/A Perfect Little World/games`.
    public static func defaultRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("A Perfect Little World/games")
    }

    static func timestamp(_ date: Date) -> String {
        SaveTimestamp.string(from: date)
    }

    /// Reads only save metadata, including SQLite's WAL, without opening games for writing.
    public static func latestGameFolder(in root: URL) throws -> URL? {
        guard FileManager.default.fileExists(atPath: root.path) else { return nil }
        let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
        var latest: (URL, Date)?
        for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let url = GameStorePaths.databaseURL(in: folder)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let db = try SQLiteDatabase(path: url.path, readOnly: true)
            guard let stamp = SQLiteRow.string(try db.scalar("SELECT saved_at FROM game WHERE id = 1")) else { continue }
            guard let date = SaveTimestamp.date(from: stamp) else {
                throw StoreError.corrupt("Invalid save timestamp in \(folder.lastPathComponent)")
            }
            if latest == nil || date > latest!.1 { latest = (folder, date) }
        }
        return latest?.0
    }

    public init(folder: URL, backupBeforeMigration: Bool = false) throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let path = GameStorePaths.databaseURL(in: folder).path
        let existed = FileManager.default.fileExists(atPath: path)
        do {
            db = try SQLiteDatabase(path: path)
            if existed, let r = SQLiteRow.string(try db.scalar("PRAGMA quick_check")), r != "ok" {
                throw StoreError.corrupt(r)
            }
            if existed && backupBeforeMigration {
                let hasVersion = try db.query("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'schema_version'").first != nil
                let version: Int64
                if hasVersion, let value = SQLiteRow.int64(try db.scalar("SELECT version FROM schema_version")) {
                    version = value
                } else {
                    version = 0
                }
                if version < Int64(Self.schemaVersion) {
                    _ = try createBackup(prefix: GameStorePaths.backupPrefix(for: .migration), now: Date())
                }
            }
            try db.execute("PRAGMA journal_mode=WAL")
            try db.execute("PRAGMA foreign_keys=ON")
            try migrate()
        } catch let e as StoreError {
            throw e
        } catch {
            throw StoreError.corrupt("\(error)")
        }
    }

    /// Exact save and full lightweight-index refresh in one transaction (D-211).
    public func save(_ g: SavedGame, summary: GameSummaryData, visitorProfile: VisitorProfile? = nil,
                     now: Date = Date()) throws {
        try db.transaction {
            try db.execute("""
            INSERT OR REPLACE INTO game(id, day, minute_of_day, rng_seed, rng_state, is_paused, speed, world_json, saved_at, pending_minutes)
            VALUES (1, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """, [.int(Int64(g.day)), .int(Int64(g.minuteOfDay)),
                  .int(Int64(bitPattern: g.rngSeed)), .int(Int64(bitPattern: g.rngState)),
                  .int(g.isPaused ? 1 : 0), .real(g.speed), .blob(g.worldJSON),
                  .text(Self.timestamp(now)), .real(g.pendingMinutes)])
            guard summary.population >= 0 else { throw StoreError.corrupt("Population cannot be negative") }
            try db.execute("""
            UPDATE game_metadata SET name = ?, village_name = ?, day = ?, population = ?, season = ?,
              is_game_over = ?, difficulty = ?, last_played_at = ? WHERE id = 1
            """, [.text(summary.villageName), .text(summary.villageName), .int(Int64(g.day)),
                  .int(Int64(summary.population)), .text(summary.season), .int(summary.isGameOver ? 1 : 0),
                  .text(summary.difficulty),
                  .text(Self.timestamp(now))])
            if let visitorProfile { try updateVisitorProfile(visitorProfile) }
        }
    }

    /// Backward-compatible save for callers not yet passing index metadata.
    /// Existing name, population, season and game-over state are preserved; day/time still update.
    public func save(_ g: SavedGame, now: Date = Date()) throws {
        guard let metadata = try readSummaryMetadata() else {
            throw StoreError.corrupt("Missing game summary metadata")
        }
        try save(g, summary: GameSummaryData(villageName: metadata.name, population: Int(metadata.population),
                                             season: metadata.season, isGameOver: metadata.isGameOver != 0, difficulty: metadata.difficulty), now: now)
    }

    private func readSummaryMetadata() throws -> (name: String, population: Int64, season: String, isGameOver: Int64, difficulty: String)? {
        guard let row = try db.query("SELECT village_name, population, season, is_game_over, difficulty FROM game_metadata WHERE id = 1").first,
              row.count == 5, let villageName = row.string(at: 0), let population = row.int64(at: 1),
              let season = row.string(at: 2), let isGameOver = row.int64(at: 3),
              let difficulty = row.string(at: 4) else {
            return nil
        }
        return (villageName, population, season, isGameOver, difficulty)
    }

    /// Returns this game's visitor profile. Migrations initialize legacy games
    /// with the new-game defaults.
    public func visitorProfile() throws -> VisitorProfile {
        guard let row = try db.query("SELECT name, sex, skin, hair, clothes FROM visitor_profile WHERE id = 1").first,
              row.count == 5,
              let name = row.string(at: 0), let sex = row.string(at: 1),
              let skin = row.string(at: 2), let hair = row.string(at: 3),
              let clothes = row.string(at: 4) else {
            throw StoreError.corrupt("Missing or invalid visitor profile")
        }
        return VisitorProfile(name: name, sex: sex, skin: skin, hair: hair, clothes: clothes)
    }

    /// Persists a profile change immediately, without advancing or rewriting
    /// the simulation world.
    public func saveVisitorProfile(_ profile: VisitorProfile) throws {
        try db.transaction { try updateVisitorProfile(profile) }
    }

    private func updateVisitorProfile(_ profile: VisitorProfile) throws {
        try db.execute("""
        INSERT INTO visitor_profile(id, name, sex, skin, hair, clothes) VALUES (1, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
          name = excluded.name, sex = excluded.sex, skin = excluded.skin,
          hair = excluded.hair, clothes = excluded.clothes
        """, [.text(profile.name), .text(profile.sex), .text(profile.skin),
              .text(profile.hair), .text(profile.clothes)])
    }

    /// Rebuild a migrated or stale index from the decoded saved world without
    /// changing the save or its last-played timestamp.
    public func refreshSummary(for saved: SavedGame, summary: GameSummaryData) throws {
        guard summary.population >= 0 else { throw StoreError.corrupt("Population cannot be negative") }
        try db.transaction {
            guard try loadCurrentSave() == saved else {
                throw StoreError.corrupt("Saved game changed while rebuilding its summary")
            }
            try db.execute("""
            UPDATE game_metadata SET name = ?, village_name = ?, day = ?, population = ?, season = ?,
              is_game_over = ?, difficulty = ? WHERE id = 1
            """, [.text(summary.villageName), .text(summary.villageName), .int(Int64(saved.day)),
                  .int(Int64(summary.population)), .text(summary.season), .int(summary.isGameOver ? 1 : 0),
                  .text(summary.difficulty)])
        }
    }

    /// Saves the terminal state immediately and creates a pinned game-over recovery copy.
    @discardableResult
    public func saveGameOver(_ g: SavedGame, summary: GameSummaryData,
                             visitorProfile: VisitorProfile? = nil, now: Date = Date()) throws -> URL {
        var terminal = summary
        terminal.isGameOver = true
        try save(g, summary: terminal, visitorProfile: visitorProfile, now: now)
        return try makeGameOverBackup(for: g, summary: terminal, now: now)
    }

    public func load() throws -> SavedGame { try loadCurrentSave() }

    private func loadCurrentSave() throws -> SavedGame { try Self.readSave(from: db) }

    private static func readSave(from database: SQLiteDatabase) throws -> SavedGame {
        guard let r = try database.query("SELECT day, minute_of_day, rng_seed, rng_state, is_paused, speed, world_json, pending_minutes FROM game WHERE id = 1").first,
              let day = r.int64(at: 0), let minute = r.int64(at: 1), let seed = r.int64(at: 2),
              let state = r.int64(at: 3), let paused = r.int64(at: 4), let speed = r.double(at: 5),
              let world = r.data(at: 6), let pending = r.double(at: 7)
        else { throw StoreError.noSave }
        return SavedGame(day: Int(day), minuteOfDay: Int(minute), rngSeed: UInt64(bitPattern: seed),
                         rngState: UInt64(bitPattern: state), isPaused: paused != 0, speed: speed, worldJSON: world, pendingMinutes: pending)
    }

    /// Copies the checkpointed completed-day save and keeps the newest five (D-216).
    @discardableResult
    public func makeBackup(now: Date = Date()) throws -> URL {
        let target = try createBackup(prefix: GameStorePaths.backupPrefix(for: .completedDay), now: now)
        try rotateCompletedDayBackups()
        return target
    }

    /// Validate the copied completed-day save before allowing it to enter rotation.
    @discardableResult
    public func makeBackup(for saved: SavedGame, summary: GameSummaryData, now: Date = Date()) throws -> URL {
        let target = try createBackup(prefix: GameStorePaths.backupPrefix(for: .completedDay), now: now)
        try validateBackup(target, saved: saved, summary: summary)
        try rotateCompletedDayBackups()
        return target
    }

    private func rotateCompletedDayBackups() throws {
        let all = try FileManager.default.contentsOfDirectory(atPath: backupsURL.path)
            .filter { GameStorePaths.isCompletedDayBackup($0) }.sorted()
        for old in all.dropLast(Self.maxBackups) {
            try FileManager.default.removeItem(at: backupsURL.appendingPathComponent(old))
        }
    }

    /// Creates a pinned game-over copy which is not removed by completed-day backup rotation.
    @discardableResult
    public func makeGameOverBackup(now: Date = Date()) throws -> URL {
        guard let metadata = try readSummaryMetadata(), metadata.isGameOver == 1 else {
            throw StoreError.corrupt("Cannot pin a non-terminal game")
        }
        return try makeGameOverBackup(for: loadCurrentSave(),
            summary: GameSummaryData(villageName: metadata.name, population: Int(metadata.population),
                                     season: metadata.season, isGameOver: true), now: now)
    }

    /// Only a pinned copy of this exact terminal state counts as its backup.
    public func hasGameOverBackup(for saved: SavedGame, summary: GameSummaryData) throws -> Bool {
        guard FileManager.default.fileExists(atPath: backupsURL.path) else { return false }
        var terminal = summary
        terminal.isGameOver = true
        let names = try FileManager.default.contentsOfDirectory(atPath: backupsURL.path)
            .filter { GameStorePaths.isGameOverBackup($0) }
        for name in names {
            if try Self.backupMatches(backupsURL.appendingPathComponent(name), saved: saved, summary: terminal) { return true }
        }
        return false
    }

    @discardableResult
    public func makeGameOverBackup(for saved: SavedGame, summary: GameSummaryData, now: Date = Date()) throws -> URL {
        let target = try createBackup(prefix: GameStorePaths.backupPrefix(for: .gameOver), now: now)
        var terminal = summary
        terminal.isGameOver = true
        try validateBackup(target, saved: saved, summary: terminal)
        return target
    }

    private func validateBackup(_ target: URL, saved: SavedGame, summary: GameSummaryData) throws {
        do {
            guard try Self.backupMatches(target, saved: saved, summary: summary) else {
                throw StoreError.corrupt("Backup does not match the saved state")
            }
        } catch {
            do { try FileManager.default.removeItem(at: target) }
            catch { throw StoreError.corrupt("Could not remove invalid backup: \(error)") }
            throw error
        }
    }

    private static func backupMatches(_ url: URL, saved: SavedGame, summary: GameSummaryData) throws -> Bool {
        let backup = try SQLiteDatabase(path: url.path, readOnly: true, immutable: true)
        guard try backup.query("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'schema_version'").first != nil,
              let version = SQLiteRow.int64(try backup.scalar("SELECT version FROM schema_version")) else {
            throw StoreError.corrupt("Invalid game-over backup schema")
        }
        if version < 3 { return false }
        if version > Int64(schemaVersion) { throw StoreError.newerSchema(Int(version)) }
        let metadata = try backup.query("SELECT village_name, day, population, season, is_game_over FROM game_metadata WHERE id = 1").first
        var stored = try Self.readSave(from: backup)
        var expected = saved
        let sameWorld = equivalentWorldJSON(stored.worldJSON, expected.worldJSON)
        stored.worldJSON = Data()
        expected.worldJSON = Data()
        return stored == expected && sameWorld &&
            metadata == [.text(summary.villageName), .int(Int64(saved.day)), .int(Int64(summary.population)),
                         .text(summary.season), .int(summary.isGameOver ? 1 : 0)]
    }

    private static func equivalentWorldJSON(_ lhs: Data, _ rhs: Data) -> Bool {
        if lhs == rhs { return true }
        guard let a = try? JSONSerialization.jsonObject(with: lhs, options: [.fragmentsAllowed]) as? NSObject,
              let b = try? JSONSerialization.jsonObject(with: rhs, options: [.fragmentsAllowed]) as? NSObject else { return false }
        return a.isEqual(b)
    }

    private func createBackup(prefix: String, now: Date) throws -> URL {
        let result = try db.query("PRAGMA wal_checkpoint(TRUNCATE)")
        guard SQLiteRow.int64(result.first?.first) == 0 else { throw StoreError.corrupt("Could not checkpoint database for backup") }
        try FileManager.default.createDirectory(at: backupsURL, withIntermediateDirectories: true)
        let target = backupsURL.appendingPathComponent(GameStorePaths.backupFileName(prefix: prefix, now: now))
        let staging = backupsURL.appendingPathComponent(".backup-\(UUID().uuidString)")
        do {
            try FileManager.default.copyItem(at: databaseURL, to: staging)
            try FileManager.default.moveItem(at: staging, to: target)
        } catch {
            if FileManager.default.fileExists(atPath: staging.path) {
                do { try FileManager.default.removeItem(at: staging) }
                catch { throw StoreError.corrupt("Could not remove incomplete backup: \(error)") }
            }
            throw error
        }
        return target
    }

    /// Moves a corrupt database aside as `game.corrupt-<stamp>` (never deleted) so the
    /// newest backup can be restored by the caller.
    public static func quarantineCorrupt(folder: URL, now: Date = Date()) throws {
        let src = GameStorePaths.databaseURL(in: folder)
        let dst = folder.appendingPathComponent("game.corrupt-\(Int(now.timeIntervalSince1970))")
        try FileManager.default.moveItem(at: src, to: dst)
        for ext in ["-wal", "-shm", "-journal"] {
            let s = URL(fileURLWithPath: src.path + ext)
            if FileManager.default.fileExists(atPath: s.path) { try? FileManager.default.removeItem(at: s) }
        }
    }

    /// Latest backup, if any, for crash/corruption recovery.
    public func latestBackup() -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: backupsURL.path)) ?? []
        return GameStorePaths.recoveryBackupCandidates(names)
            .first.map { backupsURL.appendingPathComponent($0) }
    }
}
