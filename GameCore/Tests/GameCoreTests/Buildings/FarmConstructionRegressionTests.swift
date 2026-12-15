import Testing
@testable import GameCore

@Suite struct FarmConstructionRegressionTests {
    @Test func newVillageBuildsFarmWithoutWastingMaterialsOnUnusableHouses() {
        let engine = GameEngine(seed: 42)
        #expect(engine.workplaceBuildings(.farm).isEmpty)
        var farmBuilt = false
        for _ in 0..<30 where !engine.world.gameOver && engine.world.failure == nil && !farmBuilt {
            engine.advance(minutes: Balance.minutesPerDay)
            farmBuilt = !engine.workplaceBuildings(.farm).isEmpty
            if !farmBuilt { #expect(engine.world.houses.count == 2) }
        }
        #expect(engine.world.failure == nil)
        #expect(!engine.world.gameOver)
        #expect(farmBuilt)
    }

    @Test func fullStarterHousesDoNotCauseUnusableNewHouse() throws {
        // D-595: seed 23 keeps seed 7's group order (seed % 8) with a new-building
        // site within 30 walking minutes of house 0; seed 7's site (9,0) is not.
        let engine = GameEngine(seed: 23)
        engine.world.queenWood = 100
        engine.world.queenIron = 100
        engine.world.queenStone = 100
        engine.world.houses[0].food = 100
        engine.world.houses[1].food = 0
        #expect(!engine.newHouseCanFreeSlot())
        #expect(engine.workplaceProductShortage(.farm))
        let project = try #require(engine.prepareConstruction(for: engine.world.people[0]))
        #expect(project.isNew)
        #expect([.farmPlants, .farmAnimals].contains(project.building.type)) // farm type is drawn (D-340)
    }
}
