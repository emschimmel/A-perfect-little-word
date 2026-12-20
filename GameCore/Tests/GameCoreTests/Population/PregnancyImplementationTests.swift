import Foundation
import Testing
@testable import GameCore

@Suite struct PregnancyImplementationTests {
    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    private func eligibleWorld(seed: UInt64) throws -> (World, ID, ID) {
        var world = World(seed: seed)
        let homeID = world.houses[0].id
        let residents = world.people.indices.filter { world.people[$0].homeID == homeID }
        let woman = try #require(residents.first { world.people[$0].sex == .female })
        let man = try #require(residents.first { world.people[$0].sex == .male })
        for i in world.people.indices where i != woman && i != man {
            world.people[i].isDead = true
        }
        world.houses[0].level = 3
        world.houses[0].food = 100
        return (world, world.people[woman].id, world.people[man].id)
    }

    @Test func pregnancyReservesSlotSavesBabySexAndBirthsAtNextMidnight() throws {
        var successfulEngine: GameEngine?
        var motherID: ID = 0
        var partnerID: ID = 0

        // Find a deterministic seed whose first eligible daily roll succeeds.
        for seed in UInt64(0)..<256 {
            let (world, woman, man) = try eligibleWorld(seed: seed)
            let engine = GameEngine(world: world)
            engine.checkBirths()
            if engine.world.people.first(where: { $0.id == woman })?.pregnancyDueDay != nil {
                successfulEngine = engine
                motherID = woman
                partnerID = man
                break
            }
        }

        let engine = try #require(successfulEngine)
        let mother = try #require(engine.world.people.first { $0.id == motherID })
        let babySex = try #require(mother.pregnancyBabySex)
        let home = try #require(engine.world.houses.first { $0.id == mother.homeID })
        let event = try #require(engine.world.events.last { $0.kind == .pregnancyStarted })
        #expect(event.defaultSeverity == .normal)
        #expect(event.facts.contains { $0.key == "mother" && $0.entityID == motherID })
        #expect(event.facts.contains { $0.key == "house" && $0.entityID == home.id })
        #expect(engine.world.occupiedHouseSlots(home.id) == 3)

        let consideration = try #require(engine.snapshot.houses.first { $0.id == home.id }?.birthConsideration)
        #expect(consideration.reservedSlots == 1)
        #expect(consideration.freeSlots == 0)
        #expect(consideration.eligibleWomen == 0)

        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(restored.world.people.first { $0.id == motherID }?.pregnancyBabySex == babySex)

        // A living mother gives birth even if food is gone. No male partner
        // remains, so the same midnight cannot start another pregnancy.
        let partnerIndex = try #require(restored.world.people.firstIndex { $0.id == partnerID })
        restored.world.people[partnerIndex].isDead = true
        let homeIndex = try #require(restored.world.houses.firstIndex { $0.id == home.id })
        restored.world.houses[homeIndex].food = 0
        restored.world.day += 1
        restored.checkBirths()

        let newborn = try #require(restored.world.people.first {
            $0.kind == .child && $0.homeID == home.id && $0.id > partnerID
        })
        #expect(newborn.sex == babySex)
        #expect(restored.world.people.first { $0.id == motherID }?.pregnancyDueDay == nil)
        #expect(restored.world.people.first { $0.id == motherID }?.pregnancyBabySex == nil)
        #expect(restored.world.events.last { $0.kind == .birth }?.facts.contains {
            $0.key == "mother" && $0.entityID == motherID
        } == true)
    }

    @Test func pregnancyCancelsDivineWorkButPreservesReturnTripAndCargo() throws {
        let engine = GameEngine(seed: 812)
        let homeIndex = 0
        let home = engine.world.houses[homeIndex]
        let motherIndex = try #require(engine.world.people.firstIndex {
            $0.homeID == home.id && $0.sex == .female
        })
        let start = GridPoint(x: home.position.x + 1, y: home.position.y)
        let route = [start, home.position]
        engine.world.minute = 1_200
        engine.world.people[motherIndex].pregnancyDueDay = engine.world.day + 1
        engine.world.people[motherIndex].position = start
        engine.world.people[motherIndex].journey = .init(purpose: .home, points: route)
        engine.world.people[motherIndex].job = .init(kind: .wood, buildingID: nil, skill: 10,
            divineGathering: .init(cutoff: 1_300, workStarted: true))
        engine.world.people[motherIndex].carriedResource = .wood
        engine.world.people[motherIndex].carriedAmount = 7

        #expect(engine.cancelPregnantResidentOrder(engine.world.people[motherIndex].id))
        #expect(engine.world.people[motherIndex].journey?.points == route)
        #expect(engine.world.people[motherIndex].job?.divineGathering == nil)
        #expect(engine.world.people[motherIndex].job?.finished == true)
        #expect(engine.world.people[motherIndex].visitorReturningHome == true)

        engine.advance(minutes: 10)
        #expect(engine.world.people[motherIndex].journey == nil)
        #expect(engine.world.houses[homeIndex].wood == 7)
        #expect(engine.world.people[motherIndex].carriedAmount == 0)
    }
}
