import Foundation
import Testing
@testable import GameCore

@Suite struct QueenMoodWorkTests {
    private func mood(_ world: inout World) {
        world.minute = 435
        world.jesterState = .init(day: world.day, cycle: 0, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
    }

    private func jobWorld() -> World {
        var world = World(seed: 77)
        world.firstMarketEligibleDay = nil
        // Model a pre-market legacy world to isolate work-choice scoring.
        world.buildings.removeAll { $0.type == .market }
        world.firstMarketBuilt = false
        world.houses[0].food = 100
        world.houses[0].wood = 30
        world.queenWood = 10
        world.queenIron = 5
        world.queenStone = 5
        world.buildings.append(.init(id: world.nextID, name: "Farm", type: .farmPlants, position: GridPoint(x: 4, y: 1), level: 12))
        world.nextID += 1
        world.buildings.append(.init(id: world.nextID, name: "Workshop", type: .woodWorker, position: GridPoint(x: 5, y: 1)))
        world.nextID += 1
        world.people[0].skills = [.init(skill: .woodWorking, level: 12), .init(skill: .stoneGathering, level: 20)]
        world.strictness = .lessEasy
        mood(&world)
        return world
    }

    @Test func moodChangesRealWorkChoiceWithoutChangingSettingAndSurvivesReload() throws {
        let world = jobWorld()
        let seed = try #require((0..<2_000).lazy.map(UInt64.init).first { seed in
            let engine = GameEngine(world: world)
            engine.world.rng = SplitMix64(seed: seed)
            engine.assignJobs()
            return engine.world.people[0].job?.kind == .stone
        })
        let engine = GameEngine(world: world)
        engine.world.rng = SplitMix64(seed: seed)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let unamused = GameEngine(world: engine.world)
        unamused.world.jesterState?.goodMood = false
        for game in [engine, restored, unamused] { game.assignJobs() }
        #expect(engine.world.people[0].job?.kind == .stone)
        #expect(unamused.world.people[0].job?.kind == .craftWood)
        #expect(restored.world.people[0].job?.kind == engine.world.people[0].job?.kind)
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.strictness == .lessEasy)
        #expect(engine.world.riskEffect(for: engine.world.houses[0]) == world.riskEffect(for: world.houses[0]))
    }

    @Test func priorEveningMoodAffectsMorningAssignmentAcrossReload() throws {
        var world = jobWorld()
        world.day = 2
        world.minute = Balance.breakfastMinute - 1
        world.jesterState = .init(day: 1, cycle: 19, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
        let seed = try #require((0..<2_000).lazy.map(UInt64.init).first { seed in
            let engine = GameEngine(world: world)
            engine.world.rng = SplitMix64(seed: seed)
            engine.advance(minutes: 1)
            return engine.world.people[0].job?.kind == .stone
        })
        let engine = GameEngine(world: world)
        engine.world.rng = SplitMix64(seed: seed)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let unamused = GameEngine(world: engine.world)
        unamused.world.jesterState?.goodMood = false
        for game in [engine, restored, unamused] { game.advance(minutes: 1) }
        #expect(engine.world.people[0].job?.kind == .stone)
        #expect(restored.world.people[0].job?.kind == .stone)
        #expect(unamused.world.people[0].job?.kind == .craftWood)
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.strictness == .lessEasy)
    }

    @Test func moodCanRelaxExtremeStudyChoiceButNotPreviousAcceleration() throws {
        var world = World(seed: 70)
        world.firstMarketEligibleDay = nil
        world.houses[0].level = 5
        world.houses[0].food = 100
        world.houses[1].food = 100
        let childID = world.nextID
        world.people.append(.init(id: childID, name: "Child", sex: .female, kind: .child,
                                  homeID: world.houses[0].id,
                                  skills: [.init(skill: .farming, level: 9), .init(skill: .hunting, level: 2)]))
        world.nextID += 1
        world.strictness = .extremelyStrict
        mood(&world)
        let seed = try #require((0..<2_000).lazy.map(UInt64.init).first { seed in
            let engine = GameEngine(world: world)
            engine.world.rng = SplitMix64(seed: seed)
            engine.assignJobs()
            return engine.world.people.first { $0.id == childID }?.job?.studySkill == .hunting
        })
        let engine = GameEngine(world: world)
        engine.world.rng = SplitMix64(seed: seed)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let unamused = GameEngine(world: engine.world)
        unamused.world.jesterState?.goodMood = false
        let accelerated = GameEngine(world: engine.world)
        accelerated.world.acceleratedChildIDs = [childID]
        for game in [engine, restored, unamused, accelerated] { game.assignJobs() }
        #expect(engine.world.people.first { $0.id == childID }?.job?.studySkill == .hunting)
        #expect(unamused.world.people.first { $0.id == childID }?.job?.studySkill == .farming)
        #expect(accelerated.world.people.first { $0.id == childID }?.job?.studySkill == .farming)
        #expect(restored.world.people.first { $0.id == childID }?.job?.studySkill == .hunting)
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.strictness == .extremelyStrict)
    }

    @Test func wageForecastDoesNotRollOrApplyMood() {
        var world = jobWorld()
        world.day = 1
        world.minute = 1439
        world.jesterState = .init(day: 1, cycle: 19, room: .diningHall,
                                  animation: .juggling, attended: true, goodMood: true)
        let amused = GameEngine(world: world)
        let unamused = GameEngine(world: world)
        unamused.world.jesterState?.goodMood = false
        let result = amused.forecastUnpaidWages(for: 2)
        #expect(result == unamused.forecastUnpaidWages(for: 2))
        #expect(amused.world.rng == unamused.world.rng)
        #expect(amused.world.strictness == .lessEasy)
    }

    @Test func expiredMoodDoesNotAffectAssignmentOrConsumeRandomness() {
        var world = jobWorld()
        world.minute = 465
        let expired = GameEngine(world: world)
        let unamused = GameEngine(world: world)
        unamused.world.jesterState?.goodMood = false
        expired.assignJobs()
        unamused.assignJobs()
        #expect(expired.world.people.map { $0.job?.kind } == unamused.world.people.map { $0.job?.kind })
        #expect(expired.world.rng == unamused.world.rng)
    }

    @Test func moodCanLiftEconomicRescueRejectionWithoutChangingRisk() throws {
        var world = World(seed: 70)
        world.strictness = .extremelyStrict
        world.generalRiskLevel = 6
        world.houses[0].food = 0
        for i in world.people.indices { world.people[i].skills = [] }
        mood(&world)
        let seed = try #require((0..<2_000).lazy.map(UInt64.init).first {
            var rng = SplitMix64(seed: $0)
            return rng.nextUnit() < 0.05
        })
        let engine = GameEngine(world: world)
        engine.world.rng = SplitMix64(seed: seed)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        let unamused = GameEngine(world: engine.world)
        unamused.world.jesterState?.goodMood = false
        #expect(engine.economicRescueDecision(for: engine.world.houses[0]))
        #expect(restored.economicRescueDecision(for: restored.world.houses[0]))
        #expect(!unamused.economicRescueDecision(for: unamused.world.houses[0]))
        #expect(engine.world.rng == restored.world.rng)
        #expect(engine.world.strictness == .extremelyStrict)
        #expect(engine.world.riskEffect(for: engine.world.houses[0]) == world.riskEffect(for: world.houses[0]))

        let forecast = GameEngine(world: world)
        forecast.world.rng = SplitMix64(seed: seed)
        let before = forecast.world.rng
        #expect(!forecast.economicRescueDecision(for: forecast.world.houses[0], forecast: true))
        #expect(forecast.world.rng == before)
    }
}
