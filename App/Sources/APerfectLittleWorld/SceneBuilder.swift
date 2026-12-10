import AppKit
import SceneKit
import GameCore

struct SceneBuilder {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    private let scene = SCNScene()

    func build() -> SCNScene {
        let root = scene.rootNode
        let cells = snapshot.roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position)
        let xs = cells.map(\.x), zs = cells.map(\.y)
        let centerX = Float((xs.min() ?? 0) + (xs.max() ?? 10)) / 2
        let centerZ = Float((zs.min() ?? 0) + (zs.max() ?? 8)) / 2
        let sunlight = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        box(root, 3000, 0.1, 3000, centerX, -0.07, centerZ, Palette.ground(snapshot.season)).name = "ground"
        let square = Set(snapshot.squareCells)
        for cell in snapshot.roads {
            let isSquare = square.contains(cell)
            let color = snapshot.season.hasSnowCover ? (isSquare ? "#d8e1e2" : "#e5e9e7") : (isSquare ? "#b7b0a4" : "#c5a77d")
            let tile = box(root, 1, 0.035, 1, Float(cell.x), 0.01, Float(cell.y), Palette.color(color))
            tile.name = isSquare ? "square" : "road"
            if isSquare {
                for i: Float in [-0.25, 0.25] {
                    box(tile, 0.97, 0.008, 0.02, 0, 0.023, i, Palette.color(snapshot.season.hasSnowCover ? "#c7d1d1" : "#918a7f"))
                    box(tile, 0.02, 0.008, 0.97, i, 0.023, 0, Palette.color(snapshot.season.hasSnowCover ? "#c7d1d1" : "#918a7f"))
                }
            } else if !snapshot.season.hasSnowCover {
                for (x, z) in [(-0.25 as Float, -0.21 as Float), (0.18, 0.12), (-0.12, 0.34)] {
                    let stone = box(tile, 0.18, 0.008, 0.11, x, 0.023, z, Palette.color("#d7bc91"))
                    stone.name = "roadStone"
                }
            }
        }
        let castleX = Float(snapshot.castle.position.x), castleZ = Float(snapshot.castle.position.y)
        cylinder(root, 0.58, 0.08, castleX, 0.03, castleZ, Palette.color("#78b6c8")).name = "terrain"
        cylinder(root, 0.46, 0.2, castleX, 0.14, castleZ, Palette.color(snapshot.season.hasSnowCover ? "#e1e9e9" : "#91b968")).name = "terrain"
        castle(root, x: castleX, z: castleZ, light: sunlight)
        let bridge = SCNNode()
        bridge.name = "drawbridge"
        bridge.position = SCNVector3(castleX, 0.15, castleZ + 0.325)
        root.addChildNode(bridge)
        box(bridge, 0.25, 0.06, 0.45, 0, 0, 0.225, Palette.color("#a77a4e"))
        if snapshot.castle.bridge == .closed || snapshot.castle.bridge == .closing {
            bridge.eulerAngles.x = -.pi / 2
        }
        let pondX = Float(xs.min() ?? 0) - 4, pondZ = Float(zs.max() ?? 8) + 4
        let pond = SCNNode(geometry: SCNCylinder(radius: 2.2, height: 0.08))
        pond.geometry?.firstMaterial?.diffuse.contents = Palette.color(snapshot.season.isPondFrozen ? "#d4eef4" : "#79c5df")
        pond.scale = SCNVector3(1.35, 1, 0.75); pond.position = SCNVector3(pondX, 0.04, pondZ)
        pond.name = "pond"; root.addChildNode(pond)
        if !snapshot.season.isPondFrozen {
            for i in 0..<4 {
                let fish = box(root, 0.3, 0.04, 0.13, pondX - 1.0 + Float(i) * 0.65, 0.095, pondZ + (i % 2 == 0 ? 0.4 : -0.3), Palette.color("#f5a66b"))
                fish.eulerAngles.y = CGFloat(i) * 0.8
            }
        } else {
            for i in 0..<3 {
                let crack = box(root, 0.7, 0.02, 0.025, pondX - 1.0 + Float(i) * 0.7, 0.1, pondZ, Palette.color("#ffffff"))
                crack.eulerAngles.y = CGFloat(i) * 0.4
            }
        }
        for (index, offset) in [(-12,-5),(-9,-7),(-6,-4),(-3,-8),(4,-7),(8,-5),(11,-3),(-13,4),(-10,8),(-5,9),(3,9),(8,9),(12,6)].enumerated() {
            tree(root, x: centerX + Float(offset.0), z: centerZ + Float(offset.1), index: index)
        }
        for house in snapshot.houses {
            building(root, position: house.position, name: "house:\(house.id)", appearance: house.appearance, type: .house, light: sunlight)
        }
        for item in snapshot.buildings {
            building(root, position: item.position, name: "building:\(item.id)", appearance: item.appearance, type: item.type, light: sunlight)
        }
        for worker in snapshot.workers where !worker.isDead {
            if let position = worker.position { villager(root, worker: worker, position: position) }
        }
        if let position = snapshot.castle.queenPosition {
            let queen = SCNNode(); queen.name = "queen"
            queen.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(queen)
            let selectable = SCNNode(); selectable.name = "select:__queen__"; queen.addChildNode(selectable)
            cylinder(selectable, 0.2, 0.55, 0, 0.28, 0, Palette.color("#9b4aaf"))
            let head = SCNNode(geometry: SCNSphere(radius: 0.19))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f2c9a2")
            head.position = SCNVector3(0, 0.74, 0); selectable.addChildNode(head)
            cylinder(selectable, 0.16, 0.09, 0, 0.94, 0, Palette.color("#e5b94c"))
        }
        for animal in snapshot.animals {
            if let position = animal.position { animalFigure(root, animal: animal, position: position) }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 9
        camera.zFar = 5000
        let cameraNode = SCNNode(); cameraNode.name = "mapCamera"; cameraNode.camera = camera
        cameraNode.position = SCNVector3(centerX + 18, 24, centerZ + 25)
        cameraNode.look(at: SCNVector3(centerX, 0, centerZ))
        root.addChildNode(cameraNode)
        weather(root, x: centerX, z: centerZ)
        scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
        return scene
    }

    private func label(_ type: BuildingType) -> String {
        switch type {
        case .school: return "School"
        case .chickenCoop: return "Kippenhok"
        case .woodGathererOffice: return "Houthakkerskantoor"
        case .ironGathererOffice: return "IJzerkantoor"
        case .stoneGathererOffice: return "Steenkantoor"
        case .huntingOffice: return "Jachtkantoor"
        default: return type.rawValue
        }
    }
    @discardableResult private func box(_ parent: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: NSColor) -> SCNNode {
        let chamfer = min(0.08, min(w, min(h, d)) / 2)
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: chamfer))
        node.geometry?.firstMaterial?.diffuse.contents = color
        node.position = SCNVector3(x, y, z); parent.addChildNode(node); return node
    }
    @discardableResult private func cylinder(_ parent: SCNNode, _ radius: CGFloat, _ height: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: NSColor) -> SCNNode {
        let node = SCNNode(geometry: SCNCylinder(radius: radius, height: height))
        node.geometry?.firstMaterial?.diffuse.contents = color
        node.position = SCNVector3(x, y, z); parent.addChildNode(node); return node
    }
    private func roof(_ parent: SCNNode, radius: CGFloat, height: CGFloat, x: Float, y: Float, z: Float, color: NSColor, segments: Int = 4) {
        let shape = SCNCone(topRadius: 0, bottomRadius: radius, height: height); shape.radialSegmentCount = segments
        let node = SCNNode(geometry: shape); node.geometry?.firstMaterial?.diffuse.contents = color
        node.position = SCNVector3(x, y, z); if segments == 4 { node.eulerAngles.y = .pi / 4 }; parent.addChildNode(node)
    }
    private func building(_ root: SCNNode, position: GridPoint, name: String, appearance: BuildingAppearance, type: BuildingType, light: Double) {
        let group = SCNNode(); group.position = SCNVector3(Float(position.x), 0, Float(position.y))
        group.name = "select:" + name; group.scale = SCNVector3(0.64, 0.64, 0.64); root.addChildNode(group)
        let wall = Palette.color(appearance.wallColorHex)
        let width: CGFloat = type == .school ? 1.55 : 1.15
        box(group, width, 1.05, 1.1, 0, 0.525, 0, wall)
        if let roofHex = appearance.roofColorHex {
            roof(group, radius: width * 0.82, height: 0.7, x: 0, y: 1.39, z: 0, color: Palette.color(roofHex))
        }
        box(group, 0.26, 0.5, 0.04, 0, 0.25, 0.57, Palette.color("#80583d"))
        for side: Float in [-1, 1] {
            let pane = box(group, 0.23, 0.25, 0.05, side * 0.37, 0.67, 0.57, Palette.color(light < 0.1 ? "#ffdc7f" : "#b4dce6"))
            pane.name = "window"
            if light < 0.1 { pane.geometry?.firstMaterial?.emission.contents = Palette.color("#d89936") }
            box(group, 0.025, 0.25, 0.02, side * 0.37, 0.67, 0.61, Palette.color("#76543d"))
            box(group, 0.25, 0.025, 0.02, side * 0.37, 0.67, 0.61, Palette.color("#76543d"))
        }
        if type == .school {
            box(group, 0.2, 0.38, 0.2, 0, 1.85, 0, Palette.color("#e9c977"))
        } else if appearance.roofColorHex != nil {
            box(group, 0.16, 0.45, 0.16, -0.35, 1.54, -0.15, Palette.color("#976956"))
        }
        if snapshot.season.hasSnowCover && appearance.roofColorHex != nil {
            roof(group, radius: width * 0.83, height: 0.72, x: 0, y: 1.42, z: 0, color: Palette.color("#f0f7f7"))
        }
    }
    private func castle(_ root: SCNNode, x: Float, z: Float, light: Double) {
        let group = SCNNode(); group.name = "select:__castle__"; group.position = SCNVector3(x, 0.25, z); group.scale = SCNVector3(0.23, 0.23, 0.23); root.addChildNode(group)
        let wall = Palette.color(snapshot.castle.appearance.wallColorHex)
        let roofColor = snapshot.castle.appearance.roofColorHex.map { Palette.color($0) }
        box(group, 3.1, 2.2, 2.1, 0, 1.1, 0, wall)
        box(group, 0.65, 1.0, 0.08, 0, 0.5, 1.09, Palette.color("#76543d"))
        for side: Float in [-1, 1] {
            cylinder(group, 0.65, 2.8, side * 1.6, 1.4, 0.5, wall)
            if let roofColor { roof(group, radius: 0.8, height: 1.1, x: side * 1.6, y: 3.35, z: 0.5, color: roofColor, segments: 12) }
            let pane = box(group, 0.22, 0.35, 0.08, side * 1.6, 1.65, 1.15, Palette.color(light < 0.1 ? "#ffdc7f" : "#a6d7e3"))
            if light < 0.1 { pane.geometry?.firstMaterial?.emission.contents = Palette.color("#d89936") }
            cylinder(group, 0.07, 0.8, side * 1.6, 3.8, 0.5, Palette.color("#aa8d55"))
            box(group, 0.55, 0.3, 0.03, side * 1.6 + 0.25, 4.0, 0.5, Palette.color("#c65c63"))
        }
        if let roofColor {
            roof(group, radius: 2.1, height: 0.8, x: 0, y: 2.6, z: 0, color: roofColor)
            if snapshot.season.hasSnowCover {
                roof(group, radius: 2.12, height: 0.82, x: 0, y: 2.63, z: 0, color: Palette.color("#f0f7f7"))
            }
        }
    }
    private func tree(_ root: SCNNode, x: Float, z: Float, index: Int) {
        cylinder(root, 0.16, 1.2, x, 0.6, z, Palette.color("#8c684c"))
        if snapshot.season.hasSnowCover {
            for side: Float in [-1, 1] {
                let branch = box(root, 0.1, 0.8, 0.1, x + side * 0.2, 1.2, z, Palette.color("#8c684c"))
                branch.eulerAngles.z = CGFloat(side) * 0.55
            }
        } else {
            let crown = SCNNode(geometry: SCNSphere(radius: 0.7)); crown.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: index)
            crown.position = SCNVector3(x, 1.55, z); root.addChildNode(crown)
            if snapshot.season.hasBirdNests {
                cylinder(root, 0.25, 0.12, x, 1.85, z + 0.35, Palette.color("#9c7245"))
            }
        }
        if snapshot.season.hasFallenLeaves {
            for i in 0..<4 {
                let a = Float(i) * 1.57
                cylinder(root, 0.17, 0.025, x + cos(a) * 0.65, 0.02, z + sin(a) * 0.65, Palette.foliage(snapshot.season, index: index + i))
            }
        }
    }
    private func weather(_ root: SCNNode, x: Float, z: Float) {
        guard snapshot.season.weather == .rain || snapshot.season.weather == .storm || snapshot.season.weather == .snow else { return }
        let snow = snapshot.season.weather == .snow
        let particles = SCNParticleSystem()
        particles.birthRate = snow ? 300 : 500
        particles.particleLifeSpan = snow ? 5 : 1.6
        particles.particleSize = snow ? 0.12 : 0.04
        particles.particleColor = snow ? .white : Palette.color("#aac9e0")
        particles.emitterShape = SCNBox(width: 35, height: 0.1, length: 28, chamferRadius: 0)
        particles.birthLocation = .volume
        particles.birthDirection = .constant
        particles.emittingDirection = SCNVector3(0, -1, 0)
        particles.particleVelocity = snow ? 2 : 8
        particles.spreadingAngle = snow ? 15 : 4
        let emitter = SCNNode(); emitter.name = "weather"; emitter.position = SCNVector3(x, 12, z)
        emitter.addParticleSystem(particles); root.addChildNode(emitter)
    }
    private func animalFigure(_ root: SCNNode, animal: AnimalView, position: GridPoint) {
        let carrier = SCNNode(); carrier.name = "animalID:\(animal.id)"
        carrier.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(carrier)
        let model = SCNNode(); model.name = "animalDirection"; carrier.addChildNode(model)
        let color: NSColor
        let size: CGFloat
        switch animal.kind {
        case .cat: color = Palette.color("#b88662"); size = 0.18
        case .mouse: color = Palette.color("#aaa2a4"); size = 0.10
        case .rooster: color = Palette.color("#c87853"); size = 0.15
        case .hen: color = Palette.color("#efe1be"); size = 0.14
        case .chick: color = Palette.color("#f8d85c"); size = 0.11
        }
        func oval(_ name: String, _ radius: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat,
                  _ scale: SCNVector3, _ color: NSColor) {
            let node = SCNNode(geometry: SCNSphere(radius: radius))
            node.name = name
            node.geometry?.firstMaterial?.diffuse.contents = color
            node.position = SCNVector3(x, y, z)
            node.scale = scale
            model.addChildNode(node)
        }
        let dark = Palette.color("#493d43")
        let pink = Palette.color("#eaa5a5")
        oval("animal:\(animal.kind.rawValue)", size, 0, size * 1.05, 0,
             SCNVector3(1, 0.9, 1.25), color)
        oval("animalHead", size * 0.7, 0, size * 1.65, size * 0.8,
             SCNVector3(1, 1, 1), color)
        if animal.kind == .cat || animal.kind == .mouse {
            let cat = animal.kind == .cat
            for side: Float in [-1, 1] {
                let x = CGFloat(side) * size
                if cat {
                    let ear = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: size * 0.3, height: size * 0.65))
                    ear.name = "animalEar"
                    ear.geometry?.firstMaterial?.diffuse.contents = color
                    ear.position = SCNVector3(x * 0.48, size * 2.25, size * 0.78)
                    model.addChildNode(ear)
                } else {
                    oval("animalEar", size * 0.42, x * 0.52, size * 2.12, size * 0.72,
                         SCNVector3(1, 1, 0.45), color)
                    oval("earInner", size * 0.25, x * 0.52, size * 2.12, size * 0.91,
                         SCNVector3(1, 1, 0.3), pink)
                }
                for z: CGFloat in [-0.7, 0.7] {
                    oval("animalPaw", size * 0.25, x * 0.65, size * 0.25, size * z,
                         SCNVector3(1, 0.65, 1.25), color)
                }
            }
            let tail = SCNNode(geometry: SCNCapsule(capRadius: size * (cat ? 0.13 : 0.08), height: size * 1.7))
            tail.name = "animalTail"
            tail.geometry?.firstMaterial?.diffuse.contents = cat ? color : pink
            tail.position = SCNVector3(0, size * (cat ? 1.35 : 0.8), -size * 1.55)
            tail.eulerAngles.x = cat ? -0.65 : -.pi / 2.5
            model.addChildNode(tail)
            oval("animalNose", size * 0.12, 0, size * 1.5, size * 1.5,
                 SCNVector3(1, 0.7, 0.6), pink)
        } else {
            let wingColor = Palette.color(animal.kind == .rooster ? "#e59a65" : animal.kind == .hen ? "#ddc99f" : "#ffe993")
            let tailColor = animal.kind == .rooster ? Palette.color("#397b78") : wingColor
            for side: Float in [-1, 1] {
                let x = CGFloat(side) * size
                oval("birdWing", size * 0.5, x * 0.86, size * 1.15, -size * 0.12,
                     SCNVector3(0.48, 0.8, 1.15), wingColor)
                oval("birdFoot", size * 0.2, x * 0.42, size * 0.1, size * 0.34,
                     SCNVector3(0.75, 0.45, 1.5), Palette.color("#e9a43c"))
            }
            oval("birdTail", size * 0.48, 0, size * 1.6, -size * 1.05,
                 SCNVector3(0.8, 1, 0.7), tailColor)
            let beak = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: size * 0.3, height: size * 0.6)); beak.name = "birdBeak"
            beak.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e9a43c")
            beak.position = SCNVector3(0, size * 1.55, size * 1.55); beak.eulerAngles.x = .pi / 2; model.addChildNode(beak)
            if animal.kind == .rooster {
                for z: CGFloat in [0.45, 0.75, 1.05] {
                    oval("roosterComb", size * 0.25, 0, size * 2.33, size * z,
                         SCNVector3(0.65, 1, 1), Palette.color("#d94949"))
                }
                oval("roosterWattle", size * 0.17, 0, size * 1.25, size * 1.42,
                     SCNVector3(0.7, 1.25, 0.7), Palette.color("#d94949"))
            }
        }
        for side: Float in [-1, 1] {
            oval("animalEye", size * 0.10, CGFloat(side) * size * 0.3, size * 1.8, size * 1.4,
                 SCNVector3(1, 1, 1), dark)
        }
    }
    private func villager(_ root: SCNNode, worker: WorkerView, position: GridPoint) {
        let carrier = SCNNode(); carrier.name = "workerID:\(worker.id)"
        carrier.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(carrier)
        let group = SCNNode(); group.name = "select:worker:\(worker.id)"
        carrier.addChildNode(group)
        let scale: Float = worker.kind == .child ? 0.7 : 1
        group.scale = SCNVector3(scale, scale, scale)
        let body = cylinder(group, 0.2, 0.55, 0, 0.28, 0, Palette.color(worker.sex == .female ? "#cb7595" : "#5c88b8"))
        if worker.destination != nil {
            let sway = SCNAction.sequence([.rotateBy(x: 0, y: 0, z: 0.12, duration: 0.3), .rotateBy(x: 0, y: 0, z: -0.24, duration: 0.6), .rotateBy(x: 0, y: 0, z: 0.12, duration: 0.3)])
            body.runAction(.repeatForever(sway))
        }
        for side: Float in [-1, 1] {
            box(group, 0.12, 0.32, 0.12, side * 0.13, 0.16, 0, Palette.color("#65575b"))
            let arm = SCNNode(geometry: SCNCapsule(capRadius: 0.065, height: 0.34))
            arm.geometry?.firstMaterial?.diffuse.contents = Palette.color(worker.sex == .female ? "#cb7595" : "#5c88b8")
            arm.position = SCNVector3(side * 0.23, 0.37, 0)
            arm.eulerAngles.z = CGFloat(side) * 0.16
            group.addChildNode(arm)
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.19)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color(worker.isTanned ? "#c98e65" : "#f2c9a2")
        head.position = SCNVector3(0, 0.74, 0); group.addChildNode(head)
        let hair = SCNNode(geometry: SCNSphere(radius: 0.18))
        hair.geometry?.firstMaterial?.diffuse.contents = Palette.color("#765343")
        hair.scale = SCNVector3(1, 0.46, 1)
        hair.position = SCNVector3(0, 0.88, -0.025); group.addChildNode(hair)
        for side: Float in [-1, 1] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.018))
            eye.name = "villagerEye"
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#3a3040")
            eye.position = SCNVector3(side * 0.065, 0.76, 0.175); group.addChildNode(eye)
        }
        if worker.hasUmbrella {
            cylinder(group, 0.03, 0.65, 0.2, 0.85, 0, Palette.color("#735c54"))
            roof(group, radius: 0.5, height: 0.25, x: 0.2, y: 1.22, z: 0, color: Palette.color("#d87783"), segments: 12)
        }
    }
}
