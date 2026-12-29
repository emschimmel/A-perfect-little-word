import Foundation
import Testing
@testable import GameCore

@Suite struct ConstructionTests {
    @Test func householdPaysAndBuilderCompletesUpgrade() {
        var w = World(seed: 8)
        w.firstMarketEligibleDay = nil
        w.houses[0].wood = 20; w.houses[0].iron = 10; w.houses[0].bricks = 10
        let e = GameEngine(world: w)
        let startingBudget = e.world.houses[0].budget
        let project = e.prepareConstruction(for: e.world.people[0])!
        #expect(project.payerHouseID == w.houses[0].id)
        #expect(e.world.houses[0].budget == startingBudget - 20)
        #expect(e.world.houses[0].wood == 0 && e.world.houses[0].iron == 10 && e.world.houses[0].bricks == 10)
        e.world.people[0].job = .init(kind: .builder, buildingID: project.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.houses[0].level == 1)
        e.finishConstructionDay()
        #expect(e.world.houses[0].level == 2)
        #expect(e.world.constructionProject == nil)
    }

    private func addAdultSeekingHome(_ world: inout World) {
        world.houses[0].level = 3
        world.houses[0].food = 100
        var adult = world.people[0]
        adult.id = world.nextID; world.nextID += 1
        adult.wantsOwnHome = true
        world.people.append(adult)
    }

    private func needWoodWorkplace(_ world: inout World) {
        world.workplaceDemandStreaks = [.init(group: .wood, days: 2)]
    }

    @Test func residentChoosesOwnUpgradeWhenNewHouseIsFaster() throws {
        var w = World(seed: 8)
        w.houses[0].wood = 20; w.houses[0].iron = 10; w.houses[0].bricks = 10
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        addAdultSeekingHome(&w)
        w.houses[0].wood = 40; w.houses[0].iron = 20; w.houses[0].bricks = 20
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        let project = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(!project.isNew && project.building.id == w.houses[0].id)
        #expect(project.payerHouseID == w.houses[0].id)
        #expect(e.world.houses[0].wood == 40 - project.wood)
    }

    @Test func riskChoosesAffordableUpgradeWhenNewHouseCannotBePaid() throws {
        var w = World(seed: 8)
        w.houses[0].wood = 20; w.houses[0].iron = 10; w.houses[0].bricks = 10
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        let project = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(!project.isNew && project.payerHouseID == w.houses[0].id)
    }

    @Test func newHouseMustCreateAnActionableBirthSlot() {
        var w = World(seed: 8)
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        e.world.people[0].wantsOwnHome = true
        #expect(!e.newHouseCanFreeSlot()) // Splitting the starter couple cannot enable a birth.
        #expect(e.housingCompletionEstimates(home: e.world.houses[0], builder: e.world.people[0]).newHouse == .infinity)
    }

    @Test func housingEstimateIncludesFutureMaterialSupply() {
        var w = World(seed: 8)
        w.buildings.append(.init(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        w.nextID += 1
        w.houses[0].wood = 50; w.houses[0].iron = 30; w.houses[0].bricks = 30
        w.houses[1].wood = 10; w.houses[1].iron = 5; w.houses[1].stone = 5
        addAdultSeekingHome(&w)
        w.houses[0].wood = 100; w.houses[0].iron = 50; w.houses[0].bricks = 50
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        let estimate = e.housingCompletionEstimates(home: e.world.houses[0], builder: e.world.people[0])
        #expect(estimate.newHouse < estimate.upgrade)
        let project = e.prepareConstruction(for: e.world.people[0])
        #expect(project?.building.id == w.houses[0].id && project?.isNew == false)
        #expect(e.world.houses[0].wood == 100 - (project?.wood ?? 0))
    }

    @Test func maxRiskAssignsBuilderAheadOfTeacherAndMarket() throws {
        var w = World(seed: 8)
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        w.houses[0].food = 0
        addAdultSeekingHome(&w)
        w.houses[1].level = 3; w.houses[1].food = 100
        w.people.append(.init(id: w.nextID, name: "Schoolchild", sex: .female, kind: .child, homeID: w.houses[1].id, skills: []))
        w.nextID += 1
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6))
        for h in w.houses { #expect(e.setHouseholdRisk(houseID: h.id, 6)) }
        e.assignJobs()
        let project = try #require(e.world.constructionProject)
        #expect(project.building.type == .house)
        #expect(e.world.people[0].job?.kind == .builder)
        #expect(e.world.people[0].job?.buildingID == project.building.id)
        #expect(e.world.people.contains { $0.job?.kind == .teacher })
    }

    @Test func generatedNamesExcludeDeferredProjectNames() throws {
        var w = World(seed: 8)
        w.houses[0].level = 3
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        var project = try #require(e.prepareConstruction(for: e.world.people[0]))
        project.building.name = "Ada"
        e.world.constructionProject = nil
        e.world.deferredConstructionProject = project
        for _ in 0..<200 { #expect(e.generatePersonName(sex: .female)?.lowercased() != "ada") }
    }

    @Test func maximumRiskKeepsNonhousingProjectWhenStartingHousing() throws {
        var w = World(seed: 8)
        w.houses[0].level = 3
        w.queenWood = 30; w.queenIron = 15; w.queenStone = 15
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        let old = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(old.building.type != .house)
        e.world.constructionProject?.workUnits = 50
        addAdultSeekingHome(&e.world)
        #expect(e.setGeneralRisk(6))
        for h in e.world.houses { #expect(e.setHouseholdRisk(houseID: h.id, 6)) }
        e.assignJobs()
        let housing = try #require(e.world.allConstructionProjects.first { $0.building.type == .house })
        #expect(housing.building.type == .house)
        #expect(housing.building.position != old.building.position)
        #expect(e.world.constructionProject(id: old.building.id)?.workUnits == 50)
        let saved = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        #expect(saved.constructionProject(id: old.building.id)?.workUnits == 50)
        #expect(saved.constructionProject(id: housing.building.id) != nil)
        #expect(saved.newBuildingPosition() != old.building.position)
        let builder = try #require(e.world.people.firstIndex { $0.job?.buildingID == housing.building.id })
        e.world.people[builder].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.constructionProject(id: old.building.id)?.workUnits == 50)
        e.world.people[builder].workedToday = false
        e.finishConstructionDay()
        #expect(e.world.constructionProject(id: old.building.id)?.needsRestartPayment == true)
        #expect(e.world.constructionProject(id: old.building.id)?.workUnits == 0)
    }

    @Test func usableHousingSlotStopsExistingNonhousingWork() throws {
        var w = World(seed: 8)
        w.houses[0].level = 3
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        let old = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(old.building.type != .house)
        addAdultSeekingHome(&e.world)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        #expect(e.housingDemand() && e.newHouseCanFreeSlot())
        e.assignJobs()
        #expect(!e.world.people.contains { $0.job?.kind == .builder && $0.job?.buildingID == old.building.id })
        #expect(e.world.constructionProject?.building.id == old.building.id || e.world.deferredConstructionProject?.building.id == old.building.id)
    }

    @Test func nonhousingWorkContinuesWhenNoNewHouseCanFreeSlot() throws {
        var w = World(seed: 8)
        w.houses[0].level = 3
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        let old = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(old.building.type != .house && old.building.type != .stoneMasonry)
        e.world.houses[0].level = 1
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        #expect(e.housingDemand() && !e.newHouseCanFreeSlot())
        #expect(e.prepareConstruction(for: e.world.people[0])?.building.id == old.building.id)
        e.assignJobs()
        #expect(e.world.constructionProject?.building.id == old.building.id)
        #expect(e.world.deferredConstructionProject == nil)
    }

    @Test func highRiskCanBuildAndResumeMasonryForHousing() throws {
        // D-595: seed 13's new-building site is within 30 walking minutes of both houses.
        var w = World(seed: 13)
        w.buildings.removeAll { $0.type == .school }
        w.houses[0].level = 3
        w.queenWood = 30; w.queenIron = 15; w.queenStone = 15
        w.people[0].skills.append(.init(skill: .stoneWorking, level: Balance.brickCraftMinimumSkill))
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        let project = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(project.building.type == .stoneMasonry)
        #expect(e.prepareConstruction(for: e.world.people[0])?.building.id == project.building.id)
        e.world.houses[0].food = 100
        e.assignJobs()
        #expect(e.world.people.contains { $0.job?.kind == .builder && $0.job?.buildingID == project.building.id })
    }

    @Test func housingDemandAllowsOtherProjectsBeforeAMoverIsReady() throws {
        var w = World(seed: 8)
        w.queenWood = 100; w.queenIron = 100; w.queenStone = 100
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        #expect(e.housingDemand() && !e.newHouseCanFreeSlot())
        let project = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(project.building.type != .house)
        #expect(e.world.queenWood < 100)
    }

    @Test func maxRiskReservesMaterialsFromNonhousingConstruction() {
        var w = World(seed: 8)
        w.houses[0].food = 100; w.houses[1].food = 100
        w.queenWood = 0; w.queenIron = 0; w.queenStone = 0
        addAdultSeekingHome(&w)
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        #expect(e.prepareConstruction(for: e.world.people[0]) == nil)
        #expect(e.world.constructionProject == nil)
    }

    @Test func queenBuildsHouseAtRoadFrontage() throws {
        // Keep this frontage test independent of a seed whose site misses the dinner deadline.
        var w = World(seed: 8)
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        addAdultSeekingHome(&w)
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        let p = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(p.isNew && p.building.type == .house)
        #expect(e.world.queenSpent == 10)
        let pos = p.building.position
        #expect(e.world.roads.contains { abs($0.x - pos.x) + abs($0.y - pos.y) == 1 })
        e.world.people[0].job = .init(kind: .builder, buildingID: p.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.houses.contains { $0.id == p.building.id })
    }

    @Test func projectIsWorkedAndCompletedByEngine() {
        // D-595: seed 13's new-building site is within 30 walking minutes of both houses.
        var w = World(seed: 13)
        w.firstMarketEligibleDay = nil
        w.buildings.removeAll { $0.type == .school }
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.people.contains { $0.job?.kind == .builder })
        let projectID = e.world.constructionProject?.building.id
        #expect(projectID != nil)
        e.advance(minutes: Balance.minutesPerDay - e.world.minute)
        #expect(e.world.buildings.contains { $0.id == projectID } || e.world.houses.contains { $0.id == projectID })
        #expect(e.world.constructionProject == nil)
    }
    @Test func householdBuysUpgradeBricks() {
        var w = World(seed: 9)
        for i in w.houses.indices { w.houses[i].food = 30 } // fixture: independent of the D-429 start food
        w.houses[0].level = 3; w.houses[0].bricks = 2
        w.houses[1].level = 3; w.houses[1].riskLevel = 6; w.generalRiskLevel = 6
        w.houses[1].food = 40; w.houses[1].budget = 700
        w.people[2].skills = []
        let market = World.Building(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 1))
        w.buildings.append(market); w.nextID += 1
        w.people[0].job = .init(kind: .market, buildingID: market.id, skill: 1)
        w.people[0].position = market.position
        let e = GameEngine(world: w)
        e.prepareMarketDay()
        e.refreshMarketStalls()
        let startingBudget = e.world.houses[1].budget
        e.world.people[2].position = market.position
        e.buyFood(2)
        #expect(e.world.people[2].carriedBricks == 2)
        #expect(e.world.houses[1].budget == startingBudget - 600)
        #expect(e.world.marketDay?.offers.first?.remaining == 0)
    }
    @Test func farmUpgradeRequiresFixedFence() {
        var w = World(seed: 9)
        w.houses[0].level = 3
        w.buildings = [
            .init(id: w.nextID, name: "Mill", type: .stoneMasonry, position: GridPoint(x: 4, y: 1), level: 20),
            .init(id: w.nextID + 1, name: "Forge", type: .forge, position: GridPoint(x: 5, y: 1), level: 20),
            .init(id: w.nextID + 2, name: "Wood", type: .woodWorker, position: GridPoint(x: 6, y: 1), level: 20),
            .init(id: w.nextID + 3, name: "Farm", type: .farmPlants, position: GridPoint(x: 7, y: 1), level: 12),
            .init(id: w.nextID + 4, name: "Barn", type: .farmAnimals, position: GridPoint(x: 8, y: 1), level: 20)
        ]
        w.nextID += 5
        w.queenWood = 200; w.queenIron = 100; w.queenBricks = 100
        let e = GameEngine(world: w)
        #expect(e.prepareConstruction(for: e.world.people[0]) == nil)
        e.world.queenFences = 1
        let project = e.prepareConstruction(for: e.world.people[0])
        #expect(project?.targetLevel == 13)
        #expect(e.world.queenFences == 0)
    }
    @Test func newWorkplaceOpensAfterCompletion() throws {
        var w = World(seed: 8)
        w.houses[0].level = 3
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        needWoodWorkplace(&w)
        let e = GameEngine(world: w)
        let p = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(p.isNew && p.building.type != .house)
        #expect(!e.world.buildings.contains { $0.id == p.building.id })
        e.world.people[0].job = .init(kind: .builder, buildingID: p.building.id, skill: 5)
        e.world.people[0].workedToday = true
        e.finishConstructionDay()
        #expect(e.world.buildings.contains { $0.id == p.building.id })
    }
    @Test func idleProgressIsLostAndRequiresRepayment() throws {
        var w = World(seed: 8)
        w.queenWood = 20; w.queenIron = 10; w.queenBricks = 10
        let e = GameEngine(world: w)
        let home = e.world.houses[0]
        let building = World.Building(id: home.id, name: home.name, type: .house,
                                      position: home.position, level: home.level)
        let project = World.ConstructionProject(building: building, isNew: false,
                                                targetLevel: home.level + 1, payerHouseID: nil,
                                                wood: 5, iron: 2, masonry: 2)
        e.world.constructionProject = project
        let cost = project.targetLevel * Balance.constructionCoinsPerLevel
        e.world.constructionProject?.workUnits = 50
        e.finishConstructionDay(); e.finishConstructionDay()
        #expect(e.world.constructionProject?.needsRestartPayment == true)
        #expect(e.world.constructionProject?.workUnits == 0)
        let spentBefore = e.world.queenSpent
        let restarted = e.prepareConstruction(for: e.world.people[0])
        #expect(restarted != nil)
        #expect(e.world.queenSpent == spentBefore + cost)
        #expect(e.world.constructionProject?.needsRestartPayment == false)
    }
    @Test func householdUpgradeBeforeMarketReconstruction() throws {
        var w = World(seed: 8)
        w.firstMarketBuilt = true
        w.houses[0].wood = 20; w.houses[0].iron = 10; w.houses[0].bricks = 10
        w.queenWood = 100; w.queenIron = 100; w.queenStone = 100
        let e = GameEngine(world: w)
        let project = try #require(e.prepareConstruction(for: e.world.people[0]))
        #expect(project.payerHouseID == w.houses[0].id)
        #expect(e.world.queenWood == 100)
    }
}
