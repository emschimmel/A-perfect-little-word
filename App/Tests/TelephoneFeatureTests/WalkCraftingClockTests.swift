import Foundation
import GameCore
import Persistence
import Testing
@testable import APerfectLittleWorld

@Suite(.serialized)
@MainActor
struct WalkCraftingClockTests {
    private final class Clock {
        var nanoseconds: UInt64 = 1_000_000_000
        func advance(_ seconds: UInt64) { nanoseconds += seconds * 1_000_000_000 }
    }

    private func withWorkshop(_ body: (EngineController, Clock, ID, URL) throws -> Void) throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-craft-\(token)")
        let suite = "walk-craft-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let clock = Clock()
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { clock.nanoseconds })
        let gameID = try #require(controller.activeGameID)
        let buildingID = try #require(controller.snapshot.buildings.first {
            $0.type == .woodGathererOffice
        }?.id)
        let store = try GameStore(folder: root.appendingPathComponent(gameID))
        var saved = try store.load()
        var json = try #require(JSONSerialization.jsonObject(with: saved.worldJSON) as? [String: Any])
        var buildings = try #require(json["buildings"] as? [[String: Any]])
        let index = try #require(buildings.firstIndex { ($0["id"] as? Int64) == buildingID })
        buildings[index]["type"] = BuildingType.woodWorker.rawValue
        json["buildings"] = buildings
        let nextID = try #require(json["nextID"] as? Int)
        json["visitorInventory"] = (0..<10).map { ["id": nextID + $0, "kind": "wood"] as [String: Any] }
        json["nextID"] = nextID + 10
        saved.worldJSON = try JSONSerialization.data(withJSONObject: json)
        try store.save(saved)
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        try body(controller, clock, buildingID, root)
    }

    @Test
    func stopSettlesElapsedTimeAndPersistsOutput() throws {
        try withWorkshop { controller, clock, buildingID, root in
            let generation = controller.gameGeneration
            try controller.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration,
                                                expectedGeneration: generation,
                                                currentBuildingID: { buildingID }).get()
            clock.advance(66)
            let output = try controller.stopVisitorCrafting(expectedGeneration: generation).get()
            #expect(output.count == 4)
            #expect(controller.snapshot.visitorAction == nil)
            #expect(controller.visitorInventory?.filter { $0.kind == .wood }.count == 6)
            let gameID = try #require(controller.activeGameID)
            let saved = try GameStore(folder: root.appendingPathComponent(gameID)).load()
            let world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
            #expect(world.snapshot().visitorAction == nil)
            #expect(GameEngine(world: world).visitorInventory?.filter { $0.kind == .woodDecoration }.count == 4)
        }
    }

    @Test
    func suspendAndResumeExcludeTimeOutsideTheAction() throws {
        try withWorkshop { controller, clock, buildingID, _ in
            let generation = controller.gameGeneration
            try controller.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration,
                                                expectedGeneration: generation,
                                                currentBuildingID: { buildingID }).get()
            clock.advance(10)
            controller.suspendVisitorAction()
            guard case .crafting(let suspended) = controller.snapshot.visitorAction else {
                Issue.record("Craft action disappeared before suspension")
                return
            }
            #expect(suspended.elapsedWorkMinutes == 48)
            clock.advance(10)
            controller.resumeVisitorAction(expectedGeneration: generation, currentBuildingID: { buildingID })
            guard case .crafting(let resumed) = controller.snapshot.visitorAction else {
                Issue.record("Craft action disappeared before resume")
                return
            }
            #expect(resumed.elapsedWorkMinutes == 48)
            clock.advance(10)
            controller.tick()
            guard case .crafting(let progressed) = controller.snapshot.visitorAction else {
                Issue.record("Craft action disappeared after resume")
                return
            }
            #expect(progressed.elapsedWorkMinutes == 96)
        }
    }

    @Test
    func automaticBatchSettlementDuringStopReturnsActualOutput() throws {
        try withWorkshop { controller, clock, buildingID, root in
            let generation = controller.gameGeneration
            try controller.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration,
                                                expectedGeneration: generation,
                                                currentBuildingID: { buildingID }).get()
            clock.advance(138)
            let output = try controller.stopVisitorCrafting(expectedGeneration: generation).get()
            #expect(output.count == 10)
            #expect(controller.snapshot.visitorAction == nil)
            #expect(controller.visitorInventory?.filter { $0.kind == .woodDecoration }.count == 10)
            let gameID = try #require(controller.activeGameID)
            let saved = try GameStore(folder: root.appendingPathComponent(gameID)).load()
            let world = try JSONDecoder().decode(World.self, from: saved.worldJSON)
            #expect(world.snapshot().visitorAction == nil)
            #expect(GameEngine(world: world).visitorInventory?.filter { $0.kind == .woodDecoration }.count == 10)
        }
    }

    @Test
    func pausedClockDoesNotAccumulateWork() throws {
        try withWorkshop { controller, clock, buildingID, _ in
            let generation = controller.gameGeneration
            try controller.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration,
                                                expectedGeneration: generation,
                                                currentBuildingID: { buildingID }).get()
            clock.advance(10)
            controller.togglePause()
            clock.advance(30)
            controller.resumeVisitorAction(expectedGeneration: generation, currentBuildingID: { buildingID })
            controller.togglePause()
            clock.advance(10)
            controller.tick()
            guard case .crafting(let action) = controller.snapshot.visitorAction else {
                Issue.record("Craft action disappeared after pause")
                return
            }
            #expect(action.elapsedWorkMinutes == 96)
        }
    }

    @Test
    func loadedActionStaysSuspendedAndOldGenerationCannotStopIt() throws {
        try withWorkshop { controller, clock, buildingID, _ in
            let generation = controller.gameGeneration
            try controller.startVisitorCrafting(buildingID: buildingID, product: .woodDecoration,
                                                expectedGeneration: generation,
                                                currentBuildingID: { buildingID }).get()
            clock.advance(10)
            controller.suspendVisitorAction()
            #expect(controller.saveGame())
            let gameID = try #require(controller.activeGameID)
            #expect(controller.openGame(id: gameID, saveCurrent: false))
            clock.advance(10)
            guard case .failure(.contextChanged) = controller.stopVisitorCrafting(expectedGeneration: generation) else {
                Issue.record("An old generation was able to stop the saved action")
                return
            }
            controller.resumeVisitorAction(expectedGeneration: generation, currentBuildingID: { buildingID })
            controller.resumeVisitorAction(expectedGeneration: controller.gameGeneration, currentBuildingID: { nil })
            clock.advance(10)
            controller.tick()
            guard case .crafting(let stillSuspended) = controller.snapshot.visitorAction else {
                Issue.record("Saved craft action disappeared")
                return
            }
            #expect(stillSuspended.elapsedWorkMinutes == 48)
            controller.resumeVisitorAction(expectedGeneration: controller.gameGeneration, currentBuildingID: { buildingID })
            guard case .crafting(let action) = controller.snapshot.visitorAction else {
                Issue.record("Saved craft action disappeared")
                return
            }
            #expect(action.elapsedWorkMinutes == 48)
            clock.advance(10)
            controller.tick()
            guard case .crafting(let progressed) = controller.snapshot.visitorAction else {
                Issue.record("Saved craft action did not resume")
                return
            }
            #expect(progressed.elapsedWorkMinutes == 96)
        }
    }
}
