import Foundation
import Testing
@testable import GameCore

@Suite struct MarketTests {
    private func fixture() -> World {
        var w = World(seed: 123)
        w.buildings.append(.init(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        w.nextID += 1
        w.people[0].skills = [SkillLevel(skill: .trading, level: 10)]
        w.people[1].skills = []
        w.people[2].skills = [SkillLevel(skill: .ironGathering, level: 10), SkillLevel(skill: .farming, level: 1)]
        w.people[3].skills = [SkillLevel(skill: .stoneGathering, level: 10), SkillLevel(skill: .farming, level: 1)]
        w.houses[0].food = 100
        w.houses[1].food = 10
        return w
    }

    @Test func offersReserveAndQueenDeliversAndPaysOnReturn() throws {
        let engine = GameEngine(world: fixture())
        engine.advance(minutes: Balance.departureMinute)
        let offer = try #require(engine.world.marketDay?.offers.first)
        #expect(offer.resource == .food && offer.price == 11)
        #expect(engine.world.houses[0].food == 40)
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .food }?.amount == 180)
        let start = engine.world.houses[0].budget
        let close = try #require(engine.world.marketDay?.closeMinute)
        engine.advance(minutes: close - Balance.queenShoppingBeforeClose - engine.world.minute)
        #expect(engine.world.queenSpent > 0)
        #expect(engine.world.houses[0].budget == start)
        #expect(engine.world.marketDay!.queenFood > 0)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        restored.advance(minutes: Balance.dinnerMinute - restored.world.minute)
        #expect(engine.world.queenFood > 80)
        #expect(engine.world.houses[0].budget > start)
        #expect(engine.world.queenSpent == restored.world.queenSpent)
        #expect(engine.world.houses.map(\.food) == restored.world.houses.map(\.food))
        #expect(engine.world.rng == restored.world.rng)
    }

    @Test func workersBuyBeforeQueenAndCarryFoodHome() throws {
        var w = fixture()
        w.people[2].skills = [SkillLevel(skill: .farming, level: 1)]
        w.people[3].skills = [SkillLevel(skill: .farming, level: 1)]
        w.gatherables = []
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.workStartMinute + 20)
        let offer = try #require(engine.world.marketDay?.offers.first)
        #expect(offer.sold > 0)
        #expect(engine.world.queenSpent == 0)
        #expect(engine.world.houses[1].food > 0)
        #expect(engine.world.houses[1].budget < w.houses[1].budget)
        #expect(engine.world.houses[0].budget == w.houses[0].budget)
    }

    @Test func unusedMarketCollapsesAfterTwoDays() {
        var w = fixture()
        for i in w.people.indices { w.people[i].skills = [] }
        for i in w.houses.indices { w.houses[i].food = 0 }
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.minutesPerDay)
        #expect(engine.world.buildings.contains { $0.type == .market && $0.unusedDays == 1 })
        engine.advance(minutes: Balance.minutesPerDay)
        #expect(!engine.world.buildings.contains { $0.type == .market })
    }

    @Test func firstMarketStartsNextDayAndOpensFollowingDay() throws {
        var world = World(seed: 777)
        world.gatherables = []
        for i in world.people.indices { world.people[i].skills = [SkillLevel(skill: .buildingEfficiency, level: 5), SkillLevel(skill: .farming, level: 1)] }
        world.houses[0].food = 100
        world.houses[1].food = 100
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.minutesPerDay + Balance.breakfastMinute - 1)
        #expect(engine.world.firstMarketProject == nil)
        #expect(engine.world.queenSpent == 0)
        engine.advance(minutes: 1)
        #expect(engine.world.firstMarketProject != nil)
        let site = try #require(engine.world.firstMarketProject?.building.position)
        #expect(engine.world.roads.contains { abs($0.x - site.x) + abs($0.y - site.y) == 1 })
        #expect(!engine.world.roads.contains(site))
        #expect(engine.world.queenSpent == Balance.firstMarketCost)
        #expect(engine.world.queenWood == 0 && engine.world.queenIron == 0 && engine.world.queenStone == 0)
        #expect(engine.snapshot.market == nil)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: Balance.minutesPerDay - engine.world.minute)
        restored.advance(minutes: Balance.minutesPerDay - restored.world.minute)
        #expect(engine.world.firstMarketBuilt)
        #expect(engine.snapshot.market != nil)
        #expect(engine.world.queenSpent == restored.world.queenSpent)
        #expect(engine.world.rng == restored.world.rng)
    }

    @Test func untrainedSellerOffersOnlySurplusAndMarketClosesForReturn() throws {
        var w = fixture()
        w.people[0].skills = []
        w.people[1].skills = [SkillLevel(skill: .hunting, level: 10)]
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.departureMinute)
        let day = try #require(engine.world.marketDay)
        let offer = try #require(day.offers.first)
        #expect(offer.sellerID == w.people[0].id)
        #expect(offer.price == Balance.basicMarketPrice)
        #expect(engine.world.houses[0].food == 40)
        #expect(engine.snapshot.market?.isOpen == false)
        engine.advance(minutes: Balance.workStartMinute - engine.world.minute)
        #expect(engine.snapshot.market?.isOpen == true)
        engine.advance(minutes: day.closeMinute - engine.world.minute)
        #expect(engine.snapshot.market?.isOpen == false)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.people[0].position == nil)
    }

    @Test func noMarketNoTrade() {
        var world = World(seed: 42)
        world.firstMarketEligibleDay = nil
        world.houses = []
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.minutesPerDay)
        #expect(engine.world.queenSpent == 0)
        #expect(engine.world.queenFood == 80)
        #expect(engine.snapshot.market == nil)
    }
}
