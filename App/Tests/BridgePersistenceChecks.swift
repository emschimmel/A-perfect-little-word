// Standalone integration check; compile against the GameCore and Persistence
// objects from the App build. The test owns and removes its unique local folder.
import Foundation
import GameCore
import Persistence

@main
struct BridgePersistenceChecks {
    static func main() throws {
        let folder = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".bridge-save-check-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let engine = GameEngine(seed: 42)
        precondition(engine.openCastleBridge())
        let saved = SavedGame(day: engine.snapshot.day, minuteOfDay: 0,
                              rngSeed: 42, rngState: 0, isPaused: true, speed: 1,
                              worldJSON: try JSONEncoder().encode(engine.world))
        try GameStore(folder: folder).save(saved, summary: .init(villageName: "Bridge test", population: 4, season: "summer"))
        let loaded = try GameStore(folder: folder).load()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: loaded.worldJSON))
        precondition(loaded.isPaused && restored.snapshot.castle.bridge == .opening)
        restored.advance(minutes: 1)
        precondition(restored.snapshot.castle.bridge == .open)
        precondition(restored.snapshot.castle.bridgeMinutesLeft == 60)
        print("Bridge save/reload check passed")
    }
}
