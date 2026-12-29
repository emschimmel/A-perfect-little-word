import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct MapCameraTests {
    @Test func zoomSliderRoundTripsAndClamps() {
        for scale in [1.5, 9.0, 100, 900] {
            #expect(abs(MapSceneView.zoomScale(for: MapSceneView.sliderValue(for: scale)) - scale) < 0.0001)
        }
        #expect(abs(MapSceneView.zoomScale(for: -1) - 900) < 0.0001)
        #expect(abs(MapSceneView.zoomScale(for: 2) - 1.5) < 0.0001)
    }

    @MainActor @Test func cameraOrbitAndZoomSurviveSceneReplacementAndReset() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        view.update(snapshot: snapshot, style: .lowPoly)
        let initial = try #require(view.pointOfView).position
        view.applyCamera(zoom: 7, rotation: .pi / 2, lowAngle: true, resetVersion: 0)
        let rotated = try #require(view.pointOfView)
        #expect(abs(rotated.position.x - (initial.x - 18 + 25)) < 0.001)
        #expect(abs(rotated.position.z - (initial.z - 25 - 18)) < 0.001)
        #expect(rotated.position.y == 8)
        let orientation = rotated.orientation
        snapshot.dayProgress += 1.0 / 1440
        view.update(snapshot: snapshot, style: .lowPoly)
        let rebuilt = try #require(view.pointOfView)
        #expect(SCNVector3EqualToVector3(rebuilt.position, rotated.position))
        #expect(abs(rebuilt.orientation.x - orientation.x) < 0.0001)
        #expect(abs(rebuilt.orientation.y - orientation.y) < 0.0001)
        #expect(abs(rebuilt.orientation.z - orientation.z) < 0.0001)
        #expect(abs(rebuilt.orientation.w - orientation.w) < 0.0001)
        #expect(rebuilt.camera?.orthographicScale == 7)
        view.applyPanCommand(MapPanCommand(version: 1, dx: 60, dy: 20))
        view.applyCamera(zoom: 9, rotation: 0, lowAngle: false, resetVersion: 1)
        #expect(abs(rebuilt.position.x - initial.x) < 0.001)
        #expect(abs(rebuilt.position.z - initial.z) < 0.001)
        #expect(rebuilt.position.y == initial.y)
    }

    @MainActor @Test func workerFollowTracksInterpolationAfterRotationAndRebuild() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        var start = snapshot.roads[0]; start.x = 0; start.y = 0
        var end = start; end.x = 2
        snapshot.workers[0].position = start
        snapshot.workers[0].insideBuildingID = nil
        snapshot.workers[0].route = [start, end]
        snapshot.workers[0].routeProgress = 0.25
        snapshot.workers[0].routeStepMinutes = [12]
        snapshot.isPaused = false; snapshot.speed = 1
        view.update(snapshot: snapshot, style: .lowPoly)
        view.applyCamera(zoom: 9, rotation: .pi / 2, lowAngle: true, resetVersion: 0)
        view.follow(id: snapshot.workers[0].id, snapshot: snapshot)
        view.renderer(view, updateAtTime: 100)
        view.renderer(view, updateAtTime: 100.625)
        let camera = try #require(view.pointOfView)
        #expect(abs(camera.position.x - (25 + 2.0 / 3.0)) < 0.001)
        #expect(abs(camera.position.z + 18) < 0.001)
        snapshot.dayProgress += 1.0 / 1440
        view.update(snapshot: snapshot, style: .lowPoly)
        view.renderer(view, updateAtTime: 200)
        view.renderer(view, updateAtTime: 200.625)
        #expect(abs(try #require(view.pointOfView).position.x - (25 + 2.0 / 3.0)) < 0.001)
        view.follow(id: nil, snapshot: snapshot)
        let stopped = try #require(view.pointOfView).position
        view.renderer(view, updateAtTime: 201)
        #expect(SCNVector3EqualToVector3(try #require(view.pointOfView).position, stopped))
        snapshot.workers[0].position = nil
        snapshot.workers[0].insideBuildingID = snapshot.houses[0].id
        view.update(snapshot: snapshot, style: .lowPoly)
        view.follow(id: snapshot.workers[0].id, snapshot: snapshot)
        #expect(abs(try #require(view.pointOfView).position.x - CGFloat(snapshot.houses[0].position.x) - 25) < 0.001)
        #expect(abs(try #require(view.pointOfView).position.z - CGFloat(snapshot.houses[0].position.y) + 18) < 0.001)
    }

    @MainActor @Test func panCommandIsAppliedOnlyOnceAndUsesRotatedAxes() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        view.update(snapshot: MockWorldSnapshot.make(), style: .lowPoly)
        view.applyCamera(zoom: 9, rotation: .pi / 2, lowAngle: false, resetVersion: 0)
        let camera = try #require(view.pointOfView)
        let before = camera.position
        let command = MapPanCommand(version: 1, dx: 60, dy: 0)
        view.applyPanCommand(command)
        #expect(camera.position.x > before.x)
        #expect(camera.position.z > before.z)
        let after = camera.position
        view.applyPanCommand(command)
        #expect(SCNVector3EqualToVector3(camera.position, after))
    }

    @MainActor @Test func preciseScrollPansAndStopsFollowing() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.queenPosition = snapshot.roads[0]
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setQueenFollow(true, snapshot: snapshot)
        var stopped = false
        view.onManualPan = { stopped = true }
        let camera = try #require(view.pointOfView)
        let before = camera.position
        let zoomBefore = camera.camera?.orthographicScale
        let cg = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2,
                                      wheel1: 20, wheel2: 10, wheel3: 0))
        view.scrollWheel(with: try #require(NSEvent(cgEvent: cg)))
        #expect(stopped)
        #expect(!SCNVector3EqualToVector3(camera.position, before))
        #expect(camera.camera?.orthographicScale == zoomBefore)
        let after = camera.position
        view.renderer(view, updateAtTime: 100)
        #expect(SCNVector3EqualToVector3(camera.position, after))
    }

    @MainActor @Test func queenFollowUsesRotatedOffsetAcrossRebuild() throws {
        let view = MapSceneView(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        var snapshot = MockWorldSnapshot.make()
        snapshot.castle.queenPosition = snapshot.roads[0]
        view.update(snapshot: snapshot, style: .lowPoly)
        view.applyCamera(zoom: 7, rotation: .pi / 2, lowAngle: true, resetVersion: 0)
        view.setQueenFollow(true, snapshot: snapshot)
        let position = try #require(snapshot.castle.queenPosition)
        #expect(abs(try #require(view.pointOfView).position.x - CGFloat(position.x) - 25) < 0.001)
        #expect(abs(try #require(view.pointOfView).position.z - CGFloat(position.y) + 18) < 0.001)
        snapshot.castle.queenPosition = nil
        snapshot.castle.queenTargetBuildingID = snapshot.houses[0].id
        snapshot.castle.carriagePosition = nil
        view.update(snapshot: snapshot, style: .lowPoly)
        view.setQueenFollow(true, snapshot: snapshot)
        #expect(abs(try #require(view.pointOfView).position.x - CGFloat(snapshot.houses[0].position.x) - 25) < 0.001)
        #expect(abs(try #require(view.pointOfView).position.z - CGFloat(snapshot.houses[0].position.y) + 18) < 0.001)
    }
}
