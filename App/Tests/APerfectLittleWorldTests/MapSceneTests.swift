import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct MapSceneTests {
    @Test func snapshotPositionsAndIndoorWorkers() {
        var snapshot = MockWorldSnapshot.make()
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let house = scene.rootNode.childNode(withName: "select:house:1", recursively: true)
        #expect(house?.position.x == CGFloat(snapshot.houses[0].position.x))
        #expect(house?.position.z == CGFloat(snapshot.houses[0].position.y))
        #expect(scene.rootNode.childNode(withName: "select:worker:1", recursively: true) == nil)
        var point = snapshot.houses[0].position
        point.y += 2
        snapshot.workers[0].position = point
        let outdoor = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        #expect(outdoor.rootNode.childNode(withName: "workerID:1", recursively: true)?.position.z == CGFloat(point.y))
    }

    @Test func seasonalAndNightAppearance() {
        var snapshot = MockWorldSnapshot.make()
        let summer = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        snapshot.season.hasSnowCover = true
        snapshot.season.isPondFrozen = true
        snapshot.dayProgress = 0
        let winter = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let summerGround = summer.rootNode.childNode(withName: "ground", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        let winterGround = winter.rootNode.childNode(withName: "ground", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        let summerPond = summer.rootNode.childNode(withName: "pond", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        let winterPond = winter.rootNode.childNode(withName: "pond", recursively: true)?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        #expect(summerGround != winterGround)
        #expect(summerPond != winterPond)
        #expect((summer.background.contents as? NSColor) != (winter.background.contents as? NSColor))
    }

    @Test func stylesKeepPositionsAndAddOnlyOutlinesOrLighting() {
        let snapshot = MockWorldSnapshot.make()
        for style in VisualStyle.allCases {
            let scene = SceneBuilder(snapshot: snapshot, style: style).build()
            let house = scene.rootNode.childNode(withName: "select:house:1", recursively: true)
            #expect(house?.position.x == CGFloat(snapshot.houses[0].position.x))
            #expect(house?.position.z == CGFloat(snapshot.houses[0].position.y))
            #expect(scene.rootNode.childNode(withName: "mapCamera", recursively: false)?.camera?.usesOrthographicProjection == true)
            let wall = house?.childNodes.first
            #expect((wall?.childNodes.isEmpty == false) == (style == .cartoon))
            var hasShadows = false
            scene.rootNode.enumerateChildNodes { node, _ in
                if node.light?.type == .directional { hasShadows = node.light?.castsShadow == true }
            }
            #expect(hasShadows == (style == .realistic))
        }
    }

    @Test func castleRoomGraphAndSnapshotDetails() {
        let snapshot = MockWorldSnapshot.make()
        for room in CastleRoom.allCases {
            for link in CastleRooms.links(room) {
                #expect(CastleRooms.links(link.target).contains { $0.target == room })
            }
            for style in VisualStyle.allCases {
                let scene = CastleInteriorBuilder(snapshot: snapshot, style: style, room: room).build()
                for link in CastleRooms.links(room) {
                    #expect(scene.rootNode.childNode(withName: "select:" + link.target.rawValue, recursively: true) != nil)
                }
            }
        }
        var snapshot2 = snapshot
        snapshot2.season.weather = .rain
        snapshot2.castle.bridge = .open
        let rain = SceneBuilder(snapshot: snapshot2, style: .lowPoly).build()
        let closed = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        #expect(rain.rootNode.childNode(withName: "weather", recursively: true)?.particleSystems?.isEmpty == false)
        #expect(rain.rootNode.childNode(withName: "drawbridge", recursively: true)?.eulerAngles.x != closed.rootNode.childNode(withName: "drawbridge", recursively: true)?.eulerAngles.x)
    }

    @MainActor @Test func interactionOnRenderedView() throws {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
        var snapshot = MockWorldSnapshot.make()
        let villagerPoint = snapshot.roads.max { $0.x < $1.x }!
        snapshot.workers[0].position = villagerPoint
        view.update(snapshot: snapshot, style: .lowPoly)
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
        let scene = try #require(view.scene)
        let castle = try #require(scene.rootNode.childNode(withName: "select:__castle__", recursively: true))
        let point3 = view.projectPoint(castle.convertPosition(SCNVector3(0, 1.3, 0), to: nil))
        let point = NSPoint(x: point3.x, y: point3.y)
        var selected: String?
        view.onSelect = { selected = $0 }
        func event(_ type: NSEvent.EventType, _ location: NSPoint) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: location, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        view.mouseDown(with: event(.leftMouseDown, point))
        view.mouseUp(with: event(.leftMouseUp, point))
        #expect(selected == "__castle__")
        let house = try #require(scene.rootNode.childNode(withName: "select:house:1", recursively: true))
        let housePoint3 = view.projectPoint(house.convertPosition(SCNVector3(0, 1.3, 0), to: nil))
        let housePoint = NSPoint(x: housePoint3.x, y: housePoint3.y)
        view.mouseDown(with: event(.leftMouseDown, housePoint))
        view.mouseUp(with: event(.leftMouseUp, housePoint))
        #expect(selected == "house:1")
        let villager = try #require(scene.rootNode.childNode(withName: "select:worker:1", recursively: true))
        let workerPoint3 = view.projectPoint(villager.convertPosition(SCNVector3(0, 0.7, 0), to: nil))
        let workerPoint = NSPoint(x: workerPoint3.x, y: workerPoint3.y)
        view.mouseDown(with: event(.leftMouseDown, workerPoint))
        view.mouseUp(with: event(.leftMouseUp, workerPoint))
        #expect(selected == "worker:1")
        let camera = try #require(view.pointOfView)
        let before = camera.position
        view.mouseDown(with: event(.leftMouseDown, NSPoint(x: 300, y: 300)))
        view.mouseDragged(with: event(.leftMouseDragged, NSPoint(x: 360, y: 330)))
        view.mouseUp(with: event(.leftMouseUp, NSPoint(x: 360, y: 330)))
        #expect(camera.position.x != before.x || camera.position.z != before.z)
        let originalScale = try #require(camera.camera).orthographicScale
        let cgScroll = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: 20, wheel2: 0, wheel3: 0))
        let zoomEvent = try #require(NSEvent(cgEvent: cgScroll))
        view.scrollWheel(with: zoomEvent)
        #expect(try #require(camera.camera).orthographicScale < originalScale)
        let interior = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .throneRoom).build()
        view.scene = interior
        view.pointOfView = interior.rootNode.childNode(withName: "mapCamera", recursively: false)
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        let door = try #require(interior.rootNode.childNode(withName: "select:kitchen", recursively: true))
        let doorPoint3 = view.projectPoint(door.convertPosition(SCNVector3(0, 1, 0.2), to: nil))
        let doorPoint = NSPoint(x: doorPoint3.x, y: doorPoint3.y)
        view.mouseDown(with: event(.leftMouseDown, doorPoint))
        view.mouseUp(with: event(.leftMouseUp, doorPoint))
        #expect(selected == "kitchen")
        window.close()
    }

    @Test func roadCellsAndWinterSurfaces() throws {
        var snapshot = MockWorldSnapshot.make()
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let tiles = scene.rootNode.childNodes.filter { $0.name == "road" || $0.name == "square" }
        #expect(tiles.count == snapshot.roads.count)
        #expect(tiles.filter { $0.name == "square" }.count == snapshot.squareCells.count)
        for cell in snapshot.roads {
            #expect(tiles.contains { $0.position.x == CGFloat(cell.x) && $0.position.z == CGFloat(cell.y) })
        }
        let first = try #require(tiles.first { $0.name == "road" })
        let summerColor = first.geometry?.firstMaterial?.diffuse.contents as? NSColor
        snapshot.season.hasSnowCover = true
        let winter = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let winterColor = winter.rootNode.childNodes.first { $0.name == "road" }?.geometry?.firstMaterial?.diffuse.contents as? NSColor
        #expect(summerColor != winterColor)
        let bridge = try #require(scene.rootNode.childNode(withName: "drawbridge", recursively: true))
        #expect(abs(bridge.position.x - CGFloat(snapshot.castle.position.x)) < 0.01)
    }

    @MainActor @Test func realEngineClockAndMockFallback() {
        let controller = EngineController(seed: 42)
        #expect(!controller.isMock)
        #expect(controller.snapshot.schemaVersion == 7)
        let engine = GameEngine(seed: 42)
        controller.advanceElapsed(1)
        let expected = engine.advance(minutes: 4)
        #expect(controller.snapshot.dayProgress == expected.dayProgress)
        #expect(controller.snapshot.roads == expected.roads)
        controller.togglePause()
        let paused = controller.snapshot.dayProgress
        controller.advanceElapsed(5)
        #expect(controller.snapshot.dayProgress == paused)
        #expect(controller.snapshot.isPaused)
        controller.setSpeed(2)
        controller.togglePause()
        controller.advanceElapsed(1)
        let next = engine.advance(minutes: 10)
        #expect(controller.snapshot.dayProgress == next.dayProgress)
        #expect(controller.snapshot.speed == 2)
        let mock = EngineController(useMock: true)
        #expect(mock.isMock)
        #expect(mock.snapshot.workers.contains { $0.name == "Tom" })
        let initialDay = mock.snapshot.day
        mock.advanceElapsed(300)
        #expect(mock.snapshot.day == initialDay + 1)
    }

    @MainActor @Test func eventsAreDeduplicatedAndDismissible() {
        let controller = EngineController(useMock: true)
        let event = controller.snapshot.newEvents[0]
        #expect(controller.events.count == 1)
        #expect(controller.notification?.id == event.id)
        controller.ingest([event, event])
        #expect(controller.events.count == 1)
        controller.dismissNotification()
        #expect(controller.notification == nil)
    }

    @MainActor @Test func routeAnimationUsesEngineWaypoints() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var before = MockWorldSnapshot.make()
        let cells = before.roads.filter { $0.x == before.castle.position.x }.sorted { $0.y < $1.y }
        #expect(cells.count >= 3)
        let route = Array(cells.prefix(3))
        before.workers[0].position = route[0]
        before.workers[0].route = route
        before.workers[0].insideBuildingID = nil
        view.update(snapshot: before, style: .lowPoly)
        var after = before
        after.dayProgress += 0.01
        after.workers[0].position = route[2]
        after.workers[0].route = [route[2]]
        view.update(snapshot: after, style: .lowPoly)
        let node = try #require(view.scene?.rootNode.childNode(withName: "workerID:1", recursively: false))
        #expect(node.position.x == CGFloat(route[0].x))
        #expect(node.position.z == CGFloat(route[0].y))
        #expect(node.hasActions)
    }

}
