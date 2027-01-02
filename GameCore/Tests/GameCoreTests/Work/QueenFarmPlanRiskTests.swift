import Foundation
import Testing
@testable import GameCore

@Suite struct QueenFarmPlanRiskTests {
    private func fixture() -> GameEngine {
        let engine = GameEngine(seed: 42)
        engine.world.queenFocus = .buildFarms
        engine.world.strictness = .extremelyStrict
        engine.world.houses[1].position = engine.world.houses[0].position
        for i in engine.world.people.indices {
            engine.world.people[i].skills = []
        }
        for (index, level) in [(0, 10), (2, 20)] {
            engine.world.people[index].skills = [.init(skill: .buildingEfficiency, level: level)]
        }
        let site = engine.world.houses[0].position
        let building = World.Building(id: engine.world.nextID, name: "Farm", type: .farmPlants, position: site)
        engine.world.constructionProject = .init(building: building, isNew: true,
            targetLevel: 1, payerHouseID: nil, wood: 10, iron: 10, masonry: 10, workUnits: 30)
        let participants = [0, 2].map { index in
            let person = engine.world.people[index]
            let home = engine.world.houses.first { $0.id == person.homeID }!
            return World.QueenFarmPlan.Participant(id: person.id,
                skill: index == 0 ? 10 : 20, influence: engine.world.riskInfluence(for: home))
        }.sorted { $0.id < $1.id }
        let option = World.QueenFarmPlan.Option(buildingID: nil, level: 1, position: site,
                                                builderIDs: participants.map(\.id))
        let context = World.QueenFarmPlan.Context(participants: participants, options: [option],
            strictness: engine.world.strictness, queenMood: engine.world.resolvedQueenMood(),
            queenGoodMood: engine.world.queenGoodMood)
        engine.world.queenFarmPlan = .init(context: context, interest: .queen,
            decision: .extremelyStrict, option: option, projectID: building.id)
        return engine
    }

    @Test func unchangedPlanSurvivesSaveWithoutNewInterestDraw() throws {
        let engine = fixture()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let first = try #require(engine.queenFarmPriorityBuilder(prohibitions: []))
        let second = try #require(restored.queenFarmPriorityBuilder(prohibitions: []))
        #expect(first.personID == second.personID)
        #expect(first.projectID == second.projectID)
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.queenFarmPlan?.interest == .queen)
        #expect(engine.world.constructionProject?.workUnits == 30)
    }

    @Test func changedInfluenceRedrawsUsingSkillWeightedHouseholds() throws {
        let engine = fixture()
        engine.world.houses[0].riskLevel = 6
        engine.world.houses[1].riskLevel = 0
        engine.world.generalRiskLevel = 6
        var rng = engine.world.rng
        let roll = rng.nextUnit()
        let people = try #require(engine.world.queenFarmPlan).context.participants
        let influence = people.map { participant in
            engine.world.riskInfluence(for: engine.world.houses.first {
                $0.id == engine.world.people.first { $0.id == participant.id }!.homeID
            }!)
        }
        let total = Double(people.reduce(0) { $0 + $1.skill })
        let village = zip(people, influence).reduce(0.0) { $0 + Double($1.0.skill) * $1.1.village } / total
        let household = zip(people, influence).reduce(0.0) { $0 + Double($1.0.skill) * $1.1.household } / total
        let expected: World.OrdinaryWorkPlan.Interest =
            roll < village ? .village : (roll < village + household ? .household : .queen)
        _ = engine.queenFarmPriorityBuilder(prohibitions: [])
        #expect(engine.world.queenFarmPlan?.interest == expected)
        #expect(engine.world.constructionProject?.workUnits == 30)
        #expect(engine.world.queenFarmPlan?.projectID == engine.world.constructionProject?.building.id)
    }

    @Test func lossAndReturnOfBuildersReconsidersWithoutCancelling() throws {
        let engine = fixture()
        engine.world.people[0].pregnancyDueDay = engine.world.day + 1
        engine.world.people[2].divineSleeping = true
        let rng = engine.world.rng
        #expect(engine.queenFarmPriorityBuilder(prohibitions: []) == nil)
        #expect(engine.world.rng == rng)
        #expect(engine.world.queenFarmPlan?.context.participants.isEmpty == true)
        #expect(engine.world.constructionProject?.workUnits == 30)
        engine.world.people[0].pregnancyDueDay = nil
        _ = engine.queenFarmPriorityBuilder(prohibitions: [])
        #expect(engine.world.queenFarmPlan?.context.participants.map(\.id) == [engine.world.people[0].id])
        #expect(engine.world.rng != rng)
        #expect(engine.world.constructionProject?.workUnits == 30)
    }
}
