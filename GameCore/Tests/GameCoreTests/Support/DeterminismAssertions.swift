import Foundation
import Testing
@testable import GameCore

/// Sorted-key JSON makes byte comparison stable regardless of dictionary order.
func sortedJSON<T: Encodable>(_ value: T) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return try encoder.encode(value)
}

func encodedWorld(_ world: World) throws -> Data {
    try sortedJSON(world)
}

func encodedSnapshot(_ snapshot: WorldSnapshot) throws -> Data {
    try sortedJSON(snapshot)
}

func roundTrippedWorld(_ world: World) throws -> World {
    try JSONDecoder().decode(World.self, from: encodedWorld(world))
}

/// Asserts that an encode/decode/encode cycle preserves both the persisted world
/// and the snapshot the UI reads from it.
func expectWorldRoundTripPreservesState(
    _ world: World,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    let worldBytes = try encodedWorld(world)
    let snapshotBytes = try encodedSnapshot(GameEngine(world: world).snapshot)
    let restored = try roundTrippedWorld(world)
    #expect(try encodedWorld(restored) == worldBytes,
            "world bytes changed after JSON round trip", sourceLocation: sourceLocation)
    #expect(try encodedSnapshot(GameEngine(world: restored).snapshot) == snapshotBytes,
            "snapshot bytes changed after JSON round trip", sourceLocation: sourceLocation)
}

/// Asserts that the same seed and the same elapsed time produce identical
/// worlds, snapshots and RNG state.
func expectSameSeedRunsMatch(
    seed: UInt64,
    minutes: Int = 0,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    let first = GameEngine(seed: seed)
    let second = GameEngine(seed: seed)
    if minutes > 0 {
        first.advance(minutes: minutes)
        second.advance(minutes: minutes)
    }
    #expect(try encodedWorld(first.world) == encodedWorld(second.world),
            "same-seed world bytes differ", sourceLocation: sourceLocation)
    #expect(try encodedSnapshot(first.snapshot) == encodedSnapshot(second.snapshot),
            "same-seed snapshot bytes differ", sourceLocation: sourceLocation)
    #expect(first.world.rng == second.world.rng,
            "same-seed RNG differs", sourceLocation: sourceLocation)
}

/// Runs a preview/action on an isolated engine copy and asserts the source world
/// remains byte-identical. Use this for read-only preview characterization.
func expectPreviewDoesNotMutateWorld<T>(
    _ engine: GameEngine,
    _ body: (GameEngine) -> T,
    sourceLocation: SourceLocation = #_sourceLocation
) throws -> T {
    let before = try encodedWorld(engine.world)
    let result = body(engine)
    #expect(try encodedWorld(engine.world) == before,
            "preview mutated the source world", sourceLocation: sourceLocation)
    return result
}
