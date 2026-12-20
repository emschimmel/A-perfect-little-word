import Foundation
import Testing
@testable import GameCore

@Suite struct CoopCapacityInvestigationTests {
    private func fill(_ world: inout World, coop: Int, total: Int) throws {
        let hen = try #require(world.coops[coop].animals.first { $0.kind == .hen })
        while world.coops[coop].animals.count < total {
            world.coops[coop].animals.append(.init(id: world.nextID, name: "Fixture", kind: .chick, motherID: hen.id))
            world.nextID += 1
        }
    }

    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    @Test func broodingAndHatchingAreNotLimitedByBirdCount() throws {
        for total in [Balance.coopAnimalCapacity - 1, Balance.coopAnimalCapacity, Balance.coopAnimalCapacity + 5] {
            var world = World(seed: 42)
            try fill(&world, coop: 0, total: total)
            let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
            let eggID = world.nextID
            world.nextID += 1
            world.coops[0].eggs = [.init(id: eggID, motherID: hen.id)]
            let engine = GameEngine(world: world)
            var broodingDay: Int?
            var broodyHen: ID?
            var hatchingDay: Int?
            for day in 1...60 {
                engine.world.day = day
                engine.world.minute = 0
                engine.startCoopDay()
                let egg = engine.world.coops[0].eggs.first { $0.id == eggID }
                if broodingDay == nil, let brooder = egg?.broodyHenID {
                    broodingDay = day
                    broodyHen = brooder
                    #expect(brooder != hen.id)
                    #expect(egg?.hatchDay == day + Balance.broodDays)
                    #expect(engine.snapshot.coops[0].eggsIncubating == 1)
                }
                if broodingDay != nil && egg == nil {
                    hatchingDay = day
                    break
                }
            }
            let started = try #require(broodingDay)
            let mother = try #require(broodyHen)
            #expect(hatchingDay == started + Balance.broodDays)
            #expect(engine.world.coops[0].animals.count == min(total + 1, Balance.coopAnimalCapacity))
            #expect(engine.world.coops[0].animals.contains { $0.kind == .chick && $0.motherID == mother })
            #expect(engine.snapshot.coops[0].animals.count == min(total + 1, Balance.coopAnimalCapacity))
        }
    }

    @Test func overdueEggsInFullAndOverfullCoopsHatchAfterSaveReloadDeterministically() throws {
        let setup = GameEngine(seed: 42)
        _ = try setup.addChickenCoop()
        var world = setup.world
        world.day += Balance.broodDays + 1
        var eggIDs: [[ID]] = []
        var brooders: [[ID]] = []
        for c in world.coops.indices {
            // New coops are scheduled on creation; this fixture represents a later save.
            world.coops[c].manuallyScheduledDay = nil
            try fill(&world, coop: c, total: Balance.coopAnimalCapacity)
            let hens = world.coops[c].animals.filter { $0.kind == .hen }.sorted { $0.id < $1.id }
            var ids: [ID] = []
            for i in 0..<2 {
                let eggID = world.nextID
                world.nextID += 1
                ids.append(eggID)
                world.coops[c].eggs.append(.init(id: eggID, motherID: hens[2].id,
                                                 broodyHenID: hens[i].id, hatchDay: world.day - 1))
            }
            eggIDs.append(ids)
            brooders.append([hens[0].id, hens[1].id])
        }
        // The serialized World uses the unchanged legacy egg representation.
        let save = try encoded(world)
        let first = GameEngine(world: try JSONDecoder().decode(World.self, from: save))
        let second = GameEngine(world: try JSONDecoder().decode(World.self, from: save))
        let initialRNG = first.world.rng
        first.startCoopDay()
        second.startCoopDay()
        #expect(first.world.rng == initialRNG)
        #expect(try encoded(first.world) == encoded(second.world))
        #expect(try encoded(first.snapshot) == encoded(second.snapshot))
        for c in first.world.coops.indices {
            #expect(first.world.coops[c].animals.count == Balance.coopAnimalCapacity)
            #expect(first.world.coops[c].foodStock == 2 * Balance.coopHenFood)
            #expect(first.snapshot.coops[c].animals.count == first.world.coops[c].animals.count)
            for i in eggIDs[c].indices {
                #expect(!first.world.coops[c].eggs.contains { $0.id == eggIDs[c][i] })
                #expect(first.world.coops[c].animals.contains { $0.kind == .chick && $0.motherID == brooders[c][i] })
                #expect(first.world.events.contains {
                    $0.kind == .coopLifecycle && $0.facts.contains { $0.key == "action" && $0.text == "hatched" }
                    && $0.facts.contains { $0.key == "egg" && $0.entityID == eggIDs[c][i] }
                })
            }
        }
        let afterHatch = try encoded(first.world)
        let resumed = GameEngine(world: try JSONDecoder().decode(World.self, from: afterHatch))
        first.advance(minutes: Balance.minutesPerDay)
        resumed.advance(minutes: Balance.minutesPerDay)
        #expect(try encoded(first.world) == encoded(resumed.world))
        #expect(first.world.rng == resumed.world.rng)
    }

    @Test func multipleCoopsCanStartBroodingWithoutReservingPlaces() throws {
        let setup = GameEngine(seed: 41)
        _ = try setup.addChickenCoop()
        var world = setup.world
        var candidateIDs: [ID] = []
        for c in world.coops.indices {
            world.coops[c].manuallyScheduledDay = nil
            try fill(&world, coop: c, total: Balance.coopAnimalCapacity - 1 + c * 3)
            let hens = world.coops[c].animals.filter { $0.kind == .hen }.sorted { $0.id < $1.id }
            let reservedID = world.nextID
            let candidateID = reservedID + 1
            world.nextID += 2
            world.coops[c].eggs = [
                .init(id: reservedID, motherID: hens[1].id, broodyHenID: hens[0].id, hatchDay: world.day + 100),
                .init(id: candidateID, motherID: hens[0].id)
            ]
            candidateIDs.append(candidateID)
        }
        let engine = GameEngine(world: world)
        var observed: Set<ID> = []
        for day in 1...60 {
            engine.world.day = day
            engine.world.minute = 0
            engine.startCoopDay()
            for c in engine.world.coops.indices where !observed.contains(candidateIDs[c]) {
                let eggs = engine.world.coops[c].eggs
                if let candidate = eggs.first(where: { $0.id == candidateIDs[c] }),
                   let brooder = candidate.broodyHenID {
                    #expect(brooder != candidate.motherID)
                    #expect(eggs.filter { $0.broodyHenID == brooder }.count == 1)
                    #expect(eggs.filter { $0.broodyHenID != nil }.count == 2)
                    observed.insert(candidate.id)
                }
            }
            if observed.count == candidateIDs.count { break }
        }
        #expect(observed == Set(candidateIDs))
    }

    @Test func restoredOverdueEggHatchesThroughNormalMidnightTick() throws {
        var world = World(seed: 1337)
        try fill(&world, coop: 0, total: Balance.coopAnimalCapacity + 2)
        let hens = world.coops[0].animals.filter { $0.kind == .hen }
        let eggID = world.nextID
        world.nextID += 1
        world.minute = Balance.minutesPerDay - 1
        world.coopScheduledDay = world.day
        world.coops[0].eggs = [.init(id: eggID, motherID: hens[1].id,
                                     broodyHenID: hens[0].id, hatchDay: world.day - 1)]
        let save = try encoded(world)
        let uninterrupted = GameEngine(world: world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: save))
        uninterrupted.advance(minutes: 1)
        restored.advance(minutes: 1)
        #expect(restored.world.day == world.day + 1)
        #expect(restored.world.coops[0].animals.count == Balance.coopAnimalCapacity)
        #expect(!restored.world.coops[0].eggs.contains { $0.id == eggID })
        #expect(restored.world.coops[0].animals.contains { $0.kind == .chick && $0.motherID == hens[0].id })
        #expect(try encoded(restored.world) == encoded(uninterrupted.world))
        #expect(try encoded(restored.snapshot) == encoded(uninterrupted.snapshot))
        #expect(restored.world.rng == uninterrupted.world.rng)
    }

    @Test func allManualAdditionsAreBlockedUntilBelowLimit() throws {
        for kind in 0..<3 {
            var world = World(seed: 12)
            if kind == 0 { world.coops[0].animals.removeAll { $0.kind == .rooster } }
            try fill(&world, coop: 0, total: Balance.coopAnimalCapacity + 1)
            let engine = GameEngine(world: world)
            let coopID = world.coops[0].buildingID
            let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
            let addition: CoopAnimalAddition = kind == 0 ? .rooster : (kind == 1 ? .hen : .chick(motherID: hen.id))
            #expect(engine.world.coops[0].foodStock == Balance.coopHenFood)
            for count in stride(from: Balance.coopAnimalCapacity, through: Balance.coopAnimalCapacity, by: -1) {
                #expect(engine.world.coops[0].animals.count == count)
                let before = try encoded(engine.world)
                #expect(!engine.canAddCoopAnimal(coopID: coopID, animal: addition))
                #expect(throws: CoopAnimalActionError.coopFull) {
                    try engine.addCoopAnimal(coopID: coopID, animal: addition)
                }
                #expect(try encoded(engine.world) == before)
                let bird = try #require(engine.world.coops[0].animals.last)
                #expect(engine.canRemoveCoopAnimal(coopID: coopID, animalID: bird.id))
                try engine.removeCoopAnimal(coopID: coopID, animalID: bird.id)
            }
            #expect(engine.world.coops[0].animals.count == Balance.coopAnimalCapacity - 1)
            #expect(engine.canAddCoopAnimal(coopID: coopID, animal: addition))
            _ = try engine.addCoopAnimal(coopID: coopID, animal: addition)
            #expect(engine.world.coops[0].animals.count == Balance.coopAnimalCapacity)
            if kind == 0 {
                let last = try #require(engine.world.coops[0].animals.last { $0.kind == .chick })
                try engine.removeCoopAnimal(coopID: coopID, animalID: last.id)
                #expect(throws: CoopAnimalActionError.roosterAlreadyPresent) {
                    try engine.addCoopAnimal(coopID: coopID, animal: .rooster)
                }
            }
        }
    }
}
