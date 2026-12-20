import Foundation
import Testing
@testable import GameCore

@Suite struct ScavengerHuntRegressionTests {
    private func installProjection(on engine: GameEngine) throws {
        let bounds = try #require(OutdoorWalkRectangle(minX: -20, maxX: 20, minY: -20, maxY: 20))
        let map = try #require(OutdoorWalkMap(bounds: bounds, obstacles: [], visitorRadius: 0.1))
        let presentations = (0..<30).map {
            ScavengerSearchPresentation(kindKey: "search.kind.\($0)",
                                        displayKey: "search.display.\($0)")
        }
        let result = engine.installScavengerHuntWalkProjection(
            map, starts: engine.world.squareCells, presentations: presentations,
            clearance: 0.2, maximumCells: 2_000
        )
        guard case .success = result else {
            Issue.record("Expected the synthetic outdoor projection to install, got \(result)")
            return
        }
    }

    @Test func sunriseGenerationIsDeterministicAndPersistsWithoutRegeneration() throws {
        let first = GameEngine(seed: 6_721)
        let second = GameEngine(seed: 6_721)
        try installProjection(on: first)
        try installProjection(on: second)
        if case .failure(let error) = first.setScavengerHuntEnabled(true) {
            Issue.record("Could not enable the first hunt: \(error)")
        }
        if case .failure(let error) = second.setScavengerHuntEnabled(true) {
            Issue.record("Could not enable the second hunt: \(error)")
        }

        first.advance(minutes: Balance.sunriseMinute)
        second.advance(minutes: Balance.sunriseMinute)

        let generated = try #require(first.world.scavengerHuntState)
        #expect(generated.day == 1)
        #expect(generated.quests.count == Balance.scavengerDailyQuestCount)
        #expect(generated.generationBlockers.isEmpty)
        #expect(generated == second.world.scavengerHuntState)
        #expect(first.world.rng == second.world.rng)

        let saved = try JSONEncoder().encode(first.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(restored.world.scavengerHuntState == generated)
        #expect(restored.world.rng == first.world.rng)
    }

    @Test func findRewardIsQueuedAndSettledOnceAfterReload() throws {
        var world = World(seed: 6_722)
        world.visitorInventory = []
        world.minute = Balance.sunriseMinute
        let questID = world.nextID
        let itemID = questID + 1
        world.nextID += 2
        world.scavengerHuntEnabled = true
        world.scavengerHuntState = .init(
            day: world.day,
            quests: [.init(id: questID, kind: .find, displayKey: "hunt.quest.find",
                           targetID: nil, targetKey: "search.mushroom", itemKind: nil,
                           searchItemID: itemID, isCompleted: false, rewardGranted: false,
                           rewardKind: nil, rewardQuantity: nil)],
            searchItems: [.init(id: itemID, kindKey: "search.mushroom",
                                position: GridPoint(x: 0, y: 0), buildingID: nil,
                                isCollected: false)],
            generationBlockers: []
        )
        let engine = GameEngine(world: world)
        let earned = try engine.completeScavengerHuntSearchItem(id: itemID).get()
        #expect(earned.questID == questID)
        #expect(engine.world.scavengerHuntPendingRewards?.count == 1)
        #expect(engine.world.scavengerHuntState?.searchItems.first?.isCollected == true)
        #expect(engine.completeScavengerHuntSearchItem(id: itemID) == .failure(.itemUnavailable))

        let saved = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(restored.world.scavengerHuntPendingRewards?.count == 1)
        #expect(restored.settleScavengerHuntReward(questID: questID))
        #expect(!restored.settleScavengerHuntReward(questID: questID))
        #expect(restored.world.visitorInventory?.count == earned.quantity)
        #expect(restored.world.visitorInventory?.allSatisfy { $0.kind == earned.kind } == true)
        #expect(restored.world.scavengerHuntPendingRewards?.isEmpty == true)
        #expect(restored.world.scavengerHuntState?.quests.first?.isCompleted == true)
        #expect(restored.world.scavengerHuntState?.quests.first?.rewardGranted == true)
    }
}
