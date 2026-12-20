import Testing
@testable import GameCore

@Suite struct ChickenDecisionRegressionTests {
    @Test func broodyHensShareLowestBoxAndWaitingLayingTiesUseLowestHenID() throws {
        var world = World(seed: 812)
        world.minute = 500
        let coopIndex = 0
        let existingHens = world.coops[coopIndex].animals
            .filter { $0.kind == .hen }.sorted { $0.id < $1.id }
        #expect(existingHens.count == Balance.coopStarterHens)

        // Occupy all four boxes, then add a fifth broody hen. D-681 requires
        // her to share the lowest-numbered occupied box.
        for (box, hen) in existingHens.enumerated() {
            let henIndex = try #require(world.coops[coopIndex].animals.firstIndex { $0.id == hen.id })
            world.coops[coopIndex].animals[henIndex].broodyNestBox = box
            world.coops[coopIndex].animals[henIndex].layRollThroughDay = world.day + 1
            world.coops[coopIndex].eggs.append(.init(
                id: world.nextID, motherID: hen.id, broodyHenID: hen.id,
                hatchDay: world.day + Balance.broodDays
            ))
            world.nextID += 1
        }
        let sharingHenID = world.nextID
        world.nextID += 1
        world.coops[coopIndex].animals.append(.init(
            id: sharingHenID, name: "Nest sharer", kind: .hen,
            birthDay: world.day, birthMinute: world.minute,
            layRollThroughDay: world.day + 1
        ))
        world.coops[coopIndex].eggs.append(.init(
            id: world.nextID, motherID: existingHens[0].id,
            broodyHenID: sharingHenID, hatchDay: world.day + Balance.broodDays
        ))
        world.nextID += 1

        // Two additional hens wait for a nest at the same scheduled time.
        let waitingHenIDs = (0..<2).map { offset -> ID in
            let id = world.nextID
            world.nextID += 1
            world.coops[coopIndex].animals.append(.init(
                id: id, name: "Waiting \(offset)", kind: .hen,
                birthDay: world.day, birthMinute: world.minute,
                layRollThroughDay: world.day + 1
            ))
            return id
        }
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        world.coops[coopIndex].layingPlans = waitingHenIDs.map {
            .init(henID: $0, dueMinute: now + Balance.chickenNestVisitMinutes)
        }
        world.coops[coopIndex].insideLayingGroups = []
        world.coops[coopIndex].foragingGroups = []

        let engine = GameEngine(world: world)
        engine.advanceCoops()
        let coop = engine.world.coops[coopIndex]
        #expect(coop.animals.first { $0.id == sharingHenID }?.broodyNestBox == 0)
        #expect(coop.layingPlans?.allSatisfy { $0.visitStart == nil } == true)

        // Free the lowest box. The equal-time queue must start the lower-ID
        // waiting hen first, and the other hen must remain queued.
        let boxZeroBroodyIDs: Set<ID> = [existingHens[0].id, sharingHenID]
        engine.world.coops[coopIndex].eggs.removeAll { boxZeroBroodyIDs.contains($0.broodyHenID ?? -1) }
        engine.advanceCoops()
        let plans = try #require(engine.world.coops[coopIndex].layingPlans)
        #expect(plans.first { $0.henID == waitingHenIDs[0] }?.visitStart == now)
        #expect(plans.first { $0.henID == waitingHenIDs[1] }?.visitStart == nil)
    }

    @Test func sameDayCoopCollectionsOnlyScheduleFutureVisits() throws {
        var foundVisit = false
        for seed in UInt64(0)..<64 where !foundVisit {
            let engine = GameEngine(seed: seed)
            engine.world.minute = 500
            let coopID = try engine.addChickenCoop()
            let coop = try #require(engine.world.coops.first { $0.buildingID == coopID })
            #expect(coop.manuallyScheduledDay == engine.world.day)
            #expect(coop.collections.allSatisfy { $0.minute > engine.world.minute })
            foundVisit = !coop.collections.isEmpty
        }
        #expect(foundVisit)
    }
}
