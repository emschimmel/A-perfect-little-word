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

    @Test
    func animationChecksFreshTeacherOnlyAfterTwoSecondRing() throws {
        var initial = MockWorldSnapshot.make()
        initial.isPaused = false
        let teacherIndex = try #require(initial.workers.firstIndex { $0.id == 2 })
        initial.workers[teacherIndex].insideBuildingID = nil
        var animation = WalkSchoolBell.Animation()
        let began = animation.begin(schoolID: 105, snapshot: initial, generation: 7,
                                    contextIsCurrent: true, now: 10)
        #expect(began)
        let overlappingStart = animation.begin(schoolID: 105, snapshot: initial, generation: 7,
                                                contextIsCurrent: true, now: 10)
        #expect(!overlappingStart)

        var fresh = initial
        fresh.workers[teacherIndex].insideBuildingID = 105
        let beforeBoundary = animation.update(snapshot: fresh, generation: 7, contextIsCurrent: true,
                                              now: 11.999)
        if case .running(.ringing, let progress) = beforeBoundary {
            #expect(abs(progress - 0.9995) < 0.00001)
        } else {
            #expect(Bool(false))
        }
        #expect(animation.teacherID == nil)
        let ringEnded = animation.update(snapshot: fresh, generation: 7, contextIsCurrent: true,
                                         now: 12)
        #expect(ringEnded == .running(.leaving(2), progress: 0))
        #expect(animation.teacherID == 2)
        let leaves = animation.update(snapshot: fresh, generation: 7, contextIsCurrent: true,
                                      now: 12.65)
        #expect(leaves == .running(.angry(2), progress: 0))
        let beforeAngryEnd = animation.update(snapshot: fresh, generation: 7, contextIsCurrent: true,
                                              now: 14.649)
        if case .running(.angry(2), let progress) = beforeAngryEnd {
            #expect(abs(progress - 0.9995) < 0.00001)
        } else {
            #expect(Bool(false))
        }
        let angryEnded = animation.update(snapshot: fresh, generation: 7, contextIsCurrent: true,
                                          now: 14.65)
        #expect(angryEnded == .running(.returning(2), progress: 0))
        let returned = animation.update(snapshot: fresh, generation: 7, contextIsCurrent: true,
                                        now: 15.3)
        #expect(returned == .finished(teacherID: 2))
    }

    @Test
    func noTeacherStopsAfterRingAndDoesNotMutateSnapshot() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = false
        let teacherIndex = try #require(snapshot.workers.firstIndex { $0.id == 2 })
        snapshot.workers[teacherIndex].insideBuildingID = nil
        let originalWorkers = snapshot.workers
        let originalSchool = snapshot.school
        let originalBuildings = snapshot.buildings
        var animation = WalkSchoolBell.Animation()
        let began = animation.begin(schoolID: 105, snapshot: snapshot, generation: 3,
                                    contextIsCurrent: true, now: 0)
        #expect(began)
        let beforeBoundary = animation.update(snapshot: snapshot, generation: 3, contextIsCurrent: true,
                                              now: 1.99)
        #expect(beforeBoundary == .running(.ringing, progress: 0.995))
        let noTeacher = animation.update(snapshot: snapshot, generation: 3, contextIsCurrent: true,
                                         now: 2)
        #expect(noTeacher == .finished(teacherID: nil))
        #expect(snapshot.workers == originalWorkers)
        #expect(snapshot.school == originalSchool)
        #expect(snapshot.buildings == originalBuildings)
    }

    @Test
    func generationPauseAndContextChangesCancelTheAnimation() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = false
        for (generation, isCurrent, paused) in [(8, true, false), (7, false, false), (7, true, true)] {
            var animation = WalkSchoolBell.Animation()
            let began = animation.begin(schoolID: 105, snapshot: snapshot, generation: 7,
                                        contextIsCurrent: true, now: 0)
            #expect(began)
            var changed = snapshot
            changed.isPaused = paused
            let cancelled = animation.update(snapshot: changed, generation: generation,
                                             contextIsCurrent: isCurrent, now: 0.5)
            #expect(cancelled == .cancelled)
            #expect(animation.phase == .cancelled)
        }
        var paused = snapshot
        paused.isPaused = true
        var animation = WalkSchoolBell.Animation()
        let startedWhilePaused = animation.begin(schoolID: 105, snapshot: paused, generation: 7,
                                                 contextIsCurrent: true, now: 0)
        #expect(!startedWhilePaused)
    }

    @MainActor
    @Test
    func cancellationRestoresBellAndTeacherSceneTransformsAndReleasesOnce() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = false
        let root = SCNNode()
        let school = SCNNode()
        school.name = "select:building:105"
        root.addChildNode(school)
        let bell = SCNNode(geometry: SCNSphere(radius: 0.1))
        bell.name = "schoolExteriorBell"
        bell.eulerAngles = SCNVector3(0.1, 0.2, 0.3)
        school.addChildNode(bell)
        let teacher = SCNNode()
        teacher.name = "occupant:2:teaching"
        teacher.position = SCNVector3(4, 0, 5)
        teacher.eulerAngles = SCNVector3(0.1, 0.2, 0.3)
        let arm = SCNNode()
        arm.name = "arm"
        arm.eulerAngles = SCNVector3(0.4, 0.5, 0.6)
        teacher.addChildNode(arm)
        root.addChildNode(teacher)
        let originalBell = bell.eulerAngles
        let originalTeacher = teacher.position
        let originalTeacherEuler = teacher.eulerAngles
        let originalArmEuler = arm.eulerAngles
        var releaseCount = 0
        let session = WalkSchoolBell.Session(generation: 4, snapshot: { snapshot },
                                             isCurrent: { true }, release: { releaseCount += 1 })
        let run = try #require(WalkSchoolBellRun.start(schoolID: 105, context: .exterior,
            root: root, bell: bell, session: session, now: 0))
        #expect(!run.update(now: 1))
        #expect(!run.update(now: 2))
        #expect(!run.update(now: 2.1))
        #expect(!same(teacher.position, originalTeacher))
        run.cancel() // Scene rebuild, exit and explicit cancellation share this cleanup.
        #expect(releaseCount == 1)
        #expect(same(bell.eulerAngles, originalBell))
        #expect(same(teacher.position, originalTeacher))
        #expect(same(teacher.eulerAngles, originalTeacherEuler))
        #expect(same(arm.eulerAngles, originalArmEuler))
        #expect(root.childNode(withName: "walkSchoolBellTeacher:2", recursively: true) == nil)
    }

    @MainActor
    @Test
    func sceneRefreshesRebindBellAndKeepTeacherReactionRunning() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.isPaused = false
        let teacherIndex = try #require(snapshot.workers.firstIndex { $0.id == 2 })
        snapshot.workers[teacherIndex].insideBuildingID = 105
        snapshot.workers[teacherIndex].position = nil
        func scene() -> (SCNNode, SCNNode) {
            let root = SCNNode()
            let school = SCNNode()
            school.name = "select:building:105"
            root.addChildNode(school)
            let bell = SCNNode()
            bell.name = "schoolExteriorBell"
            school.addChildNode(bell)
            return (root, bell)
        }
        var releaseCount = 0
        let session = WalkSchoolBell.Session(generation: 5, snapshot: { snapshot },
                                             isCurrent: { true }, release: { releaseCount += 1 })
        let (firstRoot, firstBell) = scene()
        let run = try #require(WalkSchoolBellRun.start(schoolID: 105, context: .exterior,
            root: firstRoot, bell: firstBell, session: session, now: 0))
        #expect(!run.update(now: 2))
        let firstTeacher = try #require(firstRoot.childNodes.first {
            $0.name == "walkSchoolBellTeacher:2"
        })

        let (secondRoot, secondBell) = scene()
        #expect(run.rebind(schoolID: 105, context: .exterior, root: secondRoot, bell: secondBell))
        #expect(firstTeacher.parent == nil)
        #expect(releaseCount == 0)
        #expect(!run.update(now: 2.325))
        let secondTeacher = try #require(secondRoot.childNodes.first {
            $0.name == "walkSchoolBellTeacher:2"
        })
        #expect(secondTeacher.position.z > 0)
        #expect(!run.update(now: 2.651))
        #expect(secondTeacher.childNodes.contains { $0.name == "angryBrow" && !$0.isHidden })

        let (thirdRoot, thirdBell) = scene()
        #expect(run.rebind(schoolID: 105, context: .exterior, root: thirdRoot, bell: thirdBell))
        #expect(secondTeacher.parent == nil)
        #expect(!run.update(now: 4.652))
        let thirdTeacher = try #require(thirdRoot.childNodes.first {
            $0.name == "walkSchoolBellTeacher:2"
        })
        #expect(!run.update(now: 4.977))
        #expect(thirdTeacher.position.z < 1.2)
        #expect(run.update(now: 5.303))
        #expect(thirdTeacher.parent == nil)
        #expect(releaseCount == 1)
        #expect(snapshot.workers[teacherIndex].insideBuildingID == 105)
        #expect(snapshot.workers[teacherIndex].position == nil)
    }

    private func same(_ lhs: SCNVector3, _ rhs: SCNVector3) -> Bool {
        abs(lhs.x - rhs.x) < 0.0001 && abs(lhs.y - rhs.y) < 0.0001 &&
            abs(lhs.z - rhs.z) < 0.0001
    }
}
