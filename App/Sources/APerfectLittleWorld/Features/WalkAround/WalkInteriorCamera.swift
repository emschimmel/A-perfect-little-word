import AppKit
import SceneKit

/// Interior models use a larger coordinate scale than the outdoor map.
/// The visitor's position remains the eye position, never the chase camera.
@MainActor
final class WalkInteriorCamera {
    private let scale: CGFloat = 1.58 / WalkAvatar.eyeHeight
    private var avatar: SCNNode?
    private var appearanceKey = ""
    private var cameraObstructed = false
    private let pausedGait = WalkPausedGait()

    func apply(camera: SCNNode, root: SCNNode, eye: SCNVector3,
               yaw: CGFloat, pitch: CGFloat, perspective: WalkPerspective,
               appearance: WalkInteractionAppearance, look: WalkAvatar.Look,
               forceFirstPerson: Bool = false) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        camera.eulerAngles = SCNVector3(pitch, yaw, 0)
        guard perspective == .thirdPerson, !forceFirstPerson else {
            camera.position = eye
            avatar?.isHidden = true
            cameraObstructed = false
            pausedGait.stop()
            if let avatar { WalkAvatar.stopMovement(on: avatar) }
            return
        }

        let key = "\(appearance.skin.hashValue):\(appearance.clothes.hashValue):\(look.hair.hashValue):\(look.longHair)"
        if avatar == nil || key != appearanceKey {
            avatar?.removeFromParentNode()
            avatar = WalkAvatar.build(appearance: appearance, look: look)
            avatar?.scale = SCNVector3(scale, scale, scale)
            appearanceKey = key
        }
        guard let avatar else { return }
        if avatar.parent !== root { root.addChildNode(avatar) }
        avatar.position = SCNVector3(eye.x, eye.y - 1.58, eye.z)
        avatar.eulerAngles = SCNVector3(0, yaw, 0)

        let direction = SCNVector3(sin(yaw) * cos(pitch), -sin(pitch), cos(yaw) * cos(pitch))
        let maximum = WalkChaseCamera.distance * scale
        var distance = maximum
        // Sweep several parallel rays so the near plane does not clip through a wall.
        for offset in [SCNVector3Zero, SCNVector3(0.10, 0, 0), SCNVector3(-0.10, 0, 0),
                       SCNVector3(0, 0.10, 0), SCNVector3(0, -0.10, 0)] {
            let start = SCNVector3(eye.x + offset.x, eye.y + offset.y, eye.z + offset.z)
            let end = SCNVector3(start.x + direction.x * maximum,
                                 start.y + direction.y * maximum,
                                 start.z + direction.z * maximum)
            let hits = root.hitTestWithSegment(from: start, to: end, options: [
                SCNHitTestOption.backFaceCulling.rawValue: false,
                SCNHitTestOption.ignoreHiddenNodes.rawValue: true,
                SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.all.rawValue,
                SCNHitTestOption.categoryBitMask.rawValue: ~2
            ])
            for hit in hits {
                // Invisible portal targets are for clicking, not camera collision.
                if hit.node.geometry is SCNPlane && (hit.node.name?.hasPrefix("select:") == true) { continue }
                var ancestor: SCNNode? = hit.node
                var ignored = false
                while let node = ancestor {
                    if node === avatar || node.name == "gardenView" || node.name == WalkGardenBackdrop.nodeName ||
                        node.name == WalkWindowVillage.nodeName { ignored = true; break }
                    ancestor = node.parent
                }
                if ignored { continue }
                let p = root.convertPosition(hit.worldCoordinates, from: nil)
                let d = sqrt(pow(p.x - start.x, 2) + pow(p.y - start.y, 2) + pow(p.z - start.z, 2))
                distance = min(distance, max(0, d - 0.12))
            }
        }
        let minimum = (WalkChaseCamera.minimumVisibleDistance + (cameraObstructed ? 0.04 : 0)) * scale
        cameraObstructed = distance < minimum
        if cameraObstructed {
            camera.position = eye
            avatar.isHidden = true
        } else {
            camera.position = SCNVector3(eye.x + direction.x * distance,
                                         eye.y + direction.y * distance,
                                         eye.z + direction.z * distance)
            avatar.isHidden = false
        }
    }

    func animateMovement(isPaused: Bool) {
        guard let avatar, !avatar.isHidden else { return }
        if isPaused {
            pausedGait.animate(on: avatar)
        } else {
            pausedGait.stop()
            WalkAvatar.animateMovement(on: avatar)
        }
    }

    func armForInteraction() -> SCNNode? {
        guard let avatar, !avatar.isHidden else { return nil }
        pausedGait.stop()
        WalkAvatar.stopMovement(on: avatar)
        return avatar.childNode(withName: "walkAvatarArm:right", recursively: true)
    }

    func withoutAvatar<T>(_ body: () -> T) -> T {
        let hidden = avatar?.isHidden
        avatar?.isHidden = true
        defer { if let hidden { avatar?.isHidden = hidden } }
        return body()
    }
}
