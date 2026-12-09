import Testing
@testable import GameCore

@Suite struct HousingTests {
    @Test func vacantHouseTransfersStockExactlyAfterTwoDays() {
        var w = World(seed: 21)
        w.people[0].isDead = true; w.people[1].isDead = true
        w.houses[0].wood = 7; w.houses[0].goods = 2
        w.coops = []; w.cats = []; w.gatherables = []; w.buildings = []
        let engine = GameEngine(world: w)
        engine.advance(minutes: Balance.houseVacancyMinutes - 1)
        #expect(engine.world.houses.contains { $0.id == w.houses[0].id })
        let food = engine.world.queenFood
        let houseFood = engine.world.houses.first { $0.id == w.houses[0].id }!.food
        engine.advance(minutes: 1)
        #expect(!engine.world.houses.contains { $0.id == w.houses[0].id })
        #expect(engine.world.queenFood == food + houseFood)
        #expect(engine.world.queenWood == 7 && engine.world.queenGoods == 2)
        #expect(engine.world.queenEarned == 206)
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
