import Testing
@testable import GameCore

struct TemporaryCastleCarriageProbe {
    @Test func inspectInitialAndFinalCarriageBridgeSegments() {
        let engine = GameEngine(seed: 42)
        let castle = engine.world.main.position
        let destinations = engine.world.houses.map(\.position) + engine.world.buildings.map(\.position)
        for destination in destinations {
            if let outward = engine.carriageJourney(from: castle, to: destination,
                                                     formerTravelMinutes: 100, purpose: .workplace) {
                print("OUT \(destination) \(Array(outward.points.prefix(4)))")
            }
            if let back = engine.carriageJourney(from: destination, to: castle,
                                                  formerTravelMinutes: 100, purpose: .home) {
                print("BACK \(destination) \(Array(back.points.suffix(4)))")
            }
        }
    }
}
