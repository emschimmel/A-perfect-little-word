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
        world.coops = []
        world.minute = Balance.sunriseMinute - 1
        let house = world.houses[0]
        world.cats = [.init(id: world.nextID, name: "Cat", homeID: house.id, position: house.position, pause: 1)]
        world.mice = [.init(id: world.nextID + 1, position: house.position, missedNights: 1)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: 1)
        #expect(engine.world.mice.isEmpty)
        #expect(engine.world.events.filter { $0.kind == .catCatchesMouse }.count == 1)
        #expect(!engine.world.events.contains { $0.kind == .mouseAppearsOrDies })
        #expect(engine.world.houses[0].food == 30)
    }

    @Test func mouseEatsAndStarvesAfterTwoMissedNights() {
        var world = World(seed: 10)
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

    @Test func animalAndEggSchedulesRestoreDeterministically() throws {
        let a = GameEngine(seed: 8)
        a.advance(minutes: 1500)
        let b = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(a.world)))
        a.advance(minutes: 1600); b.advance(minutes: 1600)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(a.world) == encoder.encode(b.world))
    }
}
