import Testing
import SceneKit
import SwiftUI
import GameCore
@testable import APerfectLittleWorld

struct BuildingInteriorTests {
    @Test func aFullTeacherGroupHasDistinctSeatsInTheRightClassroom() throws {
        var snapshot = MockWorldSnapshot.make()
        var pupil = try #require(snapshot.workers.first)
        pupil.insideBuildingID = 105
        pupil.position = nil
        pupil.activity = .studying
        pupil.studyingSkill = .stoneWorking
        snapshot.workers = (1...10).map { id in
            var person = pupil
            person.id = ID(id)
            return person
        }
        let scene = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true,
                                           floor: 0, style: .lowPoly).build()
        let chairs = scene.rootNode.childNodes.filter { $0.name == "pupilChairSeat" }
        var positions = Set<String>()
        for id in 1...10 {
            let person = try #require(scene.rootNode.childNode(
                withName: "occupant:\(id):studying", recursively: true))
            #expect(chairs.contains { abs($0.position.x - person.position.x) < 0.001 &&
                abs($0.position.z - person.position.z) < 0.001 })
            #expect(abs(person.position.y - 0.34) < 0.001)
            positions.insert("\(person.position.x),\(person.position.z)")
        }
        #expect(positions.count == 10)
    }

    @Test func studyingAdultsAndChildrenSitAtSeparateClassroomDesks() throws {
        var snapshot = MockWorldSnapshot.make()
        for index in [0, 3] {
            snapshot.workers[index].insideBuildingID = 105
            snapshot.workers[index].position = nil
            snapshot.workers[index].activity = .studying
            snapshot.workers[index].studyingSkill = .woodGathering
        }
        let scene = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true,
                                           floor: 1, style: .lowPoly).build()
        let adult = try #require(scene.rootNode.childNode(withName: "occupant:1:studying", recursively: true))
        let child = try #require(scene.rootNode.childNode(withName: "occupant:4:studying", recursively: true))
        let chairs = scene.rootNode.childNodes.filter { $0.name == "pupilChairSeat" }
        for person in [adult, child] {
            #expect(chairs.contains { abs($0.position.x - person.position.x) < 0.001 &&
                abs($0.position.z - person.position.z) < 0.001 })
            #expect(abs(person.position.y - 0.34) < 0.001)
            #expect(person.childNode(withName: "dinnerShoulder", recursively: true) == nil)
        }
        #expect(adult.position.z != child.position.z)
    }

    @Test func occupantsFollowSnapshotRatherThanAssignments() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.workers[0].activity = .sleeping
        snapshot.workers[1].position = snapshot.houses[0].position
        snapshot.workers[1].insideBuildingID = nil
        snapshot.workers[3].insideBuildingID = 105
        snapshot.workers[3].activity = .studying
        snapshot.workers[3].studyingSkill = .woodGathering
        let house = BuildingInteriorBuilder(snapshot: snapshot, id: 1, isSchool: false, floor: 1, style: .lowPoly).build()
        #expect(house.rootNode.childNode(withName: "occupant:1:sleeping", recursively: true) != nil)
        #expect(house.rootNode.childNode(withName: "occupant:2:teaching", recursively: true) == nil)
        let school = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: 1, style: .lowPoly).build()
        let child = try #require(school.rootNode.childNode(withName: "occupant:4:studying", recursively: true))
        let expectedScale = WorkerFigureAppearance.interiorAdultScale *
            WorkerFigureAppearance.childScale(for: snapshot.workers[3])
        #expect(abs(child.scale.x - CGFloat(expectedScale)) < 0.0001)
        #expect(school.rootNode.childNode(withName: "occupant:2:teaching", recursively: true) == nil)
        snapshot.workers[3].isDead = true
        let after = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: 1, style: .lowPoly).build()
        #expect(after.rootNode.childNode(withName: "occupant:4:studying", recursively: true) == nil)
    }

    @Test func changingActivityAndLocationMovesFiguresWithoutInventingOccupants() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.workers[3].insideBuildingID = 105
        snapshot.workers[3].position = nil
        snapshot.workers[3].activity = .studying
        snapshot.workers[3].studyingSkill = .trading
        let classroom = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: 3, style: .lowPoly)
        #expect(classroom.displayFloor(for: snapshot.workers[3]) == 3)
        let pupil = try #require(classroom.build().rootNode.childNode(withName: "occupant:4:studying", recursively: true))
        #expect(pupil.childNode(withName: "activityBook", recursively: true) != nil)
        snapshot.workers[3].position = snapshot.buildings[1].position
        let outside = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: 3, style: .lowPoly)
        #expect(!outside.occupants.contains { $0.id == snapshot.workers[3].id })
        #expect(outside.build().rootNode.childNode(withName: "occupant:4:studying", recursively: true) == nil)
    }

    @MainActor @Test func floorsNavigationAndStyles() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.houses[0].capacity = 4
        let suite = "BuildingInteriorTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        for style in VisualStyle.allCases {
            for floor in 0..<4 {
                let builder = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: floor, style: style)
                for language in Preferences.Language.allCases {
                    preferences.language = language
                    let scene = builder.build(classroomTitle: preferences.text)
                    let signs = scene.rootNode.childNodes.filter { $0.name?.hasPrefix("classroomSign:") == true }
                    #expect(signs.count == 3)
                    for (index, skill) in BuildingInteriorBuilder.schoolSkills[floor].enumerated() {
                        let sign = try #require(signs.first { $0.name == "classroomSign:\(index)" })
                        let board = try #require(scene.rootNode.childNode(withName: "blackboard:\(index)", recursively: false))
                        let label = try #require(sign.childNode(withName: "classroomSignText", recursively: false)?.geometry as? SCNText)
                        #expect(sign.position.x == board.position.x)
                        #expect(label.string as? String == preferences.text(skill?.rawValue ?? "Leeshoek"))
                    }
                    #expect((scene.rootNode.childNode(withName: "doorPane", recursively: true) != nil) == (floor == 0))
                    #expect((scene.rootNode.childNode(withName: "select:floor:\(floor + 1)", recursively: true) != nil) == (floor < 3))
                    #expect(scene.rootNode.childNode(withName: "select:floor:\(floor - 1)", recursively: true) != nil)
                    #expect(scene.rootNode.childNode(withName: "mapCamera", recursively: false)?.camera?.usesOrthographicProjection == true)
                }
            }
            for floor in 0..<3 {
                let scene = BuildingInteriorBuilder(snapshot: snapshot, id: 1, isSchool: false, floor: floor, style: style).build()
                #expect(scene.rootNode.childNodes.filter { $0.name?.hasPrefix("classroomSign:") == true }.count == 3)
                #expect((scene.rootNode.childNode(withName: "select:floor:\(floor + 1)", recursively: true) != nil) == (floor < 2))
                #expect((scene.rootNode.childNode(withName: "doorPane", recursively: true) != nil) == (floor == 0))
                #expect((scene.rootNode.childNode(withName: "bathBase", recursively: true) != nil) == (floor == 1))
            }
        }
    }

    @Test func exteriorNavigationAndSnapshotOccupancy() throws {
        var snapshot = MockWorldSnapshot.make()
        let child = snapshot.workers.firstIndex { $0.kind == .child }!
        snapshot.school?.playgroundIDs = [snapshot.workers[child].id]
        snapshot.workers[child].position = snapshot.buildings[1].position
        snapshot.workers[child].insideBuildingID = nil
        snapshot.workers[child].activity = .playing
        let school = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: -1, style: .lowPoly)
        let scene = school.build()
        #expect(!scene.rootNode.childNodes.contains { $0.name?.hasPrefix("classroomSign:") == true })
        for name in ["walkYard:swing:105", "walkYard:slide:105", "walkYard:seesaw:105", "select:floor:0"] {
            #expect(scene.rootNode.childNode(withName: name, recursively: true) != nil)
        }
        #expect(scene.rootNode.childNode(withName: "occupant:\(snapshot.workers[child].id):playing", recursively: true) != nil)
        #expect(school.displayFloor(for: snapshot.workers[child]) == -1)
        let ground = BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: 0, style: .lowPoly).build()
        #expect(ground.rootNode.childNode(withName: "select:floor:-1", recursively: true) != nil)
        snapshot.school?.playgroundIDs = []
        #expect(BuildingInteriorBuilder(snapshot: snapshot, id: 105, isSchool: true, floor: -1, style: .lowPoly).playgroundPeople.isEmpty)

        let houseID = snapshot.houses[0].id
        snapshot.houses[0].residentIDs.append(snapshot.workers[child].id)
        let garden = BuildingInteriorBuilder(snapshot: snapshot, id: houseID, isSchool: false, floor: -1, style: .lowPoly)
        for name in ["barbecue", "gardenTable", "walkYard:swing:\(houseID)", "walkYard:slide:\(houseID)", "sandbox", "select:floor:0"] {
            #expect(garden.build().rootNode.childNode(withName: name, recursively: true) != nil)
        }
        #expect(garden.listedPeople.contains { $0.id == snapshot.workers[child].id })
        #expect(garden.displayFloor(for: snapshot.workers[child]) == nil)
        snapshot.houses[0].residentIDs.removeAll { $0 == snapshot.workers[child].id }
        #expect(BuildingInteriorBuilder(snapshot: snapshot, id: houseID, isSchool: false, floor: -1, style: .lowPoly).build().rootNode.childNode(withName: "sandbox", recursively: true) == nil)
    }

    @MainActor @Test func renderedStairIsSelectable() throws {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 320), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let suite = "BuildingInteriorTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.language = .nl
        var selectedFloor: Int?
        let hosted = NSHostingView(rootView: BuildingInteriorScene(snapshot: MockWorldSnapshot.make(),
            id: 105, isSchool: true, floor: 0, style: .lowPoly) { selectedFloor = $0 }.environmentObject(preferences))
        defer { window.contentView = nil; window.orderOut(nil); window.close() }
        window.contentView = hosted
        window.makeKeyAndOrderFront(nil)
        hosted.layoutSubtreeIfNeeded()
        func sceneView(in view: NSView) -> InteriorSceneView? {
            (view as? InteriorSceneView) ?? view.subviews.lazy.compactMap { sceneView(in: $0) }.first
        }
        let view = try #require(sceneView(in: hosted))
        defer { view.isPlaying = false; view.scene = nil }
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        func signTitle(_ index: Int) -> String? {
            let sign = view.scene?.rootNode.childNode(withName: "classroomSign:\(index)", recursively: false)
            return (sign?.childNode(withName: "classroomSignText", recursively: false)?.geometry as? SCNText)?.string as? String
        }
        #expect(signTitle(0) == "Houtbewerking")
        for index in 0..<3 {
            let sign = try #require(view.scene?.rootNode.childNode(withName: "classroomSign:\(index)", recursively: false))
            let projected = view.projectPoint(sign.convertPosition(SCNVector3(0, 0, 0.06), to: nil))
            let point = NSPoint(x: projected.x, y: projected.y)
            #expect(view.bounds.contains(point))
            let hit = view.hitTest(point, options: nil).first?.node
            #expect(hit === sign || hit?.parent === sign)
        }
        view.pointOfView?.camera?.orthographicScale = 8
        preferences.language = .en
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        #expect(signTitle(0) == "Woodworking")
        #expect(view.pointOfView?.camera?.orthographicScale == 8)
        let stair = try #require(view.scene?.rootNode.childNode(withName: "select:floor:1", recursively: true))
        let projected = view.projectPoint(stair.convertPosition(SCNVector3(0, 0.3, -0.5), to: nil))
        let point = NSPoint(x: projected.x, y: projected.y)
        func event(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        view.mouseDown(with: event(.leftMouseDown))
        view.mouseUp(with: event(.leftMouseUp))
        #expect(selectedFloor == 1)
    }

    @Test func nightLightsAndWindows() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.dayProgress = 0.5
        let day = BuildingInteriorBuilder(snapshot: snapshot, id: 1, isSchool: false, floor: 0, style: .lowPoly).build()
        snapshot.dayProgress = 0
        let night = BuildingInteriorBuilder(snapshot: snapshot, id: 1, isSchool: false, floor: 0, style: .lowPoly).build()
        #expect(day.rootNode.childNode(withName: "nightLight", recursively: true) == nil)
        #expect(night.rootNode.childNode(withName: "nightLight", recursively: true) != nil)
        let dayColor = day.rootNode.childNode(withName: "window:0", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        let nightColor = night.rootNode.childNode(withName: "window:0", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        #expect(dayColor != nightColor)
        let dayGarden = BuildingInteriorBuilder(snapshot: { var s = snapshot; s.dayProgress = 0.5; return s }(), id: 1, isSchool: false, floor: -1, style: .lowPoly).build()
        let nightGarden = BuildingInteriorBuilder(snapshot: snapshot, id: 1, isSchool: false, floor: -1, style: .lowPoly).build()
        let dayWindow = try #require(dayGarden.rootNode.childNode(withName: "exteriorWindow:0:0", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor)
        let nightWindow = try #require(nightGarden.rootNode.childNode(withName: "exteriorWindow:0:0", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor)
        #expect(dayWindow != nightWindow)
    }

    @Test func unknownRoomsRemainVisibleAndExtraBedsFollowCapacity() {
        var snapshot = MockWorldSnapshot.make()
        let id = snapshot.houses[0].id
        snapshot.workers[0].insideBuildingID = id
        snapshot.workers[0].position = nil
        snapshot.workers[0].activity = .idle
        let ground = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: false, floor: 0, style: .lowPoly)
        #expect(ground.displayFloor(for: snapshot.workers[0]) == 0)
        #expect(ground.build().rootNode.childNode(withName: "occupant:\(snapshot.workers[0].id):idle", recursively: true) != nil)
        for capacity in 4...6 {
            snapshot.houses[0].capacity = capacity
            let bedrooms = (1...2).reduce(0) { count, floor in
                let scene = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: false, floor: floor, style: .lowPoly).build()
                return count + scene.rootNode.childNodes.filter {
                    $0.name == "doubleBed" || $0.name == "singleBed" || $0.name == "cribMattress"
                }.count
            }
            #expect(bedrooms == capacity)
        }
    }
}
