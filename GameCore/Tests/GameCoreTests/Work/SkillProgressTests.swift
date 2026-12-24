import Foundation
import Testing
@testable import GameCore

@Suite struct SkillProgressTests {
    @Test func visitorGatheringProjectsLevelAndSurvivesSave() throws {
        var world = World(seed: 42)
        world.minute = 100
        let tree = try #require(world.gatherables.first { $0.kind == .tree })
        let engine = GameEngine(world: world)
        let initial = engine.snapshot.visitorSkills
        #expect(initial.map(\.skill) == VisitorSkillProgress.skills)
        #expect(initial.allSatisfy { $0.level == 1 && $0.currentXP == 0 && $0.nextLevelXP == 100 })

        try engine.beginVisitorGathering(objectID: tree.id, expectedKind: .tree).get()
        #expect(engine.updateVisitorGathering(remainingMilliseconds: 0))
        #expect(try engine.visitorGather(objectID: tree.id, expectedKind: .tree).get().count == 10)
        let progress = try #require(engine.snapshot.visitorSkills.first { $0.skill == .woodGathering })
        #expect(progress.level == 1)
        #expect(progress.currentXP == 90)
        #expect(progress.nextLevelXP == 100)
        #expect(engine.snapshot.visitorSkills.filter { $0.skill != .woodGathering } ==
                initial.filter { $0.skill != .woodGathering })

        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.visitorSkills == engine.snapshot.visitorSkills)
    }

    @Test func visitorCarryAndCapAreProjected() throws {
        var progress = VisitorSkillProgress()
        let carriedAward = progress.award(skill: .ironWorking, items: 35, xpPerItem: 1)
        #expect(carriedAward)
        let carried = try #require(progress.views.first { $0.skill == .ironWorking })
        #expect(carried.level == 3)
        #expect(carried.currentXP == 105)
        #expect(carried.nextLevelXP == 120)
        let cappedAward = progress.award(skill: .ironWorking, items: 100_000, xpPerItem: 1)
        #expect(cappedAward)
        let capped = try #require(progress.views.first { $0.skill == .ironWorking })
        #expect(capped.level == 40)
        #expect(capped.currentXP == 0)
        #expect(capped.nextLevelXP == nil)
    }

    @Test func residentProgressProjectsFractionalXPAndMigratesSchoolRemainder() throws {
        var world = World(seed: 42)
        world.people[0].skills = [
            .init(skill: .teaching, level: 40),
            .init(skill: .woodGathering, level: 2),
            .init(skill: .woodWorking, level: 0)
        ]
        world.people[0].schoolProgress = [.init(skill: .woodGathering, progress: 10)]
        world.people[0].skillExperience = [.init(skill: .woodWorking, xp: 2.5)]
        world.skillProgressVersion = nil
        let engine = GameEngine(world: world)
        let workerID = world.people[0].id
        func views() throws -> [SkillProgressView] {
            try #require(engine.snapshot.workers.first { $0.id == workerID }).skillProgress
        }
        let initial = try views()
        #expect(initial.map(\.skill) == [.woodWorking, .woodGathering, .teaching])
        #expect(initial.map(\.level) == [0, 2, 40])
        #expect(initial.map(\.currentXP) == [22.5, 27.5, 0])
        #expect(initial.map(\.nextLevelXP) == [90, 110, nil])
        #expect(engine.world.people[0].schoolProgress.count == 1)

        engine.awardResidentXP(0, skill: .woodGathering, amount: 83.75)
        let updated = try #require(views().first { $0.skill == .woodGathering })
        #expect(updated.level == 3)
        #expect(updated.currentXP == 1.25)
        #expect(updated.nextLevelXP == 120)
        #expect(engine.world.people[0].schoolProgress.isEmpty)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.workers.first { $0.id == workerID }?.skillProgress == (try views()))
    }

    @Test func oldSnapshotFallsBackButCurrentSnapshotRequiresProgress() throws {
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(MockWorldSnapshot.make())) as? [String: Any])
        var workers = try #require(json["workers"] as? [[String: Any]])
        for index in workers.indices { workers[index].removeValue(forKey: "skillProgress") }
        json["workers"] = workers
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        }
        json["schemaVersion"] = 39
        let old = try JSONDecoder().decode(WorldSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        for worker in old.workers {
            #expect(worker.skillProgress == SkillProgressView.legacyViews(worker.skills))
            #expect(worker.skillProgress.allSatisfy { $0.currentXP == 0 })
        }
    }
}
