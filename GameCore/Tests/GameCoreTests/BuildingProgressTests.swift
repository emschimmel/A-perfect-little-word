import Testing
@testable import GameCore

@Suite struct BuildingProgressTests {
    @Test func fiveActualGainsUpgradeOnceAndRespectCap() {
        var w = World(seed: 55)
        w.buildings.append(.init(id: w.nextID, name: "Forge", type: .forge, position: GridPoint(x: 0, y: 0)))
        let id = w.nextID
        let e = GameEngine(world: w)
        for _ in 0..<4 { e.recordBuildingSkillGain(buildingID: id) }
        #expect(e.world.buildings.last!.level == 1)
        e.recordBuildingSkillGain(buildingID: id)
        #expect(e.world.buildings.last!.level == 2)
        #expect(e.world.buildings.last!.craftSkillGains == 0)
        e.world.buildings[e.world.buildings.count - 1].level = Balance.maximumProductionBuildingLevel
        for _ in 0..<5 { e.recordBuildingSkillGain(buildingID: id) }
        #expect(e.world.buildings.last!.level == Balance.maximumProductionBuildingLevel)
    }
    @Test func fiveBuilderGainsCompleteFirstMarketOnlyAtDayEnd() {
        let e = GameEngine(seed: 3)
        e.world.buildings.removeAll { $0.type == .market }
        e.world.firstMarketBuilt = false
        e.world.firstMarketEligibleDay = 1
        e.prepareFirstMarket()
        let id = e.world.firstMarketProject!.building.id
        for _ in 0..<5 { e.recordBuildingSkillGain(buildingID: id) }
        #expect(!e.world.buildings.contains { $0.id == id })
        e.finishFirstMarketWork()
        #expect(e.world.buildings.first { $0.id == id }?.level == 1)
    }
}
