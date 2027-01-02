import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct WalkInteriorDoorTests {
    @Test
    func workplaceExitRequiresCrossingTheDoorOutwards() {
        #expect(WalkWorkplaceExitThreshold.crossed(
            from: SCNVector3(0, 1.58, 3.4), to: SCNVector3(0, 1.58, 3.6)))
        #expect(!WalkWorkplaceExitThreshold.crossed(
            from: SCNVector3(0, 1.58, 3.6), to: SCNVector3(0, 1.58, 3.4)))
        #expect(!WalkWorkplaceExitThreshold.crossed(
            from: SCNVector3(0.6, 1.58, 3.4), to: SCNVector3(0.6, 1.58, 3.6)))
    }

    @Test
    func walkingThroughHotelDoorSelectsOnlyTheCrossedDoor() {
        let towardFront = SCNVector3(0, 1.58, 3.4)
        let fromFront = SCNVector3(0, 1.58, 3.3)
        #expect(WalkHotelDoorThreshold.crossed(location: .lounge, floor: 1,
                                                from: fromFront, to: towardFront) == "exit")
        #expect(WalkHotelDoorThreshold.crossed(location: .room(1), floor: 1,
                                                from: fromFront, to: towardFront) == "hall")
        #expect(WalkHotelDoorThreshold.crossed(location: .lounge, floor: 1,
                                                from: towardFront, to: fromFront) == nil)
        #expect(WalkHotelDoorThreshold.crossed(location: .lounge, floor: 1,
                                                from: SCNVector3(0.7, 1.58, 3.3),
                                                to: SCNVector3(0.7, 1.58, 3.4)) == nil)
        #expect(WalkHotelDoorThreshold.crossed(location: .hall, floor: 2,
                                                from: SCNVector3(2.6, 1.58, -1.8),
                                                to: SCNVector3(2.6, 1.58, -2.0)) == "room:6")
        #expect(WalkHotelDoorThreshold.crossed(location: .hall, floor: 2,
                                                from: SCNVector3(1.3, 1.58, -1.8),
                                                to: SCNVector3(1.3, 1.58, -2.0)) == nil)
    }

    @Test
    func walkingIntoCastleDoorsAndStairsFollowsTheirLinks() throws {
        let snapshot = MockWorldSnapshot.make()
        let root = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .throneRoom,
                                         isWalkMode: true).build().rootNode
        let place = CastlePlace.room(.throneRoom)
        for target in [CastlePlace.room(.diningHall), .room(.treasury)] {
            let portal = try #require(root.childNode(withName: "select:\(target.key)", recursively: false))
            let start = portal.convertPosition(SCNVector3(0, 1.58, 2), to: root)
            let end = portal.convertPosition(SCNVector3(0, 1.58, 0.2), to: root)
            #expect(WalkCastlePortal.crossed(from: start, to: end, root: root, place: place,
                                            obstacles: []) == .place(target))
            #expect(WalkCastlePortal.crossed(from: end, to: start, root: root, place: place,
                                            obstacles: []) == nil)
            let side = portal.convertPosition(SCNVector3(1, 1.58, 0.2), to: root)
            let sideStart = portal.convertPosition(SCNVector3(1, 1.58, 2), to: root)
            #expect(WalkCastlePortal.crossed(from: sideStart, to: side, root: root, place: place,
                                            obstacles: []) == nil)
            let obstruction = WalkInteriorBounds(minX: end.x - 0.1, maxX: end.x + 0.1,
                                                  minZ: end.z - 0.1, maxZ: end.z + 0.1)
            #expect(WalkCastlePortal.crossed(from: start, to: end, root: root, place: place,
                                            obstacles: [obstruction]) == nil)
            let steps = portal.childNodes.filter {
                $0.name == "ascendingStairStep" || $0.name == "descendingStairStep"
            }
            let threshold = max(CGFloat(0.57), steps.map {
                CGFloat($0.position.z + $0.boundingBox.max.z) + 0.16
            }.max() ?? 0)
            let approach = portal.convertPosition(SCNVector3(0, 1.58, threshold + 0.01), to: root)
            let contact = portal.convertPosition(SCNVector3(0, 1.58, threshold - 0.01), to: root)
            let obstacles = WalkInteriorBounds.obstacles(in: root)
            #expect(!obstacles.contains { $0.contains(x: approach.x, z: approach.z, radius: 0.14) })
            #expect(WalkCastlePortal.crossed(from: approach, to: contact, root: root, place: place,
                                            obstacles: obstacles) == .place(target))
        }
    }

    @Test
    func walkingOutOfCastleCourtyardUsesGate() throws {
        let root = CastleInteriorBuilder(snapshot: MockWorldSnapshot.make(), style: .lowPoly,
                                         room: .throneRoom, showingCourtyard: true,
                                         isWalkMode: true).build().rootNode
        let gate = try #require(root.childNode(withName: "castleCourtyardExit", recursively: false))
        let start = gate.convertPosition(SCNVector3(0, 1.58, 1), to: root)
        let end = gate.convertPosition(SCNVector3(0, 1.58, 0.5), to: root)
        #expect(WalkCastlePortal.crossed(from: start, to: end, root: root, place: .courtyard,
                                        obstacles: []) == .outside)
        let approach = gate.convertPosition(SCNVector3(0, 1.58, 0.58), to: root)
        let contact = gate.convertPosition(SCNVector3(0, 1.58, 0.56), to: root)
        let obstacles = WalkInteriorBounds.obstacles(in: root)
        #expect(!obstacles.contains { $0.contains(x: approach.x, z: approach.z, radius: 0.14) })
        #expect(WalkCastlePortal.crossed(from: approach, to: contact, root: root, place: .courtyard,
                                        obstacles: obstacles) == .outside)
    }
}
