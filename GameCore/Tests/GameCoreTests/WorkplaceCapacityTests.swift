import Foundation
import Testing
@testable import GameCore

@Suite struct WorkplaceCapacityTests {
    private func setSkill(_ e: GameEngine, _ i: Int, _ skill: Skill, _ level: Int) {
        if let k = e.world.people[i].skills.firstIndex(where: { $0.skill == skill }) {
            e.world.people[i].skills[k].level = level
        } else {
            e.world.people[i].skills.append(SkillLevel(skill: skill, level: level))
        }
    }

    private func engine(seed: UInt64 = 8) -> GameEngine {
        let e = GameEngine(seed: seed)
        e.world.firstMarketEligibleDay = nil
        return e
    }

    private func wood(_ e: GameEngine) -> World.Building { e.workplaceBuildings(.wood)[0] }

    @Test func streakNeedsTwoConsecutiveDaysAndResets() {
        var s = WorkplaceCapacity.advance([], demand: [.wood, .farm])
        #expect(WorkplaceCapacity.needed(s).isEmpty)
        s = WorkplaceCapacity.advance(s, demand: [.wood])
        #expect(WorkplaceCapacity.needed(s) == [.wood])
        s = WorkplaceCapacity.advance(s, demand: [.wood])
        #expect(s == [.init(group: .wood, days: 2)]) // capped
        s = WorkplaceCapacity.advance(s, demand: [])
        s = WorkplaceCapacity.advance(s, demand: [.wood])
        #expect(WorkplaceCapacity.needed(s).isEmpty) // a gap restarts the count
    }

    @Test func assignmentWithoutWorkDoesNotFillAWorkplace() {
        let e = engine()
        let office = wood(e)
        e.world.people[0].job = .init(kind: .wood, buildingID: office.id, skill: 1)
        #expect(e.workplaceOccupancy(office, group: .wood) == 0)
        #expect(!e.workplaceGroupFull(.wood))
        e.world.people[0].workedToday = true
        #expect(e.workplaceOccupancy(office, group: .wood) == 1)
        #expect(e.workplaceGroupFull(.wood)) // level 1 has one place
    }

    @Test func demandNeedsShortageFullPlacesAndAnUnfilledWorker() {
        let e = engine()
        let office = wood(e)
        e.world.queenWood = 0
        for i in e.world.people.indices { e.world.people[i].job = nil; e.world.people[i].workedToday = false }
        setSkill(e, 0, .woodGathering, 1); setSkill(e, 1, .woodGathering, 1)
        e.world.people[0].job = .init(kind: .wood, buildingID: office.id, skill: 1)
        e.world.people[0].workedToday = true
        #expect(e.workplaceCapacityDemand(.wood))
        e.world.queenWood = 1_000 // no shortage
        e.world.houses.indices.forEach { e.world.houses[$0].wood = 1_000 }
        #expect(!e.workplaceCapacityDemand(.wood))
        e.world.queenWood = 0
        e.world.people[1].job = .init(kind: .iron, buildingID: nil, skill: 1) // placed elsewhere
        e.world.people[2].job = .init(kind: .iron, buildingID: nil, skill: 1)
        e.world.people[3].job = .init(kind: .iron, buildingID: nil, skill: 1)
        #expect(!e.workplaceCapacityDemand(.wood)) // nobody left without a place
        e.world.people[1].job = nil
        e.world.people[0].workedToday = false // place not actually worked
        #expect(!e.workplaceCapacityDemand(.wood))
    }

    @Test func capacityStepsFollowD78AndNewBuildingIsFasterAtLevelOne() throws {
        let e = engine()
        e.world.queenWood = 1_000; e.world.queenIron = 1_000; e.world.queenStone = 1_000; e.world.queenBricks = 1_000
        let options = e.workplaceCapacityOptions(.wood, builderLevel: 1) { _ in true }
        let build = try #require(options.build), upgrade = try #require(options.upgrade)
        #expect(build.building == nil && build.days == 1)
        #expect(upgrade.building?.id == wood(e).id)
        #expect(upgrade.days > build.days) // level 1 needs five levels to reach a second place
    }

    @Test func upgradeOneLevelFromAnExtraPlaceIsTimedAsOneLevel() throws {
        let e = engine()
        e.world.queenWood = 1_000; e.world.queenIron = 1_000; e.world.queenStone = 1_000; e.world.queenBricks = 1_000
        let i = e.world.buildings.firstIndex { $0.type == .woodGathererOffice }!
        e.world.buildings[i].level = 5
        let options = e.workplaceCapacityOptions(.wood, builderLevel: 40) { _ in true }
        #expect(try #require(options.upgrade).days == 5) // ceil(600 / 139)
        #expect(try #require(options.build).days == 1)
        let project = try #require(e.prepareCapacityProject(.wood, builderLevel: 40) { _ in true })
        #expect(project.isNew) // the new office gives its place sooner
        let f = engine()
        f.world.queenWood = 1_000; f.world.queenIron = 1_000; f.world.queenStone = 0; f.world.queenBricks = 1_000
        f.world.buildings[f.world.buildings.firstIndex { $0.type == .woodGathererOffice }!].level = 5
        let upgrade = try #require(f.prepareCapacityProject(.wood, builderLevel: 40) { _ in true })
        #expect(!upgrade.isNew && upgrade.targetLevel == 6)
    }

    @Test func constraintsDecideBetweenBuildAndUpgrade() throws {
        let e = engine()
        e.world.queenWood = 1_000; e.world.queenIron = 1_000; e.world.queenStone = 0; e.world.queenBricks = 1_000
        // No stone for a new building and no market to supply it: only the upgrade is possible.
        var options = e.workplaceCapacityOptions(.wood, builderLevel: 1) { _ in true }
        #expect(options.build?.days == .infinity)
        let project = try #require(e.prepareCapacityProject(.wood, builderLevel: 1) { _ in true })
        #expect(!project.isNew)
        // An unreachable site rules out both.
        let f = engine()
        f.world.queenWood = 1_000; f.world.queenIron = 1_000; f.world.queenStone = 1_000; f.world.queenBricks = 1_000
        options = f.workplaceCapacityOptions(.wood, builderLevel: 1) { _ in false }
        #expect(options.build == nil && options.upgrade == nil)
        #expect(f.prepareCapacityProject(.wood, builderLevel: 1) { _ in false } == nil)
        // A faster option that cannot be paid now starts nothing.
        f.world.queenWood = 0
        #expect(f.prepareCapacityProject(.wood, builderLevel: 1) { _ in true } == nil)
        #expect(f.world.constructionProject == nil)
    }

    @Test func newBuildingIsPaidAndNamedDeterministically() throws {
        func run() throws -> (String, Int, ID) {
            let e = engine(seed: 21)
            e.world.queenWood = 100; e.world.queenIron = 100; e.world.queenStone = 100
            let p = try #require(e.prepareCapacityProject(.wood, builderLevel: 1) { _ in true })
            #expect(p.isNew && p.building.type == .woodGathererOffice)
            return (p.building.name, e.world.queenWood, e.world.nextID)
        }
        let a = try run(), b = try run()
        #expect(a.0 == b.0 && a.1 == b.1 && a.2 == b.2)
        #expect(a.1 < 100)
    }

    @Test func lowestLevelWorkplaceUpgradesFirst() throws {
        let e = engine()
        e.world.queenWood = 1_000; e.world.queenIron = 1_000; e.world.queenStone = 1_000; e.world.queenBricks = 1_000
        for type in [BuildingType.woodWorker, .forge, .stoneMasonry, .farmPlants, .farmAnimals] where !e.world.buildings.contains(where: { $0.type == type }) {
            e.world.buildings.append(.init(id: e.world.nextID, name: "\(type)", type: type, position: GridPoint(x: 40 + Int(e.world.nextID), y: 40)))
            e.world.nextID += 1
        }
        for i in e.world.buildings.indices { e.world.buildings[i].level = 4 }
        let low = e.world.buildings.firstIndex { $0.type == .huntingOffice }!
        e.world.buildings[low].level = 2
        e.world.houses.indices.forEach { e.world.houses[$0].level = Balance.maximumHouseLevel }
        setSkill(e, 0, .buildingEfficiency, 5)
        let project = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(!project.isNew && project.building.id == e.world.buildings[low].id && project.targetLevel == 3)
    }

    @Test func demandRecordedAtDayEndAndSurvivesReload() throws {
        let e = engine()
        e.recordWorkplaceCapacityDemand()
        let data = try JSONEncoder().encode(e.world)
        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        #expect(reloaded.world.workplaceDemandStreaks == e.world.workplaceDemandStreaks)
        // Persisting needs World.workplaceDemandStreaks to be a stored property.
        #expect(WorkplaceCapacity.streaksPersisted == (e.world.workplaceDemandStreaks != nil))
    }
}
