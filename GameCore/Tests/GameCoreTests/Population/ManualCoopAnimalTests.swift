import Foundation
import Testing
@testable import GameCore

@Suite struct ManualCoopAnimalTests {
    private func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(value)
    }

    @Test func renameChickenValidatesAndPreservesHistoryAndFamily() throws {
        let engine = GameEngine(seed: 41)
        let coop = engine.world.coops[0].buildingID
        let hen = try #require(engine.world.coops[0].animals.first { $0.kind == .hen })
        let chick = try engine.addCoopAnimal(coopID: coop, animal: .chick(motherID: hen.id))
        let before = try encoded(engine.world)
        for invalid in [" ", String(repeating: "a", count: 21)] {
            #expect(throws: CoopAnimalActionError.invalidName) {
                try engine.renameCoopAnimal(coopID: coop, animalID: hen.id, name: invalid)
            }
            #expect(try encoded(engine.world) == before)
        }
        #expect(throws: CoopAnimalActionError.animalNotFound) {
            try engine.renameCoopAnimal(coopID: coop, animalID: -1, name: "Bird")
        }
        let historical = engine.world.events
        let duplicate = engine.world.people[0].name
        try engine.renameCoopAnimal(coopID: coop, animalID: hen.id, name: duplicate)
        #expect(engine.snapshot.coops[0].animals.first { $0.id == hen.id }?.name == duplicate)
        #expect(engine.snapshot.coops[0].animals.first { $0.id == chick }?.motherName == duplicate)
        #expect(try encoded(engine.world.events) == encoded(historical))
        let saved = try encoded(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(restored.snapshot.coops[0].animals.first { $0.id == hen.id }?.name == duplicate)
        #expect(try encoded(restored.world) == saved)
    }

    private func rejectAdd(_ engine: GameEngine, coop: ID, animal: CoopAnimalAddition,
                           error: CoopAnimalActionError) throws {
        let before = try encoded(engine.world)
        #expect(!engine.canAddCoopAnimal(coopID: coop, animal: animal))
        do {
            _ = try engine.addCoopAnimal(coopID: coop, animal: animal)
            Issue.record("Expected \(error)")
        } catch let actual as CoopAnimalActionError {
            #expect(actual == error)
        }
        #expect(try encoded(engine.world) == before)
    }

    @Test func addAndRemoveAllKindsAndPreserveIDsEventsAndNames() throws {
        let e = GameEngine(seed: 41)
        let coop = e.world.coops[0].buildingID
        let rooster = try #require(e.world.coops[0].animals.first { $0.kind == .rooster })
        let hen = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        let oldRNG = e.world.rng
        try rejectAdd(e, coop: coop, animal: .rooster, error: .roosterAlreadyPresent)
        try rejectAdd(e, coop: coop, animal: .chick(motherID: rooster.id), error: .motherNotFound)
        try rejectAdd(e, coop: -1, animal: .hen, error: .coopNotFound)
        #expect(e.eligibleCoopMotherIDs(coopID: coop) == e.world.coops[0].animals.filter { $0.kind == .hen }.map(\.id).sorted())

        let id = e.world.nextID
        let chick = try e.addCoopAnimal(coopID: coop, animal: .chick(motherID: hen.id))
        #expect(chick == id && e.world.nextID == id + 2)
        let bird = try #require(e.world.coops[0].animals.first { $0.id == chick })
        #expect(bird.motherID == hen.id && bird.kind == .chick)
        #expect(e.world.rng == oldRNG)
        #expect(e.snapshot.coops[0].animals.contains { $0.id == chick && $0.motherName == hen.name })
        let event = try #require(e.world.events.last)
        #expect(event.kind == .coopLifecycle)
        #expect(event.facts.contains { $0.key == "action" && $0.text == "added" })
        #expect(event.facts.contains { $0.key == "animal" && $0.entityID == chick && $0.text == bird.name })
        #expect(event.facts.contains { $0.key == "building" && $0.entityID == coop })
        let named = [e.world.villageName, e.world.queenName, e.world.main.name]
            + e.world.people.map(\.name) + e.world.houses.map(\.name) + e.world.buildings.map(\.name)
            + e.world.cats.map(\.name) + e.world.coops.flatMap { $0.animals.map(\.name) }
        #expect(named.filter { $0.lowercased() == bird.name.lowercased() }.count == 1)

        try e.removeCoopAnimal(coopID: coop, animalID: rooster.id)
        let replacement = try e.addCoopAnimal(coopID: coop, animal: .rooster)
        let newHen = try e.addCoopAnimal(coopID: coop, animal: .hen)
        for animal in [replacement, newHen, chick] {
            #expect(e.canRemoveCoopAnimal(coopID: coop, animalID: animal))
            try e.removeCoopAnimal(coopID: coop, animalID: animal)
            #expect(!e.world.coops[0].animals.contains { $0.id == animal })
            #expect(e.world.events.last?.facts.contains { $0.key == "action" && $0.text == "removed" } == true)
        }
        let before = try encoded(e.world)
        do {
            try e.removeCoopAnimal(coopID: coop, animalID: chick)
            Issue.record("Expected animalNotFound")
        } catch let error as CoopAnimalActionError { #expect(error == .animalNotFound) }
        #expect(try encoded(e.world) == before)
    }

    @Test func capacityIncludesRoosterAndIgnoresReservedEggs() throws {
        let e = GameEngine(seed: 8)
        let coop = e.world.coops[0].buildingID
        let hen = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        let egg = e.world.nextID
        e.world.nextID += 1
        e.world.coops[0].eggs.append(.init(id: egg, motherID: hen.id, broodyHenID: hen.id, hatchDay: e.world.day))
        while e.world.coops[0].animals.count < Balance.coopAnimalCapacity {
            _ = try e.addCoopAnimal(coopID: coop, animal: .hen)
        }
        try rejectAdd(e, coop: coop, animal: .hen, error: .coopFull)
        #expect(e.eligibleCoopMotherIDs(coopID: coop).isEmpty)
        e.startCoopDay()
        #expect(!e.world.coops[0].eggs.contains { $0.id == egg })
        #expect(e.world.coops[0].animals.contains { $0.kind == .chick && $0.motherID == hen.id })
        #expect(e.world.coops[0].animals.count == Balance.coopAnimalCapacity)
        #expect(e.world.coops[0].foodStock == Balance.coopHenFood)
        try rejectAdd(e, coop: coop, animal: .hen, error: .coopFull)
        let removed = try #require(e.world.coops[0].animals.last)
        try e.removeCoopAnimal(coopID: coop, animalID: removed.id)
        #expect(e.world.coops[0].animals.count == Balance.coopAnimalCapacity - 1)
        #expect(e.canAddCoopAnimal(coopID: coop, animal: .hen))
    }

    @Test func removingMotherReleasesBroodingAndRetainsHistoricalRelationships() throws {
        let e = GameEngine(seed: 12)
        let coop = e.world.coops[0].buildingID
        let mother = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        let chick = try e.addCoopAnimal(coopID: coop, animal: .chick(motherID: mother.id))
        let egg = e.world.nextID
        e.world.nextID += 1
        e.world.coops[0].eggs.append(.init(id: egg, motherID: mother.id, broodyHenID: mother.id, hatchDay: e.world.day + 1))
        e.world.coops[0].laySchedule.append(.init(id: mother.id, minute: 999))
        try e.removeCoopAnimal(coopID: coop, animalID: mother.id)
        let remaining = try #require(e.world.coops[0].eggs.first { $0.id == egg })
        #expect(remaining.motherID == mother.id && remaining.broodyHenID == nil && remaining.hatchDay == nil)
        #expect(e.world.coops[0].animals.first { $0.id == chick }?.motherID == mother.id)
        #expect(!e.world.coops[0].laySchedule.contains { $0.id == mother.id })
        #expect(e.snapshot.coops[0].eggsIncubating == 0)
    }

    @Test func daytimeGroupsRecomputeOnlyForChangedCoop() throws {
        let e = GameEngine(seed: 2)
        let coop = e.world.coops[0].buildingID
        e.world.minute = Balance.sunriseMinute + 20
        while e.world.coops[0].animals.count < Balance.coopAnimalCapacity - 1 {
            _ = try e.addCoopAnimal(coopID: coop, animal: .hen)
        }
        let mother = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        let added = try e.addCoopAnimal(coopID: coop, animal: .chick(motherID: mother.id))
        let groups = try #require(e.world.coops[0].foragingGroups)
        #expect(groups.flatMap(\.animalIDs).count == Balance.coopAnimalCapacity)
        #expect(groups.contains { $0.animalIDs.contains(mother.id) && $0.animalIDs.contains(added) })
        #expect(e.snapshot.animals.contains { $0.id == added })
        #expect(e.world.coops[0].nextForagingMoveMinute != nil)
        try e.removeCoopAnimal(coopID: coop, animalID: added)
        #expect(e.world.coops[0].foragingGroups?.flatMap(\.animalIDs).count == Balance.coopAnimalCapacity - 1)
        #expect(e.world.coops[0].nextForagingMoveMinute != nil)
        #expect(!e.snapshot.animals.contains { $0.id == added })
    }

    @Test func orphanJoinsFullHenFamilyAndNoHenUsesChickOnlyGroups() throws {
        let e = GameEngine(seed: 3)
        let coop = e.world.coops[0].buildingID
        let mother = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        let otherHens = e.world.coops[0].animals.filter { $0.kind == .hen && $0.id != mother.id }.map(\.id)
        for id in otherHens { try e.removeCoopAnimal(coopID: coop, animalID: id) }
        for _ in 0..<(Balance.coopAnimalCapacity - 2) {
            _ = try e.addCoopAnimal(coopID: coop, animal: .chick(motherID: mother.id))
        }
        let orphanID = try #require(e.world.coops[0].animals.last?.id)
        e.world.coops[0].animals[e.world.coops[0].animals.count - 1].motherID = -1
        e.beginChickenForaging()
        let family = try #require(e.world.coops[0].foragingGroups?.first { $0.animalIDs.contains(mother.id) })
        #expect(family.animalIDs.contains(orphanID))
        #expect(family.animalIDs.count > Balance.chickenGroupMaximum)
        try e.removeCoopAnimal(coopID: coop, animalID: mother.id)
        _ = try e.addCoopAnimal(coopID: coop, animal: .hen)
        let newHen = try #require(e.world.coops[0].animals.last)
        try e.removeCoopAnimal(coopID: coop, animalID: newHen.id)
        // Add another orphan without introducing hens.
        let id = e.world.nextID
        e.world.nextID += 1
        e.world.coops[0].animals.append(.init(id: id, name: "Orphan", kind: .chick, motherID: mother.id,
                                               birthDay: e.world.day, birthMinute: e.world.minute))
        e.beginChickenForaging()
        let groups = try #require(e.world.coops[0].foragingGroups)
        let chickIDs = Set(e.world.coops[0].animals.filter { $0.kind == .chick }.map(\.id))
        for group in groups where group.animalIDs.contains(where: { chickIDs.contains($0) }) {
            #expect(group.animalIDs.allSatisfy { chickIDs.contains($0) })
            #expect(group.animalIDs.count <= Balance.chickenGroupMaximum)
        }
        #expect(Set(groups.flatMap(\.animalIDs)) == Set(e.world.coops[0].animals.map(\.id)))
    }

    @Test func noHenGroupsForageNearHousesInUnblockedSeededLocations() throws {
        for seed in [UInt64(1), 12, 42, 1337] {
            let e = GameEngine(seed: seed)
            e.world.minute = Balance.sunriseMinute
            e.world.coops[0].animals.removeAll()
            for _ in 0..<Balance.coopAnimalCapacity {
                let id = e.world.nextID
                e.world.nextID += 1
                e.world.coops[0].animals.append(.init(id: id, name: "Chick", kind: .chick, motherID: -1,
                                                       birthDay: e.world.day, birthMinute: e.world.minute))
            }
            let original = try encoded(e.world)
            let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: original))
            let rng = e.world.rng
            e.beginChickenForaging()
            restored.beginChickenForaging()
            #expect(try encoded(e.world) == encoded(restored.world))
            #expect(e.world.rng == rng)
            let groups = try #require(e.world.coops[0].foragingGroups)
            #expect(groups.count > 1)
            #expect(groups.flatMap(\.animalIDs).count == Balance.coopAnimalCapacity)
            #expect(Set(groups.flatMap(\.animalIDs)) == Set(e.world.coops[0].animals.map(\.id)))
            let houses = e.world.houses.sorted { $0.id < $1.id }
            let radius = Balance.chickenForageRadius
            for group in groups {
                #expect(!group.animalIDs.isEmpty && group.animalIDs.count <= Balance.chickenGroupMaximum)
                #expect(!e.blockedCells.contains(group.position))
                #expect(houses.contains {
                    abs($0.position.x - group.position.x) <= radius && abs($0.position.y - group.position.y) <= radius
                })
                // Verify the exact same seeded house and candidate selection
                // as an ordinary group, starting with the group's first chick.
                let id = try #require(group.animalIDs.first)
                var stream = e.animalRNG(id, 9)
                let house = houses[Int.random(in: houses.indices, using: &stream)]
                let candidates = (-radius...radius).flatMap { x in
                    (-radius...radius).map { y in
                        GridPoint(x: house.position.x + x, y: house.position.y + y)
                    }
                }.filter { !e.blockedCells.contains($0) }
                #expect(!candidates.isEmpty)
                let expected = candidates[Int.random(in: candidates.indices, using: &stream)]
                #expect(group.position == expected)
                #expect(e.animalRoute(house.position, group.position, prefersHouses: false) != nil)
                #expect(group.animalIDs.allSatisfy { id in
                    e.snapshot.animals.contains { $0.id == id && $0.position == group.position }
                })
            }
            let saved = try encoded(e.world)
            let reloaded = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
            #expect(try encoded(reloaded.world) == saved)
            e.world.minute += 1
            reloaded.world.minute += 1
            e.moveForagingGroup(0)
            reloaded.moveForagingGroup(0)
            #expect(try encoded(e.world) == encoded(reloaded.world))
        }
    }

    @Test func orphanPlacementTriesAnotherHouseThenFallsBackToCoop() throws {
        let e = GameEngine(seed: 42)
        e.world.minute = Balance.sunriseMinute
        e.world.houses[0].position = GridPoint(x: -50, y: -50)
        e.world.houses[1].position = GridPoint(x: 50, y: 50)
        e.world.coops[0].animals.removeAll()
        for _ in 0..<Balance.coopAnimalCapacity {
            let id = e.world.nextID
            e.world.nextID += 1
            e.world.coops[0].animals.append(.init(id: id, name: "Chick", kind: .chick,
                                                   birthDay: e.world.day, birthMinute: e.world.minute))
        }
        let houses = e.world.houses.sorted { $0.id < $1.id }
        let first = try #require(e.world.coops[0].animals.first)
        var stream = e.animalRNG(first.id, 9)
        let chosen = Int.random(in: houses.indices, using: &stream)
        let radius = Balance.chickenForageRadius
        func blockRegion(_ center: GridPoint) {
            // D-725/D-783/D-787: a school/market/farm needs a bus stop; use
            // plain workshops as obstacles so blocking does not add stops.
            var template = e.world.buildings[0]
            template.type = .woodWorker
            for x in -radius...radius {
                for y in -radius...radius {
                    var building = template
                    building.id = e.world.nextID
                    e.world.nextID += 1
                    building.position = GridPoint(x: center.x + x, y: center.y + y)
                    e.world.buildings.append(building)
                }
            }
        }
        blockRegion(houses[chosen].position)
        e.beginChickenForaging()
        #expect(e.world.failure == nil)
        let groups = try #require(e.world.coops[0].foragingGroups)
        #expect(groups.count > 1)
        for group in groups {
            #expect(!e.blockedCells.contains(group.position))
            let other = houses[1 - chosen].position
            #expect(abs(other.x - group.position.x) <= radius && abs(other.y - group.position.y) <= radius)
        }
        blockRegion(houses[1 - chosen].position)
        // A free but enclosed cell is not a reachable destination.
        let isolated = GridPoint(x: houses[chosen].position.x + radius, y: houses[chosen].position.y + radius)
        e.world.buildings.removeAll { $0.position == isolated }
        #expect(!e.blockedCells.contains(isolated))
        #expect(e.animalRoute(houses[chosen].position, isolated, prefersHouses: false) == nil)
        let coopPosition = try #require(e.world.buildings.first { $0.id == e.world.coops[0].buildingID }?.position)
        let saved = try encoded(e.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        e.beginChickenForaging()
        restored.beginChickenForaging()
        #expect(e.world.failure == nil)
        #expect(try encoded(e.world) == encoded(restored.world))
        let fallbackGroups = try #require(e.world.coops[0].foragingGroups)
        #expect(fallbackGroups.count > 1)
        for group in fallbackGroups {
            #expect(abs(group.position.x - coopPosition.x) <= radius && abs(group.position.y - coopPosition.y) <= radius)
            #expect(!e.blockedCells.contains(group.position))
            #expect(e.animalRoute(coopPosition, group.position, prefersHouses: false) != nil)
        }
        let group = try #require(fallbackGroups.first)
        let id = try #require(group.animalIDs.first)
        let offsets = [GridPoint(x: -1, y: 0), GridPoint(x: 0, y: -1),
                       GridPoint(x: 0, y: 1), GridPoint(x: 1, y: 0)]
        let canMove = offsets.contains { offset in
            let destination = GridPoint(x: group.position.x + offset.x, y: group.position.y + offset.y)
            return e.moveChickenGroup(coopIndex: 0, memberID: id, to: destination)
        }
        #expect(canMove)
        // Even a free coop-near cell is unusable when the exit is enclosed.
        for offset in offsets + [GridPoint(x: -1, y: -1), GridPoint(x: -1, y: 1),
                                  GridPoint(x: 1, y: -1), GridPoint(x: 1, y: 1)] {
            var building = e.world.buildings[0]
            building.type = .woodWorker
            building.id = e.world.nextID
            e.world.nextID += 1
            building.position = GridPoint(x: coopPosition.x + offset.x, y: coopPosition.y + offset.y)
            e.world.buildings.append(building)
        }
        let enclosed = try encoded(e.world)
        let enclosedRestored = GameEngine(world: try JSONDecoder().decode(World.self, from: enclosed))
        e.beginChickenForaging()
        enclosedRestored.beginChickenForaging()
        #expect(try encoded(e.world) == encoded(enclosedRestored.world))
        #expect(e.world.failure == nil)
        #expect(!e.world.gameOver)
        #expect(e.world.coops[0].foragingGroups?.isEmpty == true)
        #expect(e.world.coops[0].nextForagingMoveMinute == nil)
        let birds = Set(e.world.coops[0].animals.map(\.id))
        #expect(e.snapshot.animals.allSatisfy { !birds.contains($0.id) })
        e.world.coopScheduledDay = e.world.day
        enclosedRestored.world.coopScheduledDay = enclosedRestored.world.day
        let minute = e.world.minute
        e.advance(minutes: 1)
        enclosedRestored.advance(minutes: 1)
        #expect(e.world.minute == minute + 1)
        #expect(e.world.failure == nil)
        #expect(try encoded(e.world) == encoded(enclosedRestored.world))
    }

    @Test func noHousesAllowsCoopFallbackForAdultsAndChicks() throws {
        let e = GameEngine(seed: 6)
        e.world.minute = Balance.sunriseMinute
        let hen = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        let coop = e.world.coops[0].buildingID
        while e.world.coops[0].animals.count < Balance.coopAnimalCapacity {
            _ = try e.addCoopAnimal(coopID: coop, animal: .chick(motherID: hen.id))
        }
        e.world.houses.removeAll()
        e.beginChickenForaging()
        let center = try #require(e.world.buildings.first { $0.id == coop }?.position)
        let groups = try #require(e.world.coops[0].foragingGroups)
        #expect(groups.flatMap(\.animalIDs).count == Balance.coopAnimalCapacity)
        #expect(e.world.failure == nil)
        for group in groups {
            #expect(abs(group.position.x - center.x) <= Balance.chickenForageRadius)
            #expect(abs(group.position.y - center.y) <= Balance.chickenForageRadius)
            #expect(!e.blockedCells.contains(group.position))
            #expect(e.animalRoute(center, group.position, prefersHouses: false) != nil)
        }
    }

    @Test func failureAndIDExhaustionAreAtomic() throws {
        let e = GameEngine(seed: 4)
        let coop = e.world.coops[0].buildingID
        let bird = try #require(e.world.coops[0].animals.first)
        e.world.gameOver = true
        try rejectAdd(e, coop: coop, animal: .hen, error: .gameOver)
        e.world.gameOver = false
        e.world.simulationError = "existing error"
        try rejectAdd(e, coop: coop, animal: .hen, error: .simulationFailed)
        e.world.simulationError = nil
        e.world.nextID = ID.max - 1
        try rejectAdd(e, coop: coop, animal: .hen, error: .idExhausted)
        #expect(e.canRemoveCoopAnimal(coopID: coop, animalID: bird.id))
        try e.removeCoopAnimal(coopID: coop, animalID: bird.id)
        #expect(e.world.nextID == ID.max)
        let before = try encoded(e.world)
        #expect(!e.canRemoveCoopAnimal(coopID: coop, animalID: e.world.coops[0].animals[0].id))
        do {
            try e.removeCoopAnimal(coopID: coop, animalID: e.world.coops[0].animals[0].id)
            Issue.record("Expected idExhausted")
        } catch let error as CoopAnimalActionError { #expect(error == .idExhausted) }
        #expect(try encoded(e.world) == before)
    }

    @Test func manuallyAddedHenLaysTodayOnlyWhenItsDrawnTimeIsFuture() throws {
        var testedFuture = false
        var testedPast = false
        var testedFailedRoll = false
        for seed in UInt64(1)...200 where !(testedFuture && testedPast && testedFailedRoll) {
            let e = GameEngine(seed: seed)
            e.world.minute = Balance.minutesPerDay / 2
            e.world.coopScheduledDay = e.world.day
            let coop = e.world.coops[0].buildingID
            let id = e.world.nextID
            var stream = e.animalRNG(id, 7)
            let succeeds = stream.nextUnit() < Balance.eggLayChance
            let drawn = succeeds ? Int.random(in: 0..<Balance.minutesPerDay, using: &stream) : nil
            let hen = try e.addCoopAnimal(coopID: coop, animal: .hen)
            let dayStart = (e.world.day - 1) * Balance.minutesPerDay
            let nowAbsolute = dayStart + e.world.minute
            let scheduled = e.world.coops[0].layingPlans?.filter {
                $0.henID == hen && $0.dueMinute < dayStart + Balance.minutesPerDay
            } ?? []
            if let drawn, drawn >= e.world.minute {
                testedFuture = true
                let expectedDue = max(dayStart + drawn, nowAbsolute + Balance.chickenNestVisitMinutes)
                #expect(scheduled.count == 1 && scheduled.first?.dueMinute == expectedDue)
                // Exact save/load preserves the pending scheduled egg.
                let saved = try encoded(e.world)
                let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
                #expect(try encoded(restored.world) == saved)
                for item in [e, restored] {
                    let coopPosition = try #require(item.world.buildings.first { $0.id == coop }?.position)
                    item.world.coops[0].foragingGroups = []
                    item.world.coops[0].insideLayingGroups = [
                        .init(animalIDs: [hen], position: coopPosition)
                    ]
                    item.world.minute = expectedDue - Balance.chickenNestVisitMinutes -
                        (item.world.day - 1) * Balance.minutesPerDay
                    item.advanceCoops()
                    item.world.minute = expectedDue - (item.world.day - 1) * Balance.minutesPerDay
                    item.advanceCoops()
                    #expect(item.world.coops[0].eggs.contains { $0.motherID == hen })
                }
                #expect(try encoded(e.world) == encoded(restored.world))
            } else {
                if succeeds { testedPast = true } else { testedFailedRoll = true }
                #expect(scheduled.isEmpty)
            }
        }
        #expect(testedFuture && testedPast && testedFailedRoll)
    }

    @Test func saveLoadAndContinuationsRemainDeterministic() throws {
        let e = GameEngine(seed: 1337)
        e.advance(minutes: 503)
        let coop = e.world.coops[0].buildingID
        let hen = try #require(e.world.coops[0].animals.first { $0.kind == .hen })
        _ = try e.addCoopAnimal(coopID: coop, animal: .chick(motherID: hen.id))
        let saved = try encoded(e.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(try encoded(restored.world) == saved)
        #expect(try encoded(restored.snapshot) == encoded(e.snapshot))
        #expect(try restored.addCoopAnimal(coopID: coop, animal: .hen) == e.addCoopAnimal(coopID: coop, animal: .hen))
        e.advance(minutes: 300)
        restored.advance(minutes: 300)
        #expect(try encoded(restored.world) == encoded(e.world))
    }
}
