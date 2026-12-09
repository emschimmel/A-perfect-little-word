import Foundation
import Testing
@testable import GameCore

@Suite struct AnimalTests {
    @Test func starterCoopAndCatsArePresentAndNamed() {
        let world = World(seed: 41)
        let coop = world.coops[0]
        #expect(world.cats.count == 2)
        #expect(coop.animals.filter { $0.kind == .hen }.count == 4)
        #expect(coop.animals.filter { $0.kind == .rooster }.count == 1)
        let names = world.cats.map(\.name) + coop.animals.map(\.name) + world.people.map(\.name) + world.buildings.map(\.name) + world.houses.map(\.name) + [world.villageName, world.queenName, world.main.name]
        #expect(Set(names.map { $0.lowercased() }).count == names.count)
        #expect(world.snapshot().coops.count == 1)
    }

    @Test func catchPrecedesMouseFoodAndSunriseStarvation() {
        var world = World(seed: 11)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.coops = []
        world.minute = Balance.sunriseMinute - 1
        let house = world.houses[0]
        world.cats = [.init(id: world.nextID, name: "Cat", homeID: house.id, position: house.position, pause: 1)]
        world.mice = [.init(id: world.nextID + 1, position: house.position, missedNights: 1)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        #expect(engine.world.mice.isEmpty)
        let event = engine.world.events.first { $0.kind == .catCatchesMouse }
        #expect(event?.defaultSeverity == .low)
        #expect(event?.facts.contains { $0.key == "cat" && $0.text == "Cat" && $0.entityID == world.cats[0].id } == true)
        #expect(event?.facts.contains { $0.key == "mouse" && $0.entityID == world.mice[0].id } == true)
        #expect(!engine.world.events.contains { $0.kind == .mouseAppearsOrDies })
        #expect(engine.world.houses[0].food == 30)
    }

    @Test func mouseEatsAndStarvesAfterTwoMissedNights() {
        var world = World(seed: 10)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.coops = []; world.cats = []; world.minute = Balance.sunsetMinute - 1
        let house = world.houses[0]
        world.mice = [.init(id: world.nextID, position: house.position)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: 2)
        #expect(engine.world.houses[0].food == 25)
        #expect(engine.world.mice.first?.ateTonight == true)
        engine.world.cats = []
        for i in engine.world.houses.indices { engine.world.houses[i].food = 0 }
        engine.world.minute = Balance.sunriseMinute - 1
        engine.world.mice[0].ateTonight = false
        engine.world.mice[0].position = GridPoint(x: -100, y: -100)
        engine.advance(minutes: 1)
        #expect(engine.world.mice.first?.missedNights == 1)
        engine.world.cats = []
        engine.world.minute = Balance.sunriseMinute - 1
        engine.advance(minutes: 1)
        #expect(engine.world.mice.isEmpty)
    }

    @Test func eggsRespectBroodingAndCollectionLimit() {
        var world = World(seed: 99)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.cats = []
        let coop = world.coops[0]
        let hens = coop.animals.filter { $0.kind == .hen }
        world.coops[0].eggs = (0..<6).map { offset in
            World.Egg(id: world.nextID + Int64(offset), motherID: hens[0].id,
                      broodyHenID: offset == 0 ? hens[1].id : nil,
                      hatchDay: offset == 0 ? world.day + Balance.broodDays : nil)
        }
        let person = world.people[0]
        let engine = GameEngine(world: world)
        engine.world.people[0].position = world.buildings.first { $0.id == coop.buildingID }!.position
        engine.collectEggs(0, coopID: coop.buildingID)
        #expect(engine.world.houses.first { $0.id == person.homeID }!.food == 50)
        #expect(engine.world.coops[0].eggs.count == 2)
        #expect(engine.world.events.filter { $0.kind == .coopLifecycle && $0.facts.contains { $0.key == "action" && $0.text == "collected" } }.count == 4)
        #expect(engine.world.coops[0].eggs.contains { $0.broodyHenID != nil })
    }

    @Test func incubatedEggHatchesAfterThreeDaysWithMother() {
        var world = World(seed: 91)
        world.cats = []
        let hen = world.coops[0].animals.first { $0.kind == .hen }!
        let other = world.coops[0].animals.last { $0.kind == .hen }!
        world.coops[0].eggs = [.init(id: world.nextID, motherID: other.id, broodyHenID: hen.id, hatchDay: world.day + Balance.broodDays)]
        let engine = GameEngine(world: world)
        engine.world.day += Balance.broodDays - 1
        engine.startCoopDay()
        #expect(engine.world.coops[0].animals.count == 5)
        engine.world.day += 1
        engine.startCoopDay()
        #expect(engine.world.coops[0].animals.contains { $0.kind == .chick && $0.motherID == hen.id })
        #expect(engine.world.coops[0].eggs.allSatisfy { $0.broodyHenID != hen.id })
    }

    @Test func fullCoopForagesInSmallGroupsWithChicksNearMother() throws {
        var w = World(seed: 55)
        let mother = w.coops[0].animals.first { $0.kind == .hen }!.id
        let hens = w.coops[0].animals.filter { $0.kind == .hen }.map(\.id)
        for index in 0..<10 {
            let hen = index < 3 ? hens[0] : (index < 5 ? hens[1] : (index < 7 ? hens[2] : hens[3]))
            w.coops[0].animals.append(.init(id: w.nextID, name: "Chick", kind: .chick, motherID: hen))
            w.nextID += 1
        }
        let e = GameEngine(world: w)
        e.beginChickenForaging()
        let groups = try #require(e.world.coops[0].foragingGroups)
        #expect(groups.filter { $0.animalIDs.count > 3 }.allSatisfy { group in
            group.animalIDs.contains { id in
                e.world.coops[0].animals.contains { bird in
                    bird.id == id && bird.kind == .hen &&
                        e.world.coops[0].animals.filter { $0.motherID == id }.allSatisfy { group.animalIDs.contains($0.id) }
                }
            }
        })
        #expect(groups.first { $0.animalIDs.contains(mother) }?.animalIDs.count == 4)
        #expect(groups.contains { $0.animalIDs.count == 1 })
        #expect(Set(groups.flatMap(\.animalIDs)).count == 15)
        let motherPosition = try #require(groups.first { $0.animalIDs.contains(mother) }?.position)
        #expect(groups.filter { $0.animalIDs.contains { id in e.world.coops[0].animals.contains { $0.id == id && $0.motherID == mother } } }.allSatisfy { $0.position == motherPosition })
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world))
        #expect(restored.coops[0].foragingGroups?.map(\.animalIDs) == groups.map(\.animalIDs))
        e.world.minute = Balance.sunsetMinute
        e.advanceCoops()
        #expect(e.world.coops[0].foragingGroups?.isEmpty == true)
    }

    @Test func twoAnimalFamilyFormsValidGroup() {
        var w = World(seed: 55)
        let first = w.coops[0].animals[1], second = w.coops[0].animals[2]
        w.coops[0].animals = [first, second]
        for n in 0..<13 {
            w.coops[0].animals.append(.init(id: w.nextID, name: "Chick", kind: .chick, motherID: n == 0 ? first.id : second.id))
            w.nextID += 1
        }
        let e = GameEngine(world: w)
        e.beginChickenForaging()
        #expect(e.world.coops[0].foragingGroups?.contains { $0.animalIDs.count == 2 } == true)
    }

    @Test func animalAndEggSchedulesRestoreDeterministically() throws {
        let a = GameEngine(seed: 8)
        a.advance(minutes: 1500)
        let b = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(a.world)))
        a.advance(minutes: 1600); b.advance(minutes: 1600)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(a.world) == encoder.encode(b.world))
    }

    @Test func eggCollectionSchedulesPersistAndWaitForBusyResidents() throws {
        var w = World(seed: 812)
        w.minute = Balance.workStartMinute
        let adult = w.people[0]
        w.coops[0].collections = [.init(id: adult.id, minute: w.minute)]
        w.people[0].job = .init(kind: .teacher, buildingID: nil, skill: 0)
        let engine = GameEngine(world: w)
        engine.advanceCoops()
        #expect(engine.world.coops[0].collections.count == 1)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        let replay = GameEngine(world: restored)
        for item in [engine, replay] {
            item.world.minute += 1
            item.world.people[0].job?.finished = true
            item.advanceCoops()
            #expect(item.world.coops[0].collections.isEmpty)
            #expect(item.world.people[0].journey?.purpose == .eggs)
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))
    }

    @Test func layingAtMidnightOccursOnlyOnce() {
        var w = World(seed: 35)
        w.minute = 0
        let hen = w.coops[0].animals.first { $0.kind == .hen }!
        w.coops[0].laySchedule = [.init(id: hen.id, minute: 0)]
        let engine = GameEngine(world: w)
        engine.advanceCoops()
        engine.advanceCoops()
        #expect(engine.world.coops[0].eggs.count == 1)
        #expect(engine.world.coops[0].laySchedule.isEmpty)
    }
    @Test func movingOneChickenOnlyMovesItsOwnGroup() throws {
        var w = World(seed: 55)
        let house = w.houses[0].position
        let points = (-Balance.chickenForageRadius...Balance.chickenForageRadius).flatMap { x in
            (-Balance.chickenForageRadius...Balance.chickenForageRadius).map { y in GridPoint(x: house.x + x, y: house.y + y) }
        }
        let e = GameEngine(world: w)
        let available = points.filter { !e.blockedCells.contains($0) }
        let start = try #require(available.first)
        let destination = try #require(available.first { $0 != start })
        let birds = w.coops[0].animals
        w.coops[0].foragingGroups = [.init(animalIDs: [birds[0].id, birds[1].id], position: start), .init(animalIDs: [birds[2].id], position: start)]
        let engine = GameEngine(world: w)
        #expect(engine.moveChickenGroup(coopIndex: 0, memberID: birds[1].id, to: destination))
        #expect(engine.world.coops[0].foragingGroups?[0].position == destination)
        #expect(engine.world.coops[0].foragingGroups?[1].position == start)
    }
    @Test func splitChickCannotMoveAwayFromMother() throws {
        var w = World(seed: 55)
        let mother = w.coops[0].animals[1]
        let chick = World.Chicken(id: w.nextID, name: "Chick", kind: .chick, motherID: mother.id)
        w.coops[0].animals.append(chick)
        let house = w.houses[0].position
        let e = GameEngine(world: w)
        let cells = (-3...3).flatMap { x in (-3...3).map { y in GridPoint(x: house.x + x, y: house.y + y) } }.filter { !e.blockedCells.contains($0) }
        let pair = try #require(cells.flatMap { a in cells.map { (a, $0) } }.first { max(abs($0.0.x - $0.1.x), abs($0.0.y - $0.1.y)) > Balance.chickenFamilyProximity })
        w.coops[0].foragingGroups = [.init(animalIDs: [mother.id], position: pair.0), .init(animalIDs: [chick.id], position: pair.0)]
        let engine = GameEngine(world: w)
        #expect(!engine.moveChickenGroup(coopIndex: 0, memberID: chick.id, to: pair.1))
        #expect(engine.world.coops[0].foragingGroups?[1].position == pair.0)
    }
    @Test func randomMovementSchedulePersistsAndIsSeeded() throws {
        var w = World(seed: 55)
        let mother = w.coops[0].animals[1].id
        for _ in 0..<10 {
            w.coops[0].animals.append(.init(id: w.nextID, name: "Chick", kind: .chick, motherID: mother))
            w.nextID += 1
        }
        w.minute = Balance.sunriseMinute
        let a = GameEngine(world: w)
        a.beginChickenForaging()
        let first = try #require(a.world.coops[0].nextForagingMoveMinute)
        #expect((Balance.sunriseMinute + 1...Balance.sunriseMinute + Balance.chickenMoveMaxInterval).contains(first))
        let b = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(a.world)))
        for minute in (Balance.sunriseMinute + 1)..<Balance.sunsetMinute {
            a.world.minute = minute; b.world.minute = minute
            a.advanceCoops(); b.advanceCoops()
        }
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        #expect(try enc.encode(a.world.coops) == enc.encode(b.world.coops))
        #expect(a.world.rng == b.world.rng)
    }
}
