import Foundation
import Testing
@testable import GameCore

@Suite struct EarlyHouseUpgradeTests {
    @Test func earlyLevelsUseOnlyDiscountedWoodAndLevelFourUsesAllMaterials() {
        let engine = GameEngine(seed: 8)
        for skill in [1, 5, 40] {
            for level in [2, 3] {
                let costs = engine.houseUpgradeMaterials(level: level, skill: skill)
                let normal = engine.projectMaterials(level: level, skill: skill)
                #expect(costs.0 == normal.0 && costs.1 == 0 && costs.2 == 0)
            }
            let levelFour = engine.houseUpgradeMaterials(level: 4, skill: skill)
            let normal = engine.projectMaterials(level: 4, skill: skill)
            #expect(levelFour.0 == normal.0 && levelFour.1 == normal.1 && levelFour.2 == normal.2)
            #expect(normal.1 > 0 && normal.2 > 0)
        }
    }

    @Test func woodAndCoinsStartEarlyUpgradeWithoutIronOrBricks() throws {
        for level in [1, 2] {
            var world = World(seed: 8)
            world.firstMarketEligibleDay = nil
            world.houses[0].level = level
            world.houses[0].wood = 100
            world.houses[0].iron = 0
            world.houses[0].bricks = 0
            let engine = GameEngine(world: world)
            let house = engine.world.houses[0]
            let need = try #require(engine.upgradeRequirements(house))
            #expect(need.iron == 0 && need.bricks == 0)
            let expected = engine.houseUpgradeMaterials(level: level + 1, skill: engine.skill(engine.world.people[0], .buildingEfficiency))
            let project = try #require(engine.prepareConstruction(for: engine.world.people[0], housingOnly: true))
            #expect(!project.isNew && project.targetLevel == level + 1)
            #expect(project.wood == expected.0 && project.iron == 0 && project.masonry == 0)
            #expect(engine.world.houses[0].wood == house.wood - expected.0)
            #expect(engine.world.houses[0].budget == house.budget - (level + 1) * Balance.constructionCoinsPerLevel)
        }
    }

    @Test func alreadyStartedProjectRetainsItsSavedRequirementsOnRestart() throws {
        var world = World(seed: 8)
        let house = world.houses[0]
        world.houses[0].wood = 20
        world.houses[0].iron = 10
        world.houses[0].bricks = 10
        let building = World.Building(id: house.id, name: house.name, type: .house, position: house.position, level: house.level)
        world.constructionProject = .init(building: building, isNew: false, targetLevel: 2,
                                          payerHouseID: house.id, wood: 20, iron: 10, masonry: 10,
                                          needsRestartPayment: true)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        let engine = GameEngine(world: restored)
        let need = try #require(engine.upgradeRequirements(engine.world.houses[0]))
        #expect(need.wood == 20 && need.iron == 10 && need.bricks == 10)
        let project = try #require(engine.prepareConstruction(for: engine.world.people[0]))
        #expect(project.iron == 10 && project.masonry == 10)
        #expect(engine.world.houses[0].iron == 0 && engine.world.houses[0].bricks == 0)
    }
}
