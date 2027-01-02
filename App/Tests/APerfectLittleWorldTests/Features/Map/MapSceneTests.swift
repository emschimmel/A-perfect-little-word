import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct MapSceneTests {
    @Test
    func walkingIntoAHouseDoorSelectsOnlyTheUnobstructedEntrance() throws {
        let scene = SceneBuilder(snapshot: MockWorldSnapshot.make(), style: .lowPoly).build()
        let root = scene.rootNode
        let house = try #require(root.childNode(withName: "select:house:1", recursively: true))
        let entrance = try #require(house.childNode(withName: "walkEntrance", recursively: true))
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = root.childNode(withName: "mapCamera", recursively: true)
        _ = renderer.snapshot(atTime: 0, with: CGSize(width: 32, height: 32), antialiasingMode: .none)
        let start = entrance.convertPosition(SCNVector3(0, 0, 0.13), to: root)
        let next = entrance.convertPosition(SCNVector3(0, 0, 0.08), to: root)
        #expect(WalkAutomaticEntrance.buildingID(root: root, from: start, to: next) == 1)
        #expect(WalkAutomaticEntrance.buildingID(root: root, from: next, to: start) == nil)
        let obstruction = SCNNode(geometry: SCNBox(width: 0.3, height: 0.5, length: 0.02, chamferRadius: 0))
        obstruction.position = entrance.convertPosition(SCNVector3(0, 0, 0.1), to: root)
        root.addChildNode(obstruction)
        _ = renderer.snapshot(atTime: 1, with: CGSize(width: 32, height: 32), antialiasingMode: .none)
        #expect(WalkAutomaticEntrance.buildingID(root: root, from: start, to: next) == nil)
    }

    @Test func fairStallDisplaysOnlyItsSelectedProduct() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.fair?.isFairWeek = true
        let decoder = JSONDecoder()
        for product in FairFoodProduct.allCases {
            snapshot.fair?.stallProducts = try decoder.decode([FairFoodStallProductView].self, from: Data("""
            [{"side":"west","product":"\(product.rawValue)"},{"side":"east","product":"fries"}]
            """.utf8))
            let stall = try #require(FairFoodStallScenery.make(snapshot: snapshot, appearance: .red))
            #expect(stall.childNode(withName: "stallProduct:\(product.rawValue)", recursively: true) != nil)
            for other in FairFoodProduct.allCases where other != product {
                #expect(stall.childNode(withName: "stallProduct:\(other.rawValue)", recursively: true) == nil)
            }
        }
        snapshot.fair?.stallProducts = nil
        let unknown = try #require(FairFoodStallScenery.make(snapshot: snapshot, appearance: .red))
        #expect(!unknown.childNodes.contains { $0.name?.hasPrefix("stallProduct:") == true })
        snapshot.fair?.isFairWeek = false
        #expect(FairFoodStallScenery.make(snapshot: snapshot, appearance: .red) == nil)
    }

    @Test func fairSceneryFingerprintChangesWithProduct() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.fair?.isFairWeek = true
        snapshot.fair?.siteAvailability = try JSONDecoder().decode(FairSiteAvailabilityView.self, from: Data("""
        {"status":"reserved","site":{"origin":{"x":0,"y":20},"width":14,"depth":9,
        "coasterCenter":{"x":4,"y":23},"carouselCenter":{"x":11,"y":23}}}
        """.utf8))
        _ = try #require(FairSiteScenery.site(in: snapshot))
        func fingerprint(_ snapshot: WorldSnapshot) -> Int {
            var hasher = Hasher()
            FairSiteScenery.hash(snapshot, into: &hasher)
            return hasher.finalize()
        }
        snapshot.fair?.stallProducts = try JSONDecoder().decode([FairFoodStallProductView].self, from: Data("""
        [{"side":"west","product":"popcorn"}]
        """.utf8))
        let before = fingerprint(snapshot)
        snapshot.fair?.stallProducts = try JSONDecoder().decode([FairFoodStallProductView].self, from: Data("""
        [{"side":"west","product":"iceCream"}]
        """.utf8))
        #expect(fingerprint(snapshot) != before)
    }

    @Test func playfulMapKeepsGridPositionsAndAddsVisualDetail() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.season.hasSnowCover = false
        snapshot.workers[0].position = snapshot.roads[0]
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let house = try #require(scene.rootNode.childNode(withName: "select:house:1", recursively: true))
        #expect(house.position.x == CGFloat(snapshot.houses[0].position.x))
        #expect(house.position.z == CGFloat(snapshot.houses[0].position.y))
        #expect(abs(house.scale.x - 0.64) < 0.0001)
        let wall = try #require(house.childNodes.first?.geometry as? SCNBox)
        #expect(wall.width > 0 && wall.height > 0)
        let person = try #require(scene.rootNode.childNode(withName: "mapFigure:worker:1", recursively: true))
        #expect(person.childNodes.filter { $0.name == "villagerEye" }.count == 2)
        #expect(scene.rootNode.childNode(withName: "sidewalk", recursively: true) != nil)
        #expect(scene.rootNode.childNode(withName: "streetLamp", recursively: true) != nil)
        #expect(scene.rootNode.childNode(withName: "villageGarden", recursively: true) != nil)
        for index in 1...5 {
            snapshot.houses[0].appearance.layoutIndex = index
            snapshot.houses[0].appearance.houseSkinIndex = index
            for type in BuildingType.allCases where type != .main && type != .house && type != .market {
                snapshot.buildings[0].type = type
                snapshot.buildings[0].appearance.layoutIndex = index
                let variant = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
                let variantHouse = try #require(variant.rootNode.childNode(withName: "select:house:1", recursively: true))
                let workplace = try #require(variant.rootNode.childNode(withName: "select:building:101", recursively: true))
                #expect(variantHouse.childNode(withName: "themedDesign:house:\(index)", recursively: false)?.childNodes.isEmpty == false)
                switch type {
                case .farmPlants:
                    #expect(workplace.childNode(withName: "plantFarmRows", recursively: false)?.childNodes.isEmpty == false)
                case .farmAnimals:
                    #expect(workplace.childNode(withName: "farmFenceRail", recursively: false) != nil)
                case .chickenCoop:
                    #expect(workplace.childNode(withName: "coopRun", recursively: false) != nil)
                default:
                    #expect(workplace.childNode(withName: "themedDesign:\(type.rawValue):\(index)", recursively: false)?.childNodes.isEmpty == false)
                }
            }
        }
    }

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
        let dayLamp = summer.rootNode.childNode(withName: "lampGlass", recursively: true)
        let nightLamp = winter.rootNode.childNode(withName: "lampGlass", recursively: true)
        #expect(dayLamp?.geometry?.firstMaterial?.emission.contents as? NSColor != nightLamp?.geometry?.firstMaterial?.emission.contents as? NSColor)
    }

    @Test func parkedBusFacesAlongItsRoadApproach() throws {
        let snapshot = MockWorldSnapshot.make()
        let service = try #require(snapshot.busService)
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let direction = try #require(scene.rootNode.childNode(withName: "busDirection", recursively: true))
        let dx = CGFloat(service.station.x - service.stationRoad.x)
        let dz = CGFloat(service.station.y - service.stationRoad.y)
        #expect(abs(direction.eulerAngles.y - atan2(dx, dz)) < 1e-6)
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

    @Test func bridgeTransitionSurvivesSceneReplacementAndPausing() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.bridge = .closed
        let closed = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        snapshot.castle.bridge = .opening
        snapshot.isPaused = true
        let opening = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        BridgePresentation.transfer(from: closed, to: opening, snapshot: snapshot)
        let bridge = try #require(opening.rootNode.childNode(withName: "drawbridge", recursively: true))
        #expect(opening.isPaused)
        #expect(bridge.action(forKey: "bridgeTransition") != nil)
        #expect(abs(bridge.eulerAngles.x + .pi / 2) < 0.001)
        #expect(bridge.childNodes.contains { $0.geometry != nil })
        let duration = try #require(bridge.action(forKey: "bridgeTransition")).duration
        snapshot.isPaused = false
        snapshot.speed = 2
        let fast = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        BridgePresentation.transfer(from: nil, to: fast, snapshot: snapshot)
        let fastBridge = try #require(fast.rootNode.childNode(withName: "drawbridge", recursively: true))
        let fastDuration = try #require(fastBridge.action(forKey: "bridgeTransition")).duration
        #expect(abs(duration / 2 - fastDuration) < 0.0001)
        snapshot.castle.bridge = .closing
        let closing = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        BridgePresentation.transfer(from: nil, to: closing, snapshot: snapshot)
        let closingBridge = try #require(closing.rootNode.childNode(withName: "drawbridge", recursively: true))
        #expect(closingBridge.action(forKey: "bridgeTransition") != nil)
        #expect(abs(closingBridge.eulerAngles.x - DrawbridgeGeometry.loweredAngle) < 0.001)
    }

    @MainActor @Test func interactionOnRenderedView() throws {
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        // Swift owns this window; AppKit must not release it a second time on close.
        window.isReleasedWhenClosed = false
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        defer {
            view.isPlaying = false
            view.onSelect = nil
            view.scene = nil
            window.contentView = nil
            window.orderOut(nil)
            window.close()
        }
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
        var snapshot = MockWorldSnapshot.make()
        let villagerPoint = snapshot.roads.max { $0.x < $1.x }!
        snapshot.workers[0].position = villagerPoint
        var queenPoint = villagerPoint
        queenPoint.x += 3
        snapshot.castle.queenPosition = queenPoint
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
        let villager = try #require(scene.rootNode.childNode(withName: "mapFigure:worker:1", recursively: true))
        let workerPoint3 = view.projectPoint(villager.convertPosition(SCNVector3(0, 0.7, 0), to: nil))
        let workerPoint = NSPoint(x: workerPoint3.x, y: workerPoint3.y)
        selected = nil
        view.mouseDown(with: event(.leftMouseDown, workerPoint))
        view.mouseUp(with: event(.leftMouseUp, workerPoint))
        #expect(selected != "worker:1")
        let queen = try #require(scene.rootNode.childNode(withName: "select:__queen__", recursively: true))
        let queenPoint3 = view.projectPoint(queen.convertPosition(SCNVector3(0, 0.74, 0), to: nil))
        let queenScreenPoint = NSPoint(x: queenPoint3.x, y: queenPoint3.y)
        view.mouseDown(with: event(.leftMouseDown, queenScreenPoint))
        view.mouseUp(with: event(.leftMouseUp, queenScreenPoint))
        #expect(selected == "__queen__")
        view.applyCamera(zoom: 7, rotation: .pi / 2, lowAngle: false, resetVersion: 0)
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        let rotatedQueenPoint = view.projectPoint(queen.convertPosition(SCNVector3(0, 0.74, 0), to: nil))
        selected = nil
        let rotatedPoint = NSPoint(x: rotatedQueenPoint.x, y: rotatedQueenPoint.y)
        view.mouseDown(with: event(.leftMouseDown, rotatedPoint))
        view.mouseUp(with: event(.leftMouseUp, rotatedPoint))
        #expect(selected == "__queen__")
        let camera = try #require(view.pointOfView)
        let before = camera.position
        view.mouseDown(with: event(.leftMouseDown, NSPoint(x: 300, y: 300)))
        view.mouseDragged(with: event(.leftMouseDragged, NSPoint(x: 360, y: 330)))
        view.mouseUp(with: event(.leftMouseUp, NSPoint(x: 360, y: 330)))
        #expect(camera.position.x != before.x || camera.position.z != before.z)
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        let beforeVerticalDrag = view.projectPoint(SCNVector3(0, 0, 0)).y
        view.mouseDown(with: event(.leftMouseDown, NSPoint(x: 400, y: 300)))
        view.mouseDragged(with: event(.leftMouseDragged, NSPoint(x: 400, y: 350)))
        view.mouseUp(with: event(.leftMouseUp, NSPoint(x: 400, y: 350)))
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        let afterVerticalDrag = view.projectPoint(SCNVector3(0, 0, 0)).y
        #expect(afterVerticalDrag > beforeVerticalDrag)
        let originalScale = try #require(camera.camera).orthographicScale
        let cgScroll = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 2, wheel2: 0, wheel3: 0))
        cgScroll.flags = .maskControl
        let zoomEvent = try #require(NSEvent(cgEvent: cgScroll))
        view.scrollWheel(with: zoomEvent)
        #expect(try #require(camera.camera).orthographicScale < originalScale)
        let interior = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .throneRoom).build()
        view.scene = interior
        view.pointOfView = interior.rootNode.childNode(withName: "mapCamera", recursively: false)
        view.display()
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        let door = try #require(interior.rootNode.childNode(withName: "select:courtyard", recursively: true))
        let doorPoint3 = view.projectPoint(door.convertPosition(SCNVector3(0, 1, 0.2), to: nil))
        let doorPoint = NSPoint(x: doorPoint3.x, y: doorPoint3.y)
        view.mouseDown(with: event(.leftMouseDown, doorPoint))
        view.mouseUp(with: event(.leftMouseUp, doorPoint))
        #expect(selected == "courtyard")
    }

    @Test func roadCellsAndWinterSurfaces() throws {
        var snapshot = MockWorldSnapshot.make()
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let tiles = scene.rootNode.childNodes.filter { $0.name == "road" || $0.name == "square" }
        #expect(tiles.filter { $0.name == "square" }.count == snapshot.squareCells.count)
        for cell in snapshot.roads {
            #expect(tiles.contains { tile in
                if tile.position.x == CGFloat(cell.x) && tile.position.z == CGFloat(cell.y) { return true }
                guard let plane = tile.geometry as? SCNPlane else { return false }
                return abs(tile.position.x - CGFloat(cell.x)) <= plane.width / 2 &&
                    abs(tile.position.z - CGFloat(cell.y)) <= plane.height / 2
            })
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

    @MainActor @Test func realEngineClockAdvances() {
        let controller = EngineController(seed: 42)
        #expect(controller.snapshot.schemaVersion == 99)
        let engine = GameEngine(seed: 42)
        controller.advanceElapsed(1)
        let expected = engine.advance(minutes: 1)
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
        let next = engine.advance(minutes: 3)
        #expect(controller.snapshot.dayProgress == next.dayProgress)
        #expect(controller.snapshot.speed == 2)
    }

    @MainActor @Test func eventsAreDeduplicatedAndDismissible() throws {
        let suite = "map-scene-events-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        let controller = EngineController(seed: 42, preferences: preferences)
        var event = try #require(MockWorldSnapshot.make().newEvents.first)
        event.id = Int64.max
        let initialEventCount = controller.events.count

        controller.ingest([event, event])
        #expect(controller.events.count == initialEventCount + 1)
        #expect(controller.notification?.id == event.id)
        controller.ingest([event])
        #expect(controller.events.count == initialEventCount + 1)
        controller.dismissNotification()
        #expect(!controller.notifications.contains { $0.id == event.id })
        #expect(controller.events.count == initialEventCount + 1)
    }



    @MainActor @Test func sceneUsesSnapshotProgressAcrossRefreshes() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        var start = snapshot.roads[0]
        start.x = 0
        start.y = 0
        var end = start
        end.x = 2
        snapshot.workers[0].position = start
        snapshot.workers[0].insideBuildingID = nil
        snapshot.workers[0].route = [start, end]
        snapshot.workers[0].routeProgress = 0.25
        snapshot.workers[0].routeStepMinutes = [12]
        view.update(snapshot: snapshot, style: .lowPoly)
        let first = try #require(view.scene?.rootNode.childNode(withName: "workerID:1", recursively: false))
        #expect(first.position.x == 0.5 && first.position.z == 0)
        #expect(!first.hasActions)

        snapshot.workers[0].routeProgress = 0.5
        snapshot.dayProgress += 1.0 / 1440
        view.update(snapshot: snapshot, style: .lowPoly)
        let refreshed = try #require(view.scene?.rootNode.childNode(withName: "workerID:1", recursively: false))
        #expect(refreshed.position.x == 1 && refreshed.position.z == 0)
        #expect(!refreshed.hasActions)
    }

    @MainActor @Test func animalsFollowSnapshotRoutesAndDisappearWhenAbsent() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        let start = snapshot.roads[0]
        var end = start; end.x += 2
        var cat = try #require(snapshot.animals.first { $0.kind == .cat })
        cat.position = start; cat.route = [start, end]
        cat.routeProgress = 0.25; cat.routeStepMinutes = [12]
        var mouse = try #require(snapshot.animals.first { $0.kind == .mouse })
        mouse.position = start; mouse.route = []
        var birds = [AnimalView]()
        for (index, kind) in [AnimalKind.rooster, .hen, .chick].enumerated() {
            var bird = cat; bird.id = Int64(900 + index); bird.kind = kind
            birds.append(bird)
        }
        var hidden = cat; hidden.id = 999; hidden.position = nil
        snapshot.animals = [cat, mouse] + birds + [hidden]
        snapshot.isPaused = false; snapshot.speed = 1
        view.update(snapshot: snapshot, style: .lowPoly)
        let root = try #require(view.scene?.rootNode)
        let catNode = try #require(root.childNode(withName: "animalID:\(cat.id)", recursively: false))
        #expect(abs(catNode.position.x - CGFloat(start.x) - 0.5) < 0.001)
        #expect(root.childNodes.filter { $0.name?.hasPrefix("animalID:") == true }.count == 5)
        for kind in AnimalKind.allCases {
            #expect(root.childNode(withName: "animal:\(kind.rawValue)", recursively: true) != nil)
        }
        view.renderer(view, updateAtTime: 100)
        view.renderer(view, updateAtTime: 100.5)
        let elapsedMinutes = min(1, 0.5 * Double(Balance.minutesPerDay) /
                                 Balance.realSecondsPerDay * snapshot.speed)
        let expectedCatX = CGFloat(start.x) +
            CGFloat(2 * (cat.routeProgress + elapsedMinutes / cat.routeStepMinutes[0]))
        #expect(abs(catNode.position.x - expectedCatX) < 0.001)
        #expect(root.childNode(withName: "animalID:\(mouse.id)", recursively: false)?.position.x == CGFloat(start.x))

        snapshot.isPaused = true; snapshot.animals.removeAll { $0.id == mouse.id }
        snapshot.animals[0].routeProgress = 0.5
        view.update(snapshot: snapshot, style: .lowPoly)
        let refreshed = try #require(view.scene?.rootNode)
        let pausedCat = try #require(refreshed.childNode(withName: "animalID:\(cat.id)", recursively: false))
        #expect(refreshed.childNode(withName: "animalID:\(mouse.id)", recursively: false) == nil)
        view.renderer(view, updateAtTime: 200)
        view.renderer(view, updateAtTime: 210)
        #expect(abs(pausedCat.position.x - CGFloat(start.x) - 1) < 0.001)
    }

}
