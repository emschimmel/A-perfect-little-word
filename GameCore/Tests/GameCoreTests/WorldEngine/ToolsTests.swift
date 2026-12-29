import Foundation
import Testing
@testable import GameCore

@Suite struct ToolsTests {
    @Test func demandPrioritizesWorkThenHouseholdThenWorkerID() {
        var w = World(seed: 120)
        for i in w.people.indices { w.people[i].skills = []; w.people[i].job = nil }
        let buyer = w.people[0]
        w.people[0].skills = [.init(skill: .farming, level: 1)]
        w.people[1].skills = [.init(skill: .hunting, level: 1)]
        w.people[1].job = .init(kind: .hunting, buildingID: nil, skill: 1)
        w.people[2].skills = [.init(skill: .ironGathering, level: 1)]
        w.people[2].job = .init(kind: .iron, buildingID: nil, skill: 1)
        let e = GameEngine(world: w)

        #expect(e.householdToolDemand(for: buyer) == .gun)
        #expect(e.preferredToolDemand(for: buyer, craftSkill: 16) == .gun)
        #expect(e.preferredToolDemand(for: buyer, craftSkill: 14) == .pickaxe)

        e.world.people[1].job = nil
        e.world.people[2].job = nil
        #expect(e.householdToolDemand(for: buyer) == .shovel)
        #expect(e.preferredToolDemand(for: buyer, craftSkill: 16) == .shovel)

        e.world.people[0].skills = []
        #expect(e.preferredToolDemand(for: buyer, craftSkill: 16) == .gun)
    }

    @Test func demandReservesEachStockedOrIncomingToolOnlyOnce() {
        var w = World(seed: 121)
        for i in w.people.indices { w.people[i].skills = []; w.people[i].job = nil }
        w.people[0].skills = [.init(skill: .ironGathering, level: 1)]
        w.people[1].skills = [.init(skill: .stoneGathering, level: 1)]
        w.people[1].job = .init(kind: .stone, buildingID: nil, skill: 1)
        w.houses[0].tools = [.pickaxe]
        let e = GameEngine(world: w)

        #expect(e.demandedTool(for: w.people[1]) == nil)
        #expect(e.demandedTool(for: w.people[0]) == .pickaxe)
        #expect(e.householdToolDemand(for: w.people[1]) == .pickaxe)
        e.world.people[0].carriedTools = [.pickaxe]
        #expect(e.householdToolDemand(for: w.people[1]) == nil)
        e.world.people[0].carriedTools = []
        e.world.people[0].tools = [.init(kind: .pickaxe)]
        #expect(e.householdToolDemand(for: w.people[1]) == nil)
    }

    @Test func demandExcludesDeadAndHomelessPeople() {
        var w = World(seed: 122)
        for i in w.people.indices { w.people[i].skills = []; w.people[i].job = nil }
        w.people[0].skills = [.init(skill: .farming, level: 1)]
        w.people[0].isDead = true
        w.people[1].skills = [.init(skill: .hunting, level: 1)]
        w.people[1].homeID = nil
        let e = GameEngine(world: w)
        #expect(e.householdToolDemand(for: w.people[1]) == nil)
        #expect(e.preferredToolDemand(for: w.people[2], craftSkill: 16) == nil)
    }

    @Test func competingDemandsRemainDeterministicAfterSaveReloadAndReordering() throws {
        var w = World(seed: 123)
        for i in w.people.indices { w.people[i].skills = []; w.people[i].job = nil }
        w.people[0].skills = [.init(skill: .ironGathering, level: 1)]
        w.people[1].skills = [.init(skill: .hunting, level: 1)]
        w.people[0].job = .init(kind: .iron, buildingID: nil, skill: 1)
        w.people[1].job = .init(kind: .hunting, buildingID: nil, skill: 1)
        w.people[2].skills = [.init(skill: .farming, level: 1)]
        w.people[2].job = .init(kind: .farm, buildingID: nil, skill: 1)
        let buyer = w.people[0]
        let original = GameEngine(world: w)
        let restoredWorld = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w))
        var reorderedWorld = restoredWorld
        reorderedWorld.people.reverse()
        reorderedWorld.houses.reverse()
        let restored = GameEngine(world: restoredWorld)
        let reordered = GameEngine(world: reorderedWorld)

        for engine in [original, restored, reordered] {
            #expect(engine.householdToolDemand(for: buyer) == .pickaxe)
            #expect(engine.preferredToolDemand(for: buyer, craftSkill: 16) == .pickaxe)
            #expect(engine.preferredToolDemand(for: buyer, craftSkill: 10) == .shovel)
        }
    }

    @Test func competingWorkplaceAllocationMatchesAfterSaveReload() throws {
        var w = World(seed: 124)
        let office = try #require(w.buildings.first { $0.type == .ironGathererOffice })
        w.minute = Balance.workStartMinute
        w.houses[0].tools = [.pickaxe]
        for i in 0...1 {
            w.people[i].job = .init(kind: .iron, buildingID: office.id, skill: 1)
            w.people[i].position = office.position
        }
        let lowID = w.people[0].id
        let highID = w.people[1].id
        var decoded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w))
        decoded.people.reverse()
        let original = GameEngine(world: w)
        let restored = GameEngine(world: decoded)
        for engine in [original, restored] {
            engine.allocateWorkplaceTools()
            let low = try #require(engine.world.people.first { $0.id == lowID })
            let high = try #require(engine.world.people.first { $0.id == highID })
            #expect(low.tools.map(\.kind) == [.pickaxe])
            #expect(high.tools.isEmpty)
            #expect(engine.world.houses[0].tools.isEmpty)
        }
    }

    @Test func toolAllocationBonusAndSavedExpiry() throws {
        var w = World(seed: 9)
        w.houses[0].tools = [.pickaxe]
        let e = GameEngine(world: w)
        e.allocateTool(0, for: .iron)
        #expect(e.effectiveSkill(0, job: .iron, actual: 10) == 11)
        #expect(e.effectiveSkill(0, job: .stone, actual: 40) == 40)
        #expect(e.world.people[0].tools.first?.firstUseDay == nil)
        e.world.day = 5; e.useTool(0, kind: .pickaxe)
        let saved = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        let restored = GameEngine(world: saved)
        restored.world.day = 14; restored.expireTools()
        #expect(restored.world.people[0].tools.count == 1)
        restored.world.day = 15; restored.expireTools()
        #expect(restored.world.people[0].tools.isEmpty)
    }
    @Test func allocationWaitsForWorkplaceAndTeacherHasPriority() {
        var w = World(seed: 77)
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.people[1].kind = .child
        w.people[1].skills = [.init(skill: .farming, level: 2)]
        w.houses[0].tools = [.pencil]
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.houses[0].tools == [.pencil])
        #expect(e.world.people[0].tools.isEmpty && e.world.people[1].tools.isEmpty)
        e.advance(minutes: Balance.workStartMinute - e.world.minute)
        #expect(e.world.people[0].job?.kind == .teacher)
        #expect(e.world.people[0].tools.contains { $0.kind == .pencil })
        #expect(e.world.people[1].tools.isEmpty)
    }
    @Test func pupilWaitsForLaterArrivingTeacher() throws {
        var w = World(seed: 77)
        w.people[1].kind = .child
        w.houses[0].tools = [.pencil]
        let school = try #require(w.buildings.first { $0.type == .school })
        w.people[0].job = .init(kind: .teacher, buildingID: school.id, skill: 1)
        w.people[1].job = .init(kind: .student, buildingID: school.id, skill: 1)
        w.people[1].position = school.position
        w.minute = Balance.workStartMinute
        let e = GameEngine(world: w)
        e.allocateWorkplaceTools()
        #expect(e.world.houses[0].tools == [.pencil])
        e.world.people[0].position = school.position
        e.allocateWorkplaceTools()
        #expect(e.world.people[0].tools.contains { $0.kind == .pencil })
        #expect(e.world.people[1].tools.isEmpty)
    }
    @Test func maximumTeacherWaitsForLaterArrivingPupil() throws {
        var w = World(seed: 77)
        w.people[1].kind = .child
        w.people[0].skills = [.init(skill: .teaching, level: Balance.maximumWorkSkill)]
        w.houses[0].tools = [.pencil]
        let school = try #require(w.buildings.first { $0.type == .school })
        w.people[0].job = .init(kind: .teacher, buildingID: school.id, skill: Balance.maximumWorkSkill)
        w.people[1].job = .init(kind: .student, buildingID: school.id, skill: 1)
        w.people[0].position = school.position
        w.minute = Balance.workStartMinute
        let e = GameEngine(world: w)
        e.allocateWorkplaceTools()
        #expect(e.world.houses[0].tools == [.pencil])
        e.world.people[1].position = school.position
        e.allocateWorkplaceTools()
        #expect(e.world.people[1].tools.contains { $0.kind == .pencil })
        #expect(e.world.people[0].tools.isEmpty)
    }
    @Test func pencilDoesNotBoostTeachingEfficiency() {
        var w = World(seed: 4)
        w.houses[0].tools = [.pencil]
        let e = GameEngine(world: w)
        e.allocateTool(0, for: .teacher)
        #expect(e.effectiveSkill(0, job: .teacher, actual: 10) == 10)
        e.pencilRoll(0, skill: .teaching)
        #expect(e.world.people[0].tools.first?.firstUseDay == 1)
    }
    @Test func toolsAreTradedAndDelivered() {
        var w = World(seed: 9)
        w.houses[0].food = 30
        w.houses[0].tools = [.pickaxe, .pickaxe]
        w.people[0].skills = []; w.people[1].skills = []
        w.houses[1].food = 50; w.houses[1].budget = 400
        w.people[2].skills = [.init(skill: .ironGathering, level: 1)]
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
        #expect(e.world.people[2].carriedTools == [.pickaxe])
        #expect(e.world.houses[1].budget == startingBudget - 300)
        #expect(e.world.marketDay?.offers.first?.remaining == 1)
        #expect(e.world.productSalesToday?.amounts.first(where: { $0.product == .pickaxe })?.quantity == 1)
        #expect(e.productStocks().first(where: { $0.product == .pickaxe })?.quantity == 2)
        e.world.houses[0].goods = 7
        e.world.houses[0].identifiedGoods = [.init(product: .furniture, quantity: 2)]
        e.world.queenGoods = 1
        e.world.queenIdentifiedGoods = [.init(product: .furniture, quantity: 1)]
        e.world.people[2].carriedProducts = [.init(product: .furniture, quantity: 3)]
        e.world.marketDay?.queenProducts = [.init(product: .furniture, quantity: 4)]
        #expect(e.productStocks().first(where: { $0.product == .furniture })?.quantity == 10)
        e.world.houses[0].tools = []
        e.world.houses[0].goods = 3
        e.world.houses[0].identifiedGoods = [.init(product: .woodDecoration, quantity: 3,
                                                  subtype: CraftedProductSubtype.defaultSubtype(for: .woodDecoration))]
        e.prepareMarketDay()
        #expect(e.world.marketDay?.offers.first?.product == .woodDecoration)
        #expect(e.world.houses[0].goods == 0)
        e.releaseMarketReservation(for: 0)
        #expect(e.world.people[0].carriedProducts?.first?.quantity == 3)
        #expect(e.productStocks().first(where: { $0.product == .woodDecoration })?.quantity == 3)
    }
    @Test func craftspersonProducesNeededTools() {
        var w = World(seed: 5)
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.firstMarketEligibleDay = nil
        w.buildings = [World.Building(id: w.nextID, name: "Forge", type: .forge, position: GridPoint(x: 4, y: 1))]
        w.nextID += 1
        w.people[0].skills = [.init(skill: .ironWorking, level: 10), .init(skill: .farming, level: 1)]
        for i in 1..<w.people.count { w.people[i].isDead = true }
        w.houses[0].food = 100; w.houses[0].iron = 10
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.dinnerMinute)
        #expect(e.world.houses[0].tools.contains(.shovel))
    }

    @Test func craftspersonPrioritizesAnotherWorkersActualWorkTool() throws {
        var w = World(seed: 5)
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.firstMarketEligibleDay = nil
        let forge = World.Building(id: w.nextID, name: "Forge", type: .forge, position: GridPoint(x: 4, y: 1))
        w.nextID += 1
        w.buildings.append(forge)
        w.people[0].skills = [.init(skill: .ironWorking, level: 16), .init(skill: .farming, level: 1)]
        w.people[1].skills = [.init(skill: .hunting, level: 1)]
        for i in 2..<w.people.count { w.people[i].isDead = true }
        w.houses[0].food = 100
        w.houses[0].iron = 10
        // D-595: the starter hunting office (9,2) is beyond 30 walking minutes from house (2,2).
        if let h = w.buildings.firstIndex(where: { $0.type == .huntingOffice }) { w.buildings[h].position = GridPoint(x: 3, y: 2) }
        w.day = 2
        w.productSalesYesterday = .init(day: 1, amounts: [
            .init(product: .nails, quantity: 3), .init(product: .pickaxe, quantity: 5),
            .init(product: .gun, quantity: 5)
        ])
        w.productStockYesterday = .init(day: 1, amounts: [])
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w))
        for world in [w, restored] {
            let e = GameEngine(world: world)
            #expect(e.scarceProduct(for: .craftIron, skill: 16) == .pickaxe)
            #expect(e.scarceProduct(for: .craftIron, skill: 10) == .nails)
            e.assignJobs()

            #expect(e.world.people[0].job?.kind == .craftIron)
            #expect(e.world.people[1].job?.kind == .hunting)
            #expect(e.world.people[0].job?.productTool == .gun)
            #expect(e.world.people[0].job?.reservedCraftInput == Balance.craftingInputPerWorker)
            #expect(e.productStocks().first(where: { $0.product == .iron })?.quantity == Balance.craftingInputPerWorker)
            let resumed = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
            #expect(resumed.productStocks().first(where: { $0.product == .iron })?.quantity == Balance.craftingInputPerWorker)
        }
        w.people[0].skills = [.init(skill: .ironWorking, level: 16)]
        w.people[1].skills = []
        w.people[1].isDead = true
        let e = GameEngine(world: w)
        e.assignJobs()
        #expect(e.world.people[0].job?.productTool == .pickaxe)
    }

    @Test func competingCraftersPrioritizeTheirHouseholdWorkToolsAfterReload() throws {
        var w = World(seed: 125)
        w.firstMarketEligibleDay = nil
        let huntingOffice = try #require(w.buildings.first { $0.type == .huntingOffice })
        let forge = World.Building(id: w.nextID, name: "Forge", type: .forge,
                                   position: GridPoint(x: 4, y: 1), level: 6)
        w.nextID += 1
        w.buildings = [forge, huntingOffice]
        w.people[0].skills = [.init(skill: .ironWorking, level: 16)]
        w.people[1].skills = [.init(skill: .farming, level: 1)]
        w.people[2].skills = [.init(skill: .ironWorking, level: 16)]
        w.people[3].skills = [.init(skill: .hunting, level: 1)]
        for i in w.houses.indices {
            w.houses[i].food = 100
            w.houses[i].iron = Balance.craftingInputPerWorker
        }
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w))
        let engines = [GameEngine(world: w), GameEngine(world: restored)]
        for engine in engines {
            engine.assignJobs()
            #expect(engine.world.people[0].job?.kind == .craftIron)
            #expect(engine.world.people[2].job?.kind == .craftIron)
            #expect(engine.world.people[1].job?.kind == .plant)
            #expect(engine.world.people[3].job?.kind == .hunting)
            #expect(engine.world.people[0].job?.productTool == .shovel)
            #expect(engine.world.people[2].job?.productTool == .gun)
        }
        #expect(engines[0].world.rng == engines[1].world.rng)
    }

    @Test func strictQueenDoesNotOverrideForToolDemand() {
        var w = World(seed: 11)
        w.firstMarketEligibleDay = nil
        // Model the pre-market legacy fixture so selling cannot preempt work scoring.
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.houses[0].food = 100; w.houses[0].iron = 10
        w.queenWood = 10; w.queenIron = 5; w.queenStone = 5
        w.buildings.append(.init(id: w.nextID, name: "Forge", type: .forge, position: GridPoint(x: 4, y: 1)))
        w.nextID += 1
        w.people[0].skills = [.init(skill: .woodGathering, level: 20), .init(skill: .ironWorking, level: Balance.shovelPencilMinimumSkill), .init(skill: .farming, level: 1)]
        for i in 1..<w.people.count { w.people[i].isDead = true }
        let friendly = GameEngine(world: w)
        #expect(friendly.preferredToolDemand(for: w.people[0], craftSkill: Balance.shovelPencilMinimumSkill) == .shovel)
        #expect(friendly.scarceProduct(for: .craftIron, skill: Balance.shovelPencilMinimumSkill) == nil)
        friendly.assignJobs()
        w.strictness = .lessEasy
        let strict = GameEngine(world: w)
        strict.assignJobs()
        #expect(friendly.world.people[0].job?.kind == .wood)
        #expect(strict.world.people[0].job?.kind == .wood)
        #expect(!strict.world.events.contains { $0.kind == .queenIntervention })

        // Without the higher-skilled alternative, the same input and demand
        // must permit crafting a shovel; otherwise the comparison is vacuous.
        w.people[0].skills.removeAll { $0.skill == .woodGathering }
        let crafting = GameEngine(world: w)
        crafting.assignJobs()
        #expect(crafting.world.people[0].job?.kind == .craftIron)
        #expect(crafting.world.people[0].job?.productTool == .shovel)
        #expect(crafting.world.people[0].job?.reservedCraftInput == Balance.craftingInputPerWorker)
    }
    @Test func strictQueenOverridesOrdinarySkillPreference() {
        var w = World(seed: 11)
        w.firstMarketEligibleDay = nil
        // Model the pre-market legacy fixture so schooling cannot preempt work scoring.
        w.buildings.removeAll { $0.type == .market }
        w.firstMarketBuilt = false
        w.houses[0].food = 100; w.houses[1].food = 100
        w.people[0].skills = [.init(skill: .woodGathering, level: 10), .init(skill: .ironGathering, level: 1)]
        w.queenWood = 10; w.queenIron = 0; w.queenStone = 5
        let friendly = GameEngine(world: w)
        friendly.assignJobs()
        w.strictness = .lessEasy
        let strict = GameEngine(world: w)
        strict.assignJobs()
        #expect(friendly.world.people[0].job?.kind == .wood)
        #expect(strict.world.people[0].job?.kind == .iron)
        #expect(!friendly.world.events.contains { $0.kind == .queenIntervention })
        #expect(strict.world.events.contains { event in
            event.kind == .queenIntervention && event.defaultSeverity == .high &&
            event.facts.contains { $0.key == "subject" && $0.entityID == w.people[0].id }
        })
    }
}
