import Foundation
import Testing
@testable import GameCore

@Suite struct HousingFinanceTests {
    @Test func initialTaxAssessesAdultsOnceAndChildrenOweNothing() {
        var world = World(seed: 701)
        world.people[1].kind = .child
        let engine = GameEngine(world: world)

        #expect(engine.world.housingTaxAssessedDay == 1)
        #expect(engine.world.housingTaxExemptionsResolved == true)
        #expect(engine.world.houses[0].budget == 199)
        #expect(engine.world.houses[1].budget == 198)
        #expect(engine.world.queenEarned == 3)
        engine.assessHousingTaxIfNeeded()
        #expect(engine.world.houses.map(\.budget) == [199, 198])
        #expect(engine.world.queenEarned == 3)
    }

    @Test func unpaidTaxBecomesHouseDebtWithoutInterest() {
        var world = World(seed: 702)
        world.houses[0].budget = 0
        world.houses[1].budget = 0
        let engine = GameEngine(world: world)

        #expect(engine.world.houses.map { $0.housingTaxDebt ?? 0 } == [2, 2])
        #expect(engine.world.houses.map(\.budget) == [0, 0])
        #expect(engine.world.queenEarned == 0)
        engine.assessHousingTaxIfNeeded()
        #expect(engine.world.houses.map { $0.housingTaxDebt ?? 0 } == [2, 2])

        engine.world.day = 2
        engine.assessHousingTaxIfNeeded()
        #expect(engine.world.houses.map { $0.housingTaxDebt ?? 0 } == [4, 4])
        #expect(engine.world.queenEarned == 0)
    }

    @Test func debtRemainsWithHouseAfterResidentsMove() {
        var world = World(seed: 708)
        world.houses[0].budget = 0
        let engine = GameEngine(world: world)
        let oldHouse = engine.world.houses[0].id
        let newHouse = engine.world.houses[1].id
        engine.world.people[0].homeID = newHouse
        engine.world.people[1].homeID = newHouse

        #expect(engine.world.houses[0].housingTaxDebt == 2)
        engine.creditHouseholdBudget(houseID: oldHouse, amount: 1)
        #expect(engine.world.houses[0].housingTaxDebt == 1)
        #expect(engine.world.houses[1].housingTaxDebt == 0)
    }

    @Test func marketSaleKeepsDebtUntilSellerReturnsHome() {
        var world = World(seed: 703)
        world.houses[0].budget = 0
        let seller = world.people[0]
        let marketBuilding = World.Building(
            id: world.nextID,
            name: "Market",
            type: .market,
            position: world.newBuildingPosition()!
        )
        world.nextID += 1
        world.buildings.append(marketBuilding)
        let marketDay = World.MarketDay(
            buildingID: marketBuilding.id,
            closeMinute: Balance.dinnerMinute,
            offers: [.init(sellerID: seller.id, houseID: world.houses[0].id,
                           resource: .wood, remaining: 0, sold: 1, proceeds: 5, price: 5)],
            queenArrival: nil,
            queenReturn: nil
        )
        world.marketDays = [marketDay]
        let engine = GameEngine(world: world)

        #expect(engine.world.houses[0].housingTaxDebt == 2)
        #expect(engine.world.houses[0].budget == 0)
        #expect(engine.world.queenEarned == 2)
        #expect(engine.world.marketDays?[0].offers[0].proceeds == 5)

        engine.settleSeller(0)

        #expect(engine.world.houses[0].housingTaxDebt == 0)
        #expect(engine.world.houses[0].budget == 3)
        #expect(engine.world.queenEarned == 4)
    }

    @Test func gatheringChestReceiptRepaysDebtBeforeBudgetCredit() throws {
        var world = World(seed: 704)
        world.houses[0].budget = 0
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 1)
        let object = World.Gatherable(id: world.nextID, kind: .tree, position: GridPoint(x: 1, y: 1))
        world.gatherables = [object]
        var chestSeed: UInt64 = 0
        while true {
            var rng = SplitMix64(seed: chestSeed)
            if rng.nextUnit() < Balance.chestChance { break }
            chestSeed += 1
        }
        let engine = GameEngine(world: world)
        engine.world.rng = SplitMix64(seed: chestSeed)

        engine.collect(0, id: object.id)

        #expect(engine.world.houses[0].housingTaxDebt == 0)
        #expect(engine.world.houses[0].budget == Balance.chestCoins - 2)
        #expect(engine.world.queenEarned == 4)
        #expect(engine.world.events.contains { $0.kind == .gatheringChest })
    }

    @Test func unpaidWageExemptionIsFixedAndLatePaymentCollectsOriginalHouseTaxOnce() throws {
        var world = World(seed: 705)
        world.queenFood = Balance.foodWage - 1
        world.houses[0].budget = 0
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[1].skills = [.init(skill: .woodGathering, level: 1)]
        let engine = GameEngine(world: world)

        #expect(engine.world.housingTaxExemptionsResolved == true)
        #expect(engine.world.housingTaxAssessments?.first {
            $0.personID == world.people[0].id
        }?.wageExempt == true)
        #expect(engine.world.houses[0].budget == 0)
        #expect((engine.world.houses[0].housingTaxDebt ?? 0) == 0)

        engine.world.people[0].homeID = engine.world.houses[1].id
        engine.world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 10)
        engine.world.people[0].workedToday = true
        engine.world.queenFood = Balance.foodWage
        let foodBefore = engine.world.houses[1].food
        engine.payWagesAndQueenDinner()
        #expect(engine.world.houses[1].food == foodBefore + Balance.foodWage)
        #expect(engine.world.houses[0].housingTaxDebt == 1)
        #expect(engine.world.houses[1].housingTaxDebt == 0)

        engine.payWagesAndQueenDinner()
        #expect(engine.world.houses[1].food == foodBefore + Balance.foodWage)
        #expect(engine.world.houses[0].housingTaxDebt == 1)

        let restored = GameEngine(world: try JSONDecoder().decode(
            World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.world.houses[0].housingTaxDebt == 1)
        #expect(restored.world.foodWagePaidIDs == engine.world.foodWagePaidIDs)
        #expect(restored.world.housingTaxExemptionsResolved == true)
        restored.assessHousingTaxIfNeeded()
        #expect(restored.world.houses[0].housingTaxDebt == 1)
    }

    @Test func wagePaymentAtDinnerIsFullAndPrecedesHouseholdDinner() throws {
        var world = World(seed: 706)
        world.people[0].skills = [.init(skill: .teaching, level: 1)]
        world.people[1].kind = .child
        world.people[1].skills = [.init(skill: .woodGathering, level: 1)]
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].food = 100
        world.queenFood = Balance.foodWage + Balance.queenFoodPerDay / Balance.mealsPerDay
        let school = try #require(world.buildings.first { $0.type == .school })
        world.buildings = [school]
        world.gatherables = []
        world.coops = []
        let engine = GameEngine(world: world)

        engine.advance(minutes: Balance.dinnerMinute - 1)
        #expect(engine.world.people[0].job?.kind == .teacher)
        #expect(engine.world.people[0].workedToday)
        let foodBeforeDinner = engine.world.houses[0].food
        engine.advance(minutes: 1)
        let expectedDinner = Balance.adultFoodPerDay / Balance.mealsPerDay + Balance.childDinnerFood
        #expect(engine.world.houses[0].food == foodBeforeDinner + Balance.foodWage - expectedDinner)
        #expect(engine.world.queenFood == 0)
    }

    @Test func collapseForgivesRemainingHousingTaxDebt() {
        var world = World(seed: 707)
        world.people[0].isDead = true
        world.people[1].isDead = true
        world.houses[0].budget = 0
        let houseID = world.houses[0].id
        let engine = GameEngine(world: world)
        engine.world.houses[0].housingTaxDebt = 2
        engine.world.houses[0].vacantSince = -Balance.houseVacancyMinutes
        let earnedBeforeCollapse = engine.world.queenEarned
        engine.updateVacantHouses()
        #expect(!engine.world.houses.contains { $0.id == houseID })
        #expect(engine.world.queenEarned == earnedBeforeCollapse)
    }

    @Test func exemptionPlanningUsesSeededTieBreaks() {
        var world = World(seed: 709)
        world.queenFood = Balance.foodWage
        for index in [0, 2] {
            world.people[index].job = .init(kind: .teacher, buildingID: nil, skill: 1)
            world.people[index].workedToday = true
        }
        let first = GameEngine(world: world)
        let second = GameEngine(world: world)

        #expect(first.world.housingTaxAssessments?.filter(\.wageExempt).map(\.personID) ==
                second.world.housingTaxAssessments?.filter(\.wageExempt).map(\.personID))
        #expect(first.world.rng == second.world.rng)
    }

    @Test func provisionalForecastDoesNotCommitJobsOrSpendResources() throws {
        var world = World(seed: 710)
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[1].skills = [.init(skill: .woodGathering, level: 1)]
        world.queenFood = 0
        world.minute = 500
        let engine = GameEngine(world: world)
        let original = engine.world
        let unpaid = engine.forecastUnpaidWages(for: world.day + 1)
        #expect(unpaid.contains(world.people[0].id))
        #expect(engine.world.people.map(\.job?.kind) == original.people.map(\.job?.kind))
        #expect(engine.world.houses.map(\.food) == original.houses.map(\.food))
        #expect(engine.world.houses.map(\.budget) == original.houses.map(\.budget))
        #expect(engine.world.events.count == original.events.count)
        #expect(engine.world.day == original.day)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(original)))
        #expect(restored.forecastUnpaidWages(for: world.day + 1) == unpaid)
        #expect(restored.world.rng == engine.world.rng)
    }

    @Test func foodBecomingAvailableAfterDinnerPaysOnceAndCollectsDeferredTax() throws {
        var world = World(seed: 711)
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[1].skills = [.init(skill: .woodGathering, level: 1)]
        world.houses[0].budget = 0
        world.queenFood = 0
        world.coops = []
        let engine = GameEngine(world: world)
        let teacherID = world.people[0].id
        #expect(engine.world.housingTaxAssessments?.first { $0.personID == teacherID }?.wageExempt == true)
        engine.world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 10)
        engine.world.people[0].workedToday = true
        engine.world.minute = Balance.dinnerMinute
        engine.payWagesAndQueenDinner()
        #expect(!(engine.world.foodWagePaidIDs ?? []).contains(teacherID))
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            let before = game.world.houses[0].food
            game.world.queenFood = Balance.foodWage
            game.advance(minutes: 1)
            #expect(game.world.houses[0].food == before + Balance.foodWage)
            #expect(game.world.houses[0].housingTaxDebt == 1)
            #expect(game.world.foodWagePaidIDs?.filter { $0 == teacherID }.count == 1)
            game.advance(minutes: 1)
            #expect(game.world.houses[0].food == before + Balance.foodWage)
            #expect(game.world.houses[0].housingTaxDebt == 1)
        }
    }

    @Test func extremeShortageDoesNotShuffleIneligibleDonors() {
        var world = World(seed: 712)
        world.minute = Balance.dinnerMinute
        world.strictness = .extremelyStrict
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = true
        world.houses[1].food = 5
        world.houses.append(.init(id: world.nextID, name: "Donor", position: .init(x: 0, y: 0), food: 5, budget: 0))
        let engine = GameEngine(world: world)
        let before = engine.world.rng
        engine.payWagesAndQueenDinner()
        #expect(engine.world.rng == before)
        #expect(engine.world.houses.map(\.food) == world.houses.map(\.food))
        #expect(engine.world.foodWagePaidIDs?.isEmpty != false)
    }

    @Test func nextDayPlanningDoesNotTreatYesterdayWagesAsNewCredits() {
        var world = World(seed: 714)
        world.minute = Balance.minutesPerDay - 1
        world.strictness = .extremelyStrict
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].food = 100
        world.houses[1].food = Balance.foodWage
        world.foodWageCredits = [.init(houseID: world.houses[1].id, amount: Balance.foodWage)]
        world.foodWageProhibitions = [
            .init(personID: world.people[0].id, profession: .teacher, effectiveDay: world.day + 1)
        ]
        let engine = GameEngine(world: world)
        let plan = engine.provisionalWagePlan(for: world.day + 1)
        #expect(plan.world.people[0].job?.kind == .teacher)
        #expect(engine.world.foodWageCredits?.first?.amount == Balance.foodWage)
        #expect(engine.world.foodWageProhibitions?.count == 1)
    }

    @Test func extremeLateWageCombinesDonorsOnlyOnceAfterReload() throws {
        var world = World(seed: 713)
        world.minute = Balance.dinnerMinute
        world.strictness = .extremelyStrict
        world.queenFood = 100
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = true
        world.houses[1].food = 7
        world.houses.append(.init(id: world.nextID, name: "Donor", position: .init(x: 0, y: 0), food: 7, budget: 0))
        let engine = GameEngine(world: world)
        engine.payWagesAndQueenDinner()
        let afterDinner = engine.world.queenFood
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.world.houses[2].food += 1
            let recipientFood = game.world.houses[0].food
            game.retryUnpaidFoodWagesIfFundable()
            #expect(game.world.houses[0].food == recipientFood + Balance.foodWage)
            #expect(game.world.houses[1].food + game.world.houses[2].food == 0)
            #expect(game.world.queenFood == afterDinner)
            game.retryUnpaidFoodWagesIfFundable()
            #expect(game.world.houses[0].food == recipientFood + Balance.foodWage)
            #expect(game.world.foodWagePaidIDs?.filter { $0 == world.people[0].id }.count == 1)
        }
        #expect(engine.world.rng == restored.world.rng)
    }

    @Test func initialExemptionDoesNotCommitMorningChoiceAndLaterWageTaxesOnce() throws {
        var world = World(seed: 715)
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].food = 100
        world.houses[0].budget = 0
        world.queenFood = 0
        world.coops = []
        world.buildings = [try #require(world.buildings.first { $0.type == .school })]
        let engine = GameEngine(world: world)
        let teacherID = world.people[0].id
        #expect(engine.world.housingTaxAssessments?.first { $0.personID == teacherID }?.wageExempt == true)
        #expect(engine.world.people[0].job == nil)

        engine.world.queenFood = Balance.foodWage + Balance.queenFoodPerDay
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: Balance.breakfastMinute)
            #expect(game.world.people[0].job?.kind == .teacher)
            #expect(game.world.housingTaxAssessments?.first { $0.personID == teacherID }?.wageExempt == true)
            game.advance(minutes: Balance.dinnerMinute - Balance.breakfastMinute)
            #expect(game.world.people[0].workedToday)
            #expect(game.world.foodWagePaidIDs?.filter { $0 == teacherID }.count == 1)
            #expect(game.world.houses[0].housingTaxDebt == 1)
            game.advance(minutes: 1)
            #expect(game.world.houses[0].housingTaxDebt == 1)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func laterShortageDoesNotChangeWorkOrRefundInitialTax() throws {
        var world = World(seed: 716)
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].food = 100
        world.houses[0].budget = 0
        world.queenFood = Balance.foodWage
        world.coops = []
        world.buildings = [try #require(world.buildings.first { $0.type == .school })]
        let engine = GameEngine(world: world)
        let teacherID = world.people[0].id
        #expect(engine.world.housingTaxAssessments?.first { $0.personID == teacherID }?.wageExempt == false)
        #expect(engine.world.houses[0].housingTaxDebt == 1)
        engine.advance(minutes: Balance.breakfastMinute)
        #expect(engine.world.people[0].job?.kind == .teacher)
        engine.world.queenFood = 0
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: Balance.dinnerMinute - Balance.breakfastMinute)
            #expect(game.world.people[0].job?.kind == .teacher)
            #expect(game.world.people[0].workedToday)
            #expect(!(game.world.foodWagePaidIDs ?? []).contains(teacherID))
            #expect(game.world.housingTaxAssessments?.first { $0.personID == teacherID }?.wageExempt == false)
            #expect(game.world.houses[0].housingTaxDebt == 1)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func midnightForecastRemainsProvisionalThroughMorningAndLatePayment() throws {
        var world = World(seed: 717)
        world.minute = Balance.minutesPerDay - 1
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].food = 100
        world.houses[0].budget = 0
        world.queenFood = 0
        world.coops = []
        world.buildings = [try #require(world.buildings.first { $0.type == .school })]
        let engine = GameEngine(world: world)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
        let teacherID = world.people[0].id
        for game in [engine, replay] {
            game.advance(minutes: 1)
            #expect(game.world.day == 2)
            #expect(game.world.housingTaxAssessments?.first { $0.personID == teacherID }?.wageExempt == true)
            #expect(game.world.people[0].job == nil)
            game.world.queenFood = Balance.foodWage + Balance.queenFoodPerDay
            game.advance(minutes: Balance.breakfastMinute)
            #expect(game.world.people[0].job?.kind == .teacher)
            game.advance(minutes: Balance.dinnerMinute - Balance.breakfastMinute)
            #expect(game.world.people[0].workedToday)
            #expect(game.world.foodWagePaidIDs?.filter { $0 == teacherID }.count == 1)
            #expect(game.world.houses[0].housingTaxDebt == 1)
        }
        #expect(engine.world.rng == replay.world.rng)
    }
}
