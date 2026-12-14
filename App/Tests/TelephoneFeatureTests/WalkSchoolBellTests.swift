import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WalkSchoolBellTests {
    @Test
    func actualBellMeshesAndForegroundContext() throws {
        let snapshot = MockWorldSnapshot.make()
        let exterior = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let outsideBell = try #require(exterior.childNode(withName: "schoolExteriorBell", recursively: true))
        let outsidePoint = outsideBell.convertPosition(SCNVector3Zero, to: exterior)
        #expect(WalkSchoolBell.target(node: outsideBell, point: outsidePoint, root: exterior,
            visitorPosition: outsidePoint, snapshot: snapshot, walking: true, inputEnabled: true,
            context: .exterior) == 105)
        let foreground = SCNNode()
        exterior.addChildNode(foreground)
        #expect(WalkSchoolBell.target(node: foreground, point: outsidePoint, root: exterior,
            visitorPosition: outsidePoint, snapshot: snapshot, walking: true, inputEnabled: true,
            context: .exterior) == nil)

        let inside = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true,
                                             floor: 0, style: .lowPoly)
            .build(classroomTitle: { $0 }, isDutch: false).rootNode
        let cup = try #require(inside.childNode(withName: "schoolBellCup", recursively: true))
        let insidePoint = cup.convertPosition(SCNVector3Zero, to: inside)
        #expect(WalkSchoolBell.target(node: cup, point: insidePoint, root: inside,
            visitorPosition: insidePoint, snapshot: snapshot, walking: true, inputEnabled: true,
            context: .interior(buildingID: 105, floor: 0)) == 105)
    }

    @Test
    func targetsRequireWalkContextReachAndCurrentSchool() throws {
        var snapshot = MockWorldSnapshot.make()
        let root = SCNNode()
        let building = SCNNode()
        building.name = "select:building:105"
        root.addChildNode(building)
        let bell = SCNNode(geometry: SCNSphere(radius: 0.1))
        bell.name = "schoolExteriorBell"
        building.addChildNode(bell)
        let visitor = SCNVector3(0, 0, 1)
        func target(_ walking: Bool = true, _ enabled: Bool = true,
                    _ context: WalkSchoolBell.Context = .exterior,
                    _ position: SCNVector3 = SCNVector3(0, 0, 1)) -> ID? {
            WalkSchoolBell.target(node: bell, point: SCNVector3Zero, root: root, visitorPosition: position,
                                  snapshot: snapshot, walking: walking, inputEnabled: enabled, context: context)
        }
        #expect(target() == 105)
        #expect(target(false) == nil)
        #expect(target(true, false) == nil)
        #expect(target(true, true, .interior(buildingID: 105, floor: 0)) == nil)
        #expect(target(true, true, .exterior, SCNVector3(0, 0, 3)) == nil)
        snapshot.isGameOver = true
        #expect(target() == nil)
        snapshot.isGameOver = false
        snapshot.buildings.removeAll { $0.id == 105 }
        #expect(target() == nil)

        snapshot = MockWorldSnapshot.make()
        bell.removeFromParentNode()
        bell.name = "schoolBell"
        root.addChildNode(bell)
        func interior(_ floor: Int, _ id: ID = 105, _ sceneRoot: SCNNode = root) -> ID? {
            WalkSchoolBell.target(node: bell, point: SCNVector3Zero, root: sceneRoot, visitorPosition: visitor,
                                  snapshot: snapshot, walking: true, inputEnabled: true,
                                  context: .interior(buildingID: id, floor: floor))
        }
        #expect(interior(0) == 105)
        #expect(interior(1) == nil)
        #expect(interior(-1) == nil)
        #expect(interior(0, 101) == nil)
        #expect(interior(0, 105, SCNNode()) == nil)
    }

    @Test
    func teacherMustReallyBeInsideAtSelectionTime() throws {
        var snapshot = MockWorldSnapshot.make()
        let index = try #require(snapshot.workers.firstIndex { $0.id == 2 })
        #expect(WalkSchoolBell.presentTeacher(in: snapshot, schoolID: 105) == 2)
        snapshot.workers[index].insideBuildingID = nil
        #expect(WalkSchoolBell.presentTeacher(in: snapshot, schoolID: 105) == nil)
        snapshot.workers[index].insideBuildingID = 105
        snapshot.workers[index].position = snapshot.buildings.first { $0.id == 105 }?.position
        #expect(WalkSchoolBell.presentTeacher(in: snapshot, schoolID: 105) == nil)
        snapshot.workers[index].position = nil
        snapshot.workers[index].isDead = true
        #expect(WalkSchoolBell.presentTeacher(in: snapshot, schoolID: 105) == nil)
        snapshot.workers[index].isDead = false
        snapshot.school?.teacherIDs = []
        #expect(WalkSchoolBell.presentTeacher(in: snapshot, schoolID: 105) == nil)
        #expect(WalkSchoolBell.presentTeacher(in: snapshot, schoolID: 101) == nil)
    }
}
