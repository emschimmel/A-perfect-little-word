import Foundation
import Testing
@testable import GameCore

@Suite struct ResidentWorkInstructionTests {
    private func fixture() -> World {
        var world = World(seed: 42)
        world.minute = 600
        world.people[0].skills = [.init(skill: .woodGathering, level: 10)]
        world.people[0].job = nil
        world.people[0].journey = nil
        world.people[0].position = nil
        world.people[0].knownObjects = world.gatherables.filter { $0.kind == .tree }.map(\.id)
        for i in world.people.indices.dropFirst() {
            world.people[i].job = nil
            world.people[i].journey = nil
            world.people[i].position = nil
        }
        return world
    }

    private func encoded(_ world: World) throws -> Data {
        try encodedWorld(world)
    }

    @Test func gatheringOrderRunsAndRestoresExactly() throws {
        let engine = GameEngine(world: fixture())
        let id = engine.world.people[0].id
        let homeID = try #require(engine.world.people[0].homeID)
        let before = try encoded(engine.world)
        let plan = try engine.visitorGatheringWorkPreview(residentID: id, task: .wood).get()
        #expect(try encoded(engine.world) == before)
        #expect(try engine.visitorGatheringWork(residentID: id, task: .wood).get() == plan)
        #expect(engine.snapshot.workers.first { $0.id == id }?.activity == .gatheringWood)
        let replay = GameEngine(world: try roundTrippedWorld(engine.world))
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        replay.advance(minutes: Balance.dinnerMinute - replay.world.minute)
        #expect(engine.world.houses.first { $0.id == homeID }!.wood > 0)
        #expect(try encoded(engine.world) == encoded(replay.world))
    }

    @Test func gatheringAndCraftPreviewPreserveResidentValidationOrder() throws {
        let world = fixture()
        let residentID = world.people[0].id
        let engine = GameEngine(world: world)

        func check(_ expected: ResidentGatheringInstructionError, id: ID) throws {
            let before = try encoded(engine.world)
            #expect(engine.visitorGatheringWorkPreview(residentID: id, task: .wood) == .failure(expected))
            if case .failure(let error) = engine.visitorCraftInstructionPreview(residentID: id, task: .wood) {
                #expect(error == expected)
            } else {
                Issue.record("Craft preview should reject invalid resident state.")
            }
            #expect(try encoded(engine.world) == before)
        }

        engine.world.gameOver = true
        engine.world.simulationError = "fixture"
        try check(.gameOver, id: -1)
        engine.world.gameOver = false
        try check(.simulationFailed, id: -1)
        engine.world.simulationError = nil
        try check(.residentNotFound, id: -1)
        engine.world.people[0].isDead = true
        engine.world.people[0].pregnancyDueDay = engine.world.day + 1
        engine.world.people[0].homeID = nil
        try check(.residentDead, id: residentID)
        engine.world.people[0].isDead = false
        try check(.ineligible, id: residentID)
        engine.world.people[0].pregnancyDueDay = nil
        try check(.householdNotFound, id: residentID)
    }

    @Test func residentWorkInstructionOptionsAndDirectIssuePreserveValidationOrder() throws {
        let world = fixture()
        let residentID = world.people[0].id
        let engine = GameEngine(world: world)
        let option = try #require(engine.residentWorkInstructionOptions(residentID: residentID).get().first)

        func assertNoMutation<T>(_ body: (GameEngine) -> T) throws -> T {
            try expectPreviewDoesNotMutateWorld(engine, body)
        }

        engine.world.gameOver = true
        engine.world.simulationError = "fixture"
        let gameOverOptions = try assertNoMutation { $0.residentWorkInstructionOptions(residentID: -1) }
        #expect(gameOverOptions == .failure(.gameOver))
        engine.world.gameOver = false

        let failedOptions = try assertNoMutation { $0.residentWorkInstructionOptions(residentID: -1) }
        #expect(failedOptions == .failure(.simulationFailed))
        engine.world.simulationError = nil

        let missingOptions = try assertNoMutation { $0.residentWorkInstructionOptions(residentID: -1) }
        #expect(missingOptions == .failure(.residentNotFound))
        let missingIssue = try assertNoMutation { $0.issueResidentWorkInstruction(residentID: -1, option: option) }
        #expect(missingIssue == .failure(.residentNotFound))

        engine.world.people[0].isDead = true
        engine.world.people[0].pregnancyDueDay = engine.world.day + 1
        engine.world.people[0].homeID = nil
        let deadOptions = try assertNoMutation { $0.residentWorkInstructionOptions(residentID: residentID) }
        #expect(deadOptions == .failure(.residentDead))
        // issueResidentWorkInstruction checks pregnancy before resident/death/household.
        let pregnantIssue = try assertNoMutation { $0.issueResidentWorkInstruction(residentID: residentID, option: option) }
        #expect(pregnantIssue == .failure(.unsupportedTask))

        engine.world.people[0].pregnancyDueDay = nil
        let deadIssue = try assertNoMutation { $0.issueResidentWorkInstruction(residentID: residentID, option: option) }
        #expect(deadIssue == .failure(.residentDead))

        engine.world.people[0].isDead = false
        engine.world.people[0].pregnancyDueDay = engine.world.day + 1
        let pregnantOptions = try assertNoMutation { $0.residentWorkInstructionOptions(residentID: residentID) }
        #expect(pregnantOptions == .success([]))

        engine.world.people[0].pregnancyDueDay = nil

        engine.world.people[0].pregnancyDueDay = nil
        let homelessOptions = try assertNoMutation { $0.residentWorkInstructionOptions(residentID: residentID) }
        #expect(homelessOptions == .failure(.householdNotFound))
        let homelessIssue = try assertNoMutation { $0.issueResidentWorkInstruction(residentID: residentID, option: option) }
        #expect(homelessIssue == .failure(.householdNotFound))
    }

    @Test func divineGatheringResolvesCompetingResidentsInIDOrder() throws {
        var world = fixture()
        let tree = try #require(world.gatherables.first { $0.kind == .tree })
        world.gatherables.removeAll { $0.kind == .tree && $0.id != tree.id }
        world.people.swapAt(0, 1)
        let firstID = min(world.people[0].id, world.people[1].id)
        for index in 0...1 {
            world.people[index].position = tree.position
            world.people[index].job = .init(
                kind: .wood, buildingID: nil, skill: 10,
                divineGathering: .init(cutoff: 700))
        }
        let engine = GameEngine(world: world)
        engine.advanceDivineGatheringMinute()
        let first = try #require(engine.world.people.first { $0.id == firstID })
        let second = try #require(engine.world.people.first { $0.id != firstID && $0.job?.kind == .wood })
        #expect(first.collectedToday == 1)
        #expect(second.collectedToday == 0)
        #expect(second.job?.finished == true)
        #expect(second.divineSleeping == true)
    }

    @Test(arguments: [false, true])
    func divineGatheringAtCutoffUsesOnlyAvailableLateUnit(lateUnit: Bool) throws {
        var world = fixture()
        let tree = try #require(world.gatherables.first { $0.kind == .tree })
        world.gatherables.removeAll { $0.kind == .tree && $0.id != tree.id }
        world.people[0].position = tree.position
        world.people[0].job = .init(
            kind: .wood, buildingID: nil, skill: 10,
            divineGathering: .init(cutoff: 600, lateArrivalUnitAvailable: lateUnit))
        let engine = GameEngine(world: world)
        engine.advanceDivineGatheringMinute()
        #expect(engine.world.people[0].collectedToday == (lateUnit ? 1 : 0))
        #expect(engine.world.gatherables.contains { $0.id == tree.id } == !lateUnit)
        #expect(engine.world.people[0].job?.finished == true)
        #expect(engine.world.people[0].job?.divineGathering == nil)
    }

    @Test(arguments: [false, true])
    func divineCraftFinishesUnitAtCutoffOrMaterialShortage(shortage: Bool) throws {
        var world = fixture()
        let houseIndex = try #require(world.houses.firstIndex { $0.id == world.people[0].homeID })
        let location = world.houses[houseIndex].position
        let workplaceID = world.nextID
        world.nextID += 1
        world.buildings.append(.init(id: workplaceID, name: "Workshop",
                                     type: .woodWorker, position: location))
        world.houses[houseIndex].wood = 0
        world.people[0].position = location
        world.people[0].job = .init(
            kind: .craftWood, buildingID: workplaceID, skill: 10, output: 10,
            reservedCraftInput: 1,
            divineCraft: .init(cutoff: shortage ? 601 : 600, minutesRemaining: 1))
        let engine = GameEngine(world: world)
        engine.advanceDivineCraftMinute()
        #expect(engine.world.failure == nil)
        #expect(engine.world.people[0].job?.finished == true)
        #expect(engine.world.people[0].job?.divineCraft == nil)
        #expect(engine.world.people[0].job?.reservedCraftInput == nil)
        #expect(engine.world.people[0].divineSleeping == (shortage ? true : nil))
    }

    @Test(arguments: [false, true])
    func divineWorkJourneyRetainsPartialEdgeProgressAcrossReload(crafting: Bool) throws {
        var world = fixture()
        let house = try #require(world.houses.first { $0.id == world.people[0].homeID })
        let start = house.position
        let end = GridPoint(x: start.x + 1, y: start.y)
        world.people[0].position = start
        world.people[0].journey = .init(purpose: .workplace, points: [start, end], remainingOnEdge: 3)
        if crafting {
            world.people[0].job = .init(kind: .craftWood, buildingID: nil, skill: 10,
                                        divineCraft: .init(cutoff: 700))
        } else {
            world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 10,
                                        divineGathering: .init(cutoff: 700))
        }
        let engine = GameEngine(world: world)
        if crafting { engine.advanceDivineCraftMinute() } else { engine.advanceDivineGatheringMinute() }
        #expect(engine.world.people[0].position == start)
        #expect(engine.world.people[0].journey?.next == 1)
        #expect(engine.world.people[0].journey?.remainingOnEdge == 2)
        let reloaded = GameEngine(world: try roundTrippedWorld(engine.world))
        if crafting {
            engine.advanceDivineCraftMinute()
            reloaded.advanceDivineCraftMinute()
        } else {
            engine.advanceDivineGatheringMinute()
            reloaded.advanceDivineGatheringMinute()
        }
        #expect(engine.world.people[0].journey?.remainingOnEdge == 1)
        #expect(try encoded(engine.world) == encoded(reloaded.world))
    }

    @Test func lateGatheringOrderIsSavedAndAppliedAfterNextMorningAutonomy() throws {
        var late = fixture()
        late.minute = Balance.dinnerMinute + 1
        let residentID = late.people[0].id
        let originalJob = late.people[0].job
        let engine = GameEngine(world: late)
        let before = try encoded(engine.world)
        let preview = try engine.visitorGatheringWorkPreview(residentID: residentID, task: .wood).get()
        #expect(preview.deferredUntilTomorrow)
        #expect(try encoded(engine.world) == before)

        let queued = try engine.visitorGatheringWork(residentID: residentID, task: .wood).get()
        #expect(queued.deferredUntilTomorrow)
        #expect(engine.world.people[0].visitorDeferredWork == .wood)
        #expect(engine.world.people[0].job?.kind == originalJob?.kind)

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: encoded(engine.world)))
        let minutesUntilNextWorkStart = Balance.minutesPerDay - restored.world.minute + Balance.workStartMinute
        restored.advance(minutes: minutesUntilNextWorkStart)

        #expect(restored.world.minute == Balance.workStartMinute)
        #expect(restored.world.people[0].visitorDeferredWork == nil)
        #expect(restored.world.people[0].job?.kind == .wood)
        #expect(restored.world.people[0].journey != nil)
    }

    @Test func deferredOrderReturnsAutonomousCraftReservation() throws {
        var world = fixture()
        world.minute = Balance.workStartMinute
        let residentID = world.people[0].id
        let homeIndex = try #require(world.houses.firstIndex { $0.id == world.people[0].homeID })
        world.houses[homeIndex].wood = 0
        world.houses[homeIndex].nails = 0
        world.people[0].job = .init(kind: .craftWood, buildingID: nil, skill: 10,
                                    reservedCraftInput: 10, reservedNails: 4)
        world.people[0].visitorDeferredWork = .wood
        let engine = GameEngine(world: world)

        engine.applyDeferredResidentWorkOrders()

        #expect(engine.world.people.first { $0.id == residentID }?.job?.kind == .wood)
        #expect(engine.world.houses[homeIndex].wood == 10)
        #expect(engine.world.houses[homeIndex].nails == 4)
    }

    @Test func deferredOrderFallsBackToTheMorningAutonomousChoiceWhenNoRouteExists() throws {
        var world = fixture()
        world.minute = Balance.dinnerMinute + 1
        let residentID = world.people[0].id
        world.people[0].visitorDeferredWork = .wood
        world.roads = []
        world.gatherables = world.gatherables.map { item in
            var item = item
            item.position = GridPoint(x: 100 + Int(item.id), y: 100)
            return item
        }
        world.people[0].knownObjects = world.gatherables.filter { $0.kind == .tree }.map(\.id)
        var nextMorning = world
        nextMorning.minute = Balance.workStartMinute
        let engine = GameEngine(world: nextMorning)
        engine.assignJobs()
        let autonomousKind = engine.world.people[0].job?.kind
        engine.applyDeferredResidentWorkOrders()

        #expect(engine.world.people.first { $0.id == residentID }?.visitorDeferredWork == nil)
        #expect(engine.world.people.first { $0.id == residentID }?.job?.kind == autonomousKind)
    }

    @Test func interruptedCraftReturnsInputsAndNailsWithoutOutput() throws {
        var world = fixture()
        let h = try #require(world.houses.firstIndex { $0.id == world.people[0].homeID })
        world.people[0].job = .init(kind: .craftWood, buildingID: nil, skill: 25,
                                    output: 12, reservedCraftInput: 10, reservedNails: 12)
        let initialWood = world.houses[h].wood
        let initialNails = world.houses[h].nails
        let engine = GameEngine(world: world)
        let plan = try engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood).get()
        #expect(plan.returnedRawInput == 10)
        #expect(plan.returnedNails == 12)
        #expect(engine.world.houses[h].wood == initialWood + 10)
        #expect(engine.world.houses[h].nails == initialNails + 12)
        #expect(engine.world.people[0].job?.kind == .wood)
        #expect(engine.world.people[0].productionToday?.isEmpty == true)
    }

    @Test func interruptedCraftJourneyReversesAtExactEdgeProgress() throws {
        var world = fixture()
        let house = try #require(world.houses.first { $0.id == world.people[0].homeID })
        let start = house.position
        let next = GridPoint(x: start.x + 1, y: start.y)
        world.people[0].position = start
        var oldJourney = World.Journey(purpose: .workplace, points: [start, next])
        oldJourney.remainingOnEdge = world.journeyStepMinutes(oldJourney, at: 0) / 2
        let remaining = oldJourney.remainingOnEdge
        world.people[0].journey = oldJourney
        world.people[0].job = .init(kind: .craftIron, buildingID: nil, skill: 1, reservedCraftInput: 10)
        let engine = GameEngine(world: world)
        let duration = try #require(engine.world.routeTimes(engine.world.people[0].journey).steps.first)
        _ = try engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood).get()
        let journey = try #require(engine.world.people[0].journey)
        #expect(Array(journey.points.prefix(2)) == [next, start])
        #expect(abs(journey.remainingOnEdge - (duration - remaining)) < 0.00001)
        #expect(engine.world.houses.first { $0.id == house.id }?.iron == house.iron + 10)
        let restored = GameEngine(world: try roundTrippedWorld(engine.world))
        engine.advance(minutes: 50)
        restored.advance(minutes: 50)
        #expect(try encoded(engine.world) == encoded(restored.world))
    }

    @Test(arguments: [
        World.Journey.Purpose.workplace, .exploration, .target
    ])
    func gatheringBeforeFirstCollectionCanBeRedirectedMidJourney(
        purpose: World.Journey.Purpose
    ) throws {
        var world = fixture()
        let house = try #require(world.houses.first { $0.id == world.people[0].homeID })
        let ironOffice = try #require(world.buildings.first { $0.type == .ironGathererOffice })
        let oldTarget = try #require(world.gatherables.first { $0.kind == .iron })
        let start = house.position
        let next = GridPoint(x: start.x + 1, y: start.y)
        world.people[0].position = start
        world.people[0].job = .init(kind: .iron, buildingID: ironOffice.id, skill: 10)
        var oldJourney = World.Journey(purpose: purpose, points: [start, next], targetID: oldTarget.id)
        oldJourney.remainingOnEdge = world.journeyStepMinutes(oldJourney, at: 0) / 2
        let remaining = oldJourney.remainingOnEdge
        world.people[0].journey = oldJourney
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        let duration = try #require(engine.world.routeTimes(engine.world.people[0].journey).steps.first)
        let preview = try engine.visitorGatheringWorkPreview(residentID: world.people[0].id, task: .wood).get()
        #expect(try encoded(engine.world) == before)
        #expect(try engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood).get() == preview)
        let journey = try #require(engine.world.people[0].journey)
        #expect(journey.purpose == .workplace)
        #expect(journey.targetID == nil)
        #expect(Array(journey.points.prefix(2)) == [next, start])
        #expect(abs(journey.remainingOnEdge - (duration - remaining)) < 0.00001)
        #expect(engine.world.people[0].job?.kind == .wood)
        #expect(engine.world.gatherables.contains { $0.id == oldTarget.id })

        let restored = GameEngine(world: try roundTrippedWorld(engine.world))
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        restored.advance(minutes: Balance.dinnerMinute - restored.world.minute)
        #expect(engine.world.houses.first { $0.id == house.id }!.wood > house.wood)
        #expect(engine.world.gatherables.contains { $0.id == oldTarget.id })
        #expect(try encoded(engine.world) == encoded(restored.world))
    }

    @Test func gatheringWithEarnedOutputIsStillRejectedAtomically() throws {
        var world = fixture()
        world.people[0].job = .init(kind: .iron, buildingID: nil, skill: 10)
        world.people[0].collectedToday = 1
        world.people[0].collectedKind = .iron
        world.people[0].workedToday = true
        world.people[0].carriedResource = .iron
        world.people[0].carriedAmount = 10
        world.people[0].productionToday = [.init(resource: .iron, amount: 10)]
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGatheringWorkPreview(residentID: world.people[0].id, task: .wood) == .failure(.unsupportedInterruption))
        #expect(engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.unsupportedInterruption))
        #expect(try encoded(engine.world) == before)
    }

    @Test func sameResourceGatheringInterruptionPreservesEarnedOutput() throws {
        var world = fixture()
        let remainingTree = try #require(world.gatherables.first { $0.kind == .tree })
        world.gatherables.removeAll { $0.kind == .tree && $0.id != remainingTree.id }
        world.people[0].knownObjects = [remainingTree.id]
        let houseIndex = try #require(world.houses.firstIndex { $0.id == world.people[0].homeID })
        let originalWood = world.houses[houseIndex].wood
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 10)
        world.people[0].collectedToday = 1
        world.people[0].collectedKind = .tree
        world.people[0].workedToday = true
        world.people[0].carriedResource = .wood
        world.people[0].carriedAmount = Balance.gathererDailyYield / Balance.objectsPerWorkday
        world.people[0].productionToday = [.init(resource: .wood, amount: world.people[0].carriedAmount)]
        let engine = GameEngine(world: world)
        let id = world.people[0].id
        let before = try encoded(engine.world)
        let preview = try engine.visitorGatheringWorkPreview(residentID: id, task: .wood).get()
        #expect(try encoded(engine.world) == before)
        #expect(try engine.visitorGatheringWork(residentID: id, task: .wood).get() == preview)
        #expect(engine.world.people[0].collectedToday == 1)
        #expect(engine.world.people[0].carriedAmount == Balance.gathererDailyYield / Balance.objectsPerWorkday)
        #expect(engine.world.houses[houseIndex].wood == originalWood)

        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.houses[houseIndex].wood == originalWood + Balance.gathererDailyYield)
        #expect(engine.world.people[0].collectedToday == Balance.objectsPerWorkday)
        #expect(engine.world.people[0].productionToday?.first { $0.resource == .wood }?.amount ==
                Balance.gathererDailyYield)
    }

    @Test func gatheringAtWorkplaceCanKeepItsOwnCapacitySlot() throws {
        var world = fixture()
        let office = try #require(world.buildings.first { $0.type == .woodGathererOffice })
        world.people[0].position = office.position
        world.people[0].job = .init(kind: .wood, buildingID: office.id, skill: 10)
        let engine = GameEngine(world: world)
        let plan = try engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood).get()
        #expect(plan.workplaceID == office.id)
        #expect(engine.world.people[0].journey == nil)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.world.people[0].collectedToday == Balance.objectsPerWorkday)
    }

    @Test func redirectDoesNotSkipRequiredToolAllocation() throws {
        var world = fixture()
        world.people[0].job = .init(kind: .wood, buildingID: nil, skill: 10)
        world.people[0].skills = [.init(skill: .ironGathering, level: 10)]
        world.people[0].knownObjects = world.gatherables.filter { $0.kind == .iron }.map(\.id)
        world.people[0].toolAllocationDay = world.day
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGatheringWork(residentID: world.people[0].id, task: .iron) == .failure(.unsupportedInterruption))
        #expect(try encoded(engine.world) == before)
    }

    @Test func craftInterruptionDoesNotSkipExistingToolOrRefundOnFailure() throws {
        var world = fixture()
        let houseIndex = try #require(world.houses.firstIndex { $0.id == world.people[0].homeID })
        world.people[0].skills = [.init(skill: .ironGathering, level: 10)]
        world.people[0].knownObjects = world.gatherables.filter { $0.kind == .iron }.map(\.id)
        world.people[0].job = .init(kind: .craftWood, buildingID: nil, skill: 1,
                                    reservedCraftInput: Balance.craftingInputPerWorker)
        world.people[0].toolAllocationDay = world.day
        world.houses[houseIndex].tools.append(.pickaxe)
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGatheringWorkPreview(residentID: world.people[0].id, task: .iron) == .failure(.unsupportedInterruption))
        #expect(engine.visitorGatheringWork(residentID: world.people[0].id, task: .iron) == .failure(.unsupportedInterruption))
        #expect(try encoded(engine.world) == before)
    }

    @Test func redirectTooLateOrWithInvalidJourneyDoesNotInterrupt() throws {
        var world = fixture()
        let house = try #require(world.houses.first { $0.id == world.people[0].homeID })
        world.minute = Balance.dinnerMinute - 1
        world.people[0].job = .init(kind: .iron, buildingID: nil, skill: 10)
        world.people[0].position = house.position
        let late = GameEngine(world: world)
        let before = try encoded(late.world)
        #expect(late.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.routeUnavailable))
        #expect(try encoded(late.world) == before)

        world.minute = 600
        world.people[0].journey = .init(purpose: .target, points: [house.position])
        let invalid = GameEngine(world: world)
        let invalidBefore = try encoded(invalid.world)
        #expect(invalid.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.unsupportedInterruption))
        #expect(try encoded(invalid.world) == invalidBefore)
    }

    @Test func deadlineUsesWholeMinuteLegsWithoutMutatingOnFailure() throws {
        var world = fixture()
        let house = try #require(world.houses.first { $0.id == world.people[0].homeID })
        let office = try #require(world.buildings.first { $0.type == .woodGathererOffice })
        let probe = GameEngine(world: world)
        let outward = try #require(probe.route(house.position, office.position))
        let points = (-3...3).flatMap { y in
            (-3...3).map { x in GridPoint(x: house.position.x + x, y: house.position.y + y) }
        }.filter { !probe.blockedCells.contains($0) }
        var selected: (GridPoint, GridPoint, Int)?
        for first in points {
            for second in points where first != second {
                guard let a = probe.route(office.position, first),
                      let b = probe.route(first, second),
                      let c = probe.route(second, house.position),
                      let reverseA = probe.route(office.position, second),
                      let reverseB = probe.route(second, first),
                      let reverseC = probe.route(first, house.position) else { continue }
                func ticks(_ minutes: Double) -> Double { max(1, minutes.rounded(.up)) }
                let initial = outward.points.count > 1 ? ticks(outward.minutes) : 0
                let raw = min(outward.minutes + a.minutes + b.minutes + c.minutes,
                              outward.minutes + reverseA.minutes + reverseB.minutes + reverseC.minutes)
                let required = min(initial + ticks(a.minutes) + ticks(b.minutes) + ticks(c.minutes),
                                   initial + ticks(reverseA.minutes) + ticks(reverseB.minutes) + ticks(reverseC.minutes))
                if required > raw.rounded(.up) {
                    selected = (first, second, Int(raw.rounded(.up)))
                    break
                }
            }
            if selected != nil { break }
        }
        let pair = try #require(selected)
        world.gatherables.removeAll { $0.kind == .tree }
        world.gatherables.append(.init(id: world.nextID, kind: .tree, position: pair.0))
        world.gatherables.append(.init(id: world.nextID + 1, kind: .tree, position: pair.1))
        world.people[0].knownObjects = [world.nextID, world.nextID + 1]
        world.nextID += 2
        world.minute = Balance.dinnerMinute - pair.2
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGatheringWorkPreview(residentID: world.people[0].id, task: .wood) == .failure(.routeUnavailable))
        #expect(engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.routeUnavailable))
        #expect(try encoded(engine.world) == before)
    }

    @Test func validationAndUnsupportedInterruptionsAreAtomic() throws {
        var world = fixture()
        world.people[0].skills = []
        let engine = GameEngine(world: world)
        let before = try encoded(engine.world)
        #expect(engine.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.insufficientSkill))
        #expect(try encoded(engine.world) == before)
        world.people[0].skills = [.init(skill: .woodGathering, level: 10)]
        world.people[0].job = .init(kind: .market, buildingID: nil, skill: 1)
        let market = GameEngine(world: world)
        let marketBefore = try encoded(market.world)
        #expect(market.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.unsupportedInterruption))
        #expect(try encoded(market.world) == marketBefore)
    }

    @Test(arguments: [
        (ResidentGatheringInstruction.iron, Skill.ironGathering, WorkRules.ObjectKind.iron),
        (.stone, .stoneGathering, .stone),
        (.hunting, .hunting, .wildAnimal),
        (.plants, .farming, .plant)
    ])
    func otherGatheringTasksAreAssigned(
        task: ResidentGatheringInstruction, skill: Skill, object: WorkRules.ObjectKind
    ) throws {
        var world = fixture()
        world.people[0].skills = [.init(skill: skill, level: 10)]
        world.people[0].knownObjects = world.gatherables.filter { $0.kind == object }.map(\.id)
        let engine = GameEngine(world: world)
        let plan = try engine.visitorGatheringWork(residentID: world.people[0].id, task: task).get()
        #expect(plan.task == task)
        #expect(engine.world.people[0].job?.kind.skill == skill)
    }

    @Test func fullWorkplaceAndInvalidReservationAreAtomic() throws {
        var world = fixture()
        let office = try #require(world.buildings.first { $0.type == .woodGathererOffice })
        world.people[1].job = .init(kind: .wood, buildingID: office.id, skill: 1)
        let full = GameEngine(world: world)
        let before = try encoded(full.world)
        #expect(full.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.workplaceFull))
        #expect(try encoded(full.world) == before)

        world.people[1].job = nil
        world.people[0].job = .init(kind: .craftWood, buildingID: nil, skill: 25,
                                    reservedCraftInput: 10)
        let missingNails = GameEngine(world: world)
        let beforeMissing = try encoded(missingNails.world)
        #expect(missingNails.visitorGatheringWork(residentID: world.people[0].id, task: .wood) == .failure(.invalidReservation))
        #expect(try encoded(missingNails.world) == beforeMissing)
    }

    @Test func instructionDoesNotPersistAsNextDayOverride() throws {
        let engine = GameEngine(world: fixture())
        let id = engine.world.people[0].id
        _ = try engine.visitorGatheringWork(residentID: id, task: .wood).get()
        engine.world.people[0].skills = [.init(skill: .ironGathering, level: 10)]
        engine.advance(minutes: Balance.minutesPerDay - engine.world.minute + Balance.breakfastMinute)
        #expect(engine.world.day == 2)
        #expect(engine.world.people[0].job?.kind != .wood)
    }
}
