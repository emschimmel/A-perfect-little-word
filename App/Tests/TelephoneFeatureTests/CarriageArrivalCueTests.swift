import GameCore
import Testing
@testable import APerfectLittleWorld

struct CarriageArrivalCueTests {
    @Test
    func cueOccursOnlyWhenReturningCarriageReachesCastle() throws {
        var previous = MockWorldSnapshot.make()
        var current = previous
        let castlePosition = previous.castle.position
        var roadPosition = castlePosition
        roadPosition.x += 1

        previous.castle.carriagePosition = roadPosition
        previous.castle.carriageRoute = [roadPosition, castlePosition]
        current.castle.carriagePosition = castlePosition
        current.castle.carriageRoute = nil

        #expect(CarriageArrivalCue.occurred(from: previous.castle, to: current.castle))
    }

    @Test
    func cueDoesNotOccurForDepartureOrStationaryCarriage() throws {
        var previous = MockWorldSnapshot.make()
        var current = previous
        let castlePosition = previous.castle.position
        var roadPosition = castlePosition
        roadPosition.x += 1

        current.castle.carriagePosition = roadPosition
        current.castle.carriageRoute = [castlePosition, roadPosition]
        #expect(!CarriageArrivalCue.occurred(from: previous.castle, to: current.castle))

        previous = current
        current.castle.carriagePosition = roadPosition
        current.castle.carriageRoute = nil
        #expect(!CarriageArrivalCue.occurred(from: previous.castle, to: current.castle))
    }
}
