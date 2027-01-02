import Foundation
import Testing
@testable import GameCore

@Suite struct QueenResidentPlanRiskTests {
    private func fixture() throws -> (GameEngine, Int) {
        let engine = GameEngine(seed: 42)
        engine.world.queenFocus = .moreResidents
        engine.world.strictness = .extremelyStrict
        let woman = try #require(engine.world.people.first { $0.kind == .adult && $0.sex == .female })
        let house = try #require(engine.world.houses.firstIndex { $0.id == woman.homeID })
        engine.world.houses[house].food = 0
        engine.prepareQueenResidentPlans()
        let plan = try #require(engine.world.houses[house].queenResidentPlan)
        engine.world.houses[house].queenResidentPlan = .init(
            context: plan.context, interest: .queen, decision: .extremelyStrict)
        return (engine, house)
    }

    @Test func changedRiskReconsidersHouseholdPlanBeforeFoodDecision() throws {
        let (engine, index) = try fixture()
        engine.world.generalRiskLevel = 6
        engine.world.houses[index].riskLevel = 0
        let influence = engine.world.riskInfluence(for: engine.world.houses[index])
        var rng = engine.world.rng
        let roll = rng.nextUnit()
        let expected: World.OrdinaryWorkPlan.Interest = roll < influence.village ? .village :
            (roll < influence.village + influence.household ? .household : .queen)
        let result = engine.queenResidentFoodTarget(engine.world.houses[index])
        let plan = try #require(engine.world.houses[index].queenResidentPlan)
        #expect(plan.context.influence == influence)
        #expect(plan.interest == expected)
        #expect(result == (expected == .queen ? engine.householdDailyFoodNeed(engine.world.houses[index]) +
                           Balance.childFoodPerDay : 0))
        #expect(engine.world.rng == rng)
        _ = engine.queenResidentFoodTarget(engine.world.houses[index])
        #expect(engine.world.rng == rng)
    }

    @Test func obsoletePlanIsClearedWhenNeedDisappears() throws {
        let (engine, index) = try fixture()
        engine.world.houses[index].level = Balance.maximumHouseLevel
        engine.world.houses[index].food = 1_000
        let rng = engine.world.rng
        #expect(engine.queenResidentFoodTarget(engine.world.houses[index]) == 0)
        #expect(engine.world.houses[index].queenResidentPlan == nil)
        #expect(engine.world.rng == rng)
    }

    @Test func changedPlanIsSeededAcrossSaveAndPreservesPregnancyChance() throws {
        let (engine, index) = try fixture()
        engine.world.strictness = .friendly
        engine.world.generalRiskLevel = 6
        engine.world.houses[index].riskLevel = 6
        engine.world.houses[index].level = 3
        engine.world.houses[index].food = 1_000
        let house = engine.world.houses[index]
        let inputs = engine.world.birthInputs(for: house)
        let before = engine.world.birthScenario(home: house, inputs: inputs, decision: .friendly)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(engine.queenResidentFoodTarget(house) == restored.queenResidentFoodTarget(restored.world.houses[index]))
        #expect(engine.world.rng == restored.world.rng)
        let after = engine.world.birthScenario(home: engine.world.houses[index],
            inputs: engine.world.birthInputs(for: engine.world.houses[index]), decision: .friendly)
        #expect(before.chance == 1)
        #expect(after.chance == before.chance)
        #expect(after.blockers == before.blockers)
    }
}
