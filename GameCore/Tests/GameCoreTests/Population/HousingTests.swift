import Testing
@testable import GameCore

@Suite struct HousingTests {
    @Test func vacantHouseTransfersStockExactlyAfterVacancyPeriod() {
        var w = World(seed: 21)
        w.people[0].isDead = true; w.people[1].isDead = true
        w.houses[0].wood = 7; w.houses[0].goods = 2
        w.coops = []; w.cats = []; w.gatherables = []; w.buildings = []
        let engine = GameEngine(world: w)
        let houseID = w.houses[0].id

        engine.world.minute = 0
        engine.updateVacantHouses() // sets vacantSince
        #expect(engine.world.houses.contains { $0.id == houseID })

        engine.world.minute = Balance.houseVacancyMinutes - 1
        engine.updateVacantHouses()
        #expect(engine.world.houses.contains { $0.id == houseID })

        let house = engine.world.houses.first { $0.id == houseID }!
        let queenFood = engine.world.queenFood
        let queenWood = engine.world.queenWood
        let queenGoods = engine.world.queenGoods
        let queenEarned = engine.world.queenEarned
        let houseFood = house.food
        let houseBudget = house.budget

        engine.world.minute = Balance.houseVacancyMinutes
        engine.updateVacantHouses()
        #expect(!engine.world.houses.contains { $0.id == houseID })
        #expect(engine.world.queenFood == queenFood + houseFood)
        #expect(engine.world.queenWood == queenWood + 7)
        #expect(engine.world.queenGoods == queenGoods + 2)
        #expect(engine.world.queenEarned == queenEarned + houseBudget)
    }
    @Test func assignedChildPreventsVacancy() {
        var w = World(seed: 24)
        w.people[0].kind = .child
        w.people[1].isDead = true
        let engine = GameEngine(world: w)
        engine.updateVacantHouses()
        #expect(engine.world.houses[0].vacantSince == nil)
    }
}
