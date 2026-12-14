import AppKit
import Foundation
import GameCore
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkGatheringResumeTests {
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
    func failedProgressSaveStopsBeforeCompleting() throws {
        var snapshot = MockWorldSnapshot.make()
        let object = try #require(snapshot.gatherables.first { $0.kind != .wildAnimal })
        snapshot.visitorAction = .gathering(.init(objectID: object.id, kind: object.kind,
                                                  remainingMilliseconds: 0))
        let view = MapSceneView(frame: .zero)
        let state = WalkModeState()
        state.isActive = true
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setWalkInputEnabled(true)
        view.applyWalk(state, snapshot: snapshot, fieldOfView: 60)
        var updates = 0
        var completions = 0
        var releases = 0
        let session = WalkGatheringSession(
            snapshot: { snapshot }, initialRemainingMilliseconds: 0,
            updateRemaining: { _ in updates += 1; return false },
            complete: { _ in completions += 1; return .success },
            cancel: {}, release: { releases += 1 })
        view.startWalkGathering(object, session: session)
        #expect(updates == 1)
        #expect(completions == 0)
        #expect(releases == 1)
        state.isActive = false
        view.applyWalk(state, snapshot: snapshot, fieldOfView: 60)
        view.stopWalkPresentation()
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
        try controller.visitorGather(objectID: object.id, kind: object.kind,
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
}
