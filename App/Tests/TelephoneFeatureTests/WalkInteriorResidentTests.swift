import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkInteriorResidentTests {
    private func hit(_ root: SCNNode, from: SCNVector3, to: SCNVector3) throws -> SCNHitTestResult {
        try #require(root.hitTestWithSegment(from: from, to: to, options: nil).first)
    }

    @MainActor @Test
    func actualInteriorMeshesResolveTheirSnapshotResidents() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.workers[0].insideBuildingID = 101
        let cases: [(ID, Bool, Bool, Int, Int64)] = [
            (1, true, false, 0, 3),
            (105, false, true, 0, 2),
            (101, false, false, 0, 1)
        ]
        // Put Mo in the first house; its bedroom/room is illustrative.
        snapshot.workers[2].insideBuildingID = 1
        snapshot.workers[2].activity = .idle
        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            for (buildingID, house, school, floor, residentID) in cases {
                let view = WalkBuildingSceneView()
                view.apply(snapshot: snapshot, buildingID: buildingID, isHouse: house, isSchool: school,
                           floor: floor, barn: false, style: style, fieldOfView: 60,
                           inputEnabled: true, language: .en, classroomTitle: { $0 },
                           commandVersion: 0, command: .forward, jumpVersion: 0)
                let root = try #require(view.scene?.rootNode)
                let person = try #require(root.childNodes.first {
                    $0.name?.hasPrefix("occupant:\(residentID)") == true
                })
                // Aim at the actual head from close by; the returned foremost
                // mesh (including a cartoon outline) must lead to the resident.
                let head = try #require(person.childNodes.first { $0.geometry is SCNSphere && $0.name == nil })
                let center = head.convertPosition(SCNVector3Zero, to: root)
                let from = SCNVector3(center.x, center.y, center.z + 0.4)
                let result = try hit(root, from: from, to: center)
                #expect(WalkInteriorResident.target(for: result, snapshot: snapshot, root: root,
                    visitorPosition: from, buildingID: buildingID, isHouse: house,
                    isSchool: school, floor: floor, barn: false) == residentID)
            }
        }
    }

    @MainActor @Test
    func firstHitReachAndCurrentSnapshotGateDispatch() throws {
        var snapshot = MockWorldSnapshot.make()
        let view = WalkBuildingSceneView()
        view.apply(snapshot: snapshot, buildingID: 1, isHouse: true, isSchool: false,
                   floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                   inputEnabled: true, language: .en, classroomTitle: { $0 },
                   commandVersion: 0, command: .forward, jumpVersion: 0)
        let root = try #require(view.scene?.rootNode)
        let camera = try #require(view.pointOfView)
        let from = camera.position
        let figure = SCNNode()
        figure.name = "occupant:1:idle"
        figure.position = SCNVector3(from.x, from.y, from.z + 0.8)
        let body = SCNNode(geometry: SCNBox(width: 0.2, height: 0.2, length: 0.2, chamferRadius: 0))
        figure.addChildNode(body)
        root.addChildNode(figure)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = view.scene
        renderer.pointOfView = camera
        func render() {
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        }
        render()
        let to = SCNVector3(from.x, from.y, from.z + 1)
        let result = try hit(root, from: from, to: to)
        var selected: [String] = []
        view.select = { selected.append($0) }
        #expect(view.selectResident(for: result, root: root))
        #expect(selected == ["occupant:1"])
        #expect(WalkInteriorResident.target(for: result, snapshot: snapshot, root: root,
            visitorPosition: SCNVector3(from.x, from.y, from.z + 3), buildingID: 1,
            isHouse: true, isSchool: false, floor: 0, barn: false) == nil)
        var moved = snapshot
        moved.workers[0].insideBuildingID = 101
        #expect(WalkInteriorResident.target(for: result, snapshot: moved, root: root,
            visitorPosition: from, buildingID: 1, isHouse: true,
            isSchool: false, floor: 0, barn: false) == nil)

        let blocker = SCNNode(geometry: SCNBox(width: 0.3, height: 0.3, length: 0.1, chamferRadius: 0))
        blocker.position = SCNVector3(from.x, from.y, from.z + 0.3)
        root.addChildNode(blocker)
        render()
        let foreground = try hit(root, from: from, to: to)
        #expect(!view.selectResident(for: foreground, root: root))
        #expect(selected == ["occupant:1"])
        blocker.removeFromParentNode()

        snapshot.workers[0].isDead = true
        view.apply(snapshot: snapshot, buildingID: 1, isHouse: true, isSchool: false,
                   floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                   inputEnabled: true, language: .en, classroomTitle: { $0 },
                   commandVersion: 0, command: .forward, jumpVersion: 0)
        #expect(!view.selectResident(for: result, root: root))
        #expect(selected == ["occupant:1"])
    }

    @Test
    func presenceUsesSceneAndSnapshotNotAssignmentAlone() {
        var snapshot = MockWorldSnapshot.make()
        func present(_ id: ID, _ building: ID, _ house: Bool, _ school: Bool, _ floor: Int, _ barn: Bool = false) -> Bool {
            WalkInteriorResident.isPresent(id, snapshot: snapshot, buildingID: building,
                                           isHouse: house, isSchool: school, floor: floor, barn: barn)
        }
        #expect(present(1, 1, true, false, 0))
        #expect(!present(2, 1, true, false, 0)) // assigned to this home, but at school
        #expect(present(2, 105, false, true, 0))
        snapshot.workers[0].position = snapshot.houses[0].position
        #expect(!present(1, 1, true, false, 0))
        snapshot.workers[0].position = nil
        snapshot.workers[0].dinnerLocation = .garden
        #expect(present(1, 1, true, false, -1))
        #expect(!present(1, 1, true, false, 0))
        snapshot.school?.playgroundIDs = [4]
        #expect(present(4, 105, false, true, -1))
        #expect(!present(4, 105, false, true, 1))

        snapshot.workers[0].insideBuildingID = nil
        snapshot.workers[0].workplaceID = 106
        snapshot.workers[0].activity = .farming
        snapshot.workers[0].position = snapshot.buildings.first { $0.id == 106 }?.position
        #expect(present(1, 106, false, false, 0))
        snapshot.workers[0].route = [snapshot.buildings.first { $0.id == 106 }!.position]
        #expect(!present(1, 106, false, false, 0))
        snapshot.buildings[snapshot.buildings.firstIndex { $0.id == 106 }!].type = .farmAnimals
        snapshot.workers[0].route = []
        snapshot.workers[0].position = nil
        snapshot.workers[0].insideBuildingID = 106
        #expect(!present(1, 106, false, false, 0))
        #expect(present(1, 106, false, false, 0, true))
        snapshot.workers[0].isDead = true
        #expect(!present(1, 106, false, false, 0, true))
        snapshot.isGameOver = true
        #expect(!present(2, 105, false, true, 0))
    }
}
