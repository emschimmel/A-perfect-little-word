import Foundation
import Testing
@testable import GameCore

@Suite struct CoopLifecycleTests {
    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    @Test func chickMaturesAtTheExactMinuteAndSurvivesReload() throws {
        let engine = GameEngine(seed: 31)
        engine.world.minute = 300
        let coop = engine.world.coops[0].buildingID
        let mother = try #require(engine.world.coops[0].animals.first { $0.kind == .hen })
        let chick = try engine.addCoopAnimal(coopID: coop, animal: .chick(motherID: mother.id))
        engine.world.day += Balance.chickMaturityDays
        engine.world.minute = 299
        // D-802/D-805: jumping the day skips the regular publication; restore
        // the issue a played game (or a reload) has, so only coop state differs.
        engine.restoreNewspaperForLegacySave()
        engine.world.coops[0].collections = []
        engine.advanceCoops()
        #expect(engine.world.coops[0].animals.first { $0.id == chick }?.kind == .chick)
        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        engine.world.minute = 300
        restored.world.minute = 300
        engine.advanceCoops()
        restored.advanceCoops()
        #expect(engine.world.coops[0].animals.first { $0.id == chick }?.kind == .hen)
        #expect(try encoded(engine.world) == encoded(restored.world))
    }

    @Test func legacyChickStartsGrowingAtLoad() throws {
        var world = World(seed: 32)
        world.day = 5
        world.minute = 321
        let chick = world.nextID
        world.nextID += 1
        world.coops[0].animals.append(.init(id: chick, name: "Old chick", kind: .chick))
        let engine = GameEngine(world: world)
        #expect(engine.world.coops[0].animals.last?.birthDay == 5)
        #expect(engine.world.coops[0].animals.last?.birthMinute == 321)
        let save = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: save))
        #expect(try encoded(restored.world) == save)
    }

    @Test func surplusUsesPriorityAgeAndNeverSelectsRooster() throws {
        var world = World(seed: 33)
        world.minute = 300
        let rooster = try #require(world.coops[0].animals.first { $0.kind == .rooster })
        var hens = world.coops[0].animals.filter { $0.kind == .hen }
        hens[0].birthDay = 3; hens[0].birthMinute = 0
        hens[1].birthDay = 1; hens[1].birthMinute = 0
        hens[2].birthDay = 2; hens[2].birthMinute = 0
        hens[3].birthDay = 1; hens[3].birthMinute = 0
        world.day = 5
        world.coops[0].animals = [rooster] + hens
        for i in 0..<13 {
            let id = world.nextID
            world.nextID += 1
            world.coops[0].animals.append(.init(id: id, name: "Chick \(i)", kind: .chick,
                motherID: hens[2].id, birthDay: world.day, birthMinute: world.minute))
        }
        let egg = world.nextID
        world.nextID += 1
        world.coops[0].eggs = [.init(id: egg, motherID: hens[1].id,
                                     broodyHenID: hens[3].id, hatchDay: world.day + 1)]
        let engine = GameEngine(world: world)
        let remaining = Set(engine.world.coops[0].animals.map(\.id))
        #expect(remaining.contains(rooster.id))
        #expect(!remaining.contains(hens[1].id))
        #expect(!remaining.contains(hens[0].id))
        #expect(!remaining.contains(hens[2].id))
        #expect(remaining.contains(hens[3].id))
        #expect(engine.world.coops[0].foodStock == 3 * Balance.coopHenFood)
        #expect(engine.world.coops[0].eggs.first?.broodyHenID == hens[3].id)
    }

    @Test func surplusWithoutHensConvertsChickAndReleasesBroodyEgg() throws {
        var world = World(seed: 34)
        world.minute = 300
        let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
        world.coops[0].animals = [hen]
        for i in 0..<16 {
            let id = world.nextID
            world.nextID += 1
            world.coops[0].animals.append(.init(id: id, name: "Chick \(i)", kind: .chick,
                motherID: hen.id, birthDay: world.day, birthMinute: world.minute))
        }
        let egg = world.nextID
        world.nextID += 1
        world.coops[0].eggs = [.init(id: egg, motherID: hen.id, broodyHenID: hen.id, hatchDay: 3)]
        let engine = GameEngine(world: world)
        #expect(engine.world.coops[0].animals.count == Balance.coopAnimalCapacity)
        #expect(engine.world.coops[0].animals.allSatisfy { $0.kind == .chick })
        #expect(engine.world.coops[0].foodStock == 2 * Balance.coopHenFood)
        #expect(engine.world.coops[0].eggs.first?.broodyHenID == nil)
        #expect(engine.world.coops[0].eggs.first?.hatchDay == nil)
    }

    @Test func residentAndVisitorTransferFoodWithoutLosingStock() throws {
        let engine = GameEngine(seed: 35)
        let coop = engine.world.coops[0].buildingID
        engine.world.coops[0].foodStock = 45
        let house = try #require(engine.world.houses.firstIndex { $0.id == engine.world.people[0].homeID })
        let initialFood = engine.world.houses[house].food
        engine.world.coops[0].eggs = []
        engine.collectEggs(0, coopID: coop)
        #expect(engine.world.coops[0].foodStock == 25)
        #expect(engine.world.houses[house].food == initialFood + Balance.coopFoodPerCollection)
        engine.world.visitorInventory = []
        try engine.visitorTakeCoopFood(coopID: coop, quantity: 3).get()
        let items = try #require(engine.visitorInventory)
        #expect(items.count == 3)
        try engine.visitorDepositCoopFood(coopID: coop, itemIDs: items.map(\.id)).get()
        #expect(engine.world.coops[0].foodStock == 25)
        #expect(engine.visitorInventory?.isEmpty == true)
        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(try encoded(restored.world) == saved)
    }
}
