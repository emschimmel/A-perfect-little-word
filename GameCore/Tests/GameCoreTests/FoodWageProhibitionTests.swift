import Foundation
import Testing
@testable import GameCore

@Suite struct FoodWageProhibitionTests {
    private struct SavedState: Codable {
        var world: World
        var prohibitions: [FoodWageProfessionProhibition]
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
        let unbanned = GameEngine(world: world)
        unbanned.assignJobs()
        #expect(unbanned.world.people[0].job?.kind == .teacher)
        world.foodWageProhibitions = [
            .init(personID: world.people[0].id, profession: .teacher, effectiveDay: 2)
        ]
        let engine = GameEngine(world: world)
        engine.assignJobs()
        #expect(engine.world.people[0].job?.kind != .teacher)
        #expect(engine.world.foodWageProhibitions?.count == 1)
    }
}
