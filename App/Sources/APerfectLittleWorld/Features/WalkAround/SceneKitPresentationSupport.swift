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
}
