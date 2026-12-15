import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct CastleStableTests {
    @Test
    func courtyardNavigationIsBidirectionalAndDoesNotChangeEngineRooms() {
        let throne = CastlePlace.room(.throneRoom)
        let kitchen = CastlePlace.room(.kitchen)
        let dining = CastlePlace.room(.diningHall)
        let staff = CastlePlace.room(.staffQuarters)
        let dungeon = CastlePlace.room(.dungeon)
        #expect(CastleRooms.links(throne).contains { $0.target == .courtyard && !$0.stair })
        #expect(CastleRooms.links(throne).contains { $0.target == dining && !$0.stair })
        #expect(!CastleRooms.links(throne).contains { [.room(.kitchen), staff, dungeon].contains($0.target) })
        #expect(CastleRooms.links(.courtyard).map(\.target).contains(kitchen))
        #expect(CastleRooms.links(.courtyard).map(\.target).contains(.stable))
        #expect(CastleRooms.links(.courtyard).map(\.target).contains(staff))
        #expect(CastleRooms.links(.courtyard).map(\.target).contains(dungeon))
        #expect(CastleRooms.links(.stable).first?.target == .courtyard)
        #expect(CastlePlace(key: "stable") == .stable)
        #expect(CastlePlace(key: "courtyard") == .courtyard)
        #expect(CastlePlace(key: "kitchen") == kitchen)
        #expect(CastlePlace(key: "unknown") == nil)
        #expect(CastleRoom.allCases.count == 8)
        for place in [CastlePlace.courtyard, .stable] + CastleRoom.allCases.map(CastlePlace.room) {
            for link in CastleRooms.links(place) {
                #expect(CastleRooms.links(link.target).contains { $0.target == place })
            }
        }
    }

    @Test
    func stableHasFixturesAndSnapshotOccupantsInEveryStyle() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.queenRoom = .kitchen
        snapshot.castle.queenPosition = nil
        snapshot.castle.queenTargetBuildingID = nil
        snapshot.castle.jester?.room = .kitchen
        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: style, room: .kitchen,
                                              showingStable: true).build()
            let root = scene.rootNode
            for index in 0..<3 {
                let stall = try #require(root.childNode(withName: "stableStall:\(index)", recursively: false))
                #expect(stall.childNode(withName: "stableHay:\(index)", recursively: false) != nil)
                #expect(stall.childNode(withName: "stableWater:\(index)", recursively: false) != nil)
                #expect(stall.childNode(withName: "stableSaddle:\(index)", recursively: false) != nil)
                #expect(stall.childNodes.filter { $0.name?.hasPrefix("stableFloorHay:\(index):") == true }.count == 5)
                let wall = try #require(stall.childNode(withName: "stableStallWall", recursively: false))
                #expect(abs(((wall.geometry as? SCNBox)?.length ?? 0) - 5.25) < 0.001)
            }
            #expect(root.childNodes.filter { $0.name == "stableLamp" }.count == 4)
            #expect(root.childNodes.filter { $0.name?.hasPrefix("stableStall:") == true }.count == 3)
            #expect(root.childNode(withName: "stablePitchfork", recursively: false) != nil)
            #expect(root.childNode(withName: "stableTackRack", recursively: false) != nil)
            #expect(root.childNode(withName: "select:courtyard", recursively: false) != nil)
            #expect(root.childNode(withName: "queen", recursively: true) == nil)
            #expect(root.childNode(withName: "jester", recursively: true) == nil)
            #expect(root.childNode(withName: "staff:horseGroom", recursively: false) != nil)
        }
    }

    @MainActor @Test
    func walkViewBuildsAndReturnsWithoutMovingSimulation() throws {
        let snapshot = MockWorldSnapshot.make()
        let view = WalkCastleInteriorSceneView()
        view.apply(snapshot: snapshot, style: .lowPoly, room: .kitchen, showingStable: true,
                   roomTitle: "Stable", commandVersion: 0, command: .forward,
                   jumpVersion: 0, fieldOfView: 60, inputEnabled: true)
        #expect(view.scene?.rootNode.childNode(withName: "stableStall:0", recursively: false) != nil)
        let camera = try #require(view.pointOfView)
        #expect(abs(camera.position.z - 2.45) < 0.001)
        view.apply(snapshot: snapshot, style: .lowPoly, room: .kitchen, showingStable: false,
                   roomTitle: "Kitchen", commandVersion: 0, command: .forward,
                   jumpVersion: 0, fieldOfView: 60, inputEnabled: true)
        #expect(view.scene?.rootNode.childNode(withName: "select:courtyard", recursively: false) != nil)
        #expect(view.scene?.rootNode.childNode(withName: "stableStall:0", recursively: false) == nil)
        view.apply(snapshot: snapshot, style: .lowPoly, room: .throneRoom, showingCourtyard: true,
                   roomTitle: "Courtyard", commandVersion: 0, command: .forward,
                   jumpVersion: 0, fieldOfView: 60, inputEnabled: true)
        #expect(view.scene?.rootNode.childNode(withName: "select:stable", recursively: false) != nil)
    }

    @Test
    func walkDoorMeshesAreReachableFromTheAisle() throws {
        let snapshot = MockWorldSnapshot.make()
        for place in [CastlePlace.room(.kitchen), .stable, .courtyard] {
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .kitchen,
                                              showingStable: place == .stable,
                                              showingCourtyard: place == .courtyard).build()
            let root = scene.rootNode
            let renderer = SCNRenderer(device: nil, options: nil)
            renderer.scene = scene
            renderer.pointOfView = root.childNode(withName: "mapCamera", recursively: false)
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            let expected = place == .courtyard ? "select:stable" : "select:courtyard"
            let door = try #require(root.childNode(withName: expected, recursively: false))
            let from = door.convertPosition(SCNVector3(0, 1, 1.5), to: root)
            let to = door.convertPosition(SCNVector3(0, 1, 0.05), to: root)
            let hit = try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
            var node: SCNNode? = hit.node
            var found = false
            while let current = node {
                if current === door { found = true; break }
                node = current.parent
            }
            #expect(found)
        }
    }

    @Test @MainActor
    func carriageAppearsAtItsSnapshotLocationOnly() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.carriagePosition = snapshot.buildings[0].position
        snapshot.castle.carriageRoute = [snapshot.castle.position, snapshot.buildings[0].position]
        let map = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        #expect(map.childNode(withName: "carriage", recursively: false) != nil)
        #expect(map.childNode(withName: "queen", recursively: false) == nil)
        #expect(map.childNode(withName: "carriage", recursively: false)?
            .childNode(withName: "select:__queen__", recursively: false) != nil)

        let away = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .throneRoom,
                                         showingCourtyard: true).build().rootNode
        #expect(away.childNode(withName: "courtyardCarriage", recursively: false) == nil)

        snapshot.castle.carriagePosition = snapshot.castle.position
        snapshot.castle.carriageRoute = nil
        let home = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .throneRoom,
                                         showingCourtyard: true).build().rootNode
        #expect(home.childNode(withName: "courtyardCarriage", recursively: false) != nil)
        #expect(SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
            .childNode(withName: "carriage", recursively: false) == nil)
    }
}
