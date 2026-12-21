import SceneKit

@MainActor
final class WalkHouseStorageDoors {
    private weak var fridge: SCNNode?
    private weak var chest: SCNNode?
    private var target: Bool?

    func update(root: SCNNode, isFood: Bool?) {
        let nextFridge = root.childNode(withName: "houseFridgeHinge", recursively: true)
        let nextChest = root.childNode(withName: "houseChestHinge", recursively: true)
        guard nextFridge !== fridge || nextChest !== chest || isFood != target else { return }
        fridge = nextFridge
        chest = nextChest
        target = isFood

        // The hinge model reaches its final state synchronously, so a paused
        // or concurrently refreshed view cannot leave a stale door angle.
        // SceneKit interpolates the visible presentation over the same short
        // interval; no timer or task needs to be scheduled to finish it.
        SCNTransaction.begin()
        SCNTransaction.disableActions = false
        SCNTransaction.animationDuration = 0.35
        fridge?.eulerAngles.y = target == true ? -.pi / 2 : 0
        chest?.eulerAngles.x = target == false ? -.pi / 2 : 0
        SCNTransaction.commit()
    }
}
