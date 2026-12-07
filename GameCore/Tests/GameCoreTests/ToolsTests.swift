import Foundation
import Testing
@testable import GameCore

@Suite struct ToolsTests {
    @Test func toolAllocationBonusAndSavedExpiry() throws {
        var w = World(seed: 9)
        w.houses[0].tools = [.pickaxe]
        let e = GameEngine(world: w)
        e.allocateTool(0, for: .iron)
        #expect(e.effectiveSkill(0, job: .iron, actual: 10) == 11)
        #expect(e.effectiveSkill(0, job: .stone, actual: 40) == 40)
        #expect(e.world.people[0].tools.first?.firstUseDay == nil)
        e.world.day = 5; e.useTool(0, kind: .pickaxe)
        let saved = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        let restored = GameEngine(world: saved)
        restored.world.day = 14; restored.expireTools()
        #expect(restored.world.people[0].tools.count == 1)
        restored.world.day = 15; restored.expireTools()
        #expect(restored.world.people[0].tools.isEmpty)
    }
    @Test func pencilDoesNotBoostTeachingEfficiency() {
        var w = World(seed: 4)
        w.houses[0].tools = [.pencil]
        let e = GameEngine(world: w)
        e.allocateTool(0, for: .teacher)
        #expect(e.effectiveSkill(0, job: .teacher, actual: 10) == 10)
        e.pencilRoll(0, skill: .teaching)
        #expect(e.world.people[0].tools.first?.firstUseDay == 1)
    }
    @Test func toolsAreTradedAndDelivered() {
        var w = World(seed: 9)
        w.houses[0].food = 30
        w.houses[0].tools = [.pickaxe, .pickaxe]
        w.people[0].skills = []; w.people[1].skills = []
        w.houses[1].food = 50; w.houses[1].budget = 400
        w.people[2].skills = [.init(skill: .ironGathering, level: 1)]
        let market = World.Building(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 1))
        w.buildings.append(market); w.nextID += 1
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        e.world.people[2].position = market.position
        e.buyFood(2)
        #expect(e.world.people[2].carriedTools == [.pickaxe])
        #expect(e.world.houses[1].budget == 100)
        #expect(e.world.marketDay?.offers.first?.remaining == 1)
    }
    @Test func craftspersonProducesNeededTools() {
        var w = World(seed: 5)
        w.firstMarketEligibleDay = nil
        w.buildings = [World.Building(id: w.nextID, name: "Forge", type: .forge, position: GridPoint(x: 4, y: 1))]
        w.nextID += 1
        w.people[0].skills = [.init(skill: .ironWorking, level: 10), .init(skill: .farming, level: 1)]
        for i in 1..<w.people.count { w.people[i].isDead = true }
        w.houses[0].food = 100; w.houses[0].iron = 10
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.dinnerMinute)
        #expect(e.world.houses[0].tools.contains(.shovel))
    }
    @Test func strictQueenOverridesOrdinarySkillPreference() {
        var w = World(seed: 11)
        w.firstMarketEligibleDay = nil
        w.houses[0].food = 100; w.houses[1].food = 100
        w.people[0].skills = [.init(skill: .woodGathering, level: 10), .init(skill: .ironGathering, level: 1)]
        w.queenWood = 10; w.queenIron = 0; w.queenStone = 5
        let friendly = GameEngine(world: w)
        friendly.assignJobs()
        w.strictness = .lessEasy
        let strict = GameEngine(world: w)
        strict.assignJobs()
        #expect(friendly.world.people[0].job?.kind == .wood)
        #expect(strict.world.people[0].job?.kind == .iron)
    }
}
