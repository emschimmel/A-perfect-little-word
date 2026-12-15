import Foundation
import Testing
@testable import GameCore

@Suite struct QueenCourtTests {
    @Test func scheduledRoomsAndMealBoundaries() {
        let engine = GameEngine(seed: 812)
        func check(_ minute: Int, room: CastleRoom, activity: String) {
            engine.world.minute = minute
            engine.advanceQueenCourt()
            #expect(engine.snapshot.castle.queenRoom == room)
            #expect(engine.snapshot.castle.queenActivityText == activity)
        }
        check(419, room: .bedroom, activity: "Sleeping")
        check(420, room: .diningHall, activity: "Eating")
        check(449, room: .diningHall, activity: "Eating")
        check(1080, room: .diningHall, activity: "Eating")
        check(1109, room: .diningHall, activity: "Eating")
        check(1320, room: .bedroom, activity: "Sleeping")
        check(1439, room: .bedroom, activity: "Sleeping")
    }

    @Test func roomIntervalsAndSaveResumeAreDeterministic() throws {
        let engine = GameEngine(seed: 42)
        engine.world.minute = 450
        engine.advanceQueenCourt()
        let first = try #require(engine.world.queenCourt)
        let next = try #require(first.nextChange)
        #expect((510...570).contains(next))
        engine.world.minute = next - 1
        engine.advanceQueenCourt()
        #expect(engine.world.queenCourt?.room == first.room)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        engine.world.minute = next
        restored.world.minute = next
        engine.advanceQueenCourt()
        restored.advanceQueenCourt()
        #expect(engine.world.queenCourt?.room != first.room)
        #expect(engine.world.queenCourt?.room == restored.world.queenCourt?.room)
        #expect(engine.world.queenCourt?.nextChange == restored.world.queenCourt?.nextChange)
        let nextChange = try #require(engine.world.queenCourt?.nextChange)
        #expect((next + 60...next + 120).contains(nextChange))
    }

    @Test func travelSuspendsRoomTimerUntilReturn() throws {
        let engine = GameEngine(seed: 42)
        engine.world.minute = 500
        engine.advanceQueenCourt()
        engine.world.queenMarketTrip = .init(day: 1, phase: .outbound, marketID: nil,
                                             position: engine.world.main.position)
        engine.advanceQueenCourt()
        #expect(engine.world.queenCourt?.nextChange == nil)
        engine.world.minute = 600
        engine.world.queenMarketTrip?.phase = .done
        engine.advanceQueenCourt()
        let next = try #require(engine.world.queenCourt?.nextChange)
        #expect((660...720).contains(next))
    }

    @Test func bridgeTimerResetsAndSurvivesReload() throws {
        let engine = GameEngine(seed: 42)
        engine.world.minute = 500
        engine.triggerCastleBridge()
        #expect(engine.snapshot.castle.bridge == .opening)
        #expect(engine.snapshot.castle.bridgeMinutesLeft == 0)
        engine.triggerCastleBridge()
        #expect(engine.world.castleBridge.changedAt == 500)
        let openingCopy = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, openingCopy] {
            game.world.minute = 501
            game.advanceCastleBridge()
            #expect(game.snapshot.castle.bridge == .open)
            #expect(game.snapshot.castle.bridgeMinutesLeft == 60)
        }
        engine.world.minute = 531
        #expect(engine.snapshot.castle.bridgeMinutesLeft == 30)
        engine.triggerCastleBridge()
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.castle.bridgeMinutesLeft == 60)
        restored.world.minute = 590
        restored.advanceCastleBridge()
        #expect(restored.snapshot.castle.bridge == .open)
        restored.world.minute = 591
        restored.advanceCastleBridge()
        #expect(restored.snapshot.castle.bridge == .closing)
        restored.triggerCastleBridge()
        #expect(restored.snapshot.castle.bridge == .opening)
        #expect(restored.snapshot.castle.bridgeMinutesLeft == 0)
        restored.world.minute = 592
        restored.advanceCastleBridge()
        #expect(restored.snapshot.castle.bridge == .open)
        #expect(restored.snapshot.castle.bridgeMinutesLeft == 60)
        restored.world.minute = 652
        restored.advanceCastleBridge()
        #expect(restored.snapshot.castle.bridge == .closing)
        restored.world.minute = 653
        restored.advanceCastleBridge()
        #expect(restored.snapshot.castle.bridge == .closed)
    }

    @Test func manualBridgeOpeningUsesExistingTimerAndPersists() throws {
        let engine = GameEngine(seed: 42)
        engine.world.minute = 500
        #expect(engine.openCastleBridge())
        #expect(engine.snapshot.castle.bridge == .opening)
        #expect(!engine.openCastleBridge())
        let loaded = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(loaded.snapshot.castle.bridge == .opening)
        loaded.world.minute = 501
        loaded.advanceCastleBridge()
        #expect(loaded.snapshot.castle.bridge == .open)
        #expect(loaded.snapshot.castle.bridgeMinutesLeft == 60)
        #expect(!loaded.openCastleBridge())
        #expect(loaded.snapshot.castle.bridgeMinutesLeft == 60)
        loaded.world.minute = 561
        loaded.advanceCastleBridge()
        #expect(loaded.snapshot.castle.bridge == .closing)
        #expect(!loaded.openCastleBridge())
        loaded.world.minute = 562
        loaded.advanceCastleBridge()
        #expect(loaded.snapshot.castle.bridge == .closed)
        #expect(loaded.openCastleBridge())
    }

    @Test func manualBridgeOpeningRejectsTerminalAndFailedGames() {
        let engine = GameEngine(seed: 42)
        engine.world.gameOver = true
        #expect(!engine.openCastleBridge())
        #expect(engine.snapshot.castle.bridge == .closed)
        engine.world.gameOver = false
        engine.world.simulationError = "test failure"
        #expect(!engine.openCastleBridge())
        #expect(engine.snapshot.castle.bridge == .closed)
    }

    @Test func queenWaitsAtBridgeUntilOpen() throws {
        let engine = GameEngine(seed: 42)
        let home = engine.world.main.position
        let next = GridPoint(x: home.x, y: home.y + 1)
        engine.world.minute = 700
        engine.world.queenMarketTrip = .init(day: 1, phase: .returning, marketID: nil,
                                             position: next, journey: .init(purpose: .home, points: [next, home]))
        engine.advanceQueenMarketTravel()
        #expect(engine.snapshot.castle.bridge == .opening)
        #expect(engine.world.queenMarketTrip?.position == next)
        #expect(engine.world.queenMarketTrip?.phase == .returning)
        #expect(engine.snapshot.castle.queenRoute == [next])
        engine.advanceQueenMarketTravel()
        #expect(engine.world.queenMarketTrip?.position == next)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for game in [engine, restored] {
            game.world.minute += 1
            game.advanceCastleBridge()
            game.advanceQueenMarketTravel()
            #expect(game.snapshot.castle.bridge == .open)
            for _ in 0..<20 where game.world.queenMarketTrip?.phase != .done {
                game.world.minute += 1
                game.advanceCastleBridge()
                game.advanceQueenMarketTravel()
            }
            #expect(game.world.queenMarketTrip?.phase == .done)
            #expect(game.world.queenMarketTrip?.position == home)
        }
    }

    @Test func queenReturnsBeforeDinnerWhenBridgeMustOpen() {
        let engine = GameEngine(seed: 42)
        let home = engine.world.main.position
        let next = GridPoint(x: home.x, y: home.y + 1)
        engine.world.minute = Balance.dinnerMinute - 2
        engine.world.queenMarketTrip = .init(day: 1, phase: .returning, marketID: nil,
                                             position: next, journey: .init(purpose: .home, points: [next, home],
                                                                                         walkingMinutesPerHouseWidth: nil)) // pre-D-595 leg
        engine.advanceQueenMarketTravel()
        engine.advance(minutes: 2)
        #expect(engine.world.queenMarketTrip?.phase == .done)
        #expect(engine.world.queenMarketTrip?.position == home)
        #expect(engine.snapshot.castle.queenRoom == .diningHall)
    }

    @Test func roomScheduleRunsAcrossDayAndEvening() {
        var world = World(seed: 812)
        for i in world.houses.indices { world.houses[i].food = 1_000 }
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.queenBreakfastMinute)
        #expect(engine.snapshot.castle.queenRoom == .diningHall)
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        #expect(engine.snapshot.castle.queenRoom == .diningHall)
        engine.advance(minutes: Balance.queenBedtimeMinute - engine.world.minute)
        #expect(engine.snapshot.castle.queenRoom == .bedroom)
    }

    @Test func jesterPerformanceRestSleepAndMood() throws {
        let engine = GameEngine(seed: 812)
        func tick(_ minute: Int) {
            engine.world.minute = minute
            engine.advanceQueenCourt()
            engine.advanceJester()
        }
        tick(419)
        #expect(engine.snapshot.castle.jester?.room == .staffQuarters)
        #expect(engine.snapshot.castle.jester?.animation == nil)
        for minute in 420...434 { tick(minute) }
        #expect(engine.snapshot.castle.jester?.room == .diningHall)
        #expect(engine.snapshot.castle.jester?.animation != nil)
        #expect(engine.world.jesterState?.goodMood == false)
        tick(435)
        #expect(engine.snapshot.castle.jester?.animation == nil)
        #expect(engine.snapshot.castle.jester?.room == .staffQuarters)
        #expect(engine.world.jesterState?.goodMood == true)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.castle.jester == engine.snapshot.castle.jester)
        tick(465)
        restored.world.minute = 465
        restored.advanceQueenCourt()
        restored.advanceJester()
        #expect(engine.snapshot.castle.jester == restored.snapshot.castle.jester)
        #expect(engine.world.jesterState?.goodMood == false)
        tick(1320)
        #expect(engine.snapshot.castle.jester?.room == .staffQuarters)
        #expect(engine.snapshot.castle.jester?.animation == nil)
    }

    @Test func interruptedPerformanceDoesNotImproveMood() {
        let engine = GameEngine(seed: 812)
        for minute in 420...435 {
            engine.world.minute = minute
            if minute == 427 {
                engine.world.queenMarketTrip = .init(day: 1, phase: .outbound, marketID: nil,
                                                     position: engine.world.main.position)
            }
            if minute == 430 { engine.world.queenMarketTrip?.phase = .done }
            engine.advanceQueenCourt()
            engine.advanceJester()
        }
        #expect(engine.world.jesterState?.goodMood == false)
    }

    @Test func absentQueenAndMidPerformanceReload() throws {
        let engine = GameEngine(seed: 812)
        engine.world.queenMarketTrip = .init(day: 1, phase: .outbound, marketID: nil,
                                             position: engine.world.main.position)
        for minute in 420...427 {
            engine.world.minute = minute
            engine.advanceQueenCourt()
            engine.advanceJester()
        }
        #expect([CastleRoom.kitchen, .staffQuarters, .dungeon].contains(engine.snapshot.castle.jester!.room))
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        for minute in 428...435 {
            for game in [engine, restored] {
                game.world.minute = minute
                game.advanceQueenCourt()
                game.advanceJester()
            }
        }
        #expect(engine.world.jesterState?.goodMood == false)
        #expect(restored.world.jesterState?.goodMood == false)
        #expect(engine.snapshot.castle.jester == restored.snapshot.castle.jester)
    }

    @Test func goodMoodUsesSavedRandomnessAndExpiresAtNextPerformance() throws {
        let engine = GameEngine(seed: 812)
        engine.world.minute = 435
        engine.world.strictness = .extremelyStrict
        engine.world.jesterState = .init(day: engine.world.day, cycle: 0, room: .diningHall,
                                          animation: .juggling, attended: true, goodMood: true)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        var milder = 0
        for _ in 0..<10_000 {
            let result = engine.queenDecisionStrictness()
            #expect(result == restored.queenDecisionStrictness())
            #expect(result == .veryStrict || result == .extremelyStrict)
            if result == .veryStrict { milder += 1 }
        }
        #expect((400...600).contains(milder))
        #expect(engine.world.strictness == .extremelyStrict)
        engine.world.minute = 465
        for _ in 0..<100 { #expect(engine.queenDecisionStrictness() == .extremelyStrict) }
        engine.world.minute = 435
        engine.world.strictness = .friendly
        for _ in 0..<100 { #expect(engine.queenDecisionStrictness() == .friendly) }
    }
}
