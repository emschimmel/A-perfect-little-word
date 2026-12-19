import Testing
import GameCore
@testable import APerfectLittleWorld

struct RouteInterpolationTests {
    private func point(_ x: Int, _ y: Int) -> GridPoint {
        var point = MockWorldSnapshot.make().roads[0]
        point.x = x
        point.y = y
        return point
    }

    @Test func startsAtSnapshotSubCellProgress() {
        let pose = WorkerRouteInterpolator.position(
            route: [point(0, 0), point(10, 0)], progress: 0.25, stepMinutes: [12],
            elapsedRealSeconds: 0, speed: 1, isPaused: false, isDelayed: false
        )
        #expect(pose == .init(x: 2.5, y: 0))
    }

    @Test func advancesAcrossRouteStepsAtGameSpeed() {
        let pose = WorkerRouteInterpolator.position(
            route: [point(0, 0), point(4, 0), point(4, 4)], progress: 0.5,
            stepMinutes: [10, 20], elapsedRealSeconds: 1.25, speed: 1,
            isPaused: false, isDelayed: false
        )
        #expect(pose == .init(x: 4, y: 0.2))

        let faster = WorkerRouteInterpolator.position(
            route: [point(0, 0), point(10, 0)], progress: 0, stepMinutes: [12],
            elapsedRealSeconds: 1, speed: 2, isPaused: false, isDelayed: false
        )
        #expect(faster.map { abs($0.x - 8) < 1e-9 && $0.y == 0 } == true)
    }

    @Test func pauseAndWinterDelayHoldTheSnapshotPose() {
        for (paused, delayed) in [(true, false), (false, true)] {
            let pose = WorkerRouteInterpolator.position(
                route: [point(0, 0), point(10, 0)], progress: 0.25, stepMinutes: [12],
                elapsedRealSeconds: 5, speed: 5, isPaused: paused, isDelayed: delayed
            )
            #expect(pose == .init(x: 2.5, y: 0))
        }
    }

    @Test func clampsAtDestinationAndHandlesStationaryRoute() {
        let destination = WorkerRouteInterpolator.position(
            route: [point(1, 2), point(3, 4)], progress: 0, stepMinutes: [1],
            elapsedRealSeconds: 10, speed: 60, isPaused: false, isDelayed: false
        )
        #expect(destination == .init(x: 3, y: 4))
        let stationary = WorkerRouteInterpolator.position(
            route: [point(1, 2)], progress: 0, stepMinutes: [],
            elapsedRealSeconds: 10, speed: 60, isPaused: false, isDelayed: false
        )
        #expect(stationary == .init(x: 1, y: 2))
        #expect(WorkerRouteInterpolator.position(
            route: [], progress: 0, stepMinutes: [], elapsedRealSeconds: 10,
            speed: 60, isPaused: false, isDelayed: false
        ) == nil)
    }
}
