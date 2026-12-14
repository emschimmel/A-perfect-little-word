import Foundation
import Testing
@testable import GameCore

@Suite struct HousingFinanceTests {
    private func morningTeacher(strictness: QueenStrictness, food: Int) throws -> GameEngine {
        var world = World(seed: 821)
        world.strictness = strictness
        world.queenFood = food
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].food = 100
        world.coops = []
        world.buildings = [try #require(world.buildings.first { $0.type == .school })]
        return GameEngine(world: world)
    }

    @Test func morningWageClaimLeavesBreakfastAndChoiceUntouchedAcrossReload() throws {
        let engine = try morningTeacher(strictness: .friendly, food: Balance.foodWage)
        let id = engine.world.people[0].id
        #expect(engine.world.morningFoodWagePlan == nil)
        engine.advance(minutes: Balance.breakfastMinute)
        #expect(engine.world.people[0].job?.kind == .teacher)
        #expect(engine.world.morningFoodWagePlan?.personIDs == [id])
        #expect(engine.world.queenFood == Balance.foodWage)
        #expect(engine.morningFoodWageReservation == 0)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.advance(minutes: Balance.queenBreakfastMinute - game.world.minute)
            #expect(game.world.queenFood == Balance.foodWage - Balance.queenFoodPerDay / Balance.mealsPerDay)
            #expect(game.morningFoodWageReservation == game.world.queenFood)
            #expect(game.outstandingPlannedFoodWages == Balance.foodWage)
            #expect(game.world.people[0].job?.kind == .teacher)
            game.advance(minutes: Balance.dinnerMinute - game.world.minute)
            #expect(game.world.people[0].workedToday)
            #expect(!(game.world.foodWagePaidIDs ?? []).contains(id))
            #expect(game.world.morningFoodWagePlan == nil)
        }
        #expect(engine.world.rng == restored.world.rng)
    }

    @Test(arguments: [
        (QueenStrictness.friendly, true),
        (.strict, true),
        (.veryStrict, false)
    ])
    func morningReservationDoesNotOverrideDinnerPriority(strictness: QueenStrictness, paid: Bool) throws {
        let engine = try morningTeacher(strictness: strictness, food: Balance.foodWage + Balance.queenFoodPerDay / Balance.mealsPerDay)
        engine.advance(minutes: Balance.queenBreakfastMinute)
        #expect(engine.morningFoodWageReservation == Balance.foodWage)
        let id = engine.world.people[0].id
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: Balance.dinnerMinute - game.world.minute)
            #expect((game.world.foodWagePaidIDs ?? []).contains(id) == paid)
            #expect(game.world.queenFood == (paid ? 0 : Balance.foodWage - Balance.queenFoodPerDay / Balance.mealsPerDay))
            #expect(game.world.people[0].job?.kind == .teacher)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func extremeMorningPlanDoesNotReserveQueenFood() throws {
        let engine = try morningTeacher(strictness: .extremelyStrict, food: 100)
        engine.world.houses[1].food = 0
        engine.advance(minutes: Balance.queenBreakfastMinute)
        #expect(engine.world.people[0].job?.kind != .teacher)
        #expect(engine.world.morningFoodWagePlan?.personIDs == [])
        #expect(engine.morningFoodWageReservation == 0)
        #expect(engine.outstandingPlannedFoodWages == 0)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.foodWageProhibitions?.contains {
            $0.personID == engine.world.people[0].id && $0.effectiveDay == engine.world.day
        } == true)
    }

    @Test func wageClaimBlocksOtherWithdrawalsButNotBreakfastOrDinner() throws {
        let engine = try morningTeacher(strictness: .friendly, food: 40)
        engine.advance(minutes: Balance.breakfastMinute)
        let claim = Balance.foodWage
        #expect(engine.morningFoodWageReservation == 0)
        #expect(engine.withdrawQueenFood(1, for: .other) == 1)
        engine.advance(minutes: Balance.queenBreakfastMinute - engine.world.minute)
        #expect(engine.morningFoodWageReservation == claim)
        #expect(engine.withdrawQueenFood(100, for: .other) == 14)
        #expect(engine.world.queenFood == claim)
        #expect(engine.withdrawQueenFood(1, for: .other) == 0)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: Balance.dinnerMinute - game.world.minute)
            #expect(game.world.foodWagePaidIDs?.contains(game.world.people[0].id) == true)
            #expect(game.world.queenFood == 0)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func wageClaimTracksAvailableStockAndCurrentEmployment() throws {
        let engine = try morningTeacher(strictness: .friendly, food: 12)
        engine.advance(minutes: Balance.queenBreakfastMinute)
        #expect(engine.world.queenFood == 2)
        #expect(engine.morningFoodWageReservation == 2)
        #expect(engine.withdrawQueenFood(10, for: .other) == 0)
        engine.world.queenFood += 20
        #expect(engine.morningFoodWageReservation == Balance.foodWage)
        #expect(engine.withdrawQueenFood(10, for: .other) == 7)
        engine.world.people[0].isDead = true
        #expect(engine.morningFoodWageReservation == 0)
        #expect(engine.withdrawQueenFood(10, for: .other) == 10)
    }

    @Test func plannedShortagePromptsMarketPurchaseAndArrivalFundsWage() throws {
        var world = World(seed: 824)
        world.minute = 910
        world.queenFood = Balance.foodWage - 1
        world.coops = []
        let market = World.Building(id: world.nextID, name: "Market", type: .market, position: .init(x: 4, y: 4))
        world.nextID += 1
        world.buildings.append(market)
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = true
        world.people[1].job = .init(kind: .market, buildingID: market.id, skill: 1)
        world.people[1].position = market.position
        world.marketDays = [.init(buildingID: market.id, closeMinute: 920, offers: [
            .init(sellerID: world.people[1].id, houseID: world.houses[0].id,
                  resource: .food, remaining: 20, price: Balance.basicMarketPrice, stall: 0)
        ])]
        world.queenMarketTrip = .init(day: world.day, phase: .waiting, marketID: market.id,
                                      position: market.position, visited: [market.id])
        let engine = GameEngine(world: world)
        engine.planMorningFoodWages()
        #expect(engine.outstandingPlannedFoodWages == Balance.foodWage)
        engine.advanceMarketMinute()
        let purchased = try #require(engine.world.marketDays?.first?.queenFood)
        #expect(purchased > 0)
        #expect(engine.world.queenFood == Balance.foodWage - 1)

        // Model the existing saved in-transit representation at the 18:00 boundary.
        engine.world.queenMarketTrip = nil
        engine.world.marketDays?[0].queenReturn = Balance.dinnerMinute
        engine.world.minute = Balance.dinnerMinute - 1
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: 1)
            #expect(game.world.foodWagePaidIDs?.contains(world.people[0].id) == true)
            #expect(game.world.marketDays?.first?.queenFood == 0)
            #expect(game.world.morningFoodWagePlan == nil)
        }
        #expect(engine.world.rng == replay.world.rng)
        #expect(engine.world.queenFood == replay.world.queenFood)
    }

    @Test func foodPriorityUsesMorningPlanBeforeWorkIsRecorded() {
        var world = World(seed: 825)
        world.minute = Balance.queenBreakfastMinute
        world.queenFood = 2 * (Balance.queenFoodPerDay / Balance.mealsPerDay)
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = false
        let engine = GameEngine(world: world)
        engine.world.morningFoodWagePlan = .init(day: world.day, personIDs: [])
        #expect(!engine.queenPrioritizesMarketFood)
        engine.planMorningFoodWages()
        #expect(engine.queenPrioritizesMarketFood)
        #expect(engine.world.queenFood == world.queenFood)
        #expect(!engine.world.people[0].workedToday)
    }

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
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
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

    @Test(arguments: [true, false])
    func deferredWageTaxDoesNotChargeMissingOriginalHouse(houseCollapsed: Bool) throws {
        var world = World(seed: 705)
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
        world.queenFood = 0
        world.people[0].skills = [.init(skill: .teaching, level: 10)]
        world.people[1].kind = .child
        if !houseCollapsed { world.people[0].homeID = nil }
        let engine = GameEngine(world: world)
        let personID = world.people[0].id
        let originalHouse = world.houses[0].id
        engine.world.people[0].homeID = world.houses[1].id
        engine.world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 10)
        engine.world.people[0].workedToday = true
        if houseCollapsed {
            #expect(engine.world.housingTaxAssessments?.first { $0.personID == personID }?.wageExempt == true)
            engine.world.houses.removeAll { $0.id == originalHouse }
        } else {
            #expect(engine.world.housingTaxAssessments?.first { $0.personID == personID } == nil)
        }
        engine.world.queenFood = Balance.foodWage
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            let before = try #require(game.world.houses.first { $0.id == world.houses[1].id })
            let earned = game.world.queenEarned
            game.payWagesAndQueenDinner()
            let after = try #require(game.world.houses.first { $0.id == before.id })
            #expect(after.food == before.food + Balance.foodWage)
            #expect(after.budget == before.budget)
            #expect(after.housingTaxDebt == before.housingTaxDebt)
            #expect(game.world.queenEarned == earned)
            #expect(game.world.foodWagePaidIDs?.filter { $0 == personID }.count == 1)
            game.payWagesAndQueenDinner()
            #expect(game.world.queenEarned == earned)
        }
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
        let entrance = world.houses[0].position
        let catID = world.cats.first { $0.homeID == houseID }!.id
        let catIndex = world.cats.firstIndex { $0.id == catID }!
        world.cats[catIndex].position = GridPoint(x: entrance.x + 2, y: entrance.y)
        world.cats[catIndex].journey = .init(points: [world.cats[catIndex].position, entrance])
        let engine = GameEngine(world: world)
        engine.world.houses[0].housingTaxDebt = 2
        engine.world.houses[0].vacantSince = -Balance.houseVacancyMinutes
        let earnedBeforeCollapse = engine.world.queenEarned
        engine.updateVacantHouses()
        #expect(!engine.world.houses.contains { $0.id == houseID })
        #expect(engine.world.events.contains { event in
            event.kind == .buildingCollapse &&
            event.facts.contains { $0.key == "building" && $0.entityID == houseID } &&
            event.facts.contains { $0.key == "buildingType" && $0.text == BuildingType.house.rawValue }
        })
        #expect(engine.world.queenEarned == earnedBeforeCollapse)
        let cat = engine.world.cats.first { $0.id == catID }!
        #expect(cat.position == entrance)
        #expect(cat.homeID == world.houses[1].id && cat.rehoming)
        #expect(cat.journey?.points.first == entrance)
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
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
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

    @Test func provisionalAssignmentRandomnessDoesNotAdvanceSavedRNG() throws {
        var world = World(seed: 719)
        world.minute = 500
        world.queenFood = 0
        world.people[0].skills = [
            .init(skill: .woodGathering, level: 10),
            .init(skill: .ironGathering, level: 10)
        ]
        let engine = GameEngine(world: world)
        let original = engine.world
        let preview = engine.provisionalWagePlan(for: world.day + 1)
        #expect(preview.world.rng != original.rng)
        let unpaid = engine.forecastUnpaidWages(for: world.day + 1)
        #expect(engine.world.rng == original.rng)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(original)))
        #expect(replay.forecastUnpaidWages(for: world.day + 1) == unpaid)
        #expect(replay.world.rng == original.rng)
    }

    @Test func forecastCommitsOnlySeededExemptionTieBreak() throws {
        var world = World(seed: 8)
        world.minute = 500
        world.queenFood = Balance.foodWage
        world.queenWood = 10; world.queenIron = 5; world.queenStone = 5
        world.houses[0].level = 3; world.houses[0].food = 100
        world.houses[1].level = 3; world.houses[1].food = 100
        world.generalRiskLevel = 6
        for i in world.houses.indices { world.houses[i].riskLevel = 6 }
        var adult = world.people[0]
        adult.id = world.nextID; world.nextID += 1
        adult.wantsOwnHome = true
        world.people.append(adult)
        world.people.append(.init(id: world.nextID, name: "Schoolchild", sex: .female,
                                  kind: .child, homeID: world.houses[1].id, skills: []))
        world.nextID += 1
        let engine = GameEngine(world: world)
        let preview = engine.provisionalWagePlan(for: world.day + 1)
        let candidates = preview.world.people.indices.filter {
            let person = preview.world.people[$0]
            return !person.isDead && (person.job?.kind == .teacher || person.job?.kind == .builder)
                && preview.world.houses.contains { $0.id == person.homeID }
        }
        #expect(candidates.count == 2)
        #expect(preview.world.rng != engine.world.rng)
        preview.world.rng = engine.world.rng
        let order = preview.wagePriorityOrder(candidates)
        let expected = Set(order.dropFirst().map { preview.world.people[$0].id })
        let expectedRNG = preview.world.rng
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(engine.forecastUnpaidWages(for: world.day + 1) == expected)
        #expect(engine.world.rng == expectedRNG)
        #expect(restored.forecastUnpaidWages(for: world.day + 1) == expected)
        #expect(restored.world.rng == expectedRNG)
        for (food, unpaidCount) in [(0, 2), (2 * Balance.foodWage, 0)] {
            var variant = world
            variant.queenFood = food
            let game = GameEngine(world: variant)
            let before = game.world.rng
            #expect(game.forecastUnpaidWages(for: world.day + 1).count == unpaidCount)
            #expect(game.world.rng == before)
        }
    }

    @Test func foodBecomingAvailableAfterDinnerPaysOnceAndCollectsDeferredTax() throws {
        var world = World(seed: 711)
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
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
