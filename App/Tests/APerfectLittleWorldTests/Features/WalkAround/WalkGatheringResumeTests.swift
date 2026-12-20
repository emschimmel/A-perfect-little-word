import AppKit
import Foundation
import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkGatheringResumeTests {
    private final class Remaining {
        var value: Int
        init(_ value: Int) { self.value = value }
    }

    @Test
    func savedActionDoesNotStartRemotelyAndMissingTargetIsCancelled() throws {
        var snapshot = MockWorldSnapshot.make()
        let object = try #require(snapshot.gatherables.first { $0.kind != .wildAnimal })
        snapshot.visitorAction = .gathering(.init(objectID: object.id, kind: object.kind,
                                                  remainingMilliseconds: 6_250))
        let view = MapSceneView(frame: .zero)
        let state = WalkModeState()
        state.isActive = true
        var starts = 0
        var cancellations = 0
        var notices = 0
        view.beginWalkGathering = { _ in starts += 1; return nil }
        view.cancelStaleGathering = { cancellations += 1 }
        view.onGatheringUnavailable = { notices += 1 }
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setWalkInputEnabled(true)
        view.applyWalk(state, snapshot: snapshot, fieldOfView: 60)
        #expect(starts == 0)
        #expect(cancellations == 0)
        #expect(notices == 0)

        snapshot.gatherables.removeAll { $0.id == object.id }
        view.applyWalk(state, snapshot: snapshot, fieldOfView: 60)
        #expect(starts == 0)
        #expect(cancellations == 1)
        #expect(notices == 1)
        state.isActive = false
        view.applyWalk(state, snapshot: snapshot, fieldOfView: 60)
        view.stopWalkPresentation()
    }

    @Test
    func timerPreservesSavedRemainingDuration() throws {
        let object = try #require(MockWorldSnapshot.make().gatherables.first { $0.kind != .wildAnimal })
        let gathering = WalkGathering()
        gathering.begin(object, remainingMilliseconds: 6_250, now: 100)
        #expect(gathering.remainingMilliseconds(now: 100) == 6_250)
        #expect(gathering.remainingMilliseconds(now: 102) == 4_250)
        #expect(gathering.remainingMilliseconds(now: 107) == 0)
        gathering.cancel()
    }

    @Test
    func gatheringReachUsesHorizontalDistanceInRootCoordinates() throws {
        let scene = SCNScene()
        let root = SCNNode()
        root.position = SCNVector3(10, 0, 20)
        scene.rootNode.addChildNode(root)
        let target = SCNNode(geometry: SCNBox(width: 0.2, height: 0.2, length: 0.2, chamferRadius: 0))
        root.addChildNode(target)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(10, 0, 2)
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        _ = renderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        let hit = try #require(scene.rootNode.hitTestWithSegment(
            from: SCNVector3(10, 2, 20), to: SCNVector3(10, -2, 20), options: nil).first)
        let anchor = root.convertPosition(hit.worldCoordinates, from: nil)
        let gathering = WalkGathering()
        let object = try #require(MockWorldSnapshot.make().gatherables.first { $0.kind == .tree })
        #expect(gathering.remainsInReach(visitor: SCNVector3(100, 0, 100)))
        gathering.begin(object, remainingMilliseconds: 10_000, reachAnchor: anchor, now: 0)
        for (offset, expected) in [(1.19, true), (1.2, true), (1.21, false)] {
            let visitor = SCNVector3(anchor.x + offset, 100, anchor.z)
            #expect(WalkGathering.inReach(hit, root: root, visitor: visitor) == expected)
            #expect(gathering.remainsInReach(visitor: visitor) == expected)
        }
        gathering.cancel()
        #expect(gathering.remainsInReach(visitor: SCNVector3(100, 0, 100)))
    }

    @Test
    func gatheringToolKeepsVisitorSleeveAndHandUntilCancelled() throws {
        let object = try #require(MockWorldSnapshot.make().gatherables.first { $0.kind == .tree })
        let gathering = WalkGathering()
        let camera = SCNNode()
        gathering.begin(object, remainingMilliseconds: 10_000, now: 100)
        #expect(!gathering.animate(camera: camera, appearance: .init(skin: .brown, clothes: .blue), now: 100))
        let tool = try #require(camera.childNode(withName: "visitorGatheringTool", recursively: false))
        let sleeve = try #require(tool.childNodes.first)
        let hand = try #require(tool.childNodes.dropFirst().first)
        let box = try #require(sleeve.geometry as? SCNBox)
        #expect(box.width == 0.075 && box.height == 0.075 && box.length == 0.25)
        #expect(abs(sleeve.position.x - 0.13) < 0.00001)
        #expect(abs(sleeve.position.y + 0.16) < 0.00001)
        #expect(abs(sleeve.position.z + 0.25) < 0.00001)
        #expect(sleeve.geometry?.firstMaterial?.diffuse.contents as? NSColor == .blue)
        let sphere = try #require(hand.geometry as? SCNSphere)
        #expect(sphere.radius == 0.045)
        #expect(abs(hand.position.x - 0.13) < 0.00001)
        #expect(abs(hand.position.y + 0.12) < 0.00001)
        #expect(abs(hand.position.z + 0.39) < 0.00001)
        #expect(hand.geometry?.firstMaterial?.diffuse.contents as? NSColor == .brown)
        gathering.cancel()
        #expect(tool.parent == nil)
    }

    @Test
    func registeredClockCompletesGatheringWithoutSavingZeroProgressFirst() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-gather-complete-\(token)")
        let suite = "walk-gather-complete-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { 1_000_000_000 })
        let object = try #require(controller.snapshot.gatherables.first { $0.kind == .stone })
        let generation = controller.gameGeneration
        controller.togglePause()
        try controller.beginVisitorGathering(objectID: object.id, kind: object.kind,
                                             expectedGeneration: generation,
                                             contextIsValid: { true }).get()
        #expect(controller.registerGatheringClock(token: UUID(), generation: generation,
                                                  object: object, remaining: { 0 }))

        let output = try controller.visitorGather(objectID: object.id, kind: object.kind,
                                                  expectedGeneration: generation,
                                                  contextIsValid: { true }).get()
        #expect(output.count == 10)
        #expect(output.allSatisfy { $0.kind == .stone })
        #expect(controller.snapshot.visitorAction == nil)
        #expect(!controller.snapshot.gatherables.contains { $0.id == object.id })
        #expect(controller.visitorInventory?.filter { $0.kind == .stone }.count == 10)
    }

    @Test
    func savedProgressResumesAndCompletesOnceWhilePaused() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-gather-\(token)")
        let suite = "walk-gather-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { 1_000_000_000 })
        let gameID = try #require(controller.activeGameID)
        let object = try #require(controller.snapshot.gatherables.first { $0.kind == .tree })
        let generation = controller.gameGeneration
        controller.togglePause()
        try controller.beginVisitorGathering(objectID: object.id, kind: object.kind,
                                             expectedGeneration: generation,
                                             contextIsValid: { true }).get()
        #expect(controller.updateVisitorGathering(remainingMilliseconds: 6_250,
                                                 expectedGeneration: generation,
                                                 contextIsValid: { true }))
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        guard case .gathering(let saved) = controller.snapshot.visitorAction else {
            Issue.record("Saved gathering action is missing")
            return
        }
        #expect(saved.objectID == object.id)
        #expect(saved.remainingMilliseconds == 6_250)
        #expect(controller.snapshot.isPaused)
        #expect(!controller.updateVisitorGathering(remainingMilliseconds: 0,
                                                  expectedGeneration: generation,
                                                  contextIsValid: { true }))
        #expect(controller.updateVisitorGathering(remainingMilliseconds: 0,
                                                 expectedGeneration: controller.gameGeneration,
                                                 contextIsValid: { true }))
        _ = try controller.visitorGather(objectID: object.id, kind: object.kind,
                                         expectedGeneration: controller.gameGeneration,
                                         contextIsValid: { true }).get()
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        #expect(controller.snapshot.visitorAction == nil)
        #expect(!controller.snapshot.gatherables.contains { $0.id == object.id })
        #expect(controller.visitorInventory?.filter { $0.kind == .wood }.count == 10)
        guard case .failure(.engine(.actionNotReady)) = controller.visitorGather(
            objectID: object.id, kind: object.kind, expectedGeneration: controller.gameGeneration,
            contextIsValid: { true }) else {
            Issue.record("Gathering was completed more than once")
            return
        }
    }

    @Test
    func quitAndGameSwitchSaveCurrentRealTimeProgress() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-gather-save-\(token)")
        let suite = "walk-gather-save-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { 1_000_000_000 })
        let gameID = try #require(controller.activeGameID)
        let object = try #require(controller.snapshot.gatherables.first { $0.kind == .tree })
        let generation = controller.gameGeneration
        try controller.beginVisitorGathering(objectID: object.id, kind: object.kind,
                                             expectedGeneration: generation, contextIsValid: { true }).get()
        let clock = Remaining(6_275)
        let clockToken = UUID()
        #expect(controller.registerGatheringClock(token: clockToken, generation: generation,
                                                object: object, remaining: { clock.value }))
        #expect(controller.saveForQuit())
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        guard case .gathering(let saved) = controller.snapshot.visitorAction else {
            Issue.record("Quit did not save the gathering action")
            return
        }
        #expect(saved.remainingMilliseconds == 6_275)

        let resumedGeneration = controller.gameGeneration
        let resumedToken = UUID()
        clock.value = 4_321
        #expect(controller.registerGatheringClock(token: resumedToken, generation: resumedGeneration,
                                                object: object, remaining: { clock.value }))
        controller.unregisterGatheringClock(token: clockToken)
        #expect(controller.createGame(seed: 2469))
        clock.value = 1
        #expect(controller.openGame(id: gameID))
        guard case .gathering(let restored) = controller.snapshot.visitorAction else {
            Issue.record("Switching games lost the gathering action")
            return
        }
        #expect(restored.remainingMilliseconds == 4_321)
        #expect(controller.saveForQuit())
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        guard case .gathering(let final) = controller.snapshot.visitorAction else {
            Issue.record("The reloaded gathering action is missing")
            return
        }
        #expect(final.remainingMilliseconds == 4_321)
        controller.unregisterGatheringClock(token: resumedToken)
    }

    @Test
    func progressCanBeSavedWhenGameSelectionSuspendsTheClock() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-gather-select-\(token)")
        let suite = "walk-gather-select-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { 1_000_000_000 })
        let gameID = try #require(controller.activeGameID)
        let object = try #require(controller.snapshot.gatherables.first { $0.kind == .tree })
        let generation = controller.gameGeneration
        try controller.beginVisitorGathering(objectID: object.id, kind: object.kind,
                                             expectedGeneration: generation, contextIsValid: { true }).get()
        controller.beginGameSelection()
        #expect(controller.updateVisitorGathering(remainingMilliseconds: 7_345,
                                                 expectedGeneration: generation,
                                                 contextIsValid: { true }))
        controller.endGameSelection()
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        guard case .gathering(let saved) = controller.snapshot.visitorAction else {
            Issue.record("Gathering was not saved while selection was open")
            return
        }
        #expect(saved.remainingMilliseconds == 7_345)
    }

    @Test
    func invalidClockProgressPreventsSaving() throws {
        let token = UUID().uuidString
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("walk-gather-invalid-\(token)")
        let suite = "walk-gather-invalid-\(token)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: root)
        }
        let controller = EngineController(seed: 2468, saveRoot: root,
                                          preferences: Preferences(defaults: defaults),
                                          clockNow: { 1_000_000_000 })
        let gameID = try #require(controller.activeGameID)
        let object = try #require(controller.snapshot.gatherables.first { $0.kind == .tree })
        let generation = controller.gameGeneration
        try controller.beginVisitorGathering(objectID: object.id, kind: object.kind,
                                             expectedGeneration: generation, contextIsValid: { true }).get()
        let clockToken = UUID()
        #expect(controller.registerGatheringClock(token: clockToken, generation: generation,
                                                object: object, remaining: { -1 }))
        #expect(!controller.saveForQuit())
        #expect(controller.persistenceError != nil)
        controller.unregisterGatheringClock(token: clockToken)
        #expect(controller.openGame(id: gameID, saveCurrent: false))
        guard case .gathering(let saved) = controller.snapshot.visitorAction else {
            Issue.record("Previous valid save was not preserved")
            return
        }
        #expect(saved.remainingMilliseconds == Balance.visitorGatheringDurationMilliseconds)
    }
}
