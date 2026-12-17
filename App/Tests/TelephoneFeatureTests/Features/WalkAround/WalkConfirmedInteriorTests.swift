import AppKit
import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkConfirmedInteriorTests {
    private func selection(_ hit: SCNHitTestResult) -> String? {
        var node: SCNNode? = hit.node
        while let current = node {
            if let name = current.name, name.hasPrefix("select:") { return name }
            node = current.parent
        }
        return nil
    }

    @Test
    func houseAndSchoolStairsHaveForemostTargetsAndRespectObstacles() throws {
        let snapshot = MockWorldSnapshot.make()
        for (id, school): (ID, Bool) in [(1, false), (105, true)] {
            let builder = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: school,
                                                  floor: 0, style: .lowPoly)
            for floor in 0..<builder.floorCount {
                let view = WalkBuildingSceneView()
                view.apply(snapshot: snapshot, buildingID: id, isHouse: !school, isSchool: school,
                           floor: floor, barn: false, style: .lowPoly, fieldOfView: 60,
                           inputEnabled: true, language: .en, classroomTitle: { $0 },
                           commandVersion: 0, command: .forward, jumpVersion: 0)
                let scene = try #require(view.scene)
                let root = scene.rootNode
                let renderer = SCNRenderer(device: nil, options: nil)
                renderer.scene = scene
                renderer.pointOfView = view.pointOfView
                _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
                let flights: [(CGFloat, Int)] = (floor > 0 ? [(WalkHouseStairs.downZ, floor - 1)] : [])
                    + (floor + 1 < builder.floorCount ? [(WalkHouseStairs.upZ, floor + 1)] : [])
                for (z, destination) in flights {
                    let start = SCNVector3(4.1, 1.58, z)
                    let end = SCNVector3(5.9, 1.58, z)
                    let first = try #require(root.hitTestWithSegment(from: start, to: end, options: nil).first)
                    #expect(selection(first) == "select:floor:\(destination)")
                    let obstruction = SCNNode(geometry: SCNBox(width: 0.1, height: 2, length: 0.5, chamferRadius: 0))
                    obstruction.position = SCNVector3(4.4, 1, z)
                    root.addChildNode(obstruction)
                    _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
                    let blocked = try #require(root.hitTestWithSegment(from: start, to: end, options: nil).first)
                    #expect(blocked.node === obstruction)
                    obstruction.removeFromParentNode()
                }
                let door = try #require(root.childNode(withName: "walkRoomDoor:2", recursively: true))
                let center = door.position.x
                _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
                let doorHit = try #require(root.hitTestWithSegment(
                    from: SCNVector3(center, 1.1, 2.1),
                    to: SCNVector3(center, 1.1, 1.45), options: nil).first)
                #expect(doorHit.node === door || doorHit.node.parent === door,
                        "Door hit for \(id) floor \(floor): \(doorHit.node.name ?? "unnamed")")
            }
        }
        #expect(WalkHouseStairs.clickReach == 4)
        #expect(WalkHouseStairs.clickReach > WalkInteriorPortalAccess.reach)
        let visitor = SCNVector3Zero
        #expect(WalkHouseStairs.permits(visitor: visitor, hit: SCNVector3(3.99, 1.58, 0)))
        #expect(WalkHouseStairs.permits(visitor: visitor, hit: SCNVector3(4, 1.58, 0)))
        #expect(!WalkHouseStairs.permits(visitor: visitor, hit: SCNVector3(4.01, 1.58, 0)))
    }

    @Test
    func confirmedWorkplacesAndFarmsExposeTheirExits() throws {
        for type in [BuildingType.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice,
                     .huntingOffice, .woodWorker, .forge, .stoneMasonry, .farmPlants, .farmAnimals] {
            var snapshot = MockWorldSnapshot.make()
            let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
            snapshot.buildings[index].type = type
            for barn in type == .farmAnimals ? [false, true] : [false] {
                let view = WalkBuildingSceneView()
                view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                           floor: 0, barn: barn, style: .lowPoly, fieldOfView: 60,
                           inputEnabled: true, language: .en, classroomTitle: { $0 },
                           commandVersion: 0, command: .forward, jumpVersion: 0)
                let root = try #require(view.scene?.rootNode)
                #expect(root.childNode(withName: "select:exit", recursively: true) != nil)
                if type == .farmAnimals {
                    #expect(root.childNode(withName: barn ? "select:barn:outside" : "select:barn:inside",
                                           recursively: true) != nil)
                }
            }
        }
    }

    @Test
    func confirmedOfficeAndWorkshopExitTargetsAreVisibleFromInside() throws {
        for type in [BuildingType.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice,
                     .huntingOffice, .woodWorker, .forge, .stoneMasonry] {
            var snapshot = MockWorldSnapshot.make()
            let index = try #require(snapshot.buildings.firstIndex { $0.id == 106 })
            snapshot.buildings[index].type = type
            let view = WalkBuildingSceneView()
            view.apply(snapshot: snapshot, buildingID: 106, isHouse: false, isSchool: false,
                       floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                       inputEnabled: true, language: .en, classroomTitle: { $0 },
                       commandVersion: 0, command: .forward, jumpVersion: 0)
            let scene = try #require(view.scene)
            let renderer = SCNRenderer(device: nil, options: nil)
            renderer.scene = scene
            renderer.pointOfView = view.pointOfView
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            let hit = try #require(scene.rootNode.hitTestWithSegment(
                from: SCNVector3(0, 1.58, 2.8), to: SCNVector3(0, 1.58, 4.1),
                options: nil).first)
            #expect(selection(hit) == "select:exit", "Exit blocked for \(type)")
        }
    }

    @Test
    func confirmedInteriorThirdPersonRemainsStableOnRefresh() throws {
        for type in [BuildingType.school, .woodGathererOffice, .ironGathererOffice, .stoneGathererOffice,
                     .huntingOffice, .woodWorker, .forge, .stoneMasonry, .chickenCoop] {
            var snapshot = MockWorldSnapshot.make()
            let school = type == .school
            let id: ID = school ? 105 : 106
            let index = try #require(snapshot.buildings.firstIndex { $0.id == id })
            snapshot.buildings[index].type = type
            let view = WalkBuildingSceneView()
            view.walkPerspective = .thirdPerson
            func refresh() {
                view.apply(snapshot: snapshot, buildingID: id, isHouse: false, isSchool: school,
                           floor: 0, barn: false, style: .lowPoly, fieldOfView: 60,
                           inputEnabled: true, language: .en, classroomTitle: { $0 },
                           commandVersion: 0, command: .forward, jumpVersion: 0)
            }
            refresh()
            let root = try #require(view.scene?.rootNode)
            let camera = try #require(view.pointOfView)
            let avatar = try #require(root.childNode(withName: WalkAvatar.nodeName, recursively: true))
            let position = camera.position
            let hidden = avatar.isHidden
            for _ in 0..<5 {
                refresh()
                #expect(view.scene?.rootNode === root)
                #expect(root.childNode(withName: WalkAvatar.nodeName, recursively: true) === avatar)
                #expect(avatar.isHidden == hidden)
                #expect(abs(camera.position.x - position.x) < 0.0001)
                #expect(abs(camera.position.y - position.y) < 0.0001)
                #expect(abs(camera.position.z - position.z) < 0.0001)
            }
            view.cleanupTransientInput()
        }
    }

    @Test
    func confirmedCastleThirdPersonRemainsStableOnRefresh() throws {
        let snapshot = MockWorldSnapshot.make()
        for room in [CastleRoom.throneRoom, .kitchen, .diningHall, .staffQuarters, .dungeon] {
            let view = WalkCastleInteriorSceneView()
            view.walkPerspective = .thirdPerson
            func refresh() {
                view.apply(snapshot: snapshot, style: .lowPoly, room: room, roomTitle: "Castle",
                           commandVersion: 0, command: .forward, jumpVersion: 0,
                           fieldOfView: 60, inputEnabled: true)
            }
            refresh()
            let root = try #require(view.scene?.rootNode)
            let camera = try #require(view.pointOfView)
            let avatar = try #require(root.childNode(withName: WalkAvatar.nodeName, recursively: true))
            let initial = camera.position
            let hidden = avatar.isHidden
            for _ in 0..<5 {
                refresh()
                #expect(view.scene?.rootNode === root)
                #expect(avatar.isHidden == hidden)
                #expect(abs(camera.position.x - initial.x) < 0.0001)
                #expect(abs(camera.position.y - initial.y) < 0.0001)
                #expect(abs(camera.position.z - initial.z) < 0.0001)
            }
            view.cleanupTransientInput()
        }
    }

    @Test
    func castleRefreshKeepsWalkSceneAndCamera() throws {
        for perspective in [WalkPerspective.firstPerson, .thirdPerson] {
            var snapshot = MockWorldSnapshot.make()
            snapshot.dayProgress = 12.0 / 24
            let view = WalkCastleInteriorSceneView()
            view.walkPerspective = perspective
            func refresh(_ room: CastleRoom) {
                view.apply(snapshot: snapshot, style: .lowPoly, room: room, roomTitle: "Castle",
                           commandVersion: 0, command: .forward, jumpVersion: 0,
                           fieldOfView: 60, inputEnabled: true)
            }
            refresh(.throneRoom)
            let scene = try #require(view.scene)
            let camera = try #require(view.pointOfView)
            let originalPosition = camera.position
            let originalBackground = scene.background.contents as? NSColor

            snapshot.dayProgress = 20.0 / 24
            refresh(.throneRoom)
            #expect(view.scene === scene)
            #expect(view.pointOfView === camera)
            #expect(camera.camera?.usesOrthographicProjection == false)
            #expect(scene.background.contents as? NSColor != originalBackground)
            #expect(abs(camera.position.x - originalPosition.x) < 0.0001)
            #expect(abs(camera.position.z - originalPosition.z) < 0.0001)
            if perspective == .thirdPerson {
                #expect(scene.rootNode.childNode(withName: WalkAvatar.nodeName, recursively: true) != nil)
            }

            refresh(.kitchen)
            #expect(view.scene === scene)
            #expect(view.pointOfView === camera)
            #expect(camera.camera?.usesOrthographicProjection == false)
            #expect(scene.rootNode.childNode(withName: "castleCeiling", recursively: false) != nil)
            view.cleanupTransientInput()
        }
    }
}
