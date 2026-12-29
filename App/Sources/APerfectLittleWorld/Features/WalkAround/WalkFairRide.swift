import AppKit
import SceneKit

/// Transient presentation only. The caller must commit the engine's ride start
/// before constructing this object and must validate the boarding position.
@MainActor
final class WalkFairRide {
    enum Kind { case coaster, carousel }
    private enum Stage { case boarding, riding, disembarking, finished }

    let kind: Kind
    let boardingPosition: SCNVector3
    let returnYaw: CGFloat
    let returnPitch: CGFloat
    private var stage: Stage = .boarding
    private var stageTime: TimeInterval = 0
    private var rideTime: TimeInterval = 0
    private var stopRequested = false
    private var stopAt: TimeInterval?
    private(set) var lookYaw: CGFloat = 0
    private(set) var lookPitch: CGFloat = 0
    private let transitionDuration: TimeInterval = 0.8
    private let lapDuration: TimeInterval

    init(kind: Kind, boardingPosition: SCNVector3, yaw: CGFloat, pitch: CGFloat) {
        self.kind = kind
        self.boardingPosition = boardingPosition
        self.returnYaw = yaw
        self.returnPitch = pitch
        lapDuration = kind == .coaster ? 18 : 12
    }

    var finished: Bool { stage == .finished }

    func requestStop() {
        stopRequested = true
        if stage == .riding, stopAt == nil {
            stopAt = (floor(rideTime / lapDuration) + 1) * lapDuration
        }
    }

    func look(deltaX: CGFloat, deltaY: CGFloat) {
        lookYaw -= deltaX * 0.008
        lookPitch = min(1.45, max(-1.45, lookPitch + deltaY * 0.008))
    }

    func advance(_ seconds: TimeInterval) {
        guard seconds.isFinite, seconds > 0 else { return }
        let delta = min(seconds, 0.1)
        switch stage {
        case .boarding:
            stageTime += delta
            if stageTime >= transitionDuration {
                stage = stopRequested ? .disembarking : .riding
                stageTime = 0
            }
        case .riding:
            rideTime += delta
            if rideTime >= min(stopAt ?? .infinity, lapDuration * 2) {
                // A stop is always at the station, never in mid-air.
                stage = .disembarking
                stageTime = 0
            }
        case .disembarking:
            stageTime += delta
            if stageTime >= transitionDuration { stage = .finished }
        case .finished:
            break
        }
    }

    /// Positions the actual model and camera against the current scene, so a
    /// rebuilt scene can be rebound without replaying or recounting the ride.
    func present(root: SCNNode, camera: SCNNode) -> Bool {
        guard let site = root.childNode(withName: FairSiteScenery.nodeName, recursively: false) else { return false }
        let phase: CGFloat
        if stage == .riding {
            phase = CGFloat((rideTime.truncatingRemainder(dividingBy: lapDuration)) / lapDuration)
        } else {
            phase = 0
        }
        let anchor: SCNNode
        let baseYaw: CGFloat
        switch kind {
        case .coaster:
            guard let car = site.childNode(withName: FairRideNodeBuilder.coasterCarName, recursively: true),
                  let seat = car.childNode(withName: FairRideNodeBuilder.seatAnchorName, recursively: false)
            else { return false }
            car.position = FairRideNodeBuilder.coasterTrackPoint(phase: Float(phase))
            let angle = phase * 2 * .pi
            let dx = -3.2 * sin(angle), dz = 2.05 * cos(angle)
            car.eulerAngles.y = atan2(dx, dz)
            baseYaw = atan2(-dx, -dz)
            anchor = seat
        case .carousel:
            guard let rotating = site.childNode(withName: FairRideNodeBuilder.carouselRotatingName, recursively: true),
                  let horse = rotating.childNode(withName: "fairCarouselHorse:4", recursively: false),
                  let seat = horse.childNode(withName: FairRideNodeBuilder.seatAnchorName, recursively: false)
            else { return false }
            rotating.eulerAngles.y = phase * 2 * .pi
            baseYaw = phase * 2 * .pi
            anchor = seat
        }
        let seat = anchor.convertPosition(SCNVector3(0, 0.20, 0), to: root)
        let fraction: CGFloat
        switch stage {
        case .boarding: fraction = CGFloat(min(1, stageTime / transitionDuration))
        case .riding: fraction = 1
        case .disembarking: fraction = CGFloat(1 - min(1, stageTime / transitionDuration))
        case .finished: fraction = 0
        }
        camera.position = SCNVector3(
            boardingPosition.x + (seat.x - boardingPosition.x) * fraction,
            boardingPosition.y + (seat.y - boardingPosition.y) * fraction,
            boardingPosition.z + (seat.z - boardingPosition.z) * fraction)
        camera.eulerAngles = SCNVector3(lookPitch * fraction + returnPitch * (1 - fraction),
                                        (baseYaw + lookYaw) * fraction + returnYaw * (1 - fraction), 0)
        return true
    }
}
