import Foundation
import Testing
@testable import GameCore

/// Locks down the current sorted-key JSON, round-trip and same-seed behaviour
/// that the shared Support helpers must preserve.
@Suite struct DeterminismCharacterizationTests {
    /// Sorted keys make byte comparison stable across an encode/decode/encode cycle,
    /// for both the persisted world and the UI snapshot.
    @Test func sortedKeyEncodingAndRoundTripAreStable() throws {
        let world = try interruptedHomeWorld(kind: .wood)
        let worldBytes = try encodedWorld(world)
        let snapshotBytes = try encodedSnapshot(GameEngine(world: world).snapshot)
        let restored = try roundTrippedWorld(world)
        #expect(try encodedWorld(restored) == worldBytes, "world bytes changed after JSON round trip")
        #expect(try encodedSnapshot(GameEngine(world: restored).snapshot) == snapshotBytes,
                "snapshot bytes changed after JSON round trip")
        try expectWorldRoundTripPreservesState(world)
    }

    /// Same seed plus the same state produces identical worlds and snapshots,
    /// including after a mid-run save/reload.
    @Test func sameSeedAndStateProduceIdenticalWorldsAndSnapshots() throws {
        let seed: UInt64 = 42
        try expectSameSeedRunsMatch(seed: seed)
        try expectSameSeedRunsMatch(seed: seed, minutes: Balance.minutesPerDay * 3)

        let first = GameEngine(seed: seed)
        first.advance(minutes: Balance.minutesPerDay * 3)
        let restored = GameEngine(world: try roundTrippedWorld(first.world))
        #expect(try encodedSnapshot(restored.snapshot) == encodedSnapshot(first.snapshot),
                "reload changed the snapshot")
        first.advance(minutes: 300)
        restored.advance(minutes: 300)
        #expect(try encodedWorld(first.world) == encodedWorld(restored.world),
                "continuation worlds differ after reload")
        #expect(try encodedSnapshot(first.snapshot) == encodedSnapshot(restored.snapshot),
                "continuation snapshots differ after reload")
    }

    /// Current error precedence (unknown resident before invalid craft reservation)
    /// and atomicity of a rejected home order.
    @Test func visitorOrderErrorsKeepTheirCurrentOrderAndAreAtomic() throws {
        let world = try interruptedHomeWorld(kind: .craftWood)
        let engine = GameEngine(world: world)
        let before = try encodedWorld(engine.world)
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: -1) {
            #expect(error == .residentNotFound)
        } else {
            Issue.record("Expected an unknown resident error first")
        }
        if case .failure(let error) = engine.visitorSendResidentHome(residentID: world.people[0].id) {
            #expect(error == .invalidCraftReservation)
        } else {
            Issue.record("Expected an invalid craft reservation error second")
        }
        #expect(try encodedWorld(engine.world) == before, "a rejected order changed the world")
    }
}
