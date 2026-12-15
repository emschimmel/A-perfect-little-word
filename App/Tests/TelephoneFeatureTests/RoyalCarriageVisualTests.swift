import SceneKit
import Testing
import GameCore
@testable import APerfectLittleWorld

struct RoyalCarriageVisualTests {
    @Test
    func carriageHasTwoHorsesFourWheelsAndASeatedGuard() throws {
        let carriage = RoyalCarriageVisual.make()
        #expect(carriage.name == "royalCarriage")
        #expect(carriage.childNodes.filter { $0.name == "carriageWheel" }.count == 4)
        #expect(carriage.childNodes.filter { $0.name == "carriageShaft" }.count == 2)
        #expect(carriage.childNodes.filter { $0.name == "carriageRein" }.count == 2)
        let horses = carriage.childNodes.filter { $0.name == "carriageHorse" }
        #expect(horses.count == 2)
        let left = try #require(horses.first { $0.position.x < 0 })
        let right = try #require(horses.first { $0.position.x > 0 })
        #expect(left.position.z == right.position.z)
        for horse in horses {
            #expect(horse.childNodes.filter { $0.name == "horseLeg" }.count == 4)
            #expect(horse.childNode(withName: "horseHarness", recursively: false) != nil)
        }
        let guardNode = try #require(carriage.childNode(withName: "carriageGuard", recursively: false))
        #expect(guardNode.childNode(withName: "guardLegs", recursively: false) != nil)
        #expect(carriage.childNode(withName: "driverSeat", recursively: false) != nil)
        #expect(carriage.childNode(withName: "carriageCabin", recursively: false) != nil)
    }

    /// Regression: on the first edge of an outbound leg the engine still
    /// reports the castle anchor as the carriage position. The carriage is
    /// already driving (its route is present), so the map must show it.
    @Test @MainActor
    func carriageIsDrawnOnTheMapDuringItsFirstEdgeFromTheCastle() throws {
        var snapshot = MockWorldSnapshot.make()
        let castle = snapshot.castle.position
        let road = try #require(snapshot.roads.first { $0 != castle })
        snapshot.castle.carriagePosition = castle
        snapshot.castle.carriageRoute = [castle, road]
        snapshot.castle.carriageRouteProgress = 0.4
        snapshot.castle.carriageRouteStepMinutes = [1.4]
        #expect(RoyalCarriageVisual.mapPosition(for: snapshot.castle) == castle)
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let carriage = try #require(root.childNode(withName: "carriage", recursively: false))
        #expect(carriage.childNode(withName: "carriageDirection", recursively: false) != nil)

        // Parked at home without a route: courtyard only, not on the map.
        snapshot.castle.carriageRoute = nil
        snapshot.castle.carriageRouteProgress = nil
        snapshot.castle.carriageRouteStepMinutes = nil
        #expect(RoyalCarriageVisual.mapPosition(for: snapshot.castle) == nil)
        #expect(SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
            .childNode(withName: "carriage", recursively: false) == nil)

        // A one-point route is not a drive.
        snapshot.castle.carriageRoute = [castle]
        #expect(RoyalCarriageVisual.mapPosition(for: snapshot.castle) == nil)

        // Parked at a visited building: shown at that road cell.
        snapshot.castle.carriagePosition = road
        snapshot.castle.carriageRoute = nil
        #expect(RoyalCarriageVisual.mapPosition(for: snapshot.castle) == road)
    }
}
