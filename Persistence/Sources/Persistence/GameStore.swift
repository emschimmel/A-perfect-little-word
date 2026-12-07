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
    public var worldJSON: Data
    public init(day: Int, minuteOfDay: Int, rngSeed: UInt64, rngState: UInt64,
                isPaused: Bool, speed: Double, worldJSON: Data) {
        self.day = day; self.minuteOfDay = minuteOfDay; self.rngSeed = rngSeed
        self.rngState = rngState; self.isPaused = isPaused; self.speed = speed
        self.worldJSON = worldJSON
    }
}

public enum StoreError: Error { case corrupt(String), newerSchema(Int), noSave }

/// One game = one folder with `game.sqlite` and `backups/` (D-210–D-217).
public final class GameStore {
    public static let schemaVersion = 1
    public static let maxBackups = 5          // D-217

    public let folder: URL
    private var db: SQLiteDatabase
    private var databaseURL: URL { folder.appendingPathComponent("game.sqlite") }
    private var backupsURL: URL { folder.appendingPathComponent("backups") }

    /// Default root: `~/Library/Application Support/A Perfect Little World/games`.
    public static func defaultRoot() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("A Perfect Little World/games")
    }

    public init(folder: URL) throws {
        self.folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let path = folder.appendingPathComponent("game.sqlite").path
        let existed = FileManager.default.fileExists(atPath: path)
        do {
            db = try SQLiteDatabase(path: path)
            try db.execute("PRAGMA journal_mode=WAL")
            try db.execute("PRAGMA foreign_keys=ON")
            if existed, case .text(let r)? = try db.query("PRAGMA quick_check").first?.first, r != "ok" {
                throw StoreError.corrupt(r)
            }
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
            try db.execute("DELETE FROM schema_version")
            try db.execute("INSERT INTO schema_version(version) VALUES (?)", [.int(Int64(Self.schemaVersion))])
        }
    }

    /// Exact save in one transaction (D-211); a crash leaves the previous save intact.
    public func save(_ g: SavedGame, now: Date = Date()) throws {
        try db.transaction {
            try db.execute("""
            INSERT OR REPLACE INTO game(id, day, minute_of_day, rng_seed, rng_state, is_paused, speed, world_json, saved_at)
            VALUES (1, ?, ?, ?, ?, ?, ?, ?, ?)
            """, [.int(Int64(g.day)), .int(Int64(g.minuteOfDay)),
                  .int(Int64(bitPattern: g.rngSeed)), .int(Int64(bitPattern: g.rngState)),
                  .int(g.isPaused ? 1 : 0), .real(g.speed), .blob(g.worldJSON),
                  .text(ISO8601DateFormatter().string(from: now))])
        }
    }

    public func load() throws -> SavedGame {
        guard let r = try db.query("SELECT day, minute_of_day, rng_seed, rng_state, is_paused, speed, world_json FROM game WHERE id = 1").first,
              case .int(let day) = r[0], case .int(let minute) = r[1], case .int(let seed) = r[2],
              case .int(let state) = r[3], case .int(let paused) = r[4], case .real(let speed) = r[5],
              case .blob(let world) = r[6]
        else { throw StoreError.noSave }
        return SavedGame(day: Int(day), minuteOfDay: Int(minute), rngSeed: UInt64(bitPattern: seed),
                         rngState: UInt64(bitPattern: state), isPaused: paused != 0, speed: speed, worldJSON: world)
    }

    /// Copies the checkpointed database into `backups/` and keeps the newest five (D-217).
    @discardableResult
    public func makeBackup(now: Date = Date()) throws -> URL {
        try db.execute("PRAGMA wal_checkpoint(TRUNCATE)")
        try FileManager.default.createDirectory(at: backupsURL, withIntermediateDirectories: true)
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd-HHmmss-SSS"; f.locale = Locale(identifier: "en_US_POSIX")
        let target = backupsURL.appendingPathComponent("game-\(f.string(from: now)).sqlite")
        try FileManager.default.copyItem(at: databaseURL, to: target)
        let all = try FileManager.default.contentsOfDirectory(atPath: backupsURL.path)
            .filter { $0.hasPrefix("game-") }.sorted()
        for old in all.dropLast(Self.maxBackups) {
            try FileManager.default.removeItem(at: backupsURL.appendingPathComponent(old))
        }
        return target
    }

    /// Moves a corrupt database aside as `game.corrupt-<stamp>` (never deleted) so the
    /// newest backup can be restored by the caller.
    public static func quarantineCorrupt(folder: URL, now: Date = Date()) throws {
        let src = folder.appendingPathComponent("game.sqlite")
        let dst = folder.appendingPathComponent("game.corrupt-\(Int(now.timeIntervalSince1970))")
        try FileManager.default.moveItem(at: src, to: dst)
        for ext in ["-wal", "-shm"] {
            let s = URL(fileURLWithPath: src.path + ext)
            if FileManager.default.fileExists(atPath: s.path) { try? FileManager.default.removeItem(at: s) }
        }
    }

    /// Latest backup, if any, for crash/corruption recovery.
    public func latestBackup() -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: backupsURL.path)) ?? []
        return names.filter { $0.hasPrefix("game-") }.sorted().last.map { backupsURL.appendingPathComponent($0) }
    }
}
