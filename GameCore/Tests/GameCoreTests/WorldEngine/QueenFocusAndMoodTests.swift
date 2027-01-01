import Foundation
import Testing
@testable import GameCore

@Suite struct QueenFocusAndMoodTests {
    @Test func livingResidentsAndQueenDefaultToNeutralMood() throws {
        var world = World(seed: 12)
        let snapshot = world.snapshot()
        #expect(snapshot.workers.allSatisfy { $0.mood == .neutral })
        #expect(snapshot.queen.mood == .neutral)
        world.people[0].isDead = true
        #expect(world.snapshot().workers.first { $0.id == world.people[0].id }?.mood == nil)
    }

    @Test func queenFocusCanBeSetSavedAndDefaultsForLegacySave() throws {
        let engine = GameEngine(world: World(seed: 18))
        #expect(engine.world.queenFocus == .some(.none))
        engine.setQueenFocus(.buildFarms)
        #expect(engine.snapshot.queen.focus == .buildFarms)
        let saved = try JSONEncoder().encode(engine.world)
        let restored = try JSONDecoder().decode(World.self, from: saved)
        #expect(restored.queenFocus == .buildFarms)

        var legacy = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        legacy.removeValue(forKey: "queenFocus")
        let oldWorld = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: legacy))
        #expect(oldWorld.queenFocus == nil)
        #expect(GameEngine(world: oldWorld).snapshot.queen.focus == .none)
    }

    @Test func riskFormulaMatchesStrictnessWeights() {
        let engine = GameEngine(world: World(seed: 42))
        for (index, strictness) in QueenStrictness.allCases.enumerated() {
            engine.setQueenStrictness(strictness)
            let formula = engine.snapshot.riskFormula!
            #expect(formula.generalWeight == Balance.riskGeneralWeights[index])
            #expect(formula.householdWeight == Balance.riskHouseholdWeights[index])
            #expect(formula.queenWeight == Balance.riskQueenWeights[index])
            #expect(formula.scale == Balance.riskWeightScale)
        }
    }
}
