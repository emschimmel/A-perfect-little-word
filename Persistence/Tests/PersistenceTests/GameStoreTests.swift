import Testing
import Foundation
@testable import Persistence

@Suite struct GameStoreTests {
    func tmp() -> URL {
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Persistence/.store-test-\(UUID().uuidString)")
    }
    let sample = SavedGame(day: 42, minuteOfDay: 615, rngSeed: UInt64.max, rngState: 99,
                           isPaused: true, speed: 2, worldJSON: Data("{\"a\":1}".utf8))

    @Test func roundTrip() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        #expect(throws: StoreError.self) { try store.load() }
        try store.save(sample)
        try store.save(sample)
        #expect(try store.load() == sample)
        #expect(try GameStore(folder: dir).load() == sample)   // reopen
    }

    @Test func backupsKeepNewestFive() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        let store = try GameStore(folder: dir)
        try store.save(sample)
        for i in 0..<7 { try store.makeBackup(now: Date(timeIntervalSince1970: Double(1_000 + i))) }
        let n = try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("backups").path).count
        #expect(n == 5)
        let backup = try #require(store.latestBackup())
        let copy = tmp(); defer { try? FileManager.default.removeItem(at: copy) }
        try FileManager.default.createDirectory(at: copy, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: backup, to: copy.appendingPathComponent("game.sqlite"))
        #expect(try GameStore(folder: copy).load() == sample)
    }

    @Test func corruptFileIsReportedAndQuarantined() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("this is not a database at all, definitely not".utf8).write(to: dir.appendingPathComponent("game.sqlite"))
        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
        try GameStore.quarantineCorrupt(folder: dir)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(names.contains { $0.hasPrefix("game.corrupt-") })
        let fresh = try GameStore(folder: dir)
        #expect(throws: StoreError.self) { try fresh.load() }
    }

    @Test func newerSchemaIsRefused() throws {
        let dir = tmp(); defer { try? FileManager.default.removeItem(at: dir) }
        _ = try GameStore(folder: dir)
        let db = try SQLiteDatabase(path: dir.appendingPathComponent("game.sqlite").path)
        try db.execute("UPDATE schema_version SET version = 99")
        #expect(throws: StoreError.self) { try GameStore(folder: dir) }
    }
}
