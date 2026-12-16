import Foundation
import SceneKit

@MainActor
final class WalkHouseStorageDoors {
    private weak var fridge: SCNNode?
    private weak var chest: SCNNode?
    private var target: Bool?
    private var timer: Timer?
    private var startTime: TimeInterval = 0
    private var startFridge: CGFloat = 0
    private var startChest: CGFloat = 0

    deinit { timer?.invalidate() }

    func update(root: SCNNode, isFood: Bool?) {
        let nextFridge = root.childNode(withName: "houseFridgeHinge", recursively: true)
        let nextChest = root.childNode(withName: "houseChestHinge", recursively: true)
        guard nextFridge !== fridge || nextChest !== chest || isFood != target else { return }
        let previousFridge = fridge?.eulerAngles.y ?? 0
        let previousChest = chest?.eulerAngles.x ?? 0
        fridge = nextFridge
        chest = nextChest
        target = isFood
        startFridge = previousFridge
        startChest = previousChest
        startTime = ProcessInfo.processInfo.systemUptime
        timer?.invalidate()
        guard fridge != nil || chest != nil else { timer = nil; return }
        tick()
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        let fraction = min(1, max(0, (ProcessInfo.processInfo.systemUptime - startTime) / 0.35))
        let smooth = CGFloat(fraction * fraction * (3 - 2 * fraction))
        let fridgeEnd: CGFloat = target == true ? -.pi / 2 : 0
        let chestEnd: CGFloat = target == false ? -.pi / 2 : 0
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        fridge?.eulerAngles.y = startFridge + (fridgeEnd - startFridge) * smooth
        chest?.eulerAngles.x = startChest + (chestEnd - startChest) * smooth
        SCNTransaction.commit()
        if fraction >= 1 { stop() }
    }
}
