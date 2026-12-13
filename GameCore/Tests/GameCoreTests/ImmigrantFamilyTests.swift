import Foundation
import Testing
@testable import GameCore

@Suite struct ImmigrantFamilyTests {
    private func bytes(_ world: World) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(world)
    }

    @Test func createsWholeFamilyAtMinimumLevelAndProjectsSnapshot() throws {
        let engine = GameEngine(seed: 42)
        let old = engine.world
        let homeID = try engine.createImmigrantFamily().get()
        let home = try #require(engine.world.houses.first { $0.id == homeID })
        let family = engine.world.people.filter { $0.homeID == homeID }
        #expect(homeID == old.nextID)
        #expect(engine.world.nextID == old.nextID + 5)
        #expect(family.map(\.id) == (1...4).map { homeID + ID($0) })
        #expect(family.map(\.kind) == [.adult, .adult, .child, .child])
        #expect(family.map(\.sex) == [.male, .female, .male, .female])
        #expect(family.prefix(2).allSatisfy {
            $0.skills.count == 1 && $0.skills[0].level == 10 && Skill.allCases.contains($0.skills[0].skill)
        })
        #expect(family.suffix(2).allSatisfy { $0.skills.isEmpty })
        #expect(home.level == 5 && Balance.houseCapacity(level: home.level) == 4)
        #expect(Balance.houseCapacity(level: home.level - 1) < family.count)
        #expect(home.food == 1_000 && home.budget == 1_000)
        #expect(home.wood == 50 && home.iron == 50 && home.stone == 50)
        #expect(home.position == old.newBuildingPosition())
        #expect(old.roads.contains { abs($0.x - home.position.x) + abs($0.y - home.position.y) == 1 })
        #expect(home.occupiedSince == 0)
        #expect(engine.world.buildings.count == old.buildings.count)
        #expect(engine.world.queenWood == old.queenWood && engine.world.queenSpent == old.queenSpent)
        let allNames = [old.villageName, old.queenName, old.main.name] + engine.world.people.map(\.name)
            + engine.world.houses.map(\.name) + engine.world.buildings.map(\.name)
            + engine.world.coops.flatMap { $0.animals.map(\.name) } + engine.world.cats.map(\.name)
        #expect(Set(allNames.map { $0.lowercased() }).count == allNames.count)

        let view = try #require(engine.snapshot.houses.first { $0.id == homeID })
        #expect(view.residentIDs == family.map(\.id))
        #expect(view.level == home.level && view.householdBudget == 1_000)
        #expect(engine.snapshot.workers.filter { family.map(\.id).contains($0.id) }.count == 4)
    }

    @Test func siblingLinksSurviveSaveAndEnforceMovesAfterAdulthood() throws {
        let engine = GameEngine(seed: 10)
        let home = try engine.createImmigrantFamily().get()
        let saved = try JSONDecoder().decode(World.self, from: bytes(engine.world))
        let restored = GameEngine(world: saved)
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
            let a = GameEngine(seed: UInt64(seed))
            let b = GameEngine(seed: UInt64(seed))
            let id = try a.createImmigrantFamily().get()
            #expect(try b.createImmigrantFamily().get() == id)
            #expect(try bytes(a.world) == bytes(b.world))
            for person in a.world.people where person.homeID == id {
                if let skill = person.skills.first?.skill { observed.insert(skill) }
            }
        }
        #expect(observed == Set(Skill.allCases))
        let original = GameEngine(seed: 1337)
        _ = try original.createImmigrantFamily().get()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: bytes(original.world)))
        original.advance(minutes: Balance.minutesPerDay)
        restored.advance(minutes: Balance.minutesPerDay)
        #expect(try bytes(original.world) == bytes(restored.world))
    }

    @Test func failureDoesNotConsumeIDsNamesOrRandomness() throws {
        let engine = GameEngine(seed: 1)
        engine.world.roads = []
        var before = try bytes(engine.world)
        #expect(engine.createImmigrantFamily() == .failure(.noHouseSite))
        #expect(try bytes(engine.world) == before)

        engine.world.roads = StarterLayout.sorted(StarterLayout.roadCells)
        engine.world.nextID = ID.max - 4
        before = try bytes(engine.world)
        #expect(engine.createImmigrantFamily() == .failure(.idExhausted))
        #expect(try bytes(engine.world) == before)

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
        let engine = GameEngine(seed: 12)
        #expect(engine.setImmigrationSchedulingEnabled(true))
        var before = try bytes(engine.world)
        #expect(engine.completeScheduledImmigrationArrival() == .failure(.notScheduledForToday))
        #expect(try bytes(engine.world) == before)

        engine.world.day = try #require(engine.world.immigrationNextArrivalDay)
        let roads = engine.world.roads
        engine.world.roads = []
        before = try bytes(engine.world)
        #expect(engine.completeScheduledImmigrationArrival() == .failure(.noHouseSite))
        #expect(try bytes(engine.world) == before)
        engine.world.roads = roads
        engine.world.minute = 1

        let resumed = GameEngine(world: try JSONDecoder().decode(World.self, from: bytes(engine.world)))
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
}
