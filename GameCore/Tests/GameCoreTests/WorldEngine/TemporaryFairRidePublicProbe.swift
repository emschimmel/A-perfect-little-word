import Testing
import GameCore

@Suite struct TemporaryFairRidePublicProbe {
    @Test func publicTypedIdentities() throws {
        let engine = GameEngine(seed: 42)
        #expect(FairWalkAttraction.rollerCoaster.rawValue == "rollerCoaster")
        #expect(FairWalkAttraction.carousel.rawValue == "carousel")
        #expect(throws: FairWalkRideStartError.fairClosed) {
            try engine.recordLocalFairRideStart(.carousel).get()
        }
    }
}
