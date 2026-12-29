import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkPortalInteractionTests {
    @Test
    func actualStairHitDispatchesAndBlockerDoesNot() throws {
        let snapshot = MockWorldSnapshot.make()
        for (id, school): (ID, Bool) in [(1, false), (105, true)] {
            let view = WalkBuildingSceneView()
            var version = 0
            func apply(_ direction: WalkModeState.Direction) {
                view.apply(snapshot: snapshot, buildingID: id, isHouse: !school, isSchool: school,
                           floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                           inputEnabled: true, language: .en, classroomTitle: { $0 },
                           commandVersion: version, command: direction, jumpVersion: 0)
            }
            apply(.forward)
            for _ in 0..<12 { version += 1; apply(.right) }
            for _ in 0..<20 { version += 1; apply(.forward) }
            let scene = try #require(view.scene)
            let root = scene.rootNode
            let camera = try #require(view.pointOfView)
            let start = camera.position
            let end = SCNVector3(5.9, start.y, WalkHouseStairs.upZ)
            let renderer = SCNRenderer(device: nil, options: nil)
            renderer.scene = scene
            renderer.pointOfView = camera
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            let hit = try #require(root.hitTestWithSegment(from: start, to: end, options: nil).first)
            var selections: [String] = []
            view.select = { selections.append($0) }
            view.dispatchClick(hit, root: root)
            #expect(selections == ["floor:1"], "Stair dispatch failed for \(id)")
            let wall = SCNNode(geometry: SCNBox(width: 0.1, height: 2, length: 1, chamferRadius: 0))
            wall.position = SCNVector3(start.x + 0.3, 1, start.z)
            root.addChildNode(wall)
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            let blocked = try #require(root.hitTestWithSegment(from: start, to: end, options: nil).first)
            #expect(blocked.node === wall)
            view.dispatchClick(blocked, root: root)
            #expect(selections == ["floor:1"])
            view.cleanupTransientInput()
        }
    }

    @Test
    func walkingThroughPastureGateDispatchesExitOnce() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
        snapshot.buildings[index].type = .farmAnimals
        let view = WalkBuildingSceneView()
        var version = 0
        func apply() {
            view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                       floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: version, command: .backward, jumpVersion: 0)
        }
        var selections: [String] = []
        view.select = { if $0 != "workbench:leave" { selections.append($0) } }
        apply()
        for _ in 0..<200 { version += 1; apply() }
        #expect(selections == ["exit"])
        view.cleanupTransientInput()
    }

    @Test
    func walkingFromBarnToPastureDispatchesTransition() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
        snapshot.buildings[index].type = .farmAnimals
        let view = WalkBuildingSceneView()
        var version = 0
        func apply(_ direction: WalkModeState.Direction) {
            view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                       floor: 0, barn: true, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: version, command: direction, jumpVersion: 0)
        }
        var selections: [String] = []
        view.select = { if $0 != "workbench:leave" { selections.append($0) } }
        apply(.forward)
        for _ in 0..<12 { version += 1; apply(.right) }
        for _ in 0..<100 {
            if let camera = view.pointOfView, camera.position.x >= 3.45 { break }
            version += 1; apply(.forward)
        }
        #expect(abs(try #require(view.pointOfView).position.x - 3.5) < 0.4)
        for _ in 0..<12 { version += 1; apply(.left) }
        for _ in 0..<100 { version += 1; apply(.backward) }
        #expect(selections == ["barn:outside"], "Position \(String(describing: view.pointOfView?.position))")
        view.cleanupTransientInput()
    }

    @Test
    func walkingFromPastureToBarnDispatchesTransition() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
        snapshot.buildings[index].type = .farmAnimals
        let view = WalkBuildingSceneView()
        defer { view.cleanupTransientInput() }
        var version = 0
        func apply(_ direction: WalkModeState.Direction) {
            view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                       floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: version, command: direction, jumpVersion: 0)
        }
        var selections: [String] = []
        view.select = { if $0 != "workbench:leave" { selections.append($0) } }
        apply(.forward)
        for _ in 0..<12 { version += 1; apply(.right) }
        for _ in 0..<100 {
            if let camera = view.pointOfView, camera.position.x >= 3.45 { break }
            version += 1; apply(.forward)
        }
        #expect(abs(try #require(view.pointOfView).position.x - 3.5) < 0.4)
        for _ in 0..<12 { version += 1; apply(.left) }
        for _ in 0..<130 { version += 1; apply(.forward) }
        #expect(selections == ["barn:inside"], "Position \(String(describing: view.pointOfView?.position))")
    }

    @Test
    func walkingFromBarnToMapDispatchesExitOnce() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
        snapshot.buildings[index].type = .farmAnimals
        let view = WalkBuildingSceneView()
        defer { view.cleanupTransientInput() }
        var selections: [String] = []
        view.select = { if $0 != "workbench:leave" { selections.append($0) } }
        for version in 0...200 {
            view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                       floor: 0, barn: true, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: version, command: .backward, jumpVersion: 0)
        }
        #expect(selections == ["exit"], "Position \(String(describing: view.pointOfView?.position))")
    }

    @Test
    func pastureBarnWallStillBlocksAwayFromDoor() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
        snapshot.buildings[index].type = .farmAnimals
        let view = WalkBuildingSceneView()
        defer { view.cleanupTransientInput() }
        var version = 0
        func apply(_ direction: WalkModeState.Direction) {
            view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                       floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: version, command: direction, jumpVersion: 0)
        }
        var selections: [String] = []
        view.select = { if $0 != "workbench:leave" { selections.append($0) } }
        apply(.forward)
        for _ in 0..<12 { version += 1; apply(.right) }
        for _ in 0..<50 { version += 1; apply(.forward) }
        for _ in 0..<12 { version += 1; apply(.left) }
        for _ in 0..<130 { version += 1; apply(.forward) }
        let camera = try #require(view.pointOfView)
        #expect(selections.isEmpty)
        #expect(camera.position.z > -2.95)
    }
}
