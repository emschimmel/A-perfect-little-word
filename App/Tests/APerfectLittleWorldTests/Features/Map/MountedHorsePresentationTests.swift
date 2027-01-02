import SceneKit
import Testing
import GameCore
@testable import APerfectLittleWorld

struct MountedHorsePresentationTests {
    @Test
    func postAndTelephoneBoothHaveVisitorRelativeHeights() throws {
        let snapshot = MockWorldSnapshot.make()
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let house = try #require(snapshot.houses.first)
        let post = try #require(root.childNode(withName: "hitchPost:house:\(house.id)", recursively: false))
        let booth = try #require(root.childNodes.first { $0.name?.hasPrefix("telephoneBooth:") == true })
        func height(_ node: SCNNode) -> CGFloat {
            let bounds = node.boundingBox
            let bottom = node.convertPosition(bounds.min, to: root)
            let top = node.convertPosition(bounds.max, to: root)
            return top.y - bottom.y
        }
        #expect(abs(height(post) - WalkAvatar.height * 0.5) < 0.001)
        #expect(abs(height(booth) - WalkAvatar.height * 1.2) < 0.001)
        let ring = try #require(post.childNode(withName: "hitchRing", recursively: false))
        #expect(ring.position.y < height(post))
    }

    @Test
    func hitchingPostsArePlacedOutsideEveryStarterBuilding() throws {
        let snapshot = MockWorldSnapshot.make()
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let root = scene.rootNode
        let obstacles = WalkCollision(root: root, visitorRadius: 0.12)
        for house in snapshot.houses {
            let post = try #require(root.childNode(withName: "hitchPost:house:\(house.id)", recursively: false))
            let houseNode = try #require(root.childNode(withName: "select:house:\(house.id)", recursively: false))
            let entrance = try #require(houseNode.childNode(withName: "walkEntrance", recursively: true))
            let door = root.convertPosition(entrance.worldPosition, from: nil)
            let center = houseNode.position
            let dx = door.x - center.x, dz = door.z - center.z
            let distance = hypot(dx, dz)
            let forward = ((post.position.x - center.x) * dx + (post.position.z - center.z) * dz) / distance
            let lateral = abs((post.position.x - center.x) * dz - (post.position.z - center.z) * dx) / distance
            #expect(forward > distance)
            #expect(lateral >= 0.35)
            #expect(!obstacles.allows(x: post.position.x, z: post.position.z))
        }
        for building in snapshot.buildings {
            let post = try #require(root.childNode(withName: "hitchPost:building:\(building.id)", recursively: false))
            let buildingNode = try #require(root.childNode(withName: "select:building:\(building.id)", recursively: false))
            let marker = buildingNode.childNode(withName: "marketNameEntrance", recursively: true)
            let door = buildingNode.childNode(withName: "walkEntrance", recursively: true)
            let facingNode = marker ?? buildingNode
            let entrance = door.map { root.convertPosition($0.worldPosition, from: nil) }
                ?? facingNode.convertPosition(SCNVector3(0, 0, marker == nil ? 0.6 : 0.72), to: root)
            let dx = entrance.x - buildingNode.position.x
            let dz = entrance.z - buildingNode.position.z
            let forward = (post.position.x - buildingNode.position.x) * dx
                + (post.position.z - buildingNode.position.z) * dz
            #expect(forward > dx * dx + dz * dz)
        }
        let castle = try #require(root.childNode(withName: "select:__castle__", recursively: false))
        let castleDoor = try #require(castle.childNode(withName: "castleEntranceTarget", recursively: true))
        let castlePost = try #require(root.childNode(withName: "hitchPost:castle", recursively: false))
        let localCastleDoor = castle.convertPosition(castleDoor.worldPosition, from: nil)
        let localCastlePost = castle.convertPosition(castlePost.position, from: root)
        #expect(localCastlePost.z > localCastleDoor.z)
        if snapshot.hotel != nil {
            #expect(root.childNode(withName: "hitchPost:hotel", recursively: false) != nil)
        }
        if let station = snapshot.trainStation {
            #expect(root.childNode(withName: "hitchPost:station:\(station.id)", recursively: false) != nil)
        }
    }

    @Test
    func houseHitchingPostsFollowTheEntranceInEveryDirection() throws {
        var snapshot = MockWorldSnapshot.make()
        let house = try #require(snapshot.houses.first)
        snapshot.houses = [house]
        snapshot.buildings = []
        snapshot.hotel = nil
        snapshot.trainStation = nil
        snapshot.castle.position = GridPoint(x: house.position.x + 100, y: house.position.y + 100)
        for angle: CGFloat in [0, .pi / 2, .pi, -.pi / 2] {
            let root = SCNNode()
            let building = SCNNode()
            building.name = "select:house:\(house.id)"
            building.position = SCNVector3(CGFloat(house.position.x), 0, CGFloat(house.position.y))
            building.eulerAngles.y = angle
            let body = SCNNode(geometry: SCNBox(width: 0.6, height: 0.5, length: 0.6, chamferRadius: 0))
            body.position.y = 0.25
            building.addChildNode(body)
            let door = SCNNode()
            door.name = "walkEntrance"
            door.position = SCNVector3(0, 0.2, 0.32)
            building.addChildNode(door)
            root.addChildNode(building)
            WalkHitchingPostLayout.addPosts(to: root, snapshot: snapshot)
            let post = try #require(root.childNode(withName: "hitchPost:house:\(house.id)", recursively: false))
            let local = building.convertPosition(post.position, from: root)
            #expect(local.z > door.position.z)
            #expect(abs(local.x) >= 0.35)
            let approach = building.convertPosition(SCNVector3(0, 0, 0.46), to: root)
            let beyond = building.convertPosition(SCNVector3(0, 0, 1.2), to: root)
            let collision = WalkCollision(root: root, visitorRadius: 0.12)
            #expect(collision.allows(x: beyond.x, z: beyond.z, fromX: approach.x, fromZ: approach.z))
        }
    }

    @Test
    func workplaceHitchingPostsFollowTheEntranceInEveryDirection() throws {
        var snapshot = MockWorldSnapshot.make()
        let workplace = try #require(snapshot.buildings.first)
        snapshot.houses = []
        snapshot.buildings = [workplace]
        snapshot.hotel = nil
        snapshot.trainStation = nil
        for angle: CGFloat in [0, .pi / 2, .pi, -.pi / 2] {
            let root = SCNNode()
            let building = SCNNode()
            building.name = "select:building:\(workplace.id)"
            building.position = SCNVector3(CGFloat(workplace.position.x), 0, CGFloat(workplace.position.y))
            building.eulerAngles.y = angle
            let body = SCNNode(geometry: SCNBox(width: 0.6, height: 0.5, length: 0.6, chamferRadius: 0))
            body.position.y = 0.25
            building.addChildNode(body)
            let door = SCNNode()
            door.name = "walkEntrance"
            door.position = SCNVector3(0, 0.2, 0.32)
            building.addChildNode(door)
            root.addChildNode(building)
            WalkHitchingPostLayout.addPosts(to: root, snapshot: snapshot)
            let post = try #require(root.childNode(withName: "hitchPost:building:\(workplace.id)", recursively: false))
            let local = building.convertPosition(post.position, from: root)
            #expect(local.z > door.position.z)
            #expect(abs(local.x) >= 0.35)
        }
    }

    @Test
    func generatedVillagesPlaceHousePostsAtTheFront() throws {
        for seed in [1, 12, 42, 1337] as [UInt64] {
            let snapshot = GameEngine(seed: seed).snapshot
            let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
            for house in snapshot.houses {
                let building = try #require(root.childNode(withName: "select:house:\(house.id)", recursively: false))
                let door = try #require(building.childNode(withName: "walkEntrance", recursively: true))
                let post = try #require(root.childNode(withName: "hitchPost:house:\(house.id)", recursively: false))
                let local = building.convertPosition(post.position, from: root)
                let localDoor = building.convertPosition(door.worldPosition, from: nil)
                #expect(local.z > localDoor.z)
            }
        }
    }

    @MainActor @Test
    func whistledHorseActuallyLeavesMeadowAndApproachesVisitor() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.meadows = [try JSONDecoder().decode(MeadowView.self, from: Data("""
            {"id":700,"name":"Meadow","position":{"x":12,"y":12},
             "horseIDs":[51,52,53],"horseNames":["A","B","C"]}
            """.utf8))]
        let view = MapSceneView(frame: .zero)
        defer { view.stopWalkPresentation() }
        view.initialWalkPosition = GridPoint(x: 12, y: 15)
        view.update(snapshot: snapshot, style: .lowPoly)
        let walk = WalkModeState()
        walk.isActive = true
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        let root = try #require(view.scene?.rootNode)
        let horse = try #require(root.childNode(withName: "walkMeadowHorse:52", recursively: true))
        let start = root.convertPosition(horse.worldPosition, from: nil)
        let visitor = try #require(view.pointOfView).position
        walk.callFavoriteHorse(52)
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        let startTime = ProcessInfo.processInfo.systemUptime
        for tick in 1...600 {
            view.advanceMeadowHorseReturns(now: startTime + Double(tick) / 30)
        }
        let end = horse.position
        #expect(view.isFollowingHorse(52))
        #expect(hypot(end.x - start.x, end.z - start.z) > 0.5)
        #expect(hypot(end.x - visitor.x, end.z - visitor.z) <
                hypot(start.x - visitor.x, start.z - visitor.z))
    }

    @MainActor @Test
    func whistleRequiresFavoriteAndOutdoorWalkMode() {
        let walk = WalkModeState()
        walk.callFavoriteHorse(52)
        #expect(walk.meadowHorseAction == nil)
        walk.isActive = true
        walk.callFavoriteHorse(nil)
        #expect(walk.meadowHorseAction == nil)
        walk.enterBuilding(105)
        walk.callFavoriteHorse(52)
        #expect(walk.meadowHorseAction == nil)
        walk.leaveBuilding()
        walk.callFavoriteHorse(52)
        #expect(walk.meadowHorseAction?.id == 52)
        #expect(walk.meadowHorseAction?.action == .whistle)
        #expect(!WalkWhistleShape().path(in: CGRect(x: 0, y: 0, width: 20, height: 20)).isEmpty)
    }

    @MainActor @Test
    func tiedHorseStaysThroughBuildingEntryAndRefreshAndWhistleUntiesIt() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.meadows = [try JSONDecoder().decode(MeadowView.self, from: Data("""
            {"id":700,"name":"Meadow","position":{"x":40,"y":40},
             "horseIDs":[52],"horseNames":["Horse"]}
            """.utf8))]
        let view = MapSceneView(frame: .zero)
        defer { view.stopWalkPresentation() }
        view.update(snapshot: snapshot, style: .lowPoly)
        let walk = WalkModeState()
        walk.isActive = true
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        view.canWhistleFavoriteHorse = true
        walk.meadowHorseAction = (id: 52, action: .whistle)
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        let oldRoot = try #require(view.scene?.rootNode)
        let horse = try #require(oldRoot.childNode(withName: "walkMeadowHorseWaiting:52", recursively: true))
        let post = SCNNode()
        post.name = "hitchPost:test"
        post.position = SCNVector3(horse.position.x + 0.6, 0, horse.position.z)
        let ring = SCNNode()
        ring.name = "hitchRing"
        ring.position = SCNVector3(0, 0.135, 0.03)
        post.addChildNode(ring)
        oldRoot.addChildNode(post)
        view.tieHorse(to: post, root: oldRoot)
        #expect(!view.isFollowingHorse(52))
        let rope = try #require(oldRoot.childNode(withName: "walkHorseTether", recursively: false))
        let cylinder = try #require(rope.geometry as? SCNCylinder)
        let endpoint = rope.simdPosition + rope.simdOrientation.act(SIMD3<Float>(0, Float(cylinder.height / 2), 0))
        #expect(simd_distance(endpoint, ring.simdWorldPosition) < 0.001)

        walk.enterBuilding(105)
        view.advanceMeadowHorseReturns()
        #expect(horse.parent === oldRoot)
        #expect(oldRoot.childNode(withName: "walkHorseTether", recursively: false) != nil)
        let newRoot = SCNNode()
        let replacementPost = SCNNode()
        replacementPost.name = "hitchPost:test"
        replacementPost.position = post.position
        newRoot.addChildNode(replacementPost)
        view.preserveTransientMeadowHorses(from: oldRoot, to: newRoot)
        #expect(horse.parent === newRoot)
        #expect(newRoot.childNode(withName: "walkHorseTether", recursively: false) != nil)

        view.preserveTransientMeadowHorses(from: newRoot, to: oldRoot)
        walk.leaveBuilding()
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        walk.meadowHorseAction = (id: 52, action: .whistle)
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        #expect(view.isFollowingHorse(52))
        #expect(oldRoot.childNode(withName: "walkHorseTether", recursively: false) == nil)
        #expect(oldRoot.childNode(withName: "walkMeadowHorseWaiting:52", recursively: false) === horse)
    }

    @MainActor @Test
    func whistledHorseIsNotDuplicatedAndReturnsWhenVisitorEntersBuilding() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.meadows = [try JSONDecoder().decode(MeadowView.self, from: Data("""
            {"id":700,"name":"Meadow","position":{"x":40,"y":40},
             "horseIDs":[52],"horseNames":["Horse"]}
            """.utf8))]
        let view = MapSceneView(frame: .zero)
        defer { view.stopWalkPresentation() }
        view.update(snapshot: snapshot, style: .lowPoly)
        let walk = WalkModeState()
        walk.isActive = true
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        #expect(walk.isActive)

        view.canWhistleFavoriteHorse = false
        var rejected = false
        view.onWalkEntranceFailure = { rejected = true }
        walk.meadowHorseAction = (id: 52, action: .whistle)
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        #expect(rejected && !view.isFollowingHorse(52))

        view.canWhistleFavoriteHorse = true
        let root = try #require(view.scene?.rootNode)
        let original = try #require(root.childNode(withName: "walkMeadowHorse:52", recursively: true))
        walk.meadowHorseAction = (id: 52, action: .whistle)
        view.applyWalk(walk, snapshot: snapshot, fieldOfView: 60)
        #expect(view.isFollowingHorse(52))
        #expect(root.childNode(withName: "walkMeadowHorseWaiting:52", recursively: true) === original)
        #expect(root.childNode(withName: "walkMeadowHorse:52", recursively: true) == nil)

        walk.enterBuilding(105)
        view.advanceMeadowHorseReturns()
        #expect(!view.isFollowingHorse(52))
        #expect(original.parent === root)
    }

    @Test
    func sendingWaitingHorseHomeStartsReturnWithoutWaitingForTimeout() {
        var journey = MapSceneView.MeadowHorseReturn(
            horse: SCNNode(), home: SCNVector3(1, 0, 2), nextAttempt: 115,
            lastUpdate: 100, reportedFailure: true)
        journey.sendHome(now: 102)
        #expect(journey.nextAttempt == 102)
        #expect(!journey.reportedFailure)
        #expect(journey.route.isEmpty)
    }

    @Test
    func remountPrefersWaitingHorseOverStaleMeadowCopy() {
        let root = SCNNode()
        let meadowCopy = SCNNode()
        meadowCopy.name = "walkMeadowHorse:52"
        root.addChildNode(meadowCopy)
        let waiting = SCNNode()
        waiting.name = "walkMeadowHorseWaiting:52"
        root.addChildNode(waiting)

        #expect(WalkMeadowHorseHitSelection.actionHorse(id: 52, in: root) === waiting)
        waiting.removeFromParentNode()
        #expect(WalkMeadowHorseHitSelection.actionHorse(id: 52, in: root) === meadowCopy)
    }

    @Test
    func dismountUsesAnUnblockedSideWithoutMovingTheHorse() throws {
        let position = SCNVector3(3, 0.32, 4)
        let right = try #require(WalkHorseDismountPosition.resolve(from: position, yaw: 0) { _, _ in true })
        #expect(right.x > position.x)
        #expect(right.z == position.z)
        let left = try #require(WalkHorseDismountPosition.resolve(from: position, yaw: 0) { x, _ in
            x < position.x
        })
        #expect(left.x < position.x)
        #expect(WalkHorseDismountPosition.resolve(from: position, yaw: 0) { _, _ in false } == nil)
    }

    @Test
    func meadowHorseCoatsVaryAndRemainStableForAnID() throws {
        func coat(_ id: Int64) throws -> NSColor {
            let horse = SceneBuilder.meadowHorse(name: "Horse", id: id)
            return try #require(horse.childNode(withName: "horseBody", recursively: true)?
                .geometry?.firstMaterial?.diffuse.contents as? NSColor)
        }
        let colors = try (1...6).map { try coat(Int64($0)) }
        #expect(Set(colors).count > 3)
        #expect(try coat(1) == coat(1))
    }

    @Test
    func horseRemainsSelectableWhenMeadowGroundIsTheFirstHit() {
        let meadow = SCNNode()
        meadow.name = "walkMeadow:7"
        let grass = SCNNode()
        grass.name = "meadowGrass"
        meadow.addChildNode(grass)
        let horse = SCNNode()
        horse.name = "walkMeadowHorse:52"
        let body = SCNNode()
        body.name = "horseBody"
        horse.addChildNode(body)
        meadow.addChildNode(horse)

        #expect(WalkMeadowHorseHitSelection.resolve(
            firstHit: grass, allHits: [grass, body]
        ) === horse)

        let fence = SCNNode()
        fence.name = "meadowFenceRail"
        meadow.addChildNode(fence)
        #expect(WalkMeadowHorseHitSelection.resolve(
            firstHit: fence, allHits: [fence, body]
        ) == nil)
    }

    @Test
    func returningHorseAndNonHorseMeadowClicksRemainInactive() {
        let meadow = SCNNode()
        meadow.name = "walkMeadow:7"
        let ground = SCNNode()
        ground.name = "meadowGround"
        meadow.addChildNode(ground)
        let returningHorse = SCNNode()
        returningHorse.name = "walkMeadowHorseReturning:52"
        let body = SCNNode()
        body.name = "horseBody"
        returningHorse.addChildNode(body)
        meadow.addChildNode(returningHorse)

        #expect(WalkMeadowHorseHitSelection.resolve(
            firstHit: body, allHits: [body]
        ) == nil)
        #expect(WalkMeadowHorseHitSelection.isInMeadow(ground))
    }

    @MainActor
    @Test
    func sceneRefreshPreservesMountedWaitingAndReturningHorses() throws {
        let view = MapSceneView(frame: .zero)
        let oldRoot = SCNNode()
        let newRoot = SCNNode()
        let states = [
            ("walkMeadowHorse:41", "41"),
            ("walkMeadowHorseWaiting:42", "42"),
            ("walkMeadowHorseReturning:43", "43")
        ]
        var horses: [String: SCNNode] = [:]
        for (name, id) in states {
            let horse = SCNNode()
            horse.name = name
            if id != "41" {
                horse.runAction(SCNAction.wait(duration: 15), forKey: "meadowHorseReturn")
            }
            oldRoot.addChildNode(horse)
            horses[id] = horse
            let snapshotHorse = SCNNode()
            snapshotHorse.name = "walkMeadowHorse:\(id)"
            newRoot.addChildNode(snapshotHorse)
        }

        view.preserveTransientMeadowHorses(from: oldRoot, to: newRoot)

        #expect(oldRoot.childNodes.isEmpty)
        for (name, id) in states {
            let horse = try #require(horses[id])
            #expect(horse.parent === newRoot)
            #expect(horse.name == name)
            #expect(newRoot.childNode(withName: name, recursively: false) === horse)
            #expect((horse.action(forKey: "meadowHorseReturn") != nil) == (id != "41"))
        }
    }

    @Test
    func mountedHorseCollisionRoutesAroundObstaclesAndReturnsHome() throws {
        let root = SCNNode()
        let objects = SCNNode()
        objects.name = "gatherableID:1"
        root.addChildNode(objects)
        let horse = SCNNode(geometry: SCNBox(width: 0.4, height: 0.5, length: 0.6,
                                              chamferRadius: 0))
        horse.name = "walkMeadowHorse:52"
        horse.position = SCNVector3(-1, 0.25, 0)
        objects.addChildNode(horse)
        let tree = SCNNode(geometry: SCNBox(width: 0.6, height: 0.7, length: 0.6,
                                             chamferRadius: 0))
        tree.name = "tree"
        tree.position = SCNVector3(0, 0.35, 0)
        objects.addChildNode(tree)

        let collision = WalkCollision(root: root, visitorRadius: 0.24,
                                      ignoredMeadowHorseID: 52)
        #expect(collision.allows(x: -1, z: 0))
        #expect(!collision.allows(x: 0, z: 0))
        let returnRoute = try #require(collision.route(
            from: SCNVector3(-1, 0, 0), to: SCNVector3(1, 0, 0)
        ))
        #expect(returnRoute.count > 2)
        for index in 1..<returnRoute.count {
            let start = returnRoute[index - 1]
            let end = returnRoute[index]
            #expect(collision.allows(x: end.x, z: end.z, fromX: start.x, fromZ: start.z))
        }
        #expect(abs(WalkJump.offset(elapsed: WalkJump.duration / 2, heightMultiplier: 0.8) -
                    WalkAvatar.jumpHeight * 0.8) < 1e-9)
    }

    @Test
    func returningHorsesCanEnterTheirMeadowWithoutCrossingFencePosts() throws {
        let meadow = try JSONDecoder().decode(MeadowView.self, from: Data("""
            {"id":7,"name":"Meadow","position":{"x":0,"y":0},
             "horseIDs":[51,52,53],"horseNames":["A","B","C"]}
            """.utf8))
        let root = SceneBuilder(snapshot: MockWorldSnapshot.make(), style: .lowPoly)
            .buildMeadowScene(for: meadow).rootNode
        let start = SCNVector3(0, 0, 1.1)
        let closed = WalkCollision(root: root, visitorRadius: MeadowAccess.horseRadius)
        #expect(!closed.allows(x: 0, z: 0.4, fromX: start.x, fromZ: start.z))
        let open = WalkCollision(root: root, visitorRadius: MeadowAccess.horseRadius,
                                 openMeadowGateID: meadow.id)

        for id in meadow.horseIDs {
            let horse = try #require(root.childNode(withName: "walkMeadowHorse:\(id)", recursively: true))
            let home = root.convertPosition(horse.worldPosition, from: nil)
            let route = try #require(WalkMeadowHorseReturnRoute.resolve(from: start, home: home,
                                                                         meadow: meadow, collision: open,
                                                                         settledCollision: closed))
            for index in 1..<route.count {
                let from = route[index - 1], to = route[index]
                #expect(open.allows(x: to.x, z: to.z, fromX: from.x, fromZ: from.z))
            }
            let destination = try #require(route.last)
            #expect(abs(destination.x) < 0.4)
            #expect(abs(destination.z) < 0.4)
            #expect(closed.allows(x: destination.x, z: destination.z))
            let outward = try #require(WalkMeadowHorseFollowRoute.resolve(
                from: home, to: start, meadow: meadow, collision: open, settledCollision: closed))
            for index in 1..<outward.count {
                let from = outward[index - 1], to = outward[index]
                #expect(open.allows(x: to.x, z: to.z, fromX: from.x, fromZ: from.z))
            }
        }
        let unrelated = WalkCollision(root: root, visitorRadius: MeadowAccess.horseRadius,
                                      openMeadowGateID: 8)
        #expect(!unrelated.allows(x: 0, z: 0.4, fromX: start.x, fromZ: start.z))
        root.enumerateChildNodes { node, _ in
            if node.name == "meadowFenceGate" { node.isHidden = true }
        }
        let forcedClosed = WalkCollision(root: root, visitorRadius: MeadowAccess.horseRadius,
                                         closedMeadowGateID: meadow.id)
        #expect(!forcedClosed.allows(x: 0, z: 0.4, fromX: start.x, fromZ: start.z))
    }
}
