import Foundation
import Testing
@testable import GameCore

@Suite struct ImmigrantFamilyTests {
    private func configured(_ engine: GameEngine) -> GameEngine {
        #expect(engine.setImmigrationLanguageOptions(available: ["en", "nl"], selected: "en"))
        return engine
    }

    private func bytes(_ world: World) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(world)
    }

    @Test func createsWholeFamilyAtMinimumLevelAndProjectsSnapshot() throws {
        let engine = configured(GameEngine(seed: 42))
        let old = engine.world
        let homeID = try engine.createImmigrantFamily().get()
        let home = try #require(engine.world.houses.first { $0.id == homeID })
        let family = engine.world.people.filter { $0.homeID == homeID }
        let newWorkplaces = engine.world.buildings.filter { building in
            !old.buildings.contains { $0.id == building.id }
        }
        #expect(homeID == old.nextID)
        #expect(engine.world.nextID == old.nextID + 6 + ID(newWorkplaces.count * 2))
        #expect(family.map(\.id) == (1...4).map { homeID + ID($0) })
        #expect(family.map(\.kind) == [.adult, .adult, .child, .child])
        #expect(family.map(\.sex) == [.male, .female, .male, .female])
        #expect(family.prefix(2).allSatisfy {
            $0.skills.count == 1 && $0.skills[0].level == 10 && Skill.allCases.contains($0.skills[0].skill)
        })
        #expect(family.suffix(2).allSatisfy { $0.skills.isEmpty })
        #expect(home.level == 5 && Balance.houseCapacity(level: home.level) == 4)
        #expect(Balance.houseCapacity(level: home.level - 1) < family.count)
        #expect(home.food == 1_000 && home.budget == 1_000 - 10 * newWorkplaces.count)
        #expect(home.wood == 50 - 10 * newWorkplaces.count)
        #expect(home.iron == 50 - 5 * newWorkplaces.count)
        #expect(home.stone == 50 - 5 * newWorkplaces.count)
        #expect(home.position == old.newBuildingPosition())
        #expect(old.roads.contains { abs($0.x - home.position.x) + abs($0.y - home.position.y) == 1 })
        #expect(home.occupiedSince == 0)
        #expect(engine.world.buildings.count == old.buildings.count + newWorkplaces.count)
        #expect(engine.world.queenWood == old.queenWood && engine.world.queenSpent == old.queenSpent)
        #expect(engine.world.newEvents.filter { $0.kind == .buildingCompleted }.count == newWorkplaces.count)
        #expect(engine.world.newEvents.last?.kind == .immigrationArrival)
        let allNames = [old.villageName, old.queenName, old.main.name] + engine.world.people.map(\.name)
            + engine.world.houses.map(\.name) + engine.world.buildings.map(\.name)
            + engine.world.coops.flatMap { $0.animals.map(\.name) } + engine.world.cats.map(\.name)
        #expect(Set(allNames.map { $0.lowercased() }).count == allNames.count)

        let view = try #require(engine.snapshot.houses.first { $0.id == homeID })
        #expect(view.residentIDs == family.map(\.id))
        #expect(view.level == home.level && view.householdBudget == home.budget)
        #expect(engine.snapshot.workers.filter { family.map(\.id).contains($0.id) }.count == 4)
    }

    @Test func missingFarmIsBuiltInstantlyAndPaidByImmigrantHousehold() throws {
        let selected = try #require(engineWithImmigrantSkill(.farming))
        let queenEarnedBefore = selected.world.queenEarned
        let homeID = try selected.createImmigrantFamily().get()
        let farm = try #require(selected.world.buildings.first { $0.type == .farmPlants })
        let home = try #require(selected.world.houses.first { $0.id == homeID })
        #expect(farm.farmType == .grain)
        #expect(farm.farmStock == 0)
        #expect(home.budget == 990)
        #expect(home.wood == 40 && home.iron == 45 && home.stone == 45)
        #expect(selected.world.queenEarned == queenEarnedBefore + 10)
        #expect(selected.world.newEvents.contains { $0.kind == .buildingCompleted })
    }

    @Test func queenUsesStockThenUnspentMarketOffersForImmigrantHouseMaterials() throws {
        let engine = configured(GameEngine(seed: 9))
        let market = try #require(engine.world.buildings.first { $0.type == .market })
        let seller = engine.world.people[0]
        let sellerHouse = try #require(seller.homeID)
        engine.world.queenWood = 20
        engine.world.queenIron = 5
        engine.world.queenStone = 0
        engine.world.marketDays = [
            .init(buildingID: market.id, closeMinute: 0, offers: [
                .init(sellerID: seller.id, houseID: sellerHouse, resource: .wood, remaining: 40, price: 2),
                .init(sellerID: seller.id, houseID: sellerHouse, resource: .iron, remaining: 30, price: 3),
                .init(sellerID: seller.id, houseID: sellerHouse, resource: .stone, remaining: 30, price: 4),
            ], queenArrival: nil, queenReturn: nil),
        ]

        _ = try engine.createImmigrantFamily().get()

        #expect(engine.world.queenWood == 0)
        #expect(engine.world.queenIron == 0)
        #expect(engine.world.queenStone == 0)
        #expect(engine.world.queenSpent == 220)
        #expect(engine.world.queenSpentToday == 220)
        #expect(engine.world.marketDays?.first?.offers.map(\.remaining) == [10, 10, 5])
        #expect(engine.world.newEvents.filter { $0.kind == .marketTrade }.count == 3)
    }

    @Test func siblingLinksSurviveSaveAndEnforceMovesAfterAdulthood() throws {
        let engine = configured(GameEngine(seed: 10))
        let home = try engine.createImmigrantFamily().get()
        let saved = try JSONDecoder().decode(World.self, from: bytes(engine.world))
        let restored = configured(GameEngine(world: saved))
        let indices = restored.world.people.indices.filter {
            restored.world.people[$0].homeID == home && restored.world.people[$0].kind == .child
        }
        let first = indices[0], second = indices[1]
        #expect(restored.world.people[first].immigrantSibling?.siblingID == restored.world.people[second].id)
        #expect(restored.world.people[second].immigrantSibling?.siblingID == restored.world.people[first].id)
        restored.world.people[first].kind = .adult
        restored.world.people[second].kind = .adult
        let other = restored.world.houses.first { $0.id != home }!.id
        restored.world.people[second].homeID = other
        #expect(!restored.adultMayMove(restored.world.people[first], to: other))
        #expect(restored.adultMayMove(restored.world.people[first], to: home))
        restored.world.people[second].isDead = true
        #expect(restored.adultMayMove(restored.world.people[first], to: other))
    }

    @Test func creationIsSeededAndContinuesIdenticallyAfterReload() throws {
        var observed = Set<Skill>()
        for seed in 0..<100 {
            let a = configured(GameEngine(seed: UInt64(seed)))
            let b = configured(GameEngine(seed: UInt64(seed)))
            let id = try a.createImmigrantFamily().get()
            #expect(try b.createImmigrantFamily().get() == id)
            #expect(try bytes(a.world) == bytes(b.world))
            for person in a.world.people where person.homeID == id {
                if let skill = person.skills.first?.skill { observed.insert(skill) }
            }
        }
        #expect(observed == Set(Skill.allCases.filter { $0 != .cooking }))
        let original = configured(GameEngine(seed: 1337))
        _ = try original.createImmigrantFamily().get()
        let restored = configured(GameEngine(world: try JSONDecoder().decode(World.self, from: bytes(original.world))))
        original.advance(minutes: Balance.minutesPerDay)
        restored.advance(minutes: Balance.minutesPerDay)
        #expect(try bytes(original.world) == bytes(restored.world))
    }

    @Test func failureDoesNotConsumeIDsNamesOrRandomness() throws {
        let engine = configured(GameEngine(seed: 1))
        engine.world.roads = []
        var before = try bytes(engine.world)
        #expect(engine.createImmigrantFamily() == .failure(.noBuildingSite))
        #expect(try bytes(engine.world) == before)

        engine.world.roads = StarterLayout.sorted(StarterLayout.roadCells)
        for offset in 4...6 {
            engine.world.nextID = ID.max - ID(offset)
            before = try bytes(engine.world)
            #expect(engine.createImmigrantFamily() == .failure(.idExhausted))
            #expect(try bytes(engine.world) == before)
        }

        engine.world.nextID = 100_000
        let bases = BuildingNames.names(for: .house, language: .english)
        let prefixes = BuildingNames.prefixes[.english]!
        let unavailable = bases + prefixes.flatMap { prefix in bases.map { prefix + " " + $0 } }
        for name in unavailable {
            engine.world.houses.append(.init(id: engine.world.nextID, name: name,
                                            position: GridPoint(x: 999, y: 999), food: 0, budget: 0))
            engine.world.nextID += 1
        }
        before = try bytes(engine.world)
        #expect(engine.createImmigrantFamily() == .failure(.nameUnavailable))
        #expect(try bytes(engine.world) == before)
    }

    @Test func scheduledCompletionReschedulesOnlyAfterSuccessfulFamilyCreation() throws {
        let engine = configured(GameEngine(seed: 12))
        #expect(engine.setImmigrationSchedulingEnabled(true))
        var before = try bytes(engine.world)
        #expect(engine.completeScheduledImmigrationArrival() == .failure(.notScheduledForToday))
        #expect(try bytes(engine.world) == before)

        engine.world.day = try #require(engine.world.immigrationNextArrivalDay)
        let roads = engine.world.roads
        engine.world.roads = []
        before = try bytes(engine.world)
        #expect(engine.completeScheduledImmigrationArrival() == .failure(.noBuildingSite))
        #expect(try bytes(engine.world) == before)
        engine.world.roads = roads
        engine.world.minute = 1

        let resumed = configured(GameEngine(world: try JSONDecoder().decode(World.self, from: bytes(engine.world))))
        for _ in 0..<2 {
            let arrival = engine.world.day
            let house = try engine.completeScheduledImmigrationArrival().get()
            #expect(try resumed.completeScheduledImmigrationArrival().get() == house)
            #expect(engine.world.people.filter { $0.homeID == house }.count == 4)
            let next = try #require(engine.world.immigrationNextArrivalDay)
            #expect((arrival + 30...arrival + 45).contains(next))
            #expect(try bytes(engine.world) == bytes(resumed.world))
            engine.world.day = next
            resumed.world.day = next
        }
    }

    @Test func dueArrivalIsSavedAndShownAtMidnightBeforeDailyBirthCheck() throws {
        let engine = configured(GameEngine(seed: 77))
        #expect(engine.setImmigrationEnabled(true))
        let dueDay = try #require(engine.world.immigrationNextArrivalDay)
        engine.world.day = dueDay - 1
        engine.world.minute = Balance.minutesPerDay - 1

        let snapshot = engine.advance(minutes: 1)

        #expect(snapshot.day == dueDay)
        #expect(snapshot.immigrationEnabled)
        #expect(engine.world.people.filter { !$0.isDead && $0.homeID == engine.world.houses.last?.id }.count >= 4)
        let arrival = try #require(engine.world.newEvents.first { $0.kind == .immigrationArrival })
        #expect(arrival.day == dueDay && arrival.minuteOfDay == 0)
        #expect(engine.world.immigrationNextArrivalDay.map { (dueDay + 30...dueDay + 45).contains($0) } == true)
    }

    @Test func dueArrivalRetriesNextMidnightWhenNoSafeSiteExists() throws {
        let engine = configured(GameEngine(seed: 78))
        #expect(engine.setImmigrationEnabled(true))
        let dueDay = try #require(engine.world.immigrationNextArrivalDay)
        engine.world.day = dueDay - 1
        engine.world.minute = Balance.minutesPerDay - 1
        engine.world.roads = []

        let missedAttempt = engine.advance(minutes: 1)

        #expect(missedAttempt.day == dueDay)
        #expect(engine.world.simulationError == nil)
        #expect(engine.world.immigrationNextArrivalDay == dueDay + 1)
        #expect(!engine.world.newEvents.contains { $0.kind == .immigrationArrival })

        engine.world.roads = StarterLayout.sorted(StarterLayout.roadCells)
        engine.world.minute = Balance.minutesPerDay - 1
        let arrival = engine.advance(minutes: 1)

        #expect(arrival.day == dueDay + 1)
        #expect(engine.world.newEvents.contains {
            $0.kind == .immigrationArrival && $0.day == dueDay + 1 && $0.minuteOfDay == 0
        })
    }

    private func engineWithImmigrantSkill(_ skill: Skill) -> GameEngine? {
        for seed in 0..<100 {
            let engine = configured(GameEngine(seed: UInt64(seed)))
            guard let id = try? engine.createImmigrantFamily().get() else { continue }
            if engine.world.people.contains(where: {
                $0.homeID == id && $0.skills.contains { $0.skill == skill }
            }) {
                return configured(GameEngine(seed: UInt64(seed)))
            }
        }
        return nil
    }
}
