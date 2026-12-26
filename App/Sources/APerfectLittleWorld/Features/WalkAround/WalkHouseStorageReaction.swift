import AppKit
import GameCore
import SceneKit

/// D-827/D-829: temporary visual reaction for residents already at home when
/// chest/fridge storage is changed. Spawns one figure per present resident.
enum WalkHouseStorageReaction {
    static func play(root: SCNNode, anchor: SCNNode, residentCount: Int, mood: MoodView) {
        guard residentCount > 0 else { return }
        let base = root.convertPosition(anchor.position, from: anchor.parent)
        let count = min(residentCount, 12) // D-829: all present residents react (visual cap)
        for index in 0..<count {
            let actor = makeActor(mood: mood)
            let row = index / 6
            let col = index % 6
            let offset = CGFloat(col) * 0.35 - CGFloat(min(count, 6) - 1) * 0.175
            let start = SCNVector3(base.x + 1.0 + CGFloat(row) * 0.4, base.y, base.z + offset)
            let target = SCNVector3(base.x + 0.15 + CGFloat(row) * 0.25, base.y, base.z + offset)
            actor.position = start
            actor.opacity = 0
            root.addChildNode(actor)
            let wait = SCNAction.wait(duration: Double(index) * 0.05)
            let appear = SCNAction.fadeOpacity(to: 1, duration: 0.1)
            let move = SCNAction.move(to: target, duration: 0.35)
            move.timingMode = .easeOut
            let bobUp = SCNAction.moveBy(x: 0, y: 0.04, z: 0, duration: 0.12)
            let bobDown = SCNAction.moveBy(x: 0, y: -0.04, z: 0, duration: 0.12)
            let bob = SCNAction.sequence([bobUp, bobDown])
            let hold = SCNAction.group([SCNAction.repeat(bob, count: 4), SCNAction.wait(duration: 1.0)])
            let leave = SCNAction.move(to: start, duration: 0.3)
            leave.timingMode = .easeIn
            let fade = SCNAction.fadeOut(duration: 0.15)
            let cleanup = SCNAction.removeFromParentNode()
            actor.runAction(.sequence([wait, .group([appear, move]), hold, .group([leave, fade]), cleanup]))
        }
    }

    private static func material(_ color: NSColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = color
        m.lightingModel = .physicallyBased
        return m
    }

    private static func makeActor(mood: MoodView) -> SCNNode {
        let root = SCNNode()
        let bodyColor = mood == .angry ? NSColor.systemRed.withAlphaComponent(0.85) : NSColor.systemGreen.withAlphaComponent(0.85)
        let body = SCNNode(geometry: SCNCapsule(capRadius: 0.12, height: 0.45))
        body.geometry?.firstMaterial = material(bodyColor)
        body.position = SCNVector3(0, 0.32, 0)
        root.addChildNode(body)

        let head = SCNNode(geometry: SCNSphere(radius: 0.11))
        head.geometry?.firstMaterial = material(NSColor(calibratedRed: 0.96, green: 0.84, blue: 0.72, alpha: 1))
        head.position = SCNVector3(0, 0.62, 0)
        root.addChildNode(head)

        let face = SCNNode(geometry: SCNPlane(width: 0.14, height: 0.14))
        face.geometry?.firstMaterial = material(mood == .angry ? .systemRed : .systemGreen)
        face.position = SCNVector3(0, 0.78, 0)
        face.constraints = [SCNBillboardConstraint()]
        root.addChildNode(face)

        let text = SCNText(string: mood == .angry ? "!" : "<3", extrusionDepth: 0.01)
        text.font = NSFont.systemFont(ofSize: 0.12, weight: .bold)
        text.flatness = 0.2
        text.firstMaterial = material(.white)
        let textNode = SCNNode(geometry: text)
        let (minV, maxV) = textNode.boundingBox
        textNode.pivot = SCNMatrix4MakeTranslation((minV.x + maxV.x) / 2, (minV.y + maxV.y) / 2, 0)
        textNode.scale = SCNVector3(0.7, 0.7, 0.7)
        textNode.position = SCNVector3(0, 0.78, 0.01)
        textNode.constraints = [SCNBillboardConstraint()]
        root.addChildNode(textNode)
        return root
    }
}
