import Foundation
import Testing
@testable import GameCore

@Suite struct EggEligibilityTests {
    private func fixture(kind: World.WorkKind, child: Bool = false) throws -> GameEngine {
        var world = World(seed: 821)
        world.minute = Balance.workStartMinute + 30
        let coop = try #require(world.buildings.first { $0.id == world.coops[0].buildingID })
        let position = GridPoint(x: coop.position.x + 1, y: coop.position.y)
        let building = World.Building(id: world.nextID, name: "Work",
                                      type: kind == .restaurant ? .restaurant : .school,
                                      position: position)
        world.nextID += 1
        world.buildings.append(building)
        if child { world.people[0].kind = .child }
        world.people[0].position = position
        world.people[0].job = .init(kind: kind, buildingID: building.id, skill: 1,
                                    returnMinute: Balance.dinnerMinute)
        world.coops[0].collections = [.init(id: world.people[0].id, minute: world.minute)]
        return GameEngine(world: world)
    }

    @Test func selectionDoesNotDependOnAgeAndSurvivesReload() throws {
        var adult = World(seed: 822)
        adult.people[0].kind = .adult
        var child = adult
        child.people[0].kind = .child
        let a = GameEngine(world: adult)
        let b = GameEngine(world: child)
        a.scheduleCoopCollections(0, futureOnly: false)
        b.scheduleCoopCollections(0, futureOnly: false)
        let encode = JSONEncoder()
        encode.outputFormatting = .sortedKeys
        #expect(try encode.encode(a.world.coops[0].collections) == encode.encode(b.world.coops[0].collections))
        let restored = try JSONDecoder().decode(World.self, from: encode.encode(b.world))
        let replay = GameEngine(world: restored)
        b.scheduleCoopCollections(0, futureOnly: false)
        replay.scheduleCoopCollections(0, futureOnly: false)
        #expect(try encode.encode(b.world.coops[0].collections) == encode.encode(replay.world.coops[0].collections))
        #expect(Set(b.world.coops[0].collections.map(\.id)).count == b.world.coops[0].collections.count)
    }

    @Test func selectedChildrenUseTheSameSeededRollAndTimeAsAdults() throws {
        var selectedChild = false
        for seed in 1...20 {
            var world = World(seed: UInt64(seed))
            world.people[0].kind = .child
            let engine = GameEngine(world: world)
            let ids = world.people.filter { !$0.isDead && $0.homeID != nil }.map(\.id).sorted()
            var stream = engine.animalRNG(world.coops[0].buildingID, 8)
            var expected: [(ID, Int)] = []
            for id in ids {
                if stream.nextUnit() < 0.5 {
                    expected.append((id, Int.random(in: Balance.workStartMinute..<Balance.dinnerMinute,
                                                   using: &stream)))
                }
            }
            engine.scheduleCoopCollections(0, futureOnly: false)
            let visits = engine.world.coops[0].collections
            #expect(visits.map(\.id) == expected.map(\.0))
            #expect(visits.map(\.minute) == expected.map(\.1))
            selectedChild = selectedChild || visits.contains { $0.id == world.people[0].id }
        }
        #expect(selectedChild)
    }

    @Test(arguments: [World.WorkKind.teacher, .student, .restaurant])
    func schoolAndRestaurantDoNotTakeBreak(kind: World.WorkKind) throws {
        let engine = try fixture(kind: kind, child: kind == .student)
        if kind == .restaurant {
            engine.world.minute = Balance.restaurantOpenMinute
            // A restaurant worker can also have attended school earlier.
            engine.world.people[0].schoolAttendedToday = true
        }
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for item in [engine, replay] {
            item.advanceCoops()
            #expect(item.world.failure == nil)
            #expect(item.world.people[0].workErrand == nil)
            #expect(item.world.people[0].journey == nil)
            #expect(item.world.coops[0].collections.count == 1)
        }
    }

    @Test func childWaitsForSchoolThenCollectsAndReturnsHomeAfterReload() throws {
        let engine = try fixture(kind: .student, child: true)
        let hen = try #require(engine.world.coops[0].animals.first { $0.kind == .hen })
        engine.world.coops[0].eggs = [.init(id: engine.world.nextID, motherID: hen.id)]
        engine.world.nextID += 1
        engine.advanceCoops()
        #expect(engine.world.people[0].journey == nil)
        #expect(engine.world.coops[0].collections.count == 1)
        engine.world.minute = Balance.schoolEndMinute
        engine.world.people[0].job?.finished = true
        engine.world.people[0].position = nil
        let homeID = try #require(engine.world.people[0].homeID)
        let food = try #require(engine.world.houses.first { $0.id == homeID }).food
        engine.advanceCoops()
        #expect(engine.world.people[0].journey?.purpose == .eggs)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for item in [engine, replay] {
            for _ in 0..<Balance.workErrandMaximumMinutes where item.world.people[0].journey != nil {
                item.world.minute += 1
                item.advanceWorkMinute()
            }
            #expect(item.world.failure == nil)
            #expect(item.world.coops[0].eggs.isEmpty)
            #expect(item.world.houses.first { $0.id == homeID }?.food == food + Balance.eggFood)
            #expect(item.world.people[0].position == nil)
            #expect(item.world.minute <= Balance.dinnerMinute)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))
    }

    @Test func childDoesNotLeaveWhenHomecomingIsTooLate() throws {
        let engine = try fixture(kind: .student, child: true)
        engine.world.people[0].job?.finished = true
        engine.world.people[0].position = nil
        engine.world.minute = Balance.dinnerMinute - 1
        engine.advanceCoops()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[0].journey == nil)
        #expect(engine.world.coops[0].collections.isEmpty)
    }
}
