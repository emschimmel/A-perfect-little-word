import Testing
import AppKit
import GameCore
@testable import APerfectLittleWorld

struct TelephoneFeatureTests {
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
}
