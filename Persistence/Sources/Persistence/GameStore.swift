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
    public static let schemaVersion = 4
    public static let maxBackups = 5          // D-217

    public let folder: URL
    var db: SQLiteDatabase
    var databaseURL: URL { folder.appendingPathComponent("game.sqlite") }
    var backupsURL: URL { folder.appendingPathComponent("backups") }

    /// Default root: `~/Library/Application Support/A Perfect Little World/games`.
    public static func defaultRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("A Perfect Little World/games")
    }

    static func timestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let whole = floor(date.timeIntervalSince1970)
        let micros = Int((date.timeIntervalSince1970 - whole) * 1_000_000)
        return formatter.string(from: Date(timeIntervalSince1970: whole)) + String(format: ".%06dZ", micros)
    }

    /// Reads only save metadata, including SQLite's WAL, without opening games for writing.
    public static func latestGameFolder(in root: URL) throws -> URL? {
        guard FileManager.default.fileExists(atPath: root.path) else { return nil }
        let folders = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
        var latest: (URL, Date)?
        for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let url = folder.appendingPathComponent("game.sqlite")
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            let db = try SQLiteDatabase(path: url.path, readOnly: true)
            guard case .text(let stamp)? = try db.query("SELECT saved_at FROM game WHERE id = 1").first?.first else { continue }
            let fraction = ISO8601DateFormatter(); fraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let date = fraction.date(from: stamp) ?? ISO8601DateFormatter().date(from: stamp)
            guard let date else { throw StoreError.corrupt("Invalid save timestamp in \(folder.lastPathComponent)") }
            if latest == nil || date > latest!.1 { latest = (folder, date) }
        }
        return latest?.0
    }

    public init(folder: URL, backupBeforeMigration: Bool = false) throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let path = folder.appendingPathComponent("game.sqlite").path
        let existed = FileManager.default.fileExists(atPath: path)
        do {
            db = try SQLiteDatabase(path: path)
            if existed, case .text(let r)? = try db.query("PRAGMA quick_check").first?.first, r != "ok" {
                throw StoreError.corrupt(r)
            }
            if existed && backupBeforeMigration {
                let hasVersion = try db.query("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'schema_version'").first != nil
                let version: Int64
                if hasVersion, case .int(let value)? = try db.query("SELECT version FROM schema_version").first?.first {
                    version = value
                } else {
                    version = 0
                }
                if version < Int64(Self.schemaVersion) { _ = try createBackup(prefix: "migration", now: Date()) }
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

    private func migrate() throws {
        try db.execute("CREATE TABLE IF NOT EXISTS schema_version(version INTEGER NOT NULL)")
        var current = 0
        if case .int(let v)? = try db.query("SELECT version FROM schema_version").first?.first { current = Int(v) }
        if current > Self.schemaVersion { throw StoreError.newerSchema(current) }
        if current == Self.schemaVersion {
            try db.transaction {
                try ensureV2Schema()
                try ensureV3Schema()
                try ensureGameMetadata()
                try ensureV4Schema()
            }
            return
        }
        try db.transaction {
            if current < 1 {
                try db.execute("""
                CREATE TABLE game(
                  id INTEGER PRIMARY KEY CHECK (id = 1),
                  day INTEGER NOT NULL, minute_of_day INTEGER NOT NULL,
                  rng_seed INTEGER NOT NULL, rng_state INTEGER NOT NULL,
                  is_paused INTEGER NOT NULL, speed REAL NOT NULL,
                  world_json BLOB NOT NULL, saved_at TEXT NOT NULL)
                """)
            }
            try ensureV2Schema()
            if current < 3 { try ensureV3Schema() }
            try ensureGameMetadata()
            if current < 4 { try ensureV4Schema() }
            try db.execute("UPDATE game_metadata SET day = COALESCE((SELECT day FROM game WHERE id = 1), 1), last_played_at = COALESCE((SELECT saved_at FROM game WHERE id = 1), last_played_at) WHERE id = 1")
            try db.execute("DELETE FROM schema_version")
            try db.execute("INSERT INTO schema_version(version) VALUES (?)", [.int(Int64(Self.schemaVersion))])
        }
    }

    private func ensureV2Schema() throws {
        let columns = try db.query("PRAGMA table_info(game)").compactMap { row -> String? in
            guard row.count > 1, case .text(let name) = row[1] else { return nil }
            return name
        }
        if !columns.contains("pending_minutes") {
            try db.execute("ALTER TABLE game ADD COLUMN pending_minutes REAL NOT NULL DEFAULT 0")
        }
        try db.execute("""
        CREATE TABLE IF NOT EXISTS game_metadata(
          id INTEGER PRIMARY KEY CHECK (id = 1), game_id TEXT NOT NULL,
          name TEXT NOT NULL, created_at TEXT NOT NULL, last_played_at TEXT NOT NULL)
        """)
        try db.execute("""
        CREATE TABLE IF NOT EXISTS events(
          id INTEGER PRIMARY KEY AUTOINCREMENT, day INTEGER NOT NULL,
          minute_of_day INTEGER NOT NULL CHECK (minute_of_day >= 0 AND minute_of_day < 1440),
          type TEXT NOT NULL, severity TEXT NOT NULL, text TEXT NOT NULL,
          facts BLOB NOT NULL DEFAULT X'', created_at TEXT NOT NULL)
        """)
        try db.execute("""
        CREATE TABLE IF NOT EXISTS event_subjects(
          event_id INTEGER NOT NULL REFERENCES events(id) ON DELETE CASCADE,
          subject_id INTEGER NOT NULL, PRIMARY KEY(event_id, subject_id))
        """)
        try db.execute("CREATE INDEX IF NOT EXISTS events_page_idx ON events(day DESC, minute_of_day DESC, id DESC)")
        try db.execute("CREATE INDEX IF NOT EXISTS event_subjects_subject_idx ON event_subjects(subject_id, event_id)")
        try db.execute("CREATE TRIGGER IF NOT EXISTS events_no_update BEFORE UPDATE ON events BEGIN SELECT RAISE(ABORT, 'events are append-only'); END")
        try db.execute("CREATE TRIGGER IF NOT EXISTS events_no_delete BEFORE DELETE ON events BEGIN SELECT RAISE(ABORT, 'events are append-only'); END")
        try db.execute("CREATE TRIGGER IF NOT EXISTS event_subjects_no_update BEFORE UPDATE ON event_subjects BEGIN SELECT RAISE(ABORT, 'events are append-only'); END")
        try db.execute("CREATE TRIGGER IF NOT EXISTS event_subjects_no_delete BEFORE DELETE ON event_subjects BEGIN SELECT RAISE(ABORT, 'events are append-only'); END")
    }

    private func ensureV3Schema() throws {
        let columns = try db.query("PRAGMA table_info(game_metadata)").compactMap { row -> String? in
            guard row.count > 1, case .text(let name) = row[1] else { return nil }
            return name
        }
        let additions: [(String, String)] = [
            ("village_name", "TEXT NOT NULL DEFAULT ''"),
            ("day", "INTEGER NOT NULL DEFAULT 1"),
            ("population", "INTEGER NOT NULL DEFAULT 0"),
            ("season", "TEXT NOT NULL DEFAULT ''"),
            ("is_game_over", "INTEGER NOT NULL DEFAULT 0")
        ]
        for (name, definition) in additions where !columns.contains(name) {
            try db.execute("ALTER TABLE game_metadata ADD COLUMN \(name) \(definition)")
        }
        try db.execute("UPDATE game_metadata SET village_name = name WHERE village_name = ''")
    }

    /// Visitor presentation settings belong to this saved game. A legacy save
    /// gets the same defaults as a newly created game without changing world_json.
    private func ensureV4Schema() throws {
        try db.execute("""
        CREATE TABLE IF NOT EXISTS visitor_profile(
          id INTEGER PRIMARY KEY CHECK (id = 1),
          name TEXT NOT NULL, sex TEXT NOT NULL, skin TEXT NOT NULL,
          hair TEXT NOT NULL, clothes TEXT NOT NULL)
        """)
        try db.execute("""
        INSERT OR IGNORE INTO visitor_profile(id, name, sex, skin, hair, clothes)
        VALUES (1, ?, ?, ?, ?, ?)
        """, [.text(VisitorProfile.defaults.name), .text(VisitorProfile.defaults.sex),
              .text(VisitorProfile.defaults.skin), .text(VisitorProfile.defaults.hair),
              .text(VisitorProfile.defaults.clothes)])
    }

    private func ensureGameMetadata(name: String? = nil, now: Date = Date()) throws {
        let gameID = folder.lastPathComponent
        try db.execute("""
        INSERT OR IGNORE INTO game_metadata(id, game_id, name, village_name, day, population, season, is_game_over, created_at, last_played_at)
        VALUES (1, ?, ?, ?, 1, 0, '', 0, ?, ?)
        """, [.text(gameID), .text(name ?? gameID), .text(name ?? gameID), .text(Self.timestamp(now)), .text(Self.timestamp(now))])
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
              is_game_over = ?, last_played_at = ? WHERE id = 1
            """, [.text(summary.villageName), .text(summary.villageName), .int(Int64(g.day)),
                  .int(Int64(summary.population)), .text(summary.season), .int(summary.isGameOver ? 1 : 0),
                  .text(Self.timestamp(now))])
            if let visitorProfile { try updateVisitorProfile(visitorProfile) }
        }
    }

    /// Backward-compatible save for callers not yet passing index metadata.
    /// Existing name, population, season and game-over state are preserved; day/time still update.
    public func save(_ g: SavedGame, now: Date = Date()) throws {
        guard let row = try db.query("SELECT village_name, population, season, is_game_over FROM game_metadata WHERE id = 1").first,
              row.count == 4, case .text(let villageName) = row[0], case .int(let population) = row[1],
              case .text(let season) = row[2], case .int(let isGameOver) = row[3] else {
            throw StoreError.corrupt("Missing game summary metadata")
        }
        try save(g, summary: GameSummaryData(villageName: villageName, population: Int(population),
                                             season: season, isGameOver: isGameOver != 0), now: now)
    }

    /// Returns this game's visitor profile. Migrations initialize legacy games
    /// with the new-game defaults.
    public func visitorProfile() throws -> VisitorProfile {
        guard let row = try db.query("SELECT name, sex, skin, hair, clothes FROM visitor_profile WHERE id = 1").first,
              row.count == 5,
              case .text(let name) = row[0], case .text(let sex) = row[1],
              case .text(let skin) = row[2], case .text(let hair) = row[3],
              case .text(let clothes) = row[4] else {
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
              is_game_over = ? WHERE id = 1
            """, [.text(summary.villageName), .text(summary.villageName), .int(Int64(saved.day)),
                  .int(Int64(summary.population)), .text(summary.season), .int(summary.isGameOver ? 1 : 0)])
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
              case .int(let day) = r[0], case .int(let minute) = r[1], case .int(let seed) = r[2],
              case .int(let state) = r[3], case .int(let paused) = r[4], case .real(let speed) = r[5],
              case .blob(let world) = r[6], case .real(let pending) = r[7]
        else { throw StoreError.noSave }
        return SavedGame(day: Int(day), minuteOfDay: Int(minute), rngSeed: UInt64(bitPattern: seed),
                         rngState: UInt64(bitPattern: state), isPaused: paused != 0, speed: speed, worldJSON: world, pendingMinutes: pending)
    }

    /// Copies the checkpointed completed-day save and keeps the newest five (D-216).
    @discardableResult
    public func makeBackup(now: Date = Date()) throws -> URL {
        let target = try createBackup(prefix: "game", now: now)
        try rotateCompletedDayBackups()
        return target
    }

    /// Validate the copied completed-day save before allowing it to enter rotation.
    @discardableResult
    public func makeBackup(for saved: SavedGame, summary: GameSummaryData, now: Date = Date()) throws -> URL {
        let target = try createBackup(prefix: "game", now: now)
        try validateBackup(target, saved: saved, summary: summary)
        try rotateCompletedDayBackups()
        return target
    }

    private func rotateCompletedDayBackups() throws {
        let all = try FileManager.default.contentsOfDirectory(atPath: backupsURL.path)
            .filter { $0.hasPrefix("game-") && !$0.hasPrefix("game-over-") && $0.hasSuffix(".sqlite") }.sorted()
        for old in all.dropLast(Self.maxBackups) {
            try FileManager.default.removeItem(at: backupsURL.appendingPathComponent(old))
        }
    }

    /// Creates a pinned game-over copy which is not removed by completed-day backup rotation.
    @discardableResult
    public func makeGameOverBackup(now: Date = Date()) throws -> URL {
        guard let row = try db.query("SELECT village_name, population, season, is_game_over FROM game_metadata WHERE id = 1").first,
              row.count == 4, case .text(let name) = row[0], case .int(let population) = row[1],
              case .text(let season) = row[2], case .int(1) = row[3] else {
            throw StoreError.corrupt("Cannot pin a non-terminal game")
        }
        return try makeGameOverBackup(for: loadCurrentSave(),
            summary: GameSummaryData(villageName: name, population: Int(population), season: season, isGameOver: true), now: now)
    }

    /// Only a pinned copy of this exact terminal state counts as its backup.
    public func hasGameOverBackup(for saved: SavedGame, summary: GameSummaryData) throws -> Bool {
        guard FileManager.default.fileExists(atPath: backupsURL.path) else { return false }
        var terminal = summary
        terminal.isGameOver = true
        let names = try FileManager.default.contentsOfDirectory(atPath: backupsURL.path)
            .filter { $0.hasPrefix("game-over-") && $0.hasSuffix(".sqlite") }
        for name in names {
            if try Self.backupMatches(backupsURL.appendingPathComponent(name), saved: saved, summary: terminal) { return true }
        }
        return false
    }

    @discardableResult
    public func makeGameOverBackup(for saved: SavedGame, summary: GameSummaryData, now: Date = Date()) throws -> URL {
        let target = try createBackup(prefix: "game-over", now: now)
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
              case .int(let version)? = try backup.query("SELECT version FROM schema_version").first?.first else {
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
        guard case .int(0)? = result.first?.first else { throw StoreError.corrupt("Could not checkpoint database for backup") }
        try FileManager.default.createDirectory(at: backupsURL, withIntermediateDirectories: true)
        let formatter = DateFormatter(); formatter.dateFormat = "yyyyMMdd-HHmmss"; formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        let seconds = floor(now.timeIntervalSince1970)
        let micros = Int((now.timeIntervalSince1970 - seconds) * 1_000_000)
        let stamp = formatter.string(from: Date(timeIntervalSince1970: seconds)) + String(format: "-%06d", micros)
        let target = backupsURL.appendingPathComponent("\(prefix)-\(stamp)-\(UUID().uuidString).sqlite")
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
        let src = folder.appendingPathComponent("game.sqlite")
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
        let candidates = names.filter { ($0.hasPrefix("game-") || $0.hasPrefix("migration-")) && $0.hasSuffix(".sqlite") }
        return candidates.sorted { backupSortKey($0) > backupSortKey($1) }.first.map { backupsURL.appendingPathComponent($0) }
    }
}
