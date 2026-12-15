import AppKit
import GameCore
import SceneKit

/// A transient pose on an existing map figure. It never creates or moves a resident.
enum TelephonePhonePresentation {
    static let poseName = "telephoneCallPose"

    @discardableResult
    static func install(in root: SCNNode, snapshot: WorldSnapshot, residentID: ID?) -> SCNNode? {
        guard let id = residentID,
              let worker = snapshot.workers.first(where: { $0.id == id && !$0.isDead && $0.kind == .adult })
        else { return nil }
        let outdoors = worker.position != nil && worker.insideBuildingID == nil
        let garden = worker.position == nil && worker.dinnerLocation == .garden &&
            worker.homeID != nil && worker.insideBuildingID == worker.homeID
        guard outdoors || garden,
              let carrier = root.childNode(withName: "workerID:\(id)", recursively: false),
              let figure = carrier.childNode(withName: "mapFigure:worker:\(id)", recursively: true)
        else { return nil }

        return install(on: figure, worker: worker)
    }

    /// Applies the same pose to a separately rendered, adult portrait.
    @discardableResult
    static func install(on figure: SCNNode, worker: WorkerView) -> SCNNode? {
        guard !worker.isDead, worker.kind == .adult else { return nil }
        // The map's gait arm is named; portrait pieces can still be unnamed.
        // Leave all other geometry and animations untouched.
        for node in figure.childNodes where (node.name == nil || node.name == "workerWalkArm:right") && node.position.x > 0.2 {
            if node.geometry is SCNCapsule && abs(node.position.y - 0.37) < 0.01 ||
                node.geometry is SCNSphere && abs(node.position.y - 0.18) < 0.01 {
                node.isHidden = true
            }
        }

        let pose = SCNNode()
        pose.name = poseName
        pose.position = SCNVector3(0.23, 0.53, 0.015)
        figure.addChildNode(pose)
        let skin = Palette.color(worker.isTanned ? "#c98e65" : "#f2c9a2")
        let arm = SCNNode(geometry: SCNCapsule(capRadius: 0.065, height: 0.34))
        arm.geometry?.firstMaterial?.diffuse.contents = skin
        arm.position = SCNVector3(0.035, 0.10, 0)
        arm.eulerAngles.z = -0.25
        pose.addChildNode(arm)
        let hand = SCNNode(geometry: SCNSphere(radius: 0.06))
        hand.geometry?.firstMaterial?.diffuse.contents = skin
        hand.position = SCNVector3(0.075, 0.27, 0)
        pose.addChildNode(hand)
        let phone = SCNNode(geometry: SCNBox(width: 0.10, height: 0.18, length: 0.04, chamferRadius: 0.015))
        phone.name = "mobilePhone"
        phone.geometry?.firstMaterial?.diffuse.contents = Palette.color("#252b37")
        phone.position = SCNVector3(0.075, 0.30, -0.035)
        pose.addChildNode(phone)
        return pose
    }

    /// Cosmetic real-time motion: the game scene is paused during conversation.
    static func animate(_ pose: SCNNode, at time: TimeInterval) {
        pose.eulerAngles.z = CGFloat(sin(time * 2.4) * 0.06)
    }
}
