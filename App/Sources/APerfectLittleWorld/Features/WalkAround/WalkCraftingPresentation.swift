import AppKit
import GameCore
import SceneKit

/// Displays the visitor's work without changing the saved crafting action.
@MainActor
final class WalkCraftingPresentation {
    private var hands: SCNNode?
    private var state = WalkCraftingHandState()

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
        let visitor = SceneKitPresentationSupport.cameraPosition(camera, in: bench, relativeTo: root)
        guard SceneKitPresentationSupport.horizontalDistanceToBounds(visitor, bounds: bounds) <= 1.6 else {
            remove()
            return
        }
        let next = WalkCraftingHandState(product: action.product, skin: appearance.skin,
                                         clothes: appearance.clothes)
        hands = SceneKitPresentationSupport.replaceNodeIfIdentityChanged(
            current: hands, on: camera, identityChanged: state != next,
            make: { makeHands(product: action.product, appearance: appearance) }
        )
        state = next
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: hands)
    }

    func setHidden(_ hidden: Bool) {
        hands?.isHidden = hidden
    }

    func remove() {
        SceneKitPresentationSupport.removeNode(hands)
        hands = nil
        state = WalkCraftingHandState()
    }

    private func makeHands(product: VisitorCraftingProduct,
                           appearance: WalkInteractionAppearance) -> SCNNode {
        let group = SCNNode()
        group.name = "visitorCraftingHands"
        SceneKitPresentationSupport.addVisitorHand(to: group, appearance: appearance)
        let handle = SCNNode(geometry: SCNBox(width: 0.035, height: 0.28, length: 0.035, chamferRadius: 0.01))
        handle.position = SCNVector3(0.13, 0.01, -0.39)
        handle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#805b39")
        group.addChildNode(handle)
        let head = SCNNode(geometry: SCNBox(width: 0.19, height: 0.07, length: 0.07, chamferRadius: 0.01))
        head.position = SCNVector3(0.13, 0.16, -0.39)
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color(
            product.inputKind == .wood ? "#795138" : "#89979b")
        group.addChildNode(head)
        let swing = SCNAction.sequence([
            .rotateTo(x: 0, y: 0, z: 0.35, duration: 0.3),
            .rotateTo(x: 0, y: 0, z: -0.25, duration: 0.3)
        ])
        group.runAction(.repeatForever(swing), forKey: "visitorCraftingMotion")
        return group
    }
}
