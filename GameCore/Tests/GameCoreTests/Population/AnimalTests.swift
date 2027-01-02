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

    @Test func collectorTakesAllAvailableEggsWithoutDisturbingBrooding() {
        var world = World(seed: 99)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.cats = []
        let coop = world.coops[0]
        let hens = coop.animals.filter { $0.kind == .hen }
        let nextID = world.nextID
        let hatchDay = world.day + Balance.broodDays
        world.coops[0].eggs = (0..<7).map { offset -> World.Egg in
            let broody: ID? = offset == 0 ? hens[1].id : nil
            let blocked: ID? = offset == 1 ? hens[2].id : nil
            return World.Egg(id: nextID + Int64(offset), motherID: hens[0].id,
                             broodyHenID: broody, hatchDay: broody == nil ? nil : hatchDay,
                             blockedByHenID: blocked)
        }
        let person = world.people[0]
        let engine = GameEngine(world: world)
        engine.world.people[0].position = world.buildings.first { $0.id == coop.buildingID }!.position
        engine.collectEggs(0, coopID: coop.buildingID)
        #expect(engine.world.houses.first { $0.id == person.homeID }!.food == 55)
        #expect(engine.world.coops[0].eggs.count == 2)
        #expect(engine.world.events.filter { $0.kind == .coopLifecycle && $0.facts.contains { $0.key == "action" && $0.text == "collected" } }.count == 5)
        #expect(engine.world.coops[0].eggs.contains { $0.broodyHenID != nil })
        #expect(engine.world.coops[0].eggs.contains { $0.blockedByHenID != nil })
    }

    @Test func workingTeacherCollectsEggsAndReturnsAcrossSaveReload() throws {
        var world = World(seed: 812)
        world.minute = Balance.workStartMinute + 30
        let coop = try #require(world.buildings.first { $0.id == world.coops[0].buildingID })
        let origin = GridPoint(x: coop.position.x + 1, y: coop.position.y)
        let school = World.Building(id: world.nextID, name: "School", type: .school, position: origin)
        world.nextID += 1
        world.buildings.append(school)
        let pupilID = world.people[1].id
        world.people[0].position = origin
        world.people[0].job = .init(kind: .teacher, buildingID: school.id, skill: 1, pupils: [pupilID])
        world.people[1].position = origin
        world.people[1].job = .init(kind: .student, buildingID: school.id, skill: 1, studySkill: .woodGathering)
        let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
        world.coops[0].eggs = (0..<6).map { offset in
            .init(id: world.nextID + Int64(offset), motherID: hen.id)
        }
        world.nextID += 6
        world.coops[0].collections = [.init(id: world.people[0].id, minute: world.minute)]
        let homeID = try #require(world.people[0].homeID)
        let initialFood = try #require(world.houses.first { $0.id == homeID }).food
        let engine = GameEngine(world: world)
        engine.advanceCoops()
        #expect(engine.world.coops[0].collections.isEmpty)
        #expect(engine.world.people[0].workErrandState?.phase == .toCoop)
        #expect(engine.world.people[0].journey?.purpose == .eggs)
        let interruption = GameEngine(world: engine.world)
        #expect(!interruption.stageOutboundErrandInterruption(residentID: world.people[0].id))
        #expect(interruption.world.people[0].workErrandState?.phase == .toCoop)
        let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for item in [engine, replay] {
            for _ in 0..<Balance.workErrandMaximumMinutes where item.world.people[0].workErrandState?.phase == .toCoop {
                item.world.minute += 1
                item.advanceWorkMinute()
            }
            #expect(item.world.people[0].workErrandState?.phase == .returning)
            #expect(item.world.coops[0].eggs.isEmpty)
            #expect(item.world.houses.first { $0.id == homeID }?.food == initialFood + 6 * Balance.eggFood)
        }
        let returningReplay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for item in [engine, replay, returningReplay] {
            for _ in 0..<Balance.workErrandMaximumMinutes where item.world.people[0].workErrand != nil {
                item.world.minute += 1
                item.advanceWorkMinute()
            }
            #expect(item.world.failure == nil)
            #expect(item.world.people[0].workErrand == nil)
            #expect(item.world.people[0].position == origin)
            #expect(item.world.people[0].job?.finished == false)
            #expect(item.world.minute - world.minute <= Balance.workErrandMaximumMinutes)
            item.world.minute = Balance.schoolEndMinute
            item.advanceWorkMinute()
            #expect(item.world.people[0].workedToday)
            #expect(item.world.people[1].schoolAttendedToday == true)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(replay.world))
        #expect(try encoder.encode(engine.world) == encoder.encode(returningReplay.world))
    }

    @Test func legacyMarketWorkErrandDecodesWithoutCoopState() throws {
        let state = World.WorkErrandState(
            day: 1, origin: .init(x: 0, y: 0), marketID: 42,
            jobKind: .teacher, workplaceID: 43, phase: .toMarket
        )
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(World.WorkErrandState.self, from: data)
        #expect(decoded.marketID == 42)
        #expect(decoded.coopID == nil)
        #expect(decoded.phase == .toMarket)
    }

    @Test func workingEggVisitWaitsWhenDeadlineOrInterruptionPreventsIt() throws {
        var world = World(seed: 813)
        world.minute = Balance.workStartMinute + 30
        let coop = try #require(world.buildings.first { $0.id == world.coops[0].buildingID })
        let origin = GridPoint(x: coop.position.x + 1, y: coop.position.y)
        let school = World.Building(id: world.nextID, name: "School", type: .school, position: origin)
        world.nextID += 1
        world.buildings.append(school)
        world.people[0].position = origin
        world.people[0].job = .init(kind: .teacher, buildingID: school.id, skill: 1,
                                    returnMinute: world.minute + 1)
        world.coops[0].collections = [.init(id: world.people[0].id, minute: world.minute)]
        let engine = GameEngine(world: world)
        engine.advanceCoops()
        #expect(engine.world.people[0].workErrand == nil)
        #expect(engine.world.coops[0].collections.count == 1)
        engine.world.people[0].job?.returnMinute = Balance.schoolEndMinute
        engine.world.people[0].divineSleeping = true
        engine.advanceCoops()
        #expect(engine.world.people[0].workErrand == nil)
        #expect(engine.world.coops[0].collections.count == 1)
        engine.world.people[0].divineSleeping = nil
        engine.world.people[0].job?.visitorCraftOrder = true
        engine.advanceCoops()
        #expect(engine.world.people[0].workErrand == nil)
        #expect(engine.world.coops[0].collections.count == 1)
        engine.world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 1)
        engine.advanceCoops()
        #expect(engine.world.people[0].workErrand == nil)
        #expect(engine.world.coops[0].collections.count == 1)
    }

    @Test func farmEggErrandCreditsMissedWorkAndKeepsCargo() throws {
        var world = World(seed: 814)
        world.minute = Balance.workStartMinute + 30
        let coop = try #require(world.buildings.first { $0.id == world.coops[0].buildingID })
        let origin = GridPoint(x: coop.position.x + 1, y: coop.position.y)
        let farm = World.Building(id: world.nextID, name: "Farm", type: .farmPlants, position: origin)
        world.nextID += 1
        world.buildings.append(farm)
        world.people[0].position = origin
        world.people[0].job = .init(kind: .farm, buildingID: farm.id, skill: 1,
                                    output: 100, returnMinute: Balance.dinnerMinute)
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = 3
        let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
        world.coops[0].eggs = [.init(id: world.nextID, motherID: hen.id)]
        world.nextID += 1
        world.coops[0].collections = [.init(id: world.people[0].id, minute: world.minute)]
        let engine = GameEngine(world: world)
        let baseline = GameEngine(world: world)
        engine.advanceCoops()
        #expect(engine.world.people[0].workErrandState?.phase == .toCoop)
        for item in [engine, baseline] {
            for _ in 0..<20 {
                item.world.minute += 1
                let arrivals = item.prepareFarmArrivals()
                item.advanceFarmWorkMinute(arrivals: arrivals)
                item.advanceWorkMinute()
            }
        }
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[0].workErrand == nil)
        #expect(engine.world.people[0].position == origin)
        #expect(engine.world.people[0].job?.farmElapsedMinutes == baseline.world.people[0].job?.farmElapsedMinutes)
        #expect(engine.world.people[0].job?.farmCreditedOutput == baseline.world.people[0].job?.farmCreditedOutput)
        #expect(engine.world.people[0].residentFarmSettlement?.carriedResources?.first?.amount == 3)
    }

    @Test func scheduledCollectorsCanReachDifferentCoops() throws {
        let engine = GameEngine(seed: 41)
        let second = try engine.addChickenCoop()
        let first = engine.world.coops[0].buildingID
        let coops = [first, second]
        engine.world.minute = Balance.workStartMinute + 1
        for index in coops.indices {
            let hen = try #require(engine.world.coops[index].animals.first { $0.kind == .hen })
            let eggID = engine.world.nextID
            engine.world.nextID += 1
            engine.world.coops[index].eggs = [.init(id: eggID, motherID: hen.id)]
            engine.world.coops[index].collections = [.init(id: engine.world.people[index].id, minute: engine.world.minute)]
            engine.world.people[index].position = nil
            engine.world.people[index].journey = nil
            engine.world.people[index].job = nil
        }
        engine.advanceCoops()
        for index in coops.indices {
            #expect(engine.world.people[index].journey?.purpose == .eggs)
            #expect(engine.world.people[index].journey?.targetID == coops[index])
        }
        for _ in 0..<600 {
            if engine.world.coops.allSatisfy({ $0.eggs.isEmpty }) { break }
            engine.world.minute += 1
            engine.advanceWorkMinute()
        }
        #expect(engine.world.coops[0].eggs.isEmpty)
        #expect(engine.world.coops[1].eggs.isEmpty)
        for id in coops {
            #expect(engine.world.events.contains {
                $0.kind == .coopLifecycle &&
                $0.facts.contains { $0.key == "action" && $0.text == "collected" } &&
                $0.facts.contains { $0.key == "building" && $0.entityID == id }
            })
        }
    }

    @Test func hensInExtraCoopsCanBrood() throws {
        let engine = GameEngine(seed: 41)
        _ = try engine.addChickenCoop()
        for index in engine.world.coops.indices {
            let hen = try #require(engine.world.coops[index].animals.first { $0.kind == .hen })
            let eggID = engine.world.nextID
            engine.world.nextID += 1
            engine.world.coops[index].eggs = [.init(id: eggID, motherID: hen.id)]
        }
        var brooded: Set<ID> = []
        for day in 2...61 {
            engine.world.day = day
            engine.world.minute = 0
            engine.startCoopDay()
            for coop in engine.world.coops where coop.eggs.contains(where: { $0.broodyHenID != nil }) {
                brooded.insert(coop.buildingID)
            }
            if brooded.count == engine.world.coops.count { break }
        }
        #expect(brooded == Set(engine.world.coops.map(\.buildingID)))
    }

    @Test func incubatedEggHatchesAfterThreeDaysWithMother() {
        var world = World(seed: 91)
        world.cats = []
        let hen = world.coops[0].animals.first { $0.kind == .hen }!
        let other = world.coops[0].animals.last { $0.kind == .hen }!
        world.coops[0].eggs = [.init(id: world.nextID, motherID: other.id, broodyHenID: hen.id, hatchDay: world.day + Balance.broodDays)]
        let engine = GameEngine(world: world)
        let totalFood = world.queenFood + world.houses.reduce(0) { $0 + $1.food }
        #expect(engine.productStocks().first(where: { $0.product == .food })?.quantity == totalFood)
        engine.world.day += Balance.broodDays - 1
        engine.startCoopDay()
        #expect(engine.world.coops[0].animals.count == 5)
        engine.world.day += 1
        engine.startCoopDay()
        let hatched = engine.world.coops[0].animals.first { $0.kind == .chick && $0.motherID == hen.id }
        #expect(hatched != nil)
        #expect(hatched.map { (ChickenNames.roosters + ChickenNames.hens).contains($0.name) } == true)
        #expect(engine.world.coops[0].eggs.allSatisfy { $0.broodyHenID != hen.id })
    }

    @Test func broodingFamilyStaysInsideUntilHatchIncludingAfterReload() throws {
        var world = World(seed: 55)
        let hen = try #require(world.coops[0].animals.first { $0.kind == .hen })
        let other = try #require(world.coops[0].animals.last { $0.kind == .hen })
        let chickID = world.nextID
        world.nextID += 1
        world.coops[0].animals.append(.init(id: chickID, name: "Chick", kind: .chick, motherID: hen.id))
        let eggID = world.nextID
        world.nextID += 1
        world.coops[0].eggs = [.init(id: eggID, motherID: other.id, broodyHenID: hen.id,
                                     hatchDay: world.day + Balance.broodDays)]
        world.minute = Balance.sunriseMinute
        let position = world.houses[0].position
        world.coops[0].foragingGroups = [.init(animalIDs: [hen.id, chickID, other.id], position: position)]
        world.coops[0].nextForagingMoveMinute = world.minute + 1

        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        let engine = GameEngine(world: restored)
        #expect(engine.world.coops[0].foragingGroups?.first?.animalIDs == [other.id])
        #expect(!engine.snapshot.animals.contains { $0.id == hen.id || $0.id == chickID })
        #expect(engine.snapshot.coops[0].animals.first { $0.id == hen.id }?.isBroody == true)

        engine.beginChickenForaging()
        for day in 0..<Balance.broodDays {
            engine.world.day = world.day + day
            engine.world.minute = Balance.sunriseMinute
            engine.beginChickenForaging()
            #expect(!engine.snapshot.animals.contains { $0.id == hen.id || $0.id == chickID })
            #expect(engine.snapshot.animals.contains { $0.id == other.id })
        }
        engine.world.day = world.day + Balance.broodDays
        engine.startCoopDay()
        engine.beginChickenForaging()
        let group = try #require(engine.world.coops[0].foragingGroups?.first { $0.animalIDs.contains(hen.id) })
        #expect(group.animalIDs.contains(chickID))
        #expect(engine.world.coops[0].eggs.allSatisfy { $0.id != eggID })
    }

    @Test func starterCoopForagesByDayAndReturnsAtSunset() throws {
        let e = GameEngine(seed: 55)
        let ids = Set(e.world.coops[0].animals.map(\.id))
        e.world.minute = Balance.sunriseMinute
        e.advanceCoops()
        #expect(Set(e.snapshot.animals.filter { ids.contains($0.id) }.map(\.id)) == ids)
        #expect(e.world.coops[0].foragingGroups?.allSatisfy { $0.animalIDs.count <= Balance.chickenGroupMaximum } == true)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(e.world)))
        #expect(Set(restored.snapshot.animals.filter { ids.contains($0.id) }.map(\.id)) == ids)
        e.world.minute = Balance.sunsetMinute
        e.advanceCoops()
        #expect(e.snapshot.animals.allSatisfy { !ids.contains($0.id) })
        #expect(e.world.coops[0].foragingGroups?.isEmpty == true)
    }

    @Test func snapshotIdentifiesActualChickenGroupLeaders() throws {
        var world = World(seed: 55)
        let birds = world.coops[0].animals
        let rooster = try #require(birds.first { $0.kind == .rooster })
        let hens = birds.filter { $0.kind == .hen }.sorted { $0.id < $1.id }
        let chick = World.Chicken(id: world.nextID, name: "Chick", kind: .chick)
        world.coops[0].animals.append(chick)
        let position = world.houses[0].position
        world.coops[0].foragingGroups = [
            .init(animalIDs: [hens[0].id, rooster.id], position: position),
            .init(animalIDs: [hens[1].id, hens[2].id], position: position),
            .init(animalIDs: [chick.id], position: position),
        ]
        let rng = world.rng
        let snapshot = world.snapshot()
        func leader(_ id: ID) -> ID? { snapshot.animals.first { $0.id == id }?.chickenGroupLeaderID }
        #expect(leader(rooster.id) == rooster.id)
        #expect(leader(hens[0].id) == rooster.id)
        #expect(leader(hens[1].id) == leader(hens[2].id))
        #expect([hens[1].id, hens[2].id].contains(try #require(leader(hens[1].id))))
        #expect(leader(chick.id) == chick.id)
        #expect(world.rng == rng)
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(restored.snapshot().animals == snapshot.animals)
    }

    @Test func emptyCoopHasNoForagingSchedule() {
        let e = GameEngine(seed: 55)
        e.world.coops[0].animals.removeAll()
        e.world.minute = Balance.sunriseMinute
        e.advanceCoops()
        #expect(e.world.coops[0].foragingGroups?.isEmpty == true)
        #expect(e.world.coops[0].nextForagingMoveMinute == nil)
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

    @Test func layingAtMidnightRequiresAFullNestVisitAndOccursOnlyOnce() {
        var w = World(seed: 35)
        w.minute = 0
        let hen = w.coops[0].animals.first { $0.kind == .hen }!
        w.coops[0].laySchedule = [.init(id: hen.id, minute: 0)]
        w.coopScheduledDay = w.day
        let engine = GameEngine(world: w)
        engine.advanceCoops()
        engine.advanceCoops()
        #expect(engine.world.coops[0].eggs.isEmpty)
        engine.world.minute = Balance.chickenNestVisitMinutes - 1
        engine.advanceCoops()
        #expect(engine.world.coops[0].eggs.isEmpty)
        engine.world.minute = Balance.chickenNestVisitMinutes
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

    @Test func orphanStaysWithHenNotCloserRooster() throws {
        var sawRoosterCloser = false
        for seed in 0..<40 {
            var w = World(seed: UInt64(seed))
            let rooster = try #require(w.coops[0].animals.first { $0.kind == .rooster })
            let hen = try #require(w.coops[0].animals.first { $0.kind == .hen })
            w.coops[0].animals = [rooster, hen]
            for _ in 0..<12 {
                w.coops[0].animals.append(.init(id: w.nextID, name: "Chick", kind: .chick, motherID: hen.id))
                w.nextID += 1
            }
            let orphanID = w.nextID
            w.coops[0].animals.append(.init(id: orphanID, name: "Orphan", kind: .chick))
            let e = GameEngine(world: w)
            e.beginChickenForaging()
            let groups = try #require(e.world.coops[0].foragingGroups)
            let roosterGroup = try #require(groups.first { $0.animalIDs.contains(rooster.id) })
            let henGroup = try #require(groups.first { $0.animalIDs.contains(hen.id) })
            let orphanGroup = try #require(groups.first { $0.animalIDs.contains(orphanID) })
            let coop = try #require(w.buildings.first { $0.id == w.coops[0].buildingID })
            func distance(_ p: GridPoint) -> Int {
                max(abs(p.x - coop.position.x), abs(p.y - coop.position.y))
            }
            if distance(roosterGroup.position) < distance(henGroup.position) {
                sawRoosterCloser = true
                #expect(orphanGroup.position == henGroup.position)
            }
        }
        #expect(sawRoosterCloser)
    }

    @Test func foragingGroupTriesOtherDirectionsAndStaysWhenNoneAreAccessible() throws {
        var w = World(seed: 55)
        let house = w.houses[0].position
        let e = GameEngine(world: w)
        let radius = Balance.chickenForageRadius
        let offsets = [(-1, 0), (0, -1), (0, 1), (1, 0)]
        func allowed(_ point: GridPoint) -> Bool {
            !e.blockedCells.contains(point) && w.houses.contains {
                abs($0.position.x - point.x) <= radius && abs($0.position.y - point.y) <= radius
            }
        }
        let candidates = (-radius...radius).flatMap { x in
            (-radius...radius).map { y in GridPoint(x: house.x + x, y: house.y + y) }
        }.filter(allowed)
        let start = try #require(candidates.first { point in
            let count = offsets.filter { allowed(GridPoint(x: point.x + $0.0, y: point.y + $0.1)) }.count
            return count > 0 && count < offsets.count
        })
        let bird = w.coops[0].animals[0].id
        w.coops[0].foragingGroups = [.init(animalIDs: [bird], position: start)]
        for seed in 0..<40 {
            var run = w
            run.seed = UInt64(seed)
            let engine = GameEngine(world: run)
            engine.moveForagingGroup(0)
            let destination = try #require(engine.world.coops[0].foragingGroups?.first?.position)
            #expect(destination != start && allowed(destination))
        }
        let isolated = GridPoint(x: house.x + 100, y: house.y + 100)
        w.coops[0].foragingGroups = [.init(animalIDs: [bird], position: isolated)]
        let engine = GameEngine(world: w)
        engine.moveForagingGroup(0)
        #expect(engine.world.coops[0].foragingGroups?.first?.position == isolated)
    }

    @Test func movementDrawsOneGroupRegardlessOfItsSize() throws {
        var w = World(seed: 55)
        let e = GameEngine(world: w)
        let house = w.houses[0].position
        let start = try #require((-3...3).flatMap { x in
            (-3...3).map { y in GridPoint(x: house.x + x, y: house.y + y) }
        }.first { point in
            !e.blockedCells.contains(point) &&
                [(-1, 0), (0, -1), (0, 1), (1, 0)].contains { offset in
                    let neighbor = GridPoint(x: point.x + offset.0, y: point.y + offset.1)
                    return !e.blockedCells.contains(neighbor) &&
                        abs(neighbor.x - house.x) <= Balance.chickenForageRadius &&
                        abs(neighbor.y - house.y) <= Balance.chickenForageRadius
                }
        })
        let birds = w.coops[0].animals.map(\.id)
        w.coops[0].foragingGroups = [
            .init(animalIDs: [birds[0]], position: start),
            .init(animalIDs: Array(birds[1...3]), position: start)
        ]
        var selected = Set<Int>()
        for seed in 0..<40 {
            var run = w
            run.seed = UInt64(seed)
            let engine = GameEngine(world: run)
            var stream = engine.animalRNG(run.coops[0].buildingID, 12)
            let expected = Int.random(in: 0..<2, using: &stream)
            selected.insert(expected)
            engine.moveForagingGroup(0)
            let groups = try #require(engine.world.coops[0].foragingGroups)
            #expect(groups[expected].position != start)
            #expect(groups[1 - expected].position == start)
        }
        #expect(selected == Set([0, 1]))
    }

    @Test func decidedAnimalRouteWeightDoesNotChangeSpeed() throws {
        #expect(Balance.animalHouseSideWeight == 0.5) // D-474
        let engine = GameEngine(seed: 4)
        let home = engine.world.houses[0].position
        for prefersHouses in [true, false] {
            let path = try #require(engine.animalRoute(
                GridPoint(x: home.x + 3, y: home.y + 3), home, prefersHouses: prefersHouses
            ))
            #expect(abs(path.minutes - path.distance * Balance.walkingMinutesPerHouseWidth) < 1e-9)
        }
    }
}
