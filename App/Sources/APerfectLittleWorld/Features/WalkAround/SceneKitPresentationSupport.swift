import SceneKit

enum SceneKitPresentationSupport {
    static func addVisitorHand(to group: SCNNode, appearance: WalkInteractionAppearance) {
        let sleeve = SCNNode(geometry: SCNBox(width: 0.075, height: 0.075, length: 0.25, chamferRadius: 0.02))
        sleeve.position = SCNVector3(0.13, -0.16, -0.25)
        sleeve.geometry?.firstMaterial?.diffuse.contents = appearance.clothes
        group.addChildNode(sleeve)
        let hand = SCNNode(geometry: SCNSphere(radius: 0.045))
        hand.position = SCNVector3(0.13, -0.12, -0.39)
        hand.geometry?.firstMaterial?.diffuse.contents = appearance.skin
        group.addChildNode(hand)
    }

    /// Detaches a presentation node without requiring optional chaining at each call site.
    static func removeNode(_ node: SCNNode?) {
        node?.removeFromParentNode()
    }

    /// Applies the snapshot pause flag to presentation-only SceneKit actions.
    static func setPaused(_ paused: Bool, on node: SCNNode?) {
        node?.isPaused = paused
    }

    static func setPaused(_ paused: Bool, on scene: SCNScene?) {
        scene?.isPaused = paused
    }

    /// Reuses the installed node while it still belongs to `parent` and its
    /// presentation identity is unchanged; otherwise replaces it in one place.
    @discardableResult
    static func replaceNodeIfIdentityChanged(
        current: SCNNode?, on parent: SCNNode, identityChanged: Bool,
        make: () -> SCNNode
    ) -> SCNNode {
        if let current, current.parent === parent, !identityChanged { return current }
        removeNode(current)
        let replacement = make()
        parent.addChildNode(replacement)
        return replacement
    }

    /// Horizontal distance from a point to a local bounding box; zero inside the box.
    static func horizontalDistanceToBounds(_ point: SCNVector3,
                                           bounds: (min: SCNVector3, max: SCNVector3)) -> CGFloat {
        let dx = max(bounds.min.x - point.x, 0, point.x - bounds.max.x)
        let dz = max(bounds.min.z - point.z, 0, point.z - bounds.max.z)
        return CGFloat(hypot(dx, dz))
    }

    /// Camera origin expressed in `node` coordinates through the shared scene root.
    static func cameraPosition(_ camera: SCNNode, in node: SCNNode, relativeTo root: SCNNode) -> SCNVector3 {
        node.convertPosition(camera.convertPosition(SCNVector3Zero, to: root), from: root)
    }
}
