import Foundation

extension GameStore {
    func migrate() throws {
        try db.execute("CREATE TABLE IF NOT EXISTS schema_version(version INTEGER NOT NULL)")
        let current = try currentSchemaVersion()
        if current > Self.schemaVersion { throw StoreError.newerSchema(current) }
        if current == Self.schemaVersion {
            try db.transaction {
                try ensureV2Schema()
                try ensureV3Schema()
                try ensureGameMetadata()
                try ensureV4Schema()
                try ensureV5Schema()
            }
            return
        }
        try db.transaction {
            try migrateV0ToV1(currentVersion: current)
            try migrateV1ToV2(currentVersion: current)
            try migrateV2ToV3(currentVersion: current)
            try ensureGameMetadata()
            try migrateV3ToV4(currentVersion: current)
            try migrateV4ToV5(currentVersion: current)
            try finalizeMigration()
        }
    }

    func currentSchemaVersion() throws -> Int {
        guard let version = SQLiteRow.int64(try db.scalar("SELECT version FROM schema_version")) else { return 0 }
        return Int(version)
    }

    func migrateV0ToV1(currentVersion: Int) throws {
        guard currentVersion < 1 else { return }
        try db.execute("""
        CREATE TABLE game(
          id INTEGER PRIMARY KEY CHECK (id = 1),
          day INTEGER NOT NULL, minute_of_day INTEGER NOT NULL,
          rng_seed INTEGER NOT NULL, rng_state INTEGER NOT NULL,
          is_paused INTEGER NOT NULL, speed REAL NOT NULL,
          world_json BLOB NOT NULL, saved_at TEXT NOT NULL)
        """)
    }

    func migrateV1ToV2(currentVersion: Int) throws {
        // Preserve existing behavior: V2 schema is ensured unconditionally during migration
        // (idempotent repair) and on current-schema opens.
        _ = currentVersion
        try ensureV2Schema()
    }

    func migrateV2ToV3(currentVersion: Int) throws {
        guard currentVersion < 3 else { return }
        try ensureV3Schema()
    }

    func migrateV3ToV4(currentVersion: Int) throws {
        guard currentVersion < 4 else { return }
        try ensureV4Schema()
    }

    func migrateV4ToV5(currentVersion: Int) throws {
        guard currentVersion < 5 else { return }
        try ensureV5Schema()
    }

    func ensureV5Schema() throws {
        let columns = try db.query("PRAGMA table_info(game_metadata)").compactMap { row -> String? in
            row.string(at: 1)
        }
        if !columns.contains("difficulty") {
            try db.execute("ALTER TABLE game_metadata ADD COLUMN difficulty TEXT NOT NULL DEFAULT 'moeilijk'")
        }
        try db.execute("UPDATE game_metadata SET difficulty = 'moeilijk' WHERE difficulty IS NULL OR difficulty = ''")
    }

    func finalizeMigration() throws {
        try db.execute("""
        UPDATE game_metadata
        SET day = COALESCE((SELECT day FROM game WHERE id = 1), 1),
            last_played_at = COALESCE((SELECT saved_at FROM game WHERE id = 1), last_played_at)
        WHERE id = 1
        """)
        try db.execute("DELETE FROM schema_version")
        try db.execute("INSERT INTO schema_version(version) VALUES (?)", [.int(Int64(Self.schemaVersion))])
    }

    func ensureV2Schema() throws {
        let columns = try db.query("PRAGMA table_info(game)").compactMap { row -> String? in
            row.string(at: 1)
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

    func ensureV3Schema() throws {
        let columns = try db.query("PRAGMA table_info(game_metadata)").compactMap { row -> String? in
            row.string(at: 1)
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
    func ensureV4Schema() throws {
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

    func ensureGameMetadata(name: String? = nil, now: Date = Date()) throws {
        let gameID = folder.lastPathComponent
        try db.execute("""
        INSERT OR IGNORE INTO game_metadata(id, game_id, name, village_name, day, population, season, is_game_over, created_at, last_played_at)
        VALUES (1, ?, ?, ?, 1, 0, '', 0, ?, ?)
        """, [.text(gameID), .text(name ?? gameID), .text(name ?? gameID), .text(SaveTimestamp.string(from: now)), .text(SaveTimestamp.string(from: now))])
    }
}
