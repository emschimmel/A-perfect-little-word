import Foundation
import Testing
@testable import GameCore

@Suite struct FairBuilderInterruptionTests {
    private func engine(firstMarket: Bool, bonusDays: [Int], fraction: Double = 1) -> GameEngine {
        var world = World(seed: 894)
        world.day = 62
        world.minute = Balance.dinnerMinute
        world.workStateDay = world.day
        let building = World.Building(id: world.nextID, name: "Project", type: .market,
                                      position: .init(x: 4, y: 4))
        world.nextID += 1
        if firstMarket {
            world.firstMarketProject = .init(building: building, workUnits: 3, workUnitRemainder: 0.25)
        } else {
            world.constructionProject = .init(building: building, isNew: true, targetLevel: 10,
                                              payerHouseID: nil, wood: 0, iron: 0, masonry: 0,
                                              workUnits: 3, workUnitRemainder: 0.25)
        }
        world.people[0].job = .init(kind: .builder, buildingID: building.id, skill: 6)
        world.people[0].job?.newspaperWorkFraction = fraction
        world.people[0].workedToday = true
        world.people[0].fairWorkBonusDays = bonusDays
        return GameEngine(world: world)
    }

    @Test(arguments: [false, true])
    func completedDayUsesSameCreditAsDayEndAndSurvivesReload(firstMarket: Bool) throws {
        for days in [[62], [61], []] {
            let engine = engine(firstMarket: firstMarket, bonusDays: days)
            let worker = engine.world.people[0]
            let expected = try #require(engine.creditedBuilderWork([worker], remainder: 0.25))
            #expect(expected.units == (days == [62] ? 115 : 105))
            #expect(engine.stageOrdinaryBuilderInterruption(residentID: worker.id))
            let restored = GameEngine(world: try JSONDecoder().decode(
                World.self, from: JSONEncoder().encode(engine.world)))
            let units = firstMarket ? restored.world.firstMarketProject?.workUnits :
                restored.world.constructionProject?.workUnits
            let remainder = firstMarket ? restored.world.firstMarketProject?.workUnitRemainder :
                restored.world.constructionProject?.workUnitRemainder
            #expect(units == 3 + expected.units)
            #expect(abs(try #require(remainder) - expected.remainder) < 1e-9)
            #expect(restored.world.people[0].workedToday == false)
            #expect(restored.stageOrdinaryBuilderInterruption(residentID: worker.id))
            #expect((firstMarket ? restored.world.firstMarketProject?.workUnits :
                restored.world.constructionProject?.workUnits) == units)
        }
    }

    @Test(arguments: [false, true])
    func completedFractionAndUnfinishedDayDoNotInventCredit(firstMarket: Bool) throws {
        let engine = engine(firstMarket: firstMarket, bonusDays: [62], fraction: 0.5)
        let workerID = engine.world.people[0].id
        #expect(engine.stageOrdinaryBuilderInterruption(residentID: workerID))
        let units = firstMarket ? engine.world.firstMarketProject?.workUnits :
            engine.world.constructionProject?.workUnits
        let remainder = firstMarket ? engine.world.firstMarketProject?.workUnitRemainder :
            engine.world.constructionProject?.workUnitRemainder
        #expect(units == 61)
        #expect(abs(try #require(remainder)) < 1e-9)

        let unfinished = self.engine(firstMarket: firstMarket, bonusDays: [62])
        unfinished.world.people[0].workedToday = false
        #expect(unfinished.stageOrdinaryBuilderInterruption(residentID: workerID))
        #expect((firstMarket ? unfinished.world.firstMarketProject?.workUnits :
            unfinished.world.constructionProject?.workUnits) == 3)
    }

    @Test(arguments: [false, true])
    func sendHomePreviewIsPureAndExecutionPreservesBonus(firstMarket: Bool) throws {
        let engine = engine(firstMarket: firstMarket, bonusDays: [62])
        let home = try #require(engine.world.people[0].homeID)
        let position = try #require(engine.world.houses.first { $0.id == home }?.position)
        engine.world.people[0].position = .init(x: position.x + 1, y: position.y)
        let workerID = engine.world.people[0].id
        _ = try engine.visitorSendResidentHomePreview(residentID: workerID).get()
        #expect((firstMarket ? engine.world.firstMarketProject?.workUnits :
            engine.world.constructionProject?.workUnits) == 3)
        _ = try engine.visitorSendResidentHome(residentID: workerID).get()
        #expect((firstMarket ? engine.world.firstMarketProject?.workUnits :
            engine.world.constructionProject?.workUnits) == 118)
        #expect(engine.world.people[0].workedToday == false)
    }
}
