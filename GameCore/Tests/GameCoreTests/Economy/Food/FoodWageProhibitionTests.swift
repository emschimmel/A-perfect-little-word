import Foundation
import Testing
@testable import GameCore

@Suite struct FoodWageProhibitionTests {
    private struct SavedState: Codable {
        var world: World
        var prohibitions: [FoodWageProfessionProhibition]
    }

    @Test func dueBuilderWageAtMidnightDoesNotRecursivelyAssessTax() throws {
        var world = World(seed: 981)
        world.day = 2
        world.minute = 0
        world.housingTaxAssessedDay = nil
        world.strictness = .extremelyStrict
        world.divineBuilderWageClaims = [
            .init(personID: world.people[0].id, workDay: 1, dueDay: 2,
                  taxHouseID: world.people[0].homeID, taxExempt: false, paid: false)
        ]
        let replayWorld = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        let engine = GameEngine(world: world)
        let replay = GameEngine(world: replayWorld)
        #expect(engine.world.failure == nil)
        #expect(engine.world.housingTaxAssessedDay == 2)
        #expect(engine.world.divineBuilderWageClaims?.first?.paid == false)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))

        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: engine.world.people[1].id, profession: .teacher, effectiveDay: 2)
        ]
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(engine.world.divineBuilderWageClaims?.first?.paid == false)
        #expect(engine.world.failure == nil)
    }

    private func wageEngine(seed: UInt64 = 981) -> GameEngine {
        var world = World(seed: seed)
        world.minute = 1
        world.strictness = .extremelyStrict
        world.houses[0].food = 0
        world.houses[1].food = Balance.foodWage
        for i in [0, 1] {
            world.people[i].job = .init(kind: i == 0 ? .teacher : .builder, buildingID: nil, skill: 1)
            world.people[i].workedToday = true
        }
        return GameEngine(world: world)
    }

    @Test func shortageUsesActualWagePriorityAndStartsNextDay() {
        let engine = wageEngine()
        engine.world.people[0].missedMeals = 3
        engine.world.people[1].missedMeals = 1
        let teacherID = engine.world.people[0].id
        let builderID = engine.world.people[1].id
        engine.payWagesAndQueenDinner()
        var bans: [FoodWageProfessionProhibition] = []
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)

        #expect(engine.world.foodWagePaidIDs == [teacherID])
        #expect(bans == [.init(personID: builderID, profession: .builder, effectiveDay: 2)])
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: builderID, kind: .builder))
        #expect(engine.world.people[1].job?.kind == .builder)
        engine.world.day = 2
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: builderID, kind: .builder))
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: builderID, kind: .teacher))
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: teacherID, kind: .builder))
    }

    @Test func nonExtremeShortageDoesNotCreateBan() {
        let engine = wageEngine()
        engine.world.strictness = .strict
        engine.world.queenFood = 0
        engine.payWagesAndQueenDinner()
        var bans: [FoodWageProfessionProhibition] = []
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        #expect(bans.isEmpty)
    }

    @Test func jesterMoodCanPreventActualShortageBanAcrossReload() throws {
        let engine = wageEngine()
        engine.world.minute = Balance.dinnerMinute
        engine.world.houses[1].food = 0
        engine.world.people[1].workedToday = false
        engine.world.jesterState = .init(day: engine.world.day, cycle: 14, room: .diningHall,
                                         animation: .juggling, attended: true, goodMood: true)
        let seed = try #require((0..<2_000).lazy.map(UInt64.init).first {
            var rng = SplitMix64(seed: $0)
            return rng.nextUnit() < 0.05
        })
        engine.world.rng = SplitMix64(seed: seed)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let unamused = GameEngine(world: engine.world)
        unamused.world.jesterState?.goodMood = false
        for game in [engine, replay, unamused] { game.payWagesAndQueenDinner() }
        #expect(engine.world.foodWageProhibitions?.isEmpty == true)
        #expect(replay.world.foodWageProhibitions == engine.world.foodWageProhibitions)
        #expect(replay.world.rng == engine.world.rng)
        #expect(unamused.world.foodWageProhibitions == [
            .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 2)
        ])
        #expect(engine.world.strictness == .extremelyStrict)
        #expect(engine.world.people[0].job?.kind == .teacher)
        #expect(!(engine.world.foodWagePaidIDs ?? []).contains(engine.world.people[0].id))
    }

    @Test func alreadyActiveBanDoesNotRerollForMood() {
        let engine = wageEngine()
        engine.world.minute = Balance.dinnerMinute
        engine.world.houses[1].food = 0
        engine.world.people[1].workedToday = false
        engine.world.jesterState = .init(day: engine.world.day, cycle: 14, room: .diningHall,
                                         animation: .juggling, attended: true, goodMood: true)
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 1)
        ]
        let before = engine.world.rng
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        #expect(engine.world.rng == before)
        #expect(bans[0].effectiveDay == 1)
    }

    @Test func simultaneousMoodDecisionsUsePersonIDOrder() throws {
        let engine = wageEngine()
        engine.world.minute = Balance.dinnerMinute
        engine.world.jesterState = .init(day: engine.world.day, cycle: 14, room: .diningHall,
                                         animation: .juggling, attended: true, goodMood: true)
        let seed = try #require((0..<20_000).lazy.map(UInt64.init).first {
            var rng = SplitMix64(seed: $0)
            return rng.nextUnit() < 0.05 && rng.nextUnit() >= 0.05
        })
        engine.world.rng = SplitMix64(seed: seed)
        let reordered = GameEngine(world: engine.world)
        reordered.world.people.reverse()
        var bans: [FoodWageProfessionProhibition] = []
        var reorderedBans: [FoodWageProfessionProhibition] = []
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        reordered.recordFoodWageProhibitions(&reorderedBans, choicesFinalized: true)
        #expect(bans == reorderedBans)
        #expect(bans == [.init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 2)])
        #expect(engine.world.rng == reordered.world.rng)
    }

    @Test func preChoiceDecisionCanApplyImmediately() {
        let engine = wageEngine()
        engine.world.houses[1].food = 0
        engine.payWagesAndQueenDinner()
        var bans: [FoodWageProfessionProhibition] = []
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: false)
        #expect(bans.count == 2)
        #expect(bans.allSatisfy { $0.effectiveDay == engine.world.day })
    }

    @Test func liftingRequiresWholeWageFromOtherHousesAndExcludesCredits() {
        let engine = wageEngine()
        let personID = engine.world.people[0].id
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: personID, profession: .teacher, effectiveDay: 2)
        ]
        engine.world.day = 2
        engine.world.houses[0].food = 100
        engine.world.houses[1].food = Balance.foodWage - 1
        let rng = engine.world.rng
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(bans.count == 1)
        engine.world.houses[1].food += 1
        engine.world.foodWageCredits = [.init(houseID: engine.world.houses[1].id, amount: 1)]
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(bans.count == 1)
        engine.world.houses[1].food += 1
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(bans.isEmpty)
        #expect(engine.world.people[0].job?.kind == .teacher)
        #expect(engine.world.rng == rng)
    }

    @Test func liftingCanCombineOtherHouseholdsWithoutTakingFood() {
        let engine = wageEngine()
        let personID = engine.world.people[0].id
        let extra = World.House(id: engine.world.nextID, name: "Donor",
                                position: GridPoint(x: 0, y: 0), food: 8, budget: 0)
        engine.world.houses.append(extra)
        engine.world.houses[1].food = 7
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: personID, profession: .builder, effectiveDay: 2)
        ]
        let stocks = engine.world.houses.map(\.food)
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(bans.isEmpty)
        #expect(engine.world.houses.map(\.food) == stocks)
    }

    @Test func liftingAllocatesOnlyOnePortionAndRepeatedChecksCannotReuseIt() {
        let engine = wageEngine()
        engine.world.day = 2
        engine.world.people[0].missedMeals = 3
        engine.world.people[1].missedMeals = 1
        let first = engine.world.people[0].id
        let second = engine.world.people[1].id
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: second, profession: .builder, effectiveDay: 2),
            .init(personID: first, profession: .teacher, effectiveDay: 2)
        ]
        let stocks = engine.world.houses.map(\.food)
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: first, kind: .teacher))
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: second, kind: .builder))
        let rng = engine.world.rng
        for _ in 0..<5 { engine.liftFundableFoodWageProhibitions(&bans) }
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: second, kind: .builder))
        #expect(engine.world.rng == rng)
        #expect(engine.world.houses.map(\.food) == stocks)

        engine.world.houses[1].food += Balance.foodWage
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(bans.isEmpty)
        #expect(engine.world.houses[1].food == 2 * Balance.foodWage)
    }

    @Test func allocationRespectsDifferentHomesAndPreviouslyPaidFood() {
        let engine = wageEngine()
        engine.world.day = 2
        engine.world.people[1].homeID = engine.world.houses[1].id
        engine.world.people[0].missedMeals = 3
        engine.world.people[1].missedMeals = 1
        engine.world.houses[0].food = 15
        engine.world.houses[1].food = 20
        engine.world.foodWageCredits = [.init(houseID: engine.world.houses[1].id, amount: 10)]
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 2),
            .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 2)
        ]
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: engine.world.people[0].id, kind: .teacher))
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: engine.world.people[1].id, kind: .builder))
        #expect(engine.world.houses.map(\.food) == [15, 20])
    }

    @Test func releasedWorkerChoosingOtherJobFreesTheHypotheticalPortion() {
        let engine = wageEngine()
        engine.world.day = 2
        engine.world.people[0].missedMeals = 3
        let first = engine.world.people[0].id
        let second = engine.world.people[1].id
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: first, profession: .teacher, effectiveDay: 2),
            .init(personID: second, profession: .builder, effectiveDay: 2)
        ]
        engine.liftFundableFoodWageProhibitions(&bans)
        engine.world.workStateDay = 2
        engine.world.minute = Balance.breakfastMinute
        engine.world.people[0].job = nil
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: second, kind: .builder))
        engine.world.minute += 1
        engine.liftFundableFoodWageProhibitions(&bans)
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: second, kind: .builder))
        #expect(engine.world.houses[1].food == Balance.foodWage)
    }

    @Test func unpayableReleasedWorkerCanBeProhibitedAgainForNextDay() {
        let engine = wageEngine()
        engine.world.people[0].missedMeals = 3
        let first = engine.world.people[0].id
        var bans: [FoodWageProfessionProhibition] = [
            .init(personID: first, profession: .teacher, effectiveDay: 1),
            .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 1)
        ]
        engine.liftFundableFoodWageProhibitions(&bans)
        engine.world.houses[1].food = 0
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        #expect(!engine.isFoodWageProfessionProhibited(bans, personID: first, kind: .teacher))
        engine.world.day = 2
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: first, kind: .teacher))
    }

    @Test func liftedAllocationAndTieBreakSurviveWorldSaveAndReload() throws {
        let engine = wageEngine()
        engine.world.day = 2
        engine.world.foodWageProhibitions = [
            .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 2),
            .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 2)
        ]
        var bans = try #require(engine.world.foodWageProhibitions)
        engine.liftFundableFoodWageProhibitions(&bans)
        engine.world.foodWageProhibitions = bans
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        var replayBans = try #require(replay.world.foodWageProhibitions)
        engine.liftFundableFoodWageProhibitions(&bans)
        replay.liftFundableFoodWageProhibitions(&replayBans)
        #expect(replayBans == bans)
        #expect(bans.filter { $0.liftedAllocation == nil }.count == 1)
        #expect(replay.world.rng == engine.world.rng)
        #expect(replay.world.houses.map(\.food) == engine.world.houses.map(\.food))
    }

    @Test func engineMinuteChecksDoNotReleaseMoreWorkersAfterReload() throws {
        let engine = wageEngine()
        engine.world.day = 2
        engine.world.minute = 100
        engine.world.workStateDay = 1
        engine.world.people[0].missedMeals = 3
        engine.world.foodWageProhibitions = [
            .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 2),
            .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 2)
        ]
        engine.advance(minutes: 1)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.advance(minutes: 5)
        replay.advance(minutes: 5)
        let bans = try #require(engine.world.foodWageProhibitions)
        #expect(engine.isFoodWageProfessionProhibited(bans, personID: engine.world.people[1].id, kind: .builder))
        #expect(replay.world.foodWageProhibitions == bans)
        #expect(replay.world.rng == engine.world.rng)
    }

    @Test func nextAllocationUsesSeededPriorityAndDonorTies() {
        var winners: Set<ID> = []
        var donorWinners: Set<ID> = []
        for seed in UInt64(1)...32 {
            let engine = wageEngine(seed: seed)
            engine.world.day = 2
            engine.world.rng = SplitMix64(seed: seed)
            var bans: [FoodWageProfessionProhibition] = [
                .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 2),
                .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 2)
            ]
            engine.liftFundableFoodWageProhibitions(&bans)
            winners.formUnion(bans.filter { $0.liftedAllocation != nil }.map(\.personID))

            let donor = World.House(id: engine.world.nextID, name: "Donor",
                                    position: GridPoint(x: 0, y: 0), food: 8, budget: 0)
            engine.world.houses.append(donor)
            engine.world.houses[1].food = 8
            engine.world.rng = SplitMix64(seed: seed)
            bans = [
                .init(personID: engine.world.people[0].id, profession: .teacher, effectiveDay: 2),
                .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: 2)
            ]
            engine.liftFundableFoodWageProhibitions(&bans)
            let firstDonors = bans.compactMap(\.liftedAllocation).compactMap(\.first)
            donorWinners.formUnion(firstDonors.map(\.houseID))
        }
        #expect(winners.count == 2)
        #expect(donorWinners.count >= 2)
    }

    @Test func laterPaymentLiftsPendingBanAndCollectsTaxOnce() {
        let engine = wageEngine()
        engine.world.houses[1].food = 0
        let person = engine.world.people[0]
        let home = engine.world.houses[0].id
        engine.world.people[1].workedToday = false
        engine.world.housingTaxAssessments = [.init(personID: person.id, houseID: home, wageExempt: true)]
        engine.payWagesAndQueenDinner()
        var bans: [FoodWageProfessionProhibition] = []
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        #expect(bans.count == 1)
        let budget = engine.world.houses[0].budget
        engine.world.houses[1].food = Balance.foodWage
        engine.retryUnpaidFoodWagesIfFundable()
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        #expect(bans.isEmpty)
        #expect(engine.world.houses[0].budget == budget - 1)
        engine.retryUnpaidFoodWagesIfFundable()
        engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
        #expect(engine.world.houses[0].budget == budget - 1)
    }

    @Test func seededTieAndPendingStateSurviveSaveReload() throws {
        let first = wageEngine()
        let saved = SavedState(world: first.world, prohibitions: [])
        let restoredState = try JSONDecoder().decode(SavedState.self, from: JSONEncoder().encode(saved))
        let restored = GameEngine(world: restoredState.world)
        first.payWagesAndQueenDinner()
        restored.payWagesAndQueenDinner()
        var a: [FoodWageProfessionProhibition] = []
        var b = restoredState.prohibitions
        first.recordFoodWageProhibitions(&a, choicesFinalized: true)
        restored.recordFoodWageProhibitions(&b, choicesFinalized: true)
        #expect(a == b)
        #expect(a.count == 1)
        #expect(first.world.rng == restored.world.rng)

        let pending = try JSONDecoder().decode(
            SavedState.self, from: JSONEncoder().encode(SavedState(world: first.world, prohibitions: a)))
        #expect(pending.prohibitions == a)
        #expect(pending.world.rng == first.world.rng)
        let nextDay = GameEngine(world: pending.world)
        nextDay.world.day += 1
        let ban = try #require(pending.prohibitions.first)
        let kind: World.WorkKind = ban.profession == .teacher ? .teacher : .builder
        #expect(nextDay.isFoodWageProfessionProhibited(pending.prohibitions, personID: ban.personID, kind: kind))
    }

    @Test func tiedWorkersCanBothBeSelectedAcrossSeeds() {
        var unpaid: Set<ID> = []
        for seed in UInt64(1)...32 {
            let engine = wageEngine(seed: seed)
            engine.world.rng = SplitMix64(seed: seed)
            engine.payWagesAndQueenDinner()
            var bans: [FoodWageProfessionProhibition] = []
            engine.recordFoodWageProhibitions(&bans, choicesFinalized: true)
            unpaid.formUnion(bans.map(\.personID))
        }
        #expect(unpaid.count == 2)
    }

    @Test func actualShortagePersistsUntilLatePayment() throws {
        let engine = wageEngine()
        engine.world.people[1].workedToday = false
        engine.world.houses[1].food = 0
        engine.payWagesAndQueenDinner()
        let personID = engine.world.people[0].id
        #expect(engine.world.foodWageProhibitions == [
            .init(personID: personID, profession: .teacher, effectiveDay: 2)
        ])
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        let replay = GameEngine(world: restored)
        #expect(replay.world.foodWageProhibitions == engine.world.foodWageProhibitions)
        replay.world.houses[1].food = Balance.foodWage
        replay.retryUnpaidFoodWagesIfFundable()
        #expect(replay.world.foodWageProhibitions?.isEmpty == true)
        #expect(replay.world.foodWagePaidIDs?.contains(personID) == true)
    }

    @Test func activeTeacherBanChangesMorningSelection() throws {
        var world = World(seed: 77)
        world.minute = 1
        world.day = 2
        world.strictness = .extremelyStrict
        world.people[1].kind = .child
        world.people[0].skills = [.init(skill: .teaching, level: 40)]
        world.people[2].skills = []
        world.people[3].skills = []
        world.houses[0].food = 100
        world.houses[1].food = 0
        // D-405/D-431: a hungry second household would reserve the teacher as
        // food seller before school; keep this fixture about the teacher ban.
        world.people[2].isDead = true; world.people[3].isDead = true
        let unbanned = GameEngine(world: world)
        unbanned.assignJobs(preChoiceChecked: true)
        #expect(unbanned.world.people[0].job?.kind == .teacher)
        world.foodWageProhibitions = [
            .init(personID: world.people[0].id, profession: .teacher, effectiveDay: 2)
        ]
        let engine = GameEngine(world: world)
        engine.assignJobs()
        #expect(engine.world.people[0].job?.kind != .teacher)
        #expect(engine.world.foodWageProhibitions?.count == 1)
    }

    @Test func knownMorningShortageProhibitsBeforeChoiceAndReloads() throws {
        var world = World(seed: 77)
        world.minute = Balance.breakfastMinute - 1
        world.strictness = .extremelyStrict
        world.people[1].kind = .child
        world.people[0].skills = [.init(skill: .teaching, level: 40)]
        world.people[2].isDead = true; world.people[3].isDead = true
        world.houses[0].food = 100
        world.houses[1].food = Balance.foodWage - 1
        world.coops = []
        let engine = GameEngine(world: world)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
        for game in [engine, replay] {
            game.advance(minutes: 1)
            #expect(game.world.people[0].job?.kind != .teacher)
            #expect(game.world.foodWageProhibitions?.contains {
                $0.personID == world.people[0].id && $0.profession == .teacher && $0.effectiveDay == world.day
            } == true)
            #expect(game.world.houses[1].food == Balance.foodWage - 1)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func preChoicePriorityKeepsOnlyFundableProposedProfession() throws {
        var world = World(seed: 77)
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
        world.minute = Balance.breakfastMinute
        world.strictness = .extremelyStrict
        world.houses[0].food = 100
        world.houses[1].food = Balance.foodWage
        // D-795: without a restaurant-meal budget Cooking is no study option,
        // so the proposal remains about the builder wage.
        world.houses[0].budget = 0
        world.people[0].skills = [.init(skill: .teaching, level: 40)]
        world.people[0].missedMeals = 3
        world.people[1].skills = [.init(skill: .buildingEfficiency, level: 10)]
        world.people[1].missedMeals = 1
        world.people[2].isDead = true; world.people[3].isDead = true
        world.people.append(.init(id: world.nextID, name: "Child", sex: .female,
                                  kind: .child, homeID: world.houses[0].id, skills: []))
        world.nextID += 1
        let market = World.Building(id: world.nextID, name: "Market", type: .market, position: .init(x: 4, y: 4))
        world.nextID += 1
        world.firstMarketProject = .init(building: market)
        let engine = GameEngine(world: world)
        let proposal = GameEngine(world: world)
        proposal.assignJobs(preChoiceChecked: true)
        #expect(proposal.world.people[0].job?.kind == .teacher)
        #expect(proposal.world.people[1].job?.kind == .builder)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
        for game in [engine, replay] {
            game.assignJobs()
            game.planMorningFoodWages()
            #expect(game.world.people[0].job?.kind == .teacher)
            #expect(game.world.people[1].job?.kind != .builder)
            #expect(game.world.foodWageProhibitions?.contains {
                $0.personID == world.people[1].id && $0.profession == .builder && $0.effectiveDay == world.day
            } == true)
            game.advance(minutes: 1)
            #expect(game.world.foodWageProhibitions?.count == 1)
            #expect(game.world.houses[1].food == Balance.foodWage)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func preChoiceBanIsSubjectToJesterMoodAndDoesNotReroll() throws {
        var world = World(seed: 77)
        world.minute = Balance.breakfastMinute
        world.strictness = .extremelyStrict
        world.people[1].kind = .child
        world.people[0].skills = [.init(skill: .teaching, level: 40)]
        world.people[2].isDead = true; world.people[3].isDead = true
        world.houses[0].food = 100; world.houses[1].food = 0
        world.jesterState = .init(day: world.day, cycle: 0, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
        let seed = try #require((0..<2_000).lazy.map(UInt64.init).first {
            var rng = SplitMix64(seed: $0)
            return rng.nextUnit() < 0.05
        })
        world.rng = SplitMix64(seed: seed)
        let engine = GameEngine(world: world)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
        for game in [engine, replay] {
            game.assignJobs()
            #expect(game.world.people[0].job?.kind == .teacher)
            #expect(game.world.foodWageProhibitions?.isEmpty == true)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func newlyDiscoveredShortageKeepsChoiceUntilTomorrow() throws {
        var world = World(seed: 77)
        world.minute = Balance.breakfastMinute
        world.strictness = .extremelyStrict
        world.people[1].kind = .child
        world.people[0].skills = [.init(skill: .teaching, level: 40)]
        world.people[2].isDead = true; world.people[3].isDead = true
        world.houses[0].food = 100; world.houses[1].food = Balance.foodWage
        let engine = GameEngine(world: world)
        engine.assignJobs()
        engine.planMorningFoodWages()
        #expect(engine.world.people[0].job?.kind == .teacher)
        engine.world.people[0].workedToday = true
        engine.world.houses[1].food = 0
        engine.world.minute = Balance.dinnerMinute
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.payWagesAndQueenDinner()
            #expect(game.world.people[0].job?.kind == .teacher)
            #expect(game.world.foodWageProhibitions?.contains {
                $0.personID == world.people[0].id && $0.profession == .teacher && $0.effectiveDay == world.day + 1
            } == true)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func fundableProposalDoesNotCommitPreviewSideEffects() throws {
        var world = World(seed: 77)
        world.minute = Balance.breakfastMinute
        world.strictness = .extremelyStrict
        world.people[1].kind = .child
        world.people[0].skills = [.init(skill: .teaching, level: 40)]
        world.people[2].isDead = true; world.people[3].isDead = true
        world.houses[0].food = 100; world.houses[1].food = Balance.foodWage
        let actual = GameEngine(world: world)
        let direct = GameEngine(world: world)
        actual.assignJobs()
        direct.assignJobs(preChoiceChecked: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(actual.world) == encoder.encode(direct.world))
    }

    @Test func selectedWagePreventsReusingFoodToLiftAnotherBan() throws {
        let engine = wageEngine()
        engine.world.minute = Balance.breakfastMinute
        engine.world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        engine.world.people[1].job = .init(kind: .wood, buildingID: nil, skill: 1)
        engine.world.morningFoodWagePlan = .init(day: engine.world.day, personIDs: [engine.world.people[0].id])
        engine.world.workStateDay = engine.world.day
        engine.world.foodWageProhibitions = [
            .init(personID: engine.world.people[1].id, profession: .builder, effectiveDay: engine.world.day)
        ]
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: 1)
            #expect(game.world.foodWageProhibitions?.first?.liftedAllocation == nil)
            #expect(game.world.foodWageProhibitions?.count == 1)
            game.world.houses[1].food += Balance.foodWage
            game.advance(minutes: 1)
            #expect(game.world.foodWageProhibitions?.isEmpty == true)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func freshFoodAfterCompleteWageConsumptionCanPayAnotherWorker() throws {
        var world = World(seed: 719)
        world.minute = Balance.dinnerMinute - 1
        world.strictness = .extremelyStrict
        world.coops = []
        world.houses[0].food = 0
        world.houses[1].food = 0
        world.houses.append(.init(id: world.nextID, name: "Donor",
                                  position: .init(x: 0, y: 0), food: Balance.foodWage, budget: 0))
        world.people[1].homeID = world.houses[0].id
        world.people[2].homeID = world.houses[0].id
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = true
        world.people[0].missedMeals = 2
        world.people[3].job = .init(kind: .builder, buildingID: nil, skill: 1)
        world.people[3].workedToday = true
        let teacherID = world.people[0].id
        let builderID = world.people[3].id
        let engine = GameEngine(world: world)

        engine.advance(minutes: 1)
        #expect(engine.world.foodWagePaidIDs == [teacherID])
        #expect(engine.world.houses[0].food == 0)
        #expect(engine.world.houses[2].food == 0)
        #expect(engine.world.people[3].job?.kind == .builder)
        #expect(engine.world.foodWageProhibitions?.contains {
            $0.personID == builderID && $0.effectiveDay == world.day + 1
        } == true)

        // All of the previous wage has been eaten; this is new food, not a recycled wage.
        engine.world.houses[0].food += Balance.foodWage
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: 1)
            #expect(game.world.foodWagePaidIDs?.contains(builderID) == true)
            #expect(game.world.houses[0].food == 0)
            #expect(game.world.houses[1].food == Balance.foodWage)
            #expect(game.world.foodWageProhibitions?.contains { $0.personID == builderID } != true)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test(arguments: [0, 10])
    func partialDinnerAndFreshFoodPreserveRemainingWageCreditAcrossReload(startingFood: Int) throws {
        var world = World(seed: 720)
        world.minute = Balance.dinnerMinute - 1
        world.strictness = .extremelyStrict
        world.coops = []
        world.houses[0].food = startingFood
        world.houses[1].food = 0
        world.houses.append(.init(id: world.nextID, name: "Donor",
                                  position: .init(x: 0, y: 0), food: Balance.foodWage, budget: 0))
        world.people[2].isDead = true
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = true
        world.people[0].missedMeals = 2
        world.people[3].job = .init(kind: .builder, buildingID: nil, skill: 1)
        world.people[3].workedToday = true
        let houseID = world.houses[0].id
        let builderID = world.people[3].id
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        let remaining = startingFood + Balance.foodWage - Balance.adultFoodPerDay
        let remainingCredit = min(Balance.foodWage, remaining)
        #expect(engine.world.houses[0].food == remaining)
        #expect(engine.world.foodWageCredits?.first { $0.houseID == houseID }?.amount == remainingCredit)
        var seller = World.Job(kind: .market, buildingID: nil, skill: 1)
        seller.finished = true
        let home = engine.world.houses[0].position
        let previous = GridPoint(x: home.x + 1, y: home.y)
        engine.world.people[1].job = seller
        engine.world.people[1].position = previous
        // A pre-D-595 journey reaches home in the next minute, exercising
        // delivery and wage-credit settlement immediately after reload.
        engine.world.people[1].journey = .init(purpose: .home, points: [previous, home],
                                               walkingMinutesPerHouseWidth: nil)
        engine.world.people[1].carriedResource = .food
        engine.world.people[1].carriedAmount = Balance.foodWage
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.advance(minutes: 1)
            #expect(game.world.people[1].carriedAmount == 0)
            #expect(game.world.foodWagePaidIDs?.contains(builderID) == true)
            #expect(game.world.houses[0].food == remaining)
            #expect(game.world.foodWageCredits?.first { $0.houseID == houseID }?.amount == remainingCredit)
            #expect(game.world.houses[1].food == Balance.foodWage)
            #expect(game.world.foodWageProhibitions?.contains { $0.personID == builderID } != true)
        }
        #expect(engine.world.rng == replay.world.rng)
    }

    @Test func mouseFoodLossUpdatesWageCreditBeforeNewArrival() throws {
        var world = World(seed: 10)
        world.minute = Balance.sunsetMinute - 1
        world.strictness = .extremelyStrict
        world.coops = []
        world.cats = []
        world.houses[0].food = Balance.foodWage
        world.houses[1].food = 0
        world.foodWageCredits = [.init(houseID: world.houses[0].id, amount: Balance.foodWage)]
        world.mice = [.init(id: world.nextID, position: world.houses[0].position)]
        world.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 1)
        world.people[0].workedToday = true
        world.foodWagePaidIDs = [world.people[0].id]
        world.people[3].job = .init(kind: .builder, buildingID: nil, skill: 1)
        world.people[3].workedToday = true
        let builderID = world.people[3].id
        let houseID = world.houses[0].id
        let engine = GameEngine(world: world)
        engine.advance(minutes: 2)
        let remaining = Balance.foodWage - Balance.mouseFood
        #expect(engine.world.houses[0].food == remaining)
        #expect(engine.world.foodWageCredits?.first { $0.houseID == houseID }?.amount == remaining)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, replay] {
            game.world.houses[0].food += Balance.foodWage
            game.advance(minutes: 1)
            #expect(game.world.foodWagePaidIDs?.contains(builderID) == true)
            #expect(game.world.houses[0].food == remaining)
            #expect(game.world.foodWageCredits?.first { $0.houseID == houseID }?.amount == remaining)
        }
    }

}
