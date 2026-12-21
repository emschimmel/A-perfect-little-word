import AppKit
import GameCore
import SceneKit

@MainActor
final class WalkStablePetting {
    private var timer: Timer?
    private var hand: SCNNode?
    private var feed: SCNNode?
    private var arm: SCNNode?
    private var armRotation = SCNVector3Zero
    private var horseParts: [(node: SCNNode, position: SCNVector3, rotation: SCNVector3)] = []
    private var generation = UUID()
    private(set) var isActive = false
    private var brushing = false

    deinit { timer?.invalidate() }

    func begin(horse: SCNNode, camera: SCNNode, arm: SCNNode?,
               appearance: WalkInteractionAppearance, farmType: FarmType? = nil,
               brushing: Bool = false,
               finished: @escaping @MainActor () -> Void) {
        stop()
        isActive = true
        self.brushing = brushing
        generation = UUID()
        let currentGeneration = generation
        self.arm = arm
        if let arm {
            armRotation = arm.eulerAngles
            if farmType == .chickens {
                let grains = SCNNode()
                for x: Float in [-0.007, 0, 0.007] {
                    let grain = SCNNode(geometry: SCNSphere(radius: 0.003))
                    grain.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e4c15c")
                    grain.position = SCNVector3(x, -0.09, -0.01)
                    grains.addChildNode(grain)
                }
                arm.addChildNode(grains)
                feed = grains
            }
        } else {
            let hand = SCNNode()
            hand.name = "visitorPettingHand"
            let sleeve = SCNNode(geometry: SCNBox(width: 0.13, height: 0.13, length: 0.38, chamferRadius: 0.03))
            sleeve.geometry?.firstMaterial?.diffuse.contents = appearance.clothes
            sleeve.position = SCNVector3(0, 0, 0.1)
            hand.addChildNode(sleeve)
            let fingers = SCNNode(geometry: SCNSphere(radius: 0.08))
            fingers.geometry?.firstMaterial?.diffuse.contents = appearance.skin
            fingers.position = SCNVector3(0, 0, -0.13)
            hand.addChildNode(fingers)
            if farmType == .chickens {
                for x: Float in [-0.035, 0, 0.035] {
                    let grain = SCNNode(geometry: SCNSphere(radius: 0.012))
                    grain.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e4c15c")
                    grain.position = SCNVector3(x, 0.065, -0.13)
                    hand.addChildNode(grain)
                }
            }
            hand.position = SCNVector3(0.28, -0.35, -0.5)
            camera.addChildNode(hand)
            self.hand = hand
        }
        horse.enumerateChildNodes { node, _ in
            if node.name == "horseHead" || node.name == "horseEar" || node.name == "farmAnimalHead" {
                horseParts.append((node, node.position, node.eulerAngles))
            }
        }
        let started = ProcessInfo.processInfo.systemUptime
        let duration = brushing ? 2.2 : 1.8
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isActive, self.generation == currentGeneration else { return }
                let elapsed = ProcessInfo.processInfo.systemUptime - started
                guard elapsed < duration else {
                    self.stop()
                    finished()
                    return
                }
                let envelope = min(1, elapsed * 4, (duration - elapsed) * 4)
                let speed = self.brushing ? 6.5 : (farmType == .chickens ? 12 : 9)
                let stroke = CGFloat(sin(elapsed * speed) * envelope)
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                self.arm?.eulerAngles.x = self.armRotation.x + CGFloat(envelope) * 1.2 + stroke * (self.brushing ? 0.18 : 0.12)
                self.hand?.position.y = -0.35 + stroke * (farmType == .pigs ? 0.06 : (self.brushing ? 0.05 : 0.035))
                self.hand?.position.x = 0.28 + (farmType == .pigs ? stroke * 0.05 : (self.brushing ? stroke * 0.08 : 0))
                self.hand?.position.z = -0.5 - CGFloat(envelope) * 0.16
                for part in self.horseParts {
                    if farmType == .chickens {
                        part.node.position.y = part.position.y - abs(stroke) * 0.12
                        part.node.position.z = part.position.z + abs(stroke) * 0.07
                    } else {
                        let bob = self.brushing ? 0.008 : 0.012
                        let tilt = self.brushing ? 0.06 : 0.09
                        part.node.position.y = part.position.y + stroke * bob
                        part.node.eulerAngles.x = part.rotation.x + stroke * tilt
                    }
                }
                SCNTransaction.commit()
            }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        arm?.eulerAngles = armRotation
        for part in horseParts {
            part.node.position = part.position
            part.node.eulerAngles = part.rotation
        }
        hand?.removeFromParentNode()
        feed?.removeFromParentNode()
        SCNTransaction.commit()
        hand = nil
        feed = nil
        arm = nil
        horseParts.removeAll()
        isActive = false
    }
}
