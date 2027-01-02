import Foundation
import Testing
@testable import GameCore

@Suite struct BuilderEggErrandTests {
    private func fixture(firstMarket: Bool = false) throws -> World {
        var world = World(seed: 815)
        world.minute = Balance.workStartMinute + 30
        let coop = try #require(world.buildings.first { $0.id == world.coops[0].buildingID })
        let position = GridPoint(x: coop.position.x + 1, y: coop.position.y)
        let building = World.Building(id: world.nextID, name: "Project", type: .market, position: position)
        world.nextID += 1
        if firstMarket {
            world.firstMarketProject = .init(building: building, workUnits: 3)
        } else {
            world.constructionProject = .init(building: building, isNew: true, targetLevel: 10,
                                              payerHouseID: nil, wood: 7, iron: 2, masonry: 1, workUnits: 3)
        }
        world.people[0].position = position
        world.people[0].job = .init(kind: .builder, buildingID: building.id, skill: 1,
                                    returnMinute: Balance.dinnerMinute)
        world.people[0].skills = [.init(skill: .buildingEfficiency, level: 1)]
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = 3
        let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
        world.coops[0].eggs = [.init(id: world.nextID, motherID: hen.id)]
        world.nextID += 1
        world.coops[0].collections = [.init(id: world.people[0].id, minute: world.minute)]
        return world
    }

    @Test(arguments: [false, true])
    func eggTripRetainsBuilderExperienceAndFullDay(firstMarket: Bool) throws {
        let world = try fixture(firstMarket: firstMarket)
        let engine = GameEngine(world: world)
        let baseline = GameEngine(world: world)
        engine.advanceCoops()
        #expect(engine.world.people[0].workErrandState?.phase == .toCoop)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))

        for item in [engine, replay, baseline] {
            for _ in 0..<20 {
                item.world.minute += 1
                item.advanceOrdinaryBuilderExperience()
                item.advanceWorkMinute()
            }
            #expect(item.world.failure == nil)
            #expect(item.world.people[0].workErrand == nil)
            #expect(item.world.people[0].position == world.people[0].position)
        }
        let xp = try #require(engine.world.people[0].skillExperience?.first { $0.skill == .buildingEfficiency }?.xp)
        let baselineXP = try #require(baseline.world.people[0].skillExperience?.first { $0.skill == .buildingEfficiency }?.xp)
        let replayXP = try #require(replay.world.people[0].skillExperience?.first { $0.skill == .buildingEfficiency }?.xp)
        #expect(xp == baselineXP)
        #expect(xp == replayXP)
        #expect(engine.world.people[0].residentFarmSettlement?.carriedResources?.first?.amount == 3)
        #expect(engine.world.coops[0].eggs.isEmpty)
        if !firstMarket {
            #expect(engine.world.constructionProject?.wood == 7)
            #expect(engine.world.constructionProject?.iron == 2)
            #expect(engine.world.constructionProject?.masonry == 1)
        }
        for item in [engine, baseline] {
            let minute = item.world.minute
            item.world.people[0].job?.returnMinute = minute
            item.advanceWorkMinute()
            #expect(item.world.people[0].workedToday)
            if firstMarket { item.finishFirstMarketWork() }
            else { item.finishConstructionDay() }
        }
        let units = firstMarket ? engine.world.firstMarketProject?.workUnits : engine.world.constructionProject?.workUnits
        let baselineUnits = firstMarket ? baseline.world.firstMarketProject?.workUnits : baseline.world.constructionProject?.workUnits
        #expect(units == baselineUnits)
        #expect(units != 3)
        if firstMarket && units == nil {
            #expect(engine.world.buildings.contains { $0.id == world.people[0].job?.buildingID })
        }
    }

    @Test(arguments: [false, true])
    func interruptionSendsBuilderHomeWithoutLosingProperty(afterCollection: Bool) throws {
        let engine = GameEngine(world: try fixture())
        engine.advanceCoops()
        if afterCollection {
            for _ in 0..<Balance.workErrandMaximumMinutes where engine.world.people[0].workErrandState?.phase == .toCoop {
                engine.world.minute += 1
                engine.advanceOrdinaryBuilderExperience()
                engine.advanceWorkMinute()
            }
        }
        #expect(engine.world.people[0].workErrandState?.phase == (afterCollection ? .returning : .toCoop))
        let homeID = try #require(engine.world.people[0].homeID)
        let originalWood = try #require(engine.world.houses.first { $0.id == homeID }).wood
        let originalFood = try #require(engine.world.houses.first { $0.id == homeID }).food
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let beforePreview = try encoder.encode(engine.world)
        let residentID = engine.world.people[0].id
        _ = try engine.visitorSendResidentHomePreview(residentID: residentID).get()
        #expect(try encoder.encode(engine.world) == beforePreview)
        _ = try engine.visitorSendResidentHome(residentID: residentID).get()
        #expect(engine.world.constructionProject?.wood == 7)
        #expect(engine.world.constructionProject?.workUnits == 3)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: encoder.encode(engine.world)))
        for item in [engine, replay] {
            for _ in 0..<Balance.workErrandMaximumMinutes where item.world.people[0].journey != nil {
                item.world.minute += 1
                item.advanceWorkMinute()
            }
            #expect(item.world.failure == nil)
            #expect(item.world.people[0].journey == nil)
            #expect(item.world.people[0].workErrand == nil)
            #expect(item.world.houses.first { $0.id == homeID }?.wood == originalWood + 3)
            #expect(item.world.houses.first { $0.id == homeID }?.food == originalFood)
            #expect(item.world.coops[0].eggs.count == (afterCollection ? 0 : 1))
        }
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))
    }
}
