import Testing
@testable import GameCore

struct TemporaryCastleCarriageProbe {
    @Test func carriageCrossesBridgeStraightAndKeepsTripDuration() throws {
        let engine = GameEngine(seed: 42)
        let castle = engine.world.main.position
        let approach = (0...3).map { GridPoint(x: castle.x, y: castle.y + $0) }
        let destinations = engine.world.houses.map(\.position) + engine.world.buildings.map(\.position)
        var checked = 0
        for destination in destinations {
            if let outward = engine.carriageJourney(from: castle, to: destination,
                                                     formerTravelMinutes: 100, purpose: .workplace) {
                checked += 1
                #expect(Array(outward.points.prefix(4)) == approach)
                #expect(abs(try #require(outward.stepMinutes).reduce(0, +) - 100) < 0.0001)
            }
            if let back = engine.carriageJourney(from: destination, to: castle,
                                                  formerTravelMinutes: 100, purpose: .home) {
                checked += 1
                #expect(Array(back.points.suffix(4)) == Array(approach.reversed()))
                #expect(abs(try #require(back.stepMinutes).reduce(0, +) - 100) < 0.0001)
            }
        }
        #expect(checked > 0)
        engine.world.roads.removeAll { $0 == approach[2] }
        #expect(engine.carriageJourney(from: castle, to: destinations[0],
                                      formerTravelMinutes: 100, purpose: .workplace) == nil)
        #expect(engine.carriageJourney(from: destinations[0], to: castle,
                                      formerTravelMinutes: 100, purpose: .home) == nil)
    }
}
