import Foundation
import Testing
@testable import GameCore

@Suite struct RestaurantRiskPlanTests {
    private func fixture(seed: UInt64 = 42) -> GameEngine {
        let engine = GameEngine(seed: seed)
        engine.world.buildings.removeAll {
            [.restaurant, .huntingOffice, .farmPlants, .farmAnimals].contains($0.type)
        }
        engine.world.houses[1].position = engine.world.houses[0].position
        engine.world.houses[0].riskLevel = 0
        engine.world.houses[1].riskLevel = 6
        engine.world.generalRiskLevel = 6
        for i in engine.world.people.indices { engine.world.people[i].skills = [] }
        engine.world.people[0].skills = [.init(skill: .buildingEfficiency, level: 10)]
        engine.world.people[2].skills = [.init(skill: .buildingEfficiency, level: 20)]
        engine.world.queenWood = 1_000
        engine.world.queenIron = 1_000
        engine.world.queenStone = 1_000
        return engine
    }

    @Test func drawsWithProportionalEligibleBuildersAndRetainsPlan() throws {
        let engine = fixture()
        let site = engine.world.houses[0].position
        var rng = engine.world.rng
        let roll = rng.nextUnit()
        let a = engine.world.riskInfluence(for: engine.world.houses[0])
        let b = engine.world.riskInfluence(for: engine.world.houses[1])
        let village = (a.village * 10 + b.village * 20) / 30
        let household = (a.household * 10 + b.household * 20) / 30
        let expected: World.OrdinaryWorkPlan.Interest = roll < village ? .village :
            (roll < village + household ? .household : .queen)
        let permitted = engine.restaurantConstructionPermittedByVillagePlan(at: site)
        let plan = try #require(engine.world.restaurantConstructionPlan)
        #expect(plan.context.participants.map(\.buildingSkill) == [10, 20])
        #expect(plan.interest == expected)
        #expect(permitted == (expected != .village))
        #expect(engine.world.rng == rng)
        #expect(engine.restaurantConstructionPermittedByVillagePlan(at: site) == permitted)
        #expect(engine.world.rng == rng)
    }

    @Test func materialsAndExistingProhibitionsDetermineParticipants() throws {
        let engine = fixture()
        engine.world.people[0].skills = [.init(skill: .buildingEfficiency, level: 1)]
        engine.world.people[2].skills = [.init(skill: .buildingEfficiency, level: 40)]
        let lowCost = engine.projectMaterials(level: Balance.starterLevel, skill: 1)
        let highCost = engine.projectMaterials(level: Balance.starterLevel, skill: 40)
        #expect(lowCost.0 > highCost.0)
        engine.world.queenWood = highCost.0
        engine.world.queenIron = highCost.1
        engine.world.queenStone = highCost.2
        let site = engine.world.houses[0].position
        _ = engine.restaurantConstructionPermittedByVillagePlan(at: site)
        #expect(engine.world.restaurantConstructionPlan?.context.participants.map(\.personID) ==
                [engine.world.people[2].id])

        engine.world.queenWood = lowCost.0
        engine.world.queenIron = lowCost.1
        engine.world.queenStone = lowCost.2
        _ = engine.restaurantConstructionPermittedByVillagePlan(at: site)
        #expect(engine.world.restaurantConstructionPlan?.context.participants.map(\.personID) ==
                [engine.world.people[0].id, engine.world.people[2].id])
        engine.world.foodWageProhibitions = [
            .init(personID: engine.world.people[2].id, profession: .builder, effectiveDay: engine.world.day)
        ]
        _ = engine.restaurantConstructionPermittedByVillagePlan(at: site)
        #expect(engine.world.restaurantConstructionPlan?.context.participants.map(\.personID) ==
                [engine.world.people[0].id])
        engine.world.queenWood = 0
        let rng = engine.world.rng
        #expect(!engine.restaurantConstructionPermittedByVillagePlan(at: site))
        #expect(engine.world.restaurantConstructionPlan == nil)
        #expect(engine.world.rng == rng)
    }

    @Test func restaurantPreferenceIsInterestSpecificAndSurvivesRestore() throws {
        let template = fixture()
        let a = template.world.riskInfluence(for: template.world.houses[0])
        let b = template.world.riskInfluence(for: template.world.houses[1])
        let village = (a.village * 10 + b.village * 20) / 30
        let household = (a.household * 10 + b.household * 20) / 30
        var seeds: [String: UInt64] = [:]
        for seed in UInt64(0)..<100 {
            var rng = SplitMix64(seed: seed)
            let roll = rng.nextUnit()
            let name = roll < village ? "village" : (roll < village + household ? "household" : "queen")
            if seeds[name] == nil { seeds[name] = seed }
        }
        #expect(seeds.count == 3)
        var seen = Set<String>()
        for name in ["village", "household", "queen"] {
            let seed = try #require(seeds[name])
            let engine = fixture()
            engine.world.rng = SplitMix64(seed: seed)
            let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
            let site = engine.world.houses[0].position
            let permitted = engine.restaurantConstructionPermittedByVillagePlan(at: site)
            #expect(permitted == restored.restaurantConstructionPermittedByVillagePlan(at: site))
            #expect(engine.world.rng == restored.world.rng)
            let interest = try #require(engine.world.restaurantConstructionPlan?.interest)
            switch interest {
            case .village: seen.insert("village"); #expect(!permitted)
            case .household: seen.insert("household"); #expect(permitted)
            case .queen: seen.insert("queen"); #expect(permitted)
            }
        }
        #expect(seen == ["village", "household", "queen"])
    }

    @Test func capacityPlannerUsesInterestSpecificDecision() throws {
        let villageEngine = fixture(seed: 13)
        villageEngine.world.people[2].skills = []
        let site = try #require(villageEngine.world.newBuildingPosition())
        #expect(villageEngine.residentTravelMinutes(from: villageEngine.world.houses[0].position,
            to: site, departingAt: villageEngine.departureMinute) != nil)
        let householdEngine = GameEngine(world: villageEngine.world)
        let influence = villageEngine.world.riskInfluence(for: villageEngine.world.houses[0])
        let seeds = (UInt64(0)..<100).map { seed -> (UInt64, Double) in
            var rng = SplitMix64(seed: seed)
            return (seed, rng.nextUnit())
        }
        villageEngine.world.rng = SplitMix64(seed: try #require(seeds.first { $0.1 < influence.village }?.0))
        householdEngine.world.rng = SplitMix64(seed: try #require(seeds.first {
            $0.1 >= influence.village && $0.1 < influence.village + influence.household
        }?.0))
        #expect(villageEngine.prepareCapacityProject(.restaurant, builderLevel: 10) { _ in true } == nil)
        #expect(villageEngine.world.restaurantConstructionPlan?.interest == .village)
        let project = try #require(householdEngine.prepareCapacityProject(.restaurant, builderLevel: 10) { _ in true })
        #expect(householdEngine.world.restaurantConstructionPlan?.interest == .household)
        #expect(project.isNew && project.building.type == .restaurant)
        #expect(householdEngine.world.constructionProject(id: project.building.id) != nil)
    }
}
