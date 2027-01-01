import Testing
import AppKit
import GameCore
@testable import APerfectLittleWorld

struct TelephoneFeatureTests {
    @Test
    func mobileCallWorksWithoutBoothOrWalkingAndRevalidates() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead })
        let id = snapshot.workers[index].id
        let call = TelephoneCallContext(booth: nil, gameGeneration: 7)
        let source = WalkConversationSource.telephone(call)
        snapshot.roads = []
        #expect(call.canCall(id, in: snapshot, generation: 7))
        #expect(source.permits(id, snapshot: snapshot, generation: 7, walking: false,
                               buildingID: nil, marketID: nil, castleRoom: nil))
        #expect(!call.canCall(id, in: snapshot, generation: 8))
        let remote = TelephoneCallContext(booth: nil, gameGeneration: 7, participantID: "peer")
        #expect(!remote.canCall(id, in: snapshot, generation: 7))
        snapshot.workers[index].kind = .child
        #expect(!call.canCall(id, in: snapshot, generation: 7))
        snapshot.workers[index].kind = .adult
        snapshot.workers[index].isDead = true
        #expect(!call.canCall(id, in: snapshot, generation: 7))
        snapshot.workers[index].isDead = false
        snapshot.isGameOver = true
        #expect(!call.canCall(id, in: snapshot, generation: 7))
    }

    @Test @MainActor
    func testRenderedBoothsMatchSelectablePositions() {
        _ = NSApplication.shared
        for seed in 0..<3 {
            let snapshot = GameEngine(seed: UInt64(seed)).snapshot
            let positions = TelephoneBoothLayout.positions(in: snapshot)
            #expect((3...5).contains(positions.count))
            let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
            let nodes = root.childNodes.filter { $0.name?.hasPrefix("telephoneBooth:") == true }
            #expect(nodes.count == positions.count)
            for position in positions {
                let name = "telephoneBooth:\(position.road.x):\(position.road.y)"
                let node = nodes.first { $0.name == name }
                #expect(node != nil)
                #expect(node?.childNodes.isEmpty == false)
                #expect(!snapshot.squareCells.contains(position.road))
                #expect(TelephoneBoothLayout.position(named: name, in: snapshot) == position)
            }
        }
    }

    @Test
    func testBoothIdentityAndAdultEligibilityAreRevalidated() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let booth = try #require(TelephoneBoothLayout.positions(in: snapshot).first)
        let name = "telephoneBooth:\(booth.road.x):\(booth.road.y)"
        #expect(TelephoneBoothLayout.position(named: name, in: snapshot) == booth)
        #expect(TelephoneBoothLayout.position(named: "telephoneBooth:999:999", in: snapshot) == nil)

        let context = TelephoneCallContext(booth: booth, gameGeneration: 7)
        let id = try #require(TelephoneBoothLayout.callableAdults(in: snapshot).first?.id)
        #expect(context.canCall(id, in: snapshot, generation: 7))
        #expect(!context.canCall(id, in: snapshot, generation: 8))
        var refreshed = snapshot
        refreshed.dayProgress += 0.001
        #expect(context.canCall(id, in: refreshed, generation: 7))
        var occupied = booth.road
        occupied.x += booth.offsetX
        occupied.y += booth.offsetY
        let objectIndex = try #require(refreshed.gatherables.indices.first)
        refreshed.gatherables[objectIndex].position = occupied
        #expect(!context.canCall(id, in: refreshed, generation: 7))
        #expect(TelephoneBoothLayout.position(named: name, in: refreshed) != booth)
        let index = try #require(snapshot.workers.firstIndex { $0.id == id })
        snapshot.workers[index].kind = .child
        #expect(!context.canCall(id, in: snapshot, generation: 7))
        snapshot.workers[index].kind = .adult
        snapshot.workers[index].isDead = true
        #expect(!context.canCall(id, in: snapshot, generation: 7))
        snapshot.workers[index].isDead = false
        snapshot.isGameOver = true
        #expect(!context.canCall(id, in: snapshot, generation: 7))
        snapshot.isGameOver = false
        snapshot.roads = []
        #expect(!context.canCall(id, in: snapshot, generation: 7))
    }

    @Test
    func testIndoorAdultCanBeCalledWithoutInventingLocation() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let booth = try #require(TelephoneBoothLayout.positions(in: snapshot).first)
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead })
        snapshot.workers[index].position = nil
        snapshot.workers[index].insideBuildingID = nil
        let context = TelephoneCallContext(booth: booth, gameGeneration: 1)
        #expect(context.canCall(snapshot.workers[index].id, in: snapshot, generation: 1))
        #expect(snapshot.workers[index].position == nil)
        #expect(snapshot.workers[index].insideBuildingID == nil)
    }

    @Test @MainActor
    func testConversationFinishesOnlyOnceAndResumesEvenIfInitiallyPaused() throws {
        let snapshot = GameEngine(seed: 12).snapshot
        let id = try #require(TelephoneBoothLayout.callableAdults(in: snapshot).first?.id)
        var paused = true
        var begins = 0
        var finishes = 0
        var notifications = 0
        let backend = WalkAroundConversationBackend(
            begin: { selected in
                #expect(selected == id)
                begins += 1
                paused = true
                return true
            },
            finish: { selected, _ in
                #expect(selected == id)
                finishes += 1
                paused = false
                return .init(clockResumed: true, order: .notRequested)
            })
        let session = WalkAroundConversationSession(
            snapshot: snapshot, residentID: id, visitorName: "Visitor", language: .en,
            backend: backend, provider: nil, onFinished: { _ in notifications += 1 })
        session.begin()
        session.begin()
        #expect(paused)
        session.finish()
        session.finish()
        #expect(!paused)
        #expect(begins == 1 && finishes == 1 && notifications == 1)
    }

    @Test @MainActor
    func testFailedBeginNeverFinishesOrResumes() throws {
        let snapshot = GameEngine(seed: 12).snapshot
        let id = try #require(TelephoneBoothLayout.callableAdults(in: snapshot).first?.id)
        var finishes = 0
        let backend = WalkAroundConversationBackend(
            begin: { _ in false },
            finish: { _, _ in
                finishes += 1
                return .init(clockResumed: true, order: .notRequested)
            })
        let session = WalkAroundConversationSession(
            snapshot: snapshot, residentID: id, visitorName: "Visitor", language: .en,
            backend: backend, provider: nil, onFinished: { _ in })
        session.begin()
        session.finish()
        #expect(finishes == 0)
    }

    @Test
    func testPhoneRequiresCurrentSuccessfullyBegunCall() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let booth = try #require(TelephoneBoothLayout.positions(in: snapshot).first)
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead })
        let id = snapshot.workers[index].id
        let call = TelephoneCallContext(booth: booth, gameGeneration: 7)
        func active(_ selected: ID?, _ begun: ID?, _ generation: Int = 7, _ walking: Bool = true) -> ID? {
            call.activeResidentID(selectedID: selected, begunID: begun, in: snapshot,
                                  generation: generation, walking: walking)
        }
        #expect(active(id, nil) == nil)
        #expect(active(id, id + 1) == nil)
        #expect(active(nil, id) == nil)
        #expect(active(id, id, 8) == nil)
        #expect(active(id, id, 7, false) == nil)
        #expect(active(id, id) == id)
        snapshot.workers[index].kind = .child
        #expect(active(id, id) == nil)
        snapshot.workers[index].kind = .adult
        snapshot.workers[index].isDead = true
        #expect(active(id, id) == nil)
        snapshot.workers[index].isDead = false
        snapshot.isGameOver = true
        #expect(active(id, id) == nil)
    }

    @Test @MainActor
    func testPhoneFollowsOnlyTheExistingEligibleMapFigure() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead })
        let otherIndex = try #require(snapshot.workers.indices.first { $0 != index && !snapshot.workers[$0].isDead })
        let road = try #require(snapshot.roads.first)
        snapshot.workers[index].position = road
        snapshot.workers[index].insideBuildingID = nil
        snapshot.workers[index].dinnerLocation = nil
        snapshot.workers[otherIndex].position = road
        snapshot.workers[otherIndex].insideBuildingID = nil
        snapshot.workers[otherIndex].dinnerLocation = nil
        let id = snapshot.workers[index].id
        let otherID = snapshot.workers[otherIndex].id
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let carrier = try #require(root.childNode(withName: "workerID:\(id)", recursively: false))
        let originalPosition = carrier.position
        let pose = try #require(TelephonePhonePresentation.install(in: root, snapshot: snapshot, residentID: id))
        #expect(pose.childNode(withName: "mobilePhone", recursively: false) != nil)
        let figure = try #require(carrier.childNode(withName: "mapFigure:worker:\(id)", recursively: true))
        #expect(figure.childNodes.filter { $0.isHidden }.count == 2)
        #expect(carrier.position.x == originalPosition.x && carrier.position.z == originalPosition.z)
        #expect(root.childNode(withName: "workerID:\(otherID)", recursively: false)?
            .childNode(withName: TelephonePhonePresentation.poseName, recursively: true) == nil)
        TelephonePhonePresentation.animate(pose, at: 0)
        let first = pose.eulerAngles.z
        TelephonePhonePresentation.animate(pose, at: 0.5)
        #expect(first != pose.eulerAngles.z)

        let cleanRoot = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        #expect(TelephonePhonePresentation.install(in: cleanRoot, snapshot: snapshot, residentID: nil) == nil)
        snapshot.workers[index].kind = .child
        #expect(TelephonePhonePresentation.install(in: cleanRoot, snapshot: snapshot, residentID: id) == nil)
        snapshot.workers[index].kind = .adult
        snapshot.workers[index].isDead = true
        #expect(TelephonePhonePresentation.install(in: cleanRoot, snapshot: snapshot, residentID: id) == nil)
    }

    @Test @MainActor
    func testGardenAndUnknownIndoorLocationsDoNotMoveResidents() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead && $0.homeID != nil })
        let id = snapshot.workers[index].id
        snapshot.workers[index].position = nil
        snapshot.workers[index].insideBuildingID = snapshot.workers[index].homeID
        snapshot.workers[index].dinnerLocation = .garden
        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let carrier = try #require(root.childNode(withName: "workerID:\(id)", recursively: false))
        let originalPosition = carrier.position
        #expect(TelephonePhonePresentation.install(in: root, snapshot: snapshot, residentID: id) != nil)
        #expect(carrier.position.x == originalPosition.x && carrier.position.z == originalPosition.z)

        snapshot.workers[index].dinnerLocation = nil
        let indoorRoot = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        #expect(TelephonePhonePresentation.install(in: indoorRoot, snapshot: snapshot, residentID: id) == nil)
        #expect(indoorRoot.childNode(withName: "workerID:\(id)", recursively: false) == nil)
        snapshot.workers[index].insideBuildingID = nil
        #expect(TelephonePhonePresentation.install(in: indoorRoot, snapshot: snapshot, residentID: id) == nil)
    }

    @Test @MainActor
    func testIndoorTelephonePortraitShowsPhoneOnlyForLivingAdults() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead })
        snapshot.workers[index].position = nil
        snapshot.workers[index].insideBuildingID = snapshot.workers[index].homeID
        let adult = snapshot.workers[index]
        let adultScene = TelephoneIndoorPortrait.makeScene(for: adult)
        #expect(adultScene.rootNode.childNode(withName: "mobilePhone", recursively: true) != nil)

        var child = adult
        child.kind = .child
        let childScene = TelephoneIndoorPortrait.makeScene(for: child)
        #expect(childScene.rootNode.childNode(withName: "mobilePhone", recursively: true) == nil)

        var dead = adult
        dead.isDead = true
        let deadScene = TelephoneIndoorPortrait.makeScene(for: dead)
        #expect(deadScene.rootNode.childNode(withName: "mobilePhone", recursively: true) == nil)
    }

    @Test @MainActor
    func testMapRebuildRemovesPhoneWhenCallEndsAndOnSnapshotChange() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        let index = try #require(snapshot.workers.firstIndex { $0.kind == .adult && !$0.isDead })
        let road = try #require(snapshot.roads.first)
        snapshot.workers[index].position = road
        snapshot.workers[index].insideBuildingID = nil
        snapshot.workers[index].dinnerLocation = nil
        let id = snapshot.workers[index].id
        let view = MapSceneView(frame: .zero)
        defer { view.stopTelephonePresentation() }
        view.update(snapshot: snapshot, style: .lowPoly, telephoneResidentID: id)
        #expect(view.scene?.rootNode.childNode(withName: "mobilePhone", recursively: true) != nil)
        view.update(snapshot: snapshot, style: .cartoon, telephoneResidentID: id)
        #expect(view.scene?.rootNode.childNode(withName: "mobilePhone", recursively: true) != nil)
        view.update(snapshot: snapshot, style: .cartoon, telephoneResidentID: nil)
        #expect(view.scene?.rootNode.childNode(withName: "mobilePhone", recursively: true) == nil)
        view.update(snapshot: snapshot, style: .cartoon, telephoneResidentID: id)
        snapshot.workers[index].isDead = true
        view.update(snapshot: snapshot, style: .cartoon, telephoneResidentID: id)
        #expect(view.scene?.rootNode.childNode(withName: "mobilePhone", recursively: true) == nil)
    }

    @Test @MainActor
    func testMapUsesCachedBoothPositionsWhenOneSiteBecomesBlocked() throws {
        _ = NSApplication.shared
        var snapshot = GameEngine(seed: 12).snapshot
        let cache = TelephoneBoothLayout.Cache()
        let original = cache.positions(in: snapshot, generation: 1)
        let view = MapSceneView(frame: .zero)
        defer { view.stopTelephonePresentation() }
        view.update(snapshot: snapshot, style: .lowPoly, telephoneBoothPositions: original)
        #expect(view.scene?.rootNode.childNodes.filter {
            $0.name?.hasPrefix("telephoneBooth:") == true
        }.count == original.count)

        var resource = try #require(snapshot.gatherables.first)
        resource.position = original[0].road
        resource.position.x += original[0].offsetX
        resource.position.y += original[0].offsetY
        snapshot.gatherables[0] = resource
        let replaced = cache.positions(in: snapshot, generation: 1)
        view.update(snapshot: snapshot, style: .lowPoly, telephoneBoothPositions: replaced)
        let rendered = Set(view.scene?.rootNode.childNodes.compactMap(\.name).filter {
            $0.hasPrefix("telephoneBooth:")
        } ?? [])
        let expected = Set(replaced.map { "telephoneBooth:\($0.road.x):\($0.road.y)" })
        #expect(rendered == expected)
        #expect(!replaced.contains(original[0]))
    }
}
