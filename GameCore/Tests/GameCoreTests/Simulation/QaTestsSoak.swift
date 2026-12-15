import Foundation
import Testing
@testable import GameCore

@Suite struct QaTestsSoak {
    private let seeds: [UInt64] = [1, 12, 42, 1337]

    private func snapshotData(_ snapshot: WorldSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(snapshot)
    }

    private func checkInvariants(_ engine: GameEngine, seed: UInt64, day: Int) {
        let world = engine.world
        let snapshot = engine.snapshot
        #expect(world.failure == nil, "seed=\(seed), day=\(day), failure=\(world.failure ?? "none")")
        #expect(snapshot.resourceTotals.allSatisfy { $0.amount >= 0 }, "seed=\(seed), day=\(day): negative resource total")
        #expect(snapshot.houses.allSatisfy { house in
            house.householdBudget >= 0 && house.inventory.allSatisfy { $0.amount >= 0 } && house.residentIDs.count <= house.capacity
        }, "seed=\(seed), day=\(day): invalid household inventory, budget, or occupancy")
        #expect(world.queenWood >= 0 && world.queenIron >= 0 && world.queenStone >= 0 && world.queenBricks >= 0,
                "seed=\(seed), day=\(day): negative main-building resources")
        #expect(world.people.allSatisfy { person in
            person.carriedAmount >= 0 && person.carriedBricks >= 0 && person.skills.allSatisfy { (0...Balance.maximumWorkSkill).contains($0.level) }
        }, "seed=\(seed), day=\(day): invalid carried resources or skill level")
        #expect(world.coops.allSatisfy { $0.animals.filter { $0.kind == .rooster }.count <= 1 },
                "seed=\(seed), day=\(day): coop has multiple roosters")
        let structures = [world.main.position] + world.houses.map(\.position) + world.buildings.map(\.position)
        #expect(Set(structures).count == structures.count, "seed=\(seed), day=\(day): overlapping structures")
    }

    @Test func starterAndThirtyDaySoaksAreSeededAndValid() throws {
        for seed in seeds {
            let starter = GameEngine(seed: seed)
            let sameSeedStarter = GameEngine(seed: seed)
            #expect(try snapshotData(starter.snapshot) == snapshotData(sameSeedStarter.snapshot), "starter differs for seed=\(seed)")

            let first = GameEngine(seed: seed)
            let second = GameEngine(seed: seed)
            for day in 1...30 {
                first.advance(minutes: Balance.minutesPerDay)
                second.advance(minutes: Balance.minutesPerDay)
                checkInvariants(first, seed: seed, day: day)
                checkInvariants(second, seed: seed, day: day)
                #expect(try snapshotData(first.snapshot) == snapshotData(second.snapshot),
                        "same-seed snapshots differ for seed=\(seed), day=\(day)")
            }
            #expect(first.snapshot.day == 31 && second.snapshot.day == 31)
            let alive = first.snapshot.workers.filter { !$0.isDead }.count
            print("QA-SOAK seed=\(seed) days=30 alive=\(alive) population=\(first.snapshot.workers.count) houses=\(first.snapshot.houses.count) food=\(first.snapshot.houses.map { $0.inventory.first?.amount ?? 0 })")
        }
    }

    @Test func midJourneyWorldSaveRestoresExactContinuation() throws {
        for seed in seeds {
            let uninterrupted = GameEngine(seed: seed)
            uninterrupted.advance(minutes: Balance.departureMinute + 1)
            #expect(uninterrupted.world.people.contains { $0.journey != nil }, "expected an in-progress journey for seed=\(seed)")

            let bytes = try JSONEncoder().encode(uninterrupted.world)
            let restoredWorld = try JSONDecoder().decode(World.self, from: bytes)
            let restored = GameEngine(world: restoredWorld)
            #expect(try snapshotData(uninterrupted.snapshot) == snapshotData(restored.snapshot), "mid-journey snapshot mismatch for seed=\(seed)")

            uninterrupted.advance(minutes: 600)
            restored.advance(minutes: 600)
            #expect(try snapshotData(uninterrupted.snapshot) == snapshotData(restored.snapshot), "continuation mismatch for seed=\(seed)")
            #expect(uninterrupted.world.rng == restored.world.rng, "RNG mismatch after restore for seed=\(seed)")
        }
    }
}
