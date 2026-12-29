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
        e.world.buildings.removeAll { $0.type == .market }
        e.world.firstMarketBuilt = false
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

    @Test func equalCapacityCompletionTimesRetainUpgradePreference() {
        let build = WorkplaceCapacityOption(building: nil, type: .woodGathererOffice, days: 3)
        let upgrade = WorkplaceCapacityOption(building: wood(engine()), type: .woodGathererOffice, days: 3)
        #expect(WorkplaceCapacity.faster(build: build, upgrade: upgrade)?.building?.id == upgrade.building?.id)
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

    @Test func absentWorkplaceTypeIsNotFullAndClearsDemandStreak() throws {
        let e = engine(seed: 13) // D-595: new-building site within 30 walking minutes of house 0
        e.world.buildings.removeAll { $0.type == .woodGathererOffice }
        e.world.queenWood = 0
        e.world.blockedWorkplaceChoicesDay = e.world.day
        e.world.blockedWorkplaceChoices = [.init(personID: e.world.people[0].id, group: .wood)]
        e.world.workplaceDemandStreaks = [.init(group: .wood, days: 1)]
        #expect(!e.workplaceGroupFull(.wood))
        #expect(!e.workplaceCapacityDemand(.wood))
        e.recordWorkplaceCapacityDemand()
        #expect(!(e.world.workplaceDemandStreaks ?? []).contains { $0.group == .wood })
        e.world.houses.indices.forEach {
            e.world.houses[$0].level = Balance.maximumHouseLevel
            e.world.houses[$0].food = 100
        }
        e.world.people.indices.forEach { e.world.people[$0].skills = [] }
        setSkill(e, 0, .buildingEfficiency, 5)
        e.world.queenWood = 100; e.world.queenIron = 100; e.world.queenStone = 100
        e.world.day = 2
        e.world.productSalesYesterday = .init(day: 1, amounts: [.init(product: .wood, quantity: 11)])
        e.world.productStockYesterday = .init(day: 1, amounts: [.init(product: .wood, quantity: 10)])
        e.assignJobs()
        let project = try #require(e.world.constructionProject)
        #expect(project.isNew && project.building.type == .woodGathererOffice)
        #expect(e.world.people[0].job?.buildingID == project.building.id)
        #expect(e.world.people[0].job?.kind == .builder)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.workplaceBuildings(.wood).contains { $0.id == project.building.id })
    }

    @Test func blockedChoicesCountDistinctPeopleOnlyOnRecordedDay() {
        let e = engine()
        let first = e.world.people[0].id, second = e.world.people[1].id
        e.world.blockedWorkplaceChoicesDay = e.world.day
        e.world.blockedWorkplaceChoices = [
            .init(personID: first, group: .wood),
            .init(personID: first, group: .wood),
            .init(personID: second, group: .wood),
            .init(personID: first, group: .iron)
        ]
        #expect(e.workplaceUnfilledWorkers(.wood) == 2)
        #expect(e.workplaceUnfilledWorkers(.iron) == 1)
        e.world.day += 1
        #expect(e.workplaceUnfilledWorkers(.wood) == 0)
        #expect(e.workplaceUnfilledWorkers(.iron) == 0)
    }

    @Test func everyExistingWorkplaceNeedsEveryPlaceActuallyWorked() {
        let e = engine()
        let original = wood(e)
        let second = World.Building(id: e.world.nextID, name: "Second office", type: .woodGathererOffice,
                                    position: GridPoint(x: 5, y: 1), level: 6)
        e.world.buildings.append(second)
        for i in 0...2 {
            e.world.people[i].job = .init(kind: .wood, buildingID: i == 0 ? original.id : second.id, skill: 1)
            e.world.people[i].workedToday = true
        }
        #expect(e.workplaceGroupFull(.wood))
        e.world.people[2].workedToday = false
        #expect(!e.workplaceGroupFull(.wood))
        e.world.people[2].workedToday = true
        e.world.people[2].job?.kind = .iron
        #expect(!e.workplaceGroupFull(.wood))
        e.world.people[2].job?.kind = .wood
        e.world.people[0].workedToday = false
        #expect(!e.workplaceGroupFull(.wood))
    }

    @Test func noRecordedChoiceMeansNoUnfilledWorker() {
        let e = engine()
        for i in e.world.people.indices { e.world.people[i].skills = [] }
        e.world.people[0].skills = [.init(skill: .woodGathering, level: 1)]
        e.world.people[0].job = .init(kind: .wood, buildingID: wood(e).id, skill: 1)
        #expect(e.workplaceUnfilledWorkers(.wood) == 0)
    }

    @Test func demandNeedsShortageFullPlacesAndAnUnfilledWorker() throws {
        let e = engine()
        let office = wood(e)
        e.world.queenWood = 0
        for i in e.world.people.indices {
            e.world.people[i].job = nil
            e.world.people[i].workedToday = false
            e.world.people[i].skills = [.init(skill: .ironGathering, level: 10)]
        }
        setSkill(e, 0, .woodGathering, 1); setSkill(e, 1, .woodGathering, 1)
        e.world.people[0].job = .init(kind: .wood, buildingID: office.id, skill: 1)
        e.world.people[0].workedToday = true
        e.world.blockedWorkplaceChoicesDay = e.world.day
        e.world.blockedWorkplaceChoices = [.init(personID: e.world.people[1].id, group: .wood)]
        #expect(e.workplaceCapacityDemand(.wood))
        e.world.queenWood = 1_000 // no shortage
        e.world.houses.indices.forEach { e.world.houses[$0].wood = 1_000 }
        #expect(!e.workplaceCapacityDemand(.wood))
        e.world.day = 2
        e.world.blockedWorkplaceChoicesDay = 2
        e.world.productSalesYesterday = .init(day: 1, amounts: [.init(product: .wood, quantity: 11)])
        e.world.productStockYesterday = .init(day: 1, amounts: [.init(product: .wood, quantity: 10)])
        #expect(e.workplaceCapacityDemand(.wood))
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        #expect(restored.workplaceCapacityDemand(.wood))
        e.world.productStockYesterday?.amounts[0].quantity = 11
        #expect(!e.workplaceCapacityDemand(.wood))
        e.world.productSalesYesterday?.amounts = []
        e.world.productStockYesterday?.amounts = []
        #expect(!e.workplaceCapacityDemand(.wood))
        e.world.productSalesYesterday = nil
        e.world.productStockYesterday = nil
        e.world.queenWood = 0
        e.world.blockedWorkplaceChoices = []
        #expect(!e.workplaceCapacityDemand(.wood)) // nobody left without a place
        e.world.blockedWorkplaceChoices = [.init(personID: e.world.people[1].id, group: .wood)]
        e.world.people[1].job = .init(kind: .iron, buildingID: nil, skill: 1)
        #expect(e.workplaceCapacityDemand(.wood)) // a worker placed elsewhere can still want wood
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
        // D-595: the starter hunting office (9,2) is beyond 30 walking minutes from house (2,2).
        e.world.buildings[low].position = GridPoint(x: 3, y: 2)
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
        #expect(e.world.workplaceDemandStreaks != nil)
        #expect(reloaded.world.workplaceDemandStreaks == e.world.workplaceDemandStreaks)
    }

    @Test func dayBoundaryReloadAndProjectSelectionUseTwoDayDemand() throws {
        let e = engine()
        // D-595: seed 8's site (9,0) is beyond 30 walking minutes of house 0; the
        // builder lives in house 1, which still reaches it.
        e.world.people[0].homeID = e.world.houses[1].id
        e.world.houses.indices.forEach { e.world.houses[$0].level = 3 }
        for i in e.world.people.indices {
            e.world.people[i].skills = [.init(skill: .ironGathering, level: 10)]
            e.world.people[i].job = nil
        }
        setSkill(e, 0, .woodGathering, 1)
        setSkill(e, 0, .buildingEfficiency, 5)
        setSkill(e, 1, .woodGathering, 1)
        e.world.people[0].job = .init(kind: .wood, buildingID: wood(e).id, skill: 1)
        e.world.people[0].workedToday = true
        e.world.blockedWorkplaceChoicesDay = e.world.day
        e.world.blockedWorkplaceChoices = [.init(personID: e.world.people[1].id, group: .wood)]
        e.world.minute = Balance.minutesPerDay - 1
        e.advance(minutes: 1)
        #expect(e.world.workplaceDemandStreaks?.first(where: { $0.group == .wood })?.days == 1)
        #expect(!WorkplaceCapacity.needed(e.world.workplaceDemandStreaks ?? []).contains(.wood))

        let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        reloaded.world.minute = Balance.minutesPerDay - 1
        reloaded.world.people[0].job = .init(kind: .wood, buildingID: wood(reloaded).id, skill: 1)
        reloaded.world.people[0].workedToday = true
        reloaded.world.people[1].job = nil
        reloaded.world.blockedWorkplaceChoicesDay = reloaded.world.day
        reloaded.world.blockedWorkplaceChoices = [.init(personID: reloaded.world.people[1].id, group: .wood)]
        reloaded.advance(minutes: 1)
        #expect(WorkplaceCapacity.needed(reloaded.world.workplaceDemandStreaks ?? []).contains(.wood))
        reloaded.world.queenWood = 100
        reloaded.world.queenIron = 100
        reloaded.world.queenStone = 100
        let project = try #require(reloaded.prepareConstruction(for: reloaded.world.people[0]))
        #expect(project.isNew && project.building.type == .woodGathererOffice)
        reloaded.world.queenWood = 0
        reloaded.world.blockedWorkplaceChoicesDay = reloaded.world.day
        reloaded.world.blockedWorkplaceChoices = [.init(personID: reloaded.world.people[2].id, group: .wood)]
        reloaded.world.people[0].job = .init(kind: .wood, buildingID: wood(reloaded).id, skill: 1)
        reloaded.world.people[0].workedToday = true
        setSkill(reloaded, 1, .buildingEfficiency, 5)
        reloaded.world.people[1].job = .init(kind: .builder, buildingID: project.building.id, skill: 5)
        reloaded.world.people[1].workedToday = true
        reloaded.finishConstructionDay()
        #expect(reloaded.workplaceBuildings(.wood).count == 2)
        #expect(!WorkplaceCapacity.needed(reloaded.world.workplaceDemandStreaks ?? []).contains(.wood))
    }

    @Test func oldSaveWithoutDemandStreakStartsEmpty() throws {
        let e = engine()
        let data = try JSONEncoder().encode(e.world)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "workplaceDemandStreaks")
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.workplaceDemandStreaks == nil)
        #expect(WorkplaceCapacity.needed(old.workplaceDemandStreaks ?? []).isEmpty)
    }

    @Test func capacityUpgradeUsesLowestLevelBeforeFasterHigherLevel() throws {
        let e = engine()
        e.world.queenWood = 10_000; e.world.queenIron = 10_000; e.world.queenBricks = 10_000
        let original = wood(e)
        e.world.buildings.append(.init(id: e.world.nextID, name: "Higher", type: .woodGathererOffice,
                                       position: GridPoint(x: 40, y: 40), level: 5))
        let options = e.workplaceCapacityOptions(.wood, builderLevel: 40) { _ in true }
        #expect(try #require(options.upgrade).building?.id == original.id)
    }

    @Test func missingFarmUpgradeItemsDoNotBlockAnAffordableNewFarm() throws {
        let e = engine()
        e.world.buildings.append(.init(id: e.world.nextID, name: "Farm", type: .farmPlants,
                                       position: GridPoint(x: 40, y: 40), level: 12))
        e.world.queenWood = 10_000; e.world.queenIron = 10_000
        e.world.queenStone = 10_000; e.world.queenBricks = 10_000
        #expect(e.world.queenFences == 0)
        let project = try #require(e.prepareCapacityProject(.farm, builderLevel: 5) { _ in true })
        #expect(project.isNew && [.farmPlants, .farmAnimals].contains(project.building.type))
    }

    @Test func impossibleFutureSupplyDoesNotStartPartOfAnUpgrade() {
        let e = engine()
        e.world.queenWood = 20; e.world.queenIron = 10; e.world.queenBricks = 10
        e.world.queenStone = 0
        #expect(e.prepareCapacityProject(.wood, builderLevel: 1) { _ in true } == nil)
        #expect(e.world.constructionProject == nil)
        #expect(e.world.queenWood == 20)
    }

    @Test func farmEstimateCountsSpecialItemsAtEveryLevel() throws {
        let e = engine()
        e.world.buildings.append(.init(id: e.world.nextID, name: "Farm", type: .farmPlants,
                                       position: GridPoint(x: 40, y: 40), level: 12))
        e.world.nextID += 1
        e.world.queenWood = 10_000; e.world.queenIron = 10_000; e.world.queenBricks = 10_000
        e.world.queenFences = 3; e.world.queenGrindingStones = 1
        var upgrade = try #require(e.workplaceCapacityOptions(.farm, builderLevel: 1) { _ in true }.upgrade)
        #expect(upgrade.days == .infinity) // level 13–16 need four fences and two stones
        e.world.queenFences = 4; e.world.queenGrindingStones = 2
        upgrade = try #require(e.workplaceCapacityOptions(.farm, builderLevel: 1) { _ in true }.upgrade)
        #expect(upgrade.days == 57) // 13 + 14 + 15 + capped 15 workdays
        e.world.queenFences = 3; e.world.queenGrindingStones = 1
        e.world.houses[0].farmItems = [.fence, .grindingStone]
        e.world.buildings.append(.init(id: e.world.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        upgrade = try #require(e.workplaceCapacityOptions(.farm, builderLevel: 1) { _ in true }.upgrade)
        #expect(upgrade.days == 58) // existing one-day market lead
    }

    @Test func ironCraftShortageIncludesNailsRequiredByWoodworker() {
        let e = engine()
        for i in e.world.people.indices { e.world.people[i].skills = [] }
        e.world.buildings.append(.init(id: e.world.nextID, name: "Workshop", type: .woodWorker,
                                       position: GridPoint(x: 40, y: 40)))
        e.world.houses[0].level = Balance.maximumHouseLevel
        e.world.houses[0].wood = Balance.craftingInputPerWorker
        setSkill(e, 0, .woodWorking, Balance.woodworkingNailThreshold + 1)
        #expect(e.workplaceProductShortage(.forge))
        e.world.houses[0].nails = 1_000
        #expect(!e.workplaceProductShortage(.forge))
        e.world.houses[0].nails = 0
        e.world.houses[0].wood = 0
        #expect(!e.workplaceProductShortage(.forge))
    }

    @Test func farmEstimateAllowsProductionAndAppliesMarketLead() throws {
        let e = engine()
        e.world.queenWood = 10_000; e.world.queenIron = 10_000; e.world.queenBricks = 10_000
        e.world.buildings.append(.init(id: e.world.nextID, name: "Farm", type: .farmPlants,
                                       position: GridPoint(x: 40, y: 40), level: 14))
        e.world.nextID += 1
        e.world.buildings.append(.init(id: e.world.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        e.world.nextID += 1
        e.world.queenFences = 2
        var estimate = try #require(e.workplaceCapacityOptions(.farm, builderLevel: 1) { _ in true }.upgrade)
        #expect(estimate.days == .infinity)
        e.world.buildings.append(.init(id: e.world.nextID, name: "Masonry", type: .stoneMasonry,
                                       position: GridPoint(x: 41, y: 40)))
        setSkill(e, 0, .stoneWorking, Balance.grindingStoneCraftMinimumSkill)
        estimate = try #require(e.workplaceCapacityOptions(.farm, builderLevel: 1) { _ in true }.upgrade)
        #expect(estimate.days == 32) // 15 + capped 15 workdays, one production and one market day
    }

    @Test func farmTypesShareFoodProductionAndCapacity() {
        let e = engine()
        e.world.buildings.append(.init(id: e.world.nextID, name: "Crop farm", type: .farmPlants,
                                       position: GridPoint(x: 40, y: 40)))
        e.world.nextID += 1
        e.world.buildings.append(.init(id: e.world.nextID, name: "Animal farm", type: .farmAnimals,
                                       position: GridPoint(x: 41, y: 40)))
        let farms = e.workplaceBuildings(.farm)
        #expect(farms.count == 2)
        e.world.people[0].job = .init(kind: .farm, buildingID: farms[0].id, skill: 1)
        e.world.people[0].workedToday = true
        #expect(!e.workplaceGroupFull(.farm))
        e.world.people[1].job = .init(kind: .farm, buildingID: farms[1].id, skill: 1)
        e.world.people[1].workedToday = true
        #expect(e.workplaceGroupFull(.farm))
    }

    private func choiceEngine() -> GameEngine {
        let e = engine()
        e.world.buildings.removeAll { ![BuildingType.woodGathererOffice, .ironGathererOffice, .huntingOffice].contains($0.type) }
        if let iron = e.world.buildings.firstIndex(where: { $0.type == .ironGathererOffice }) {
            e.world.buildings[iron].position = GridPoint(x: 11, y: 11)
        }
        e.world.houses.indices.forEach { e.world.houses[$0].food = 100; e.world.houses[$0].level = Balance.maximumHouseLevel }
        e.world.people[0].skills = [.init(skill: .woodGathering, level: 10)]
        e.world.people[1].skills = [.init(skill: .woodGathering, level: 9), .init(skill: .ironGathering, level: 2)]
        e.world.people[2].isDead = true; e.world.people[3].isDead = true
        return e
    }

    @Test func actualBlockedPreferenceIsRecordedWhenWorkerTakesFallback() {
        let e = choiceEngine()
        e.assignJobs()
        #expect(e.world.people[0].job?.kind == .wood)
        #expect(e.world.people[1].job?.kind == .iron)
        #expect(e.world.blockedWorkplaceChoices == [.init(personID: e.world.people[1].id, group: .wood)])
        #expect(e.workplaceUnfilledWorkers(.wood) == 1)
    }

    @Test func hungerOutranksBlockedWoodAndForecastDoesNotOverwriteChoices() {
        let e = choiceEngine()
        e.world.houses[0].food = 0
        e.world.people[1].skills.append(.init(skill: .hunting, level: 1))
        // D-595: the starter hunting office (9,2) is beyond 30 walking minutes from house (2,2).
        if let h = e.world.buildings.firstIndex(where: { $0.type == .huntingOffice }) { e.world.buildings[h].position = GridPoint(x: 3, y: 2) }
        e.assignJobs()
        #expect(e.world.people[1].job.map { [World.WorkKind.hunting, .plant].contains($0.kind) } == true)
        #expect(e.workplaceUnfilledWorkers(.wood) == 0)
        let before = e.world.blockedWorkplaceChoices
        e.assignJobs(forecast: true)
        #expect(e.world.blockedWorkplaceChoices == before)
    }

    @Test func blockedChoiceAndStreakSurviveReload() throws {
        let e = choiceEngine()
        e.world.queenWood = 0
        e.assignJobs()
        e.world.people[0].workedToday = true
        e.recordWorkplaceCapacityDemand()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        #expect(restored.world.blockedWorkplaceChoices == e.world.blockedWorkplaceChoices)
        #expect(restored.world.blockedWorkplaceChoicesDay == e.world.day)
        #expect(restored.world.workplaceDemandStreaks == e.world.workplaceDemandStreaks)
        e.world.day += 1; restored.world.day += 1
        e.assignJobs(); restored.assignJobs()
        e.world.people[0].workedToday = true; restored.world.people[0].workedToday = true
        e.recordWorkplaceCapacityDemand(); restored.recordWorkplaceCapacityDemand()
        #expect(WorkplaceCapacity.needed(e.world.workplaceDemandStreaks ?? []).contains(.wood))
        #expect(restored.world.workplaceDemandStreaks == e.world.workplaceDemandStreaks)
        #expect(restored.world.blockedWorkplaceChoices == e.world.blockedWorkplaceChoices)
        #expect(restored.world.rng == e.world.rng)
    }

    @Test func freePlaceInSameFieldIsNotRejectedDemand() {
        let e = choiceEngine()
        e.world.buildings.append(.init(id: e.world.nextID, name: "Second office", type: .woodGathererOffice,
                                       position: GridPoint(x: 5, y: 1)))
        e.assignJobs()
        #expect(e.world.people[0].job?.kind == .wood)
        #expect(e.world.people[1].job?.kind == .wood)
        #expect(e.workplaceUnfilledWorkers(.wood) == 0)
    }

    @Test func unavailableInputsOrObjectsAreNotCapacityRejections() {
        let e = choiceEngine()
        e.world.gatherables.removeAll { $0.kind == .tree }
        e.assignJobs()
        #expect(e.workplaceUnfilledWorkers(.wood) == 0)

        let craft = choiceEngine()
        craft.world.buildings.append(.init(id: craft.world.nextID, name: "Workshop", type: .woodWorker,
                                           position: GridPoint(x: 5, y: 1)))
        craft.world.people[0].skills = [.init(skill: .woodWorking, level: 10)]
        craft.world.people[1].skills = [.init(skill: .woodWorking, level: 10), .init(skill: .ironGathering, level: 1)]
        craft.world.houses[0].wood = Balance.craftingInputPerWorker
        craft.assignJobs()
        #expect(craft.world.people[0].job?.kind == .craftWood)
        #expect(craft.world.people[1].job?.kind == .iron)
        #expect(craft.workplaceUnfilledWorkers(.woodCraft) == 0)
    }

    @Test func distantFullWorkplaceIsNotARejectedChoice() {
        let e = choiceEngine()
        e.world.people[1].homeID = e.world.houses[1].id
        e.world.houses[1].position = GridPoint(x: 80, y: 1)
        let travel = e.residentTravelMinutes(from: e.world.houses[1].position, to: wood(e).position)
        #expect((travel ?? .infinity) > Double(Balance.workStartMinute - e.departureMinute))
        e.assignJobs()
        #expect(e.world.people[0].job?.kind == .wood)
        #expect(e.workplaceUnfilledWorkers(.wood) == 0)
    }

    @Test func tiedChoiceUsesSavedSeedAndReloadsIdentically() throws {
        for seed in 1...12 {
            let e = choiceEngine()
            e.world.rng = SplitMix64(seed: UInt64(seed))
            e.world.people[1].skills = [.init(skill: .woodGathering, level: 1), .init(skill: .ironGathering, level: 1)]
            let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
            e.assignJobs(); restored.assignJobs()
            #expect(e.world.blockedWorkplaceChoices == restored.world.blockedWorkplaceChoices)
            #expect(e.world.people[1].job?.kind == restored.world.people[1].job?.kind)
            #expect(e.world.rng == restored.world.rng)
        }
    }

    @Test func oldSaveWithoutChoicesDoesNotReconstructDemand() throws {
        let e = choiceEngine()
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(e.world)) as? [String: Any])
        object.removeValue(forKey: "blockedWorkplaceChoices")
        object.removeValue(forKey: "blockedWorkplaceChoicesDay")
        object.removeValue(forKey: "productSalesToday")
        object.removeValue(forKey: "productSalesYesterday")
        object.removeValue(forKey: "productStockYesterday")
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object)))
        #expect(restored.workplaceUnfilledWorkers(.wood) == 0)
        #expect(restored.world.productSalesToday == nil)
        #expect(restored.world.productSalesYesterday == nil)
        #expect(restored.world.productStockYesterday == nil)
    }

    @Test func actualMorningAndDayEndContinueAcrossReload() throws {
        let e = choiceEngine()
        e.world.queenWood = 0
        e.world.houses.indices.forEach { e.world.houses[$0].budget = 0 }
        let schoolID = e.world.nextID
        e.world.buildings.append(.init(id: schoolID, name: "School", type: .school, position: StarterLayout.school))
        e.world.nextID += 1
        e.world.people[2].isDead = false
        e.world.people[2].skills = [.init(skill: .teaching, level: 10), .init(skill: .woodGathering, level: 8)]
        e.world.people[3].isDead = false
        e.world.people[3].kind = .child
        e.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.people[1].job?.kind == .iron)
        #expect(e.world.people[2].job?.kind == .teacher)
        #expect(e.world.people[3].job?.kind == .student)
        #expect(e.workplaceUnfilledWorkers(.wood) == 2)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        e.advance(minutes: Balance.minutesPerDay - e.world.minute)
        restored.advance(minutes: Balance.minutesPerDay - restored.world.minute)
        #expect(e.world.workplaceDemandStreaks?.first(where: { $0.group == .wood })?.days == 1)
        #expect(restored.world.workplaceDemandStreaks == e.world.workplaceDemandStreaks)
        e.advance(minutes: Balance.minutesPerDay)
        restored.advance(minutes: Balance.minutesPerDay)
        #expect(WorkplaceCapacity.needed(e.world.workplaceDemandStreaks ?? []).contains(.wood))
        #expect(restored.world.workplaceDemandStreaks == e.world.workplaceDemandStreaks)
        #expect(restored.world.rng == e.world.rng)
    }
}
