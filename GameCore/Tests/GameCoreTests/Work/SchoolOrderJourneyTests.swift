import Testing
@testable import GameCore

@Suite struct SchoolOrderJourneyTests {
    private func travellingTeacher() throws -> GameEngine {
        let engine = GameEngine(seed: 42)
        let school = try #require(engine.world.buildings.first { $0.type == .school })
        let start = GridPoint(x: school.position.x + 3, y: school.position.y)
        let first = GridPoint(x: school.position.x + 2, y: school.position.y)
        let second = GridPoint(x: school.position.x + 1, y: school.position.y)
        engine.world.minute = 600
        engine.world.people[0].position = start
        engine.world.people[0].journey = .init(
            purpose: .workplace, points: [start, first, second, school.position],
            stepMinutes: [0.25, 0.5, 2])
        engine.world.people[0].job = .init(
            kind: .teacher, buildingID: school.id, skill: 10,
            divineSchool: .init(issuedDay: engine.world.day, firstSchoolDay: engine.world.day + 1))
        for i in engine.world.people.indices.dropFirst() {
            engine.world.people[i].job = nil
        }
        return engine
    }

    @Test func schoolJourneyCrossesEdgesAndSurvivesReload() throws {
        let engine = try travellingTeacher()
        let school = try #require(engine.world.buildings.first { $0.type == .school })
        engine.advanceDivineSchoolOrders()
        #expect(engine.world.people[0].position == GridPoint(x: school.position.x + 1, y: school.position.y))
        #expect(engine.world.people[0].journey?.next == 3)
        #expect(engine.world.people[0].journey?.remainingOnEdge == 1.75)
        let restored = GameEngine(world: try roundTrippedWorld(engine.world))
        for _ in 0..<2 {
            engine.advanceDivineSchoolOrders()
            restored.advanceDivineSchoolOrders()
            #expect(try encodedWorld(engine.world) == encodedWorld(restored.world))
        }
        #expect(engine.world.people[0].journey == nil)
        #expect(engine.world.people[0].position == school.position)
        #expect(engine.world.people[0].job?.divineSchool != nil)
    }

    @Test func schoolJourneyDoesNotMoveWhenBlockedOrReturningHome() throws {
        let engine = try travellingTeacher()
        engine.world.people[0].slipDelayUntil = engine.world.minute + 1
        let delayed = try encodedWorld(engine.world)
        engine.advanceDivineSchoolOrders()
        #expect(try encodedWorld(engine.world) == delayed)

        engine.world.people[0].slipDelayUntil = nil
        engine.world.people[0].journey?.purpose = .home
        let returning = try encodedWorld(engine.world)
        engine.advanceDivineSchoolOrders()
        #expect(try encodedWorld(engine.world) == returning)
    }
}
