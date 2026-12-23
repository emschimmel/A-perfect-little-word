import Testing
@testable import GameCore

@Suite struct WorkRulesTests {
    @Test func yieldsAndResourceMappings() {
        #expect(WorkRules.ObjectKind.tree.fullDayYield == 20)
        #expect(WorkRules.ObjectKind.iron.fullDayYield == 20)
        #expect(WorkRules.ObjectKind.stone.fullDayYield == 20)
        #expect(WorkRules.ObjectKind.wildAnimal.fullDayYield == 40)
        #expect(WorkRules.ObjectKind.plant.fullDayYield == 20)
        #expect(WorkRules.ObjectKind.wildAnimal.skill == .hunting)
        #expect(WorkRules.ObjectKind.plant.skill == .farming)
        #expect(WorkRules.ObjectKind.stone.resource == .stone)
    }

    @Test func productionFormulaAndRounding() {
        #expect(WorkRules.output(.craft, effectiveSkill: 1, buildingLevel: 1, mainBuildingLevel: 1) == 10)
        #expect(WorkRules.output(.craft, effectiveSkill: 40, buildingLevel: 20, mainBuildingLevel: 1) == 50)
        #expect(WorkRules.output(.farm, effectiveSkill: 1, buildingLevel: 1, mainBuildingLevel: 1) == 70)
        #expect(WorkRules.output(.farm, effectiveSkill: 40, buildingLevel: 20, mainBuildingLevel: 1) == 840)
        #expect(WorkRules.output(.farm, effectiveSkill: 40, buildingLevel: 20, mainBuildingLevel: 51) == 1260)
        #expect(WorkRules.output(.craft, effectiveSkill: 0, buildingLevel: 1, mainBuildingLevel: 1) == nil)
        #expect(WorkRules.output(.craft, effectiveSkill: 41, buildingLevel: 1, mainBuildingLevel: 1) == nil)
        #expect(WorkRules.output(.craft, effectiveSkill: 10, buildingLevel: 21, mainBuildingLevel: 1) == nil)
        #expect(WorkRules.output(.craft, effectiveSkill: 10, buildingLevel: 1, mainBuildingLevel: 0) == nil)
    }

    @Test func craftAllocationIsByIDAndRequiresCompleteInputs() {
        func request(_ id: ID, _ skill: Int, _ effective: Int? = nil) -> WorkRules.CraftRequest {
            .init(workerID: id, effectiveSkill: effective ?? skill, actualSkill: skill,
                  buildingLevel: 1, mainBuildingLevel: 1, isWoodworking: true)
        }
        let early = request(1, 21)
        let late = request(2, 1)
        let needed = WorkRules.output(.craft, effectiveSkill: 21, buildingLevel: 1, mainBuildingLevel: 1)!
        let reserved = WorkRules.reserveCrafts([late, early], raw: 20, nails: needed)
        #expect(reserved.map(\.workerID) == [1, 2])
        #expect(reserved[0].nails == needed && reserved[0].input == 10)
        let shortage = WorkRules.reserveCrafts([late, early], raw: 10, nails: needed - 1)
        #expect(shortage.map(\.workerID) == [2])
        let tool = WorkRules.reserveCrafts([request(3, 20, 21)], raw: 10, nails: 0)
        #expect(tool.count == 1 && tool[0].nails == 0)
    }

    @Test func replenishmentIsSeededAndCapped() {
        var a = SplitMix64(seed: 42)
        var b = SplitMix64(seed: 42)
        let values = (0..<100).map { _ in WorkRules.replenishment(existing: 0, collected: false, rng: &a)! }
        let other = (0..<100).map { _ in WorkRules.replenishment(existing: 0, collected: false, rng: &b)! }
        #expect(values == other)
        #expect(Set(values) == Set(0...4))
        #expect(WorkRules.replenishment(existing: 50, collected: true, rng: &a) == 0)
        #expect(WorkRules.replenishment(existing: 49, collected: true, rng: &a) == 1)
        #expect(WorkRules.replenishment(existing: 51, collected: true, rng: &a) == nil)
    }

    @Test func priorityAndSight() {
        #expect(WorkRules.score(.survival, queenIntervenes: false) > WorkRules.score(.household, queenIntervenes: false))
        #expect(WorkRules.score(.village, queenIntervenes: true) > WorkRules.score(.household, queenIntervenes: true))
        #expect(WorkRules.sightRadius(effectiveSkill: 1) == 1)
        #expect(WorkRules.sightRadius(effectiveSkill: 40) == 4)
        #expect(WorkRules.sightRadius(effectiveSkill: 0) == nil)
    }
}
