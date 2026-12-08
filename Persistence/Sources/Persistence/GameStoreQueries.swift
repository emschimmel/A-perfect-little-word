import Foundation

extension GameStore {
    /// Adds an immutable event and returns its assigned stable ID.
    @discardableResult
    public func append(event: StoredEvent) throws -> StoredEvent {
        guard event.day > 0, (0..<1440).contains(event.minuteOfDay), !event.type.isEmpty, !event.severity.isEmpty else {
            throw StoreError.corrupt("Invalid event fields")
        }
        var inserted = event
        try db.transaction {
            try db.execute("INSERT INTO events(day, minute_of_day, type, severity, text, facts, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
                           [.int(Int64(event.day)), .int(Int64(event.minuteOfDay)), .text(event.type),
                            .text(event.severity), .text(event.text), .blob(event.facts), .text(Self.timestamp(event.createdAt))])
            guard case .int(let id)? = try db.query("SELECT last_insert_rowid()").first?.first else {
                throw StoreError.corrupt("Could not read inserted event ID")
            }
            inserted.id = id
            for subjectID in Set(event.subjectIDs).sorted() {
                try db.execute("INSERT INTO event_subjects(event_id, subject_id) VALUES (?, ?)", [.int(id), .int(subjectID)])
            }
        }
        return inserted
    }

    /// Returns full history newest first. Filters combine with AND; cursors are exclusive.
    public func events(matching query: EventQuery = EventQuery()) throws -> EventPage {
        var conditions: [String] = []
        var parameters: [SQLValue] = []
        if let type = query.type { conditions.append("e.type = ?"); parameters.append(.text(type)) }
        if let severity = query.severity { conditions.append("e.severity = ?"); parameters.append(.text(severity)) }
        if let subjectID = query.subjectID {
            conditions.append("EXISTS (SELECT 1 FROM event_subjects s WHERE s.event_id = e.id AND s.subject_id = ?)")
            parameters.append(.int(subjectID))
        }
        if let cursor = query.cursor {
            conditions.append("(e.day < ? OR (e.day = ? AND e.minute_of_day < ?) OR (e.day = ? AND e.minute_of_day = ? AND e.id < ?))")
            parameters += [.int(Int64(cursor.day)), .int(Int64(cursor.day)), .int(Int64(cursor.minuteOfDay)),
                           .int(Int64(cursor.day)), .int(Int64(cursor.minuteOfDay)), .int(cursor.id)]
        }
        let pageSize = min(max(query.pageSize, 1), 200)
        let whereSQL = conditions.isEmpty ? "" : "WHERE " + conditions.joined(separator: " AND ")
        parameters.append(.int(Int64(pageSize + 1)))
        let rows = try db.query("""
        SELECT e.id, e.day, e.minute_of_day, e.type, e.severity, e.text, e.facts, e.created_at
        FROM events e \(whereSQL)
        ORDER BY e.day DESC, e.minute_of_day DESC, e.id DESC LIMIT ?
        """, parameters)
        var events = try rows.prefix(pageSize).map(decodeEvent)
        for index in events.indices { events[index].subjectIDs = try subjectIDs(for: events[index].id) }
        let cursor = rows.count > pageSize ? events.last.map {
            EventCursor(day: $0.day, minuteOfDay: $0.minuteOfDay, id: $0.id)
        } : nil
        return EventPage(events: events, nextCursor: cursor)
    }

    private func decodeEvent(_ row: [SQLValue]) throws -> StoredEvent {
        guard row.count == 8, case .int(let id) = row[0], case .int(let day) = row[1],
              case .int(let minute) = row[2], case .text(let type) = row[3], case .text(let severity) = row[4],
              case .text(let text) = row[5], case .blob(let facts) = row[6], case .text(let stamp) = row[7],
              let date = parseStoreTimestamp(stamp) else { throw StoreError.corrupt("Invalid event row") }
        return StoredEvent(id: id, day: Int(day), minuteOfDay: Int(minute), type: type,
                           severity: severity, text: text, facts: facts, createdAt: date)
    }

    private func subjectIDs(for eventID: Int64) throws -> [Int64] {
        try db.query("SELECT subject_id FROM event_subjects WHERE event_id = ? ORDER BY subject_id", [.int(eventID)])
            .compactMap { row in if case .int(let id) = row.first { return id }; return nil }
    }

    /// Creates a fresh game store and its index metadata without changing existing games.
    @discardableResult
    public static func createGame(in root: URL, name: String, now: Date = Date()) throws -> GameSummary {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var id = UUID().uuidString.lowercased()
        while FileManager.default.fileExists(atPath: root.appendingPathComponent(id).path) {
            id = UUID().uuidString.lowercased()
        }
        let folder = root.appendingPathComponent(id, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        do {
            let store = try GameStore(folder: folder)
            try store.db.execute("UPDATE game_metadata SET name = ?, village_name = ?, created_at = ?, last_played_at = ? WHERE id = 1",
                                 [.text(name), .text(name), .text(timestamp(now)), .text(timestamp(now))])
            return GameSummary(id: id, name: name, createdAt: now, lastPlayedAt: now, day: 1)
        } catch {
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
    }

    /// Lists the root's games using only indexed metadata, without decoding saved worlds or updating timestamps.
    public static func listGames(in root: URL) throws -> [GameSummary] {
        guard FileManager.default.fileExists(atPath: root.path) else { return [] }
        let children = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
        var games: [GameSummary] = []
        for folder in children where (try? folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            let databaseURL = folder.appendingPathComponent("game.sqlite")
            guard FileManager.default.fileExists(atPath: databaseURL.path) else { continue }
            let database = try? SQLiteDatabase(path: databaseURL.path, readOnly: true)
            guard let database,
                  let row = (try? database.query("SELECT game_id, village_name, created_at, last_played_at, day, population, season, is_game_over FROM game_metadata WHERE id = 1"))?.first,
                  row.count == 8,
                  case .text(let id) = row[0], case .text(let name) = row[1],
                  case .text(let createdText) = row[2], case .text(let playedText) = row[3],
                  case .int(let day) = row[4], case .int(let population) = row[5],
                  case .text(let season) = row[6], case .int(let isGameOver) = row[7],
                  let createdAt = parseStoreTimestamp(createdText), let lastPlayedAt = parseStoreTimestamp(playedText) else { continue }
            games.append(GameSummary(id: id, name: name, createdAt: createdAt, lastPlayedAt: lastPlayedAt,
                                     day: Int(day), population: Int(population), season: season, isGameOver: isGameOver != 0))
        }
        return games.sorted { $0.lastPlayedAt == $1.lastPlayedAt ? $0.id < $1.id : $0.lastPlayedAt > $1.lastPlayedAt }
    }

    /// Deletes exactly the selected game folder and its own recovery files.
    public static func deleteGame(id: String, from root: URL) throws {
        guard !id.isEmpty, id != ".", id != "..", !id.contains("/"), !id.contains("\\") else {
            throw StoreError.invalidGameID(id)
        }
        let standardizedRoot = root.standardizedFileURL
        let target = standardizedRoot.appendingPathComponent(id, isDirectory: true).standardizedFileURL
        guard target.deletingLastPathComponent().path == standardizedRoot.path else { throw StoreError.invalidGameID(id) }
        guard FileManager.default.fileExists(atPath: target.appendingPathComponent("game.sqlite").path) else {
            throw StoreError.gameNotFound(id)
        }
        try FileManager.default.removeItem(at: target)
    }

    /// Quarantines a broken primary file and restores the newest valid backup, if one exists.
    public static func recoverCorruptGame(in folder: URL, now: Date = Date()) throws -> RecoveryResult {
        let primary = folder.appendingPathComponent("game.sqlite")
        let backups = folder.appendingPathComponent("backups")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: backups.path)) ?? []
        let candidates = names.filter { ($0.hasPrefix("game-") || $0.hasPrefix("migration-")) && $0.hasSuffix(".sqlite") }
            .sorted { backupSortKey($0) > backupSortKey($1) }
        var selected: URL?
        for name in candidates {
            let candidate = backups.appendingPathComponent(name)
            guard let candidateDB = try? SQLiteDatabase(path: candidate.path, readOnly: true, immutable: true) else { continue }
            let checkRows = (try? candidateDB.query("PRAGMA integrity_check")) ?? []
            let versionRows = (try? candidateDB.query("SELECT version FROM schema_version")) ?? []
            guard checkRows.first?.first == .text("ok") else { continue }
            guard let versionValue = versionRows.first?.first, case .int(let version) = versionValue,
                  version <= Int64(schemaVersion) else { continue }
            let savedState = (try? candidateDB.query("SELECT day FROM game WHERE id = 1")) ?? []
            guard savedState.first?.first != nil else { continue }
            selected = candidate
            break
        }
        let quarantined = try quarantine(primary, now: now)
        guard let selected else {
            return RecoveryResult(quarantinedURL: quarantined, restoredBackupURL: nil, didRestore: false,
                                 failureReason: "No valid recovery backup was found.")
        }
        do {
            try FileManager.default.copyItem(at: selected, to: primary)
            let restoredStore = try GameStore(folder: folder)
            _ = try restoredStore.load()
            return RecoveryResult(quarantinedURL: quarantined, restoredBackupURL: selected, didRestore: true)
        } catch {
            return RecoveryResult(quarantinedURL: quarantined, restoredBackupURL: selected, didRestore: false,
                                  failureReason: String(describing: error))
        }
    }

    private static func quarantine(_ source: URL, now: Date) throws -> URL? {
        guard FileManager.default.fileExists(atPath: source.path) else { return nil }
        let destination = source.deletingLastPathComponent().appendingPathComponent(
            "game.corrupt-\(Int(now.timeIntervalSince1970))-\(UUID().uuidString.lowercased())")
        try FileManager.default.moveItem(at: source, to: destination)
        for suffix in ["-wal", "-shm", "-journal"] {
            let sidecar = URL(fileURLWithPath: source.path + suffix)
            if FileManager.default.fileExists(atPath: sidecar.path) { try? FileManager.default.removeItem(at: sidecar) }
        }
        return destination
    }
}

func backupSortKey(_ name: String) -> String {
    if name.hasPrefix("game-over-") { return String(name.dropFirst("game-over-".count)) }
    if name.hasPrefix("migration-") { return String(name.dropFirst("migration-".count)) }
    return String(name.dropFirst("game-".count))
}

private func parseStoreTimestamp(_ value: String) -> Date? {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
}
