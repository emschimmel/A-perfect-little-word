import AppKit
import GameCore
import SceneKit

/// Displays the visitor's work without changing the saved crafting action.
@MainActor
final class WalkCraftingPresentation {
    private var hands: SCNNode?
    private var product: VisitorCraftingProduct?
    private var skin: NSColor?
    private var clothes: NSColor?

    func update(snapshot: WorldSnapshot, buildingID: ID, available: Bool,
                camera: SCNNode, root: SCNNode, appearance: WalkInteractionAppearance) {
        guard available, !snapshot.isGameOver,
              case .crafting(let action) = snapshot.visitorAction,
              action.buildingID == buildingID,
              snapshot.buildings.contains(where: {
                  $0.id == buildingID && $0.type == action.product.buildingType
              }),
              let bench = root.childNode(withName: "workbench", recursively: false),
              let bounds = bench.geometry?.boundingBox else {
            remove()
            return
        }
        let cameraPosition = camera.convertPosition(SCNVector3Zero, to: root)
        let visitor = bench.convertPosition(cameraPosition, from: root)
        let dx = max(bounds.min.x - visitor.x, 0, visitor.x - bounds.max.x)
        let dz = max(bounds.min.z - visitor.z, 0, visitor.z - bounds.max.z)
        guard hypot(dx, dz) <= 1.6 else {
            remove()
            return
        }
        if hands?.parent !== camera || product != action.product ||
            skin != appearance.skin || clothes != appearance.clothes {
            remove()
            let group = makeHands(product: action.product, appearance: appearance)
            camera.addChildNode(group)
            hands = group
            product = action.product
            skin = appearance.skin
            clothes = appearance.clothes
        }
        hands?.isPaused = snapshot.isPaused
    }

    func setHidden(_ hidden: Bool) {
        hands?.isHidden = hidden
    }

    func remove() {
        hands?.removeFromParentNode()
        hands = nil
        product = nil
        skin = nil
        clothes = nil
    }

    private func makeHands(product: VisitorCraftingProduct,
                           appearance: WalkInteractionAppearance) -> SCNNode {
        let group = SCNNode()
        group.name = "visitorCraftingHands"
        let sleeve = SCNNode(geometry: SCNBox(width: 0.075, height: 0.075, length: 0.25, chamferRadius: 0.02))
        sleeve.position = SCNVector3(0.13, -0.16, -0.25)
        sleeve.geometry?.firstMaterial?.diffuse.contents = appearance.clothes
        group.addChildNode(sleeve)
        let hand = SCNNode(geometry: SCNSphere(radius: 0.045))
        hand.position = SCNVector3(0.13, -0.12, -0.39)
        hand.geometry?.firstMaterial?.diffuse.contents = appearance.skin
        group.addChildNode(hand)
        let handle = SCNNode(geometry: SCNBox(width: 0.035, height: 0.28, length: 0.035, chamferRadius: 0.01))
        handle.position = SCNVector3(0.13, 0.01, -0.39)
        handle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#805b39")
        group.addChildNode(handle)
        let head = SCNNode(geometry: SCNBox(width: 0.19, height: 0.07, length: 0.07, chamferRadius: 0.01))
        head.position = SCNVector3(0.13, 0.16, -0.39)
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color(
            product == .woodDecoration ? "#795138" : "#89979b")
        group.addChildNode(head)
        let swing = SCNAction.sequence([
            .rotateTo(x: 0, y: 0, z: 0.35, duration: 0.3),
            .rotateTo(x: 0, y: 0, z: -0.25, duration: 0.3)
        ])
        group.runAction(.repeatForever(swing), forKey: "visitorCraftingMotion")
        return group
    }
}
