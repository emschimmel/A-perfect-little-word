import AppKit
import SceneKit
import GameCore

struct SceneBuilder {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    private let scene = SCNScene()

    func build() -> SCNScene {
        let root = scene.rootNode
        let cells = snapshot.roads + snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
            snapshot.gatherables.map(\.position) + [snapshot.castle.position]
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
        villageDecorations(root, sunlight: sunlight)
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
        // Keep this decorative pond anchored to the fixed castle position.
        // Gatherable replenishment and later village growth must not move it;
        // it remains presentation-only geometry, with no gameplay obstacle.
        let pondX = castleX - 12
        let pondZ = castleZ + 12
        let pond = SCNNode(geometry: SCNCylinder(radius: 2.2, height: 0.08))
        pond.geometry?.firstMaterial?.diffuse.contents = Palette.color(snapshot.season.isPondFrozen ? "#d4eef4" : "#79c5df")
        pond.scale = SCNVector3(1.35, 1, 0.75); pond.position = SCNVector3(pondX, 0.04, pondZ)
        pond.name = "pond"; root.addChildNode(pond)
        pondReeds(root, x: pondX, z: pondZ)
        if !snapshot.season.isPondFrozen {
            pondFish(root, x: pondX, z: pondZ)
            if snapshot.season.hasPondSwimmers {
                for (index, point) in [(-0.75 as Float, 0.45 as Float), (0.55, -0.35), (0.95, 0.7)].enumerated() {
                    let ripple = SCNCylinder(radius: 0.22, height: 0.012)
                    ripple.firstMaterial?.diffuse.contents = Palette.color("#c6e8e8")
                    ripple.firstMaterial?.transparency = 0.72
                    let ring = SCNNode(geometry: ripple)
                    ring.name = "pondSwimmerRipple"
                    ring.scale = SCNVector3(1.35, 1, 0.75)
                    ring.position = SCNVector3(pondX + point.0, 0.09, pondZ + point.1)
                    ring.eulerAngles.y = CGFloat(index) * 0.35
                    root.addChildNode(ring)
                }
            }
        } else {
            for i in 0..<3 {
                let crack = box(root, 0.7, 0.02, 0.025, pondX - 1.0 + Float(i) * 0.7, 0.1, pondZ, Palette.color("#ffffff"))
                crack.eulerAngles.y = CGFloat(i) * 0.4
            }
            frozenPondSkatingMarks(root, x: pondX, z: pondZ)
        }
        if snapshot.season.hasSnowCover {
            winterActivityVignette(root, x: castleX + 10, z: castleZ + 7)
        }
        for house in snapshot.houses {
            building(root, position: house.position, name: "house:\(house.id)", appearance: house.appearance, type: .house, light: sunlight)
        }
        for item in snapshot.buildings {
            building(root, position: item.position, name: "building:\(item.id)", appearance: item.appearance,
                     type: item.type, light: sunlight, buildingID: item.id)
        }
        schoolPlayground(root)
        gatherableObjects(root)
        for worker in snapshot.workers where !worker.isDead {
            if let position = worker.position { villager(root, worker: worker, position: position) }
        }
        if let position = snapshot.castle.queenPosition {
            let queen = SCNNode(); queen.name = "queen"
            queen.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(queen)
            let selectable = SCNNode(); selectable.name = "villagerDirection"; queen.addChildNode(selectable)
            selectable.scale = SCNVector3(0.42, 0.42, 0.42)
            let hitTarget = SCNNode(); hitTarget.name = "select:__queen__"; selectable.addChildNode(hitTarget)
            cylinder(hitTarget, 0.2, 0.55, 0, 0.28, 0, Palette.color("#9b4aaf"))
            let head = SCNNode(geometry: SCNSphere(radius: 0.19))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f2c9a2")
            head.position = SCNVector3(0, 0.74, 0); hitTarget.addChildNode(head)
            cylinder(hitTarget, 0.16, 0.09, 0, 0.94, 0, Palette.color("#e5b94c"))
        }
        for animal in snapshot.animals {
            if let position = animal.position { animalFigure(root, animal: animal, position: position) }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = MapSceneView.initialZoom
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

    private func villageDecorations(_ root: SCNNode, sunlight: Double) {
        let occupied = Set(snapshot.roads + snapshot.houses.map(\.position) +
                           snapshot.buildings.map(\.position) +
                           snapshot.gatherables.map(\.position) + [snapshot.castle.position])
        let roads = snapshot.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        var used = Set<GridPoint>()
        let directions = [(0, -1), (1, 0), (0, 1), (-1, 0)]
        for (index, road) in roads.enumerated() where index.isMultiple(of: 2) {
            for (dx, dy) in directions {
                var point = road
                point.x += dx
                point.y += dy
                guard !occupied.contains(point), !used.contains(point),
                      abs(point.x - snapshot.castle.position.x) + abs(point.y - snapshot.castle.position.y) > 1 else { continue }
                used.insert(point)
                let x = Float(point.x)
                let z = Float(point.y)
                if index.isMultiple(of: 4) {
                    streetLamp(root, x: x, z: z, lit: sunlight < 0.1)
                } else {
                    garden(root, x: x, z: z, index: index)
                }
                break
            }
        }
    }

    private func streetLamp(_ root: SCNNode, x: Float, z: Float, lit: Bool) {
        let lamp = SCNNode(); lamp.name = "streetLamp"
        lamp.position = SCNVector3(x, 0, z); root.addChildNode(lamp)
        let metal = Palette.color("#5e645d")
        cylinder(lamp, 0.11, 0.08, 0, 0.04, 0, metal)
        cylinder(lamp, 0.045, 0.95, 0, 0.51, 0, metal)
        let glass = box(lamp, 0.2, 0.25, 0.2, 0, 1.08, 0, Palette.color(lit ? "#ffe5a0" : "#cbdedb"))
        glass.name = "lampGlass"
        if lit { glass.geometry?.firstMaterial?.emission.contents = Palette.color("#c1883d") }
        roof(lamp, radius: 0.19, height: 0.16, x: 0, y: 1.28, z: 0, color: metal)
    }

    private func garden(_ root: SCNNode, x: Float, z: Float, index: Int) {
        let garden = SCNNode(); garden.name = "villageGarden"
        garden.position = SCNVector3(x, 0, z); root.addChildNode(garden)
        for (offset, radius): (Float, CGFloat) in [(-0.15, 0.16), (0.03, 0.2), (0.2, 0.14)] {
            let shrub = SCNNode(geometry: SCNSphere(radius: radius))
            shrub.geometry?.firstMaterial?.diffuse.contents = snapshot.season.hasSnowCover
                ? Palette.color("#cedfd9") : Palette.foliage(snapshot.season, index: index)
            shrub.position = SCNVector3(offset, Float(radius) * 0.65, 0)
            garden.addChildNode(shrub)
        }
        if !snapshot.season.hasSnowCover {
            for offset: Float in [-0.12, 0.12] {
                let flower = SCNNode(geometry: SCNSphere(radius: 0.045))
                flower.geometry?.firstMaterial?.diffuse.contents = Palette.color(offset < 0 ? "#f5d477" : "#df8195")
                flower.position = SCNVector3(offset, 0.13, 0.17)
                garden.addChildNode(flower)
            }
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
    private func building(_ root: SCNNode, position: GridPoint, name: String, appearance: BuildingAppearance,
                          type: BuildingType, light: Double, buildingID: ID? = nil) {
        let group = SCNNode(); group.position = SCNVector3(Float(position.x), 0, Float(position.y))
        group.name = "select:" + name
        let mapScale: Float = type == .chickenCoop ? 0.52 : 0.64
        group.scale = SCNVector3(mapScale, mapScale, mapScale)
        root.addChildNode(group)
        let wall = Palette.color(appearance.wallColorHex)
        if type == .market {
            market(group, layout: appearance.layoutIndex, color: wall)
            return
        }
        if type == .chickenCoop {
            chickenCoop(group, buildingID: buildingID, wall: wall,
                        roofColor: appearance.roofColorHex.map { Palette.color($0) }, light: light)
            return
        }
        if type == .farmPlants {
            let farmType = snapshot.buildings.first(where: { $0.id == buildingID })?.farmType
            plantFarm(group, appearance: appearance, farmType: farmType)
            return
        }
        if type == .farmAnimals {
            let farmType = snapshot.buildings.first(where: { $0.id == buildingID })?.farmType
            animalFarm(group, appearance: appearance, farmType: farmType)
            return
        }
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
        buildingLayout(group, index: appearance.layoutIndex, width: width, wall: wall,
                       roofColor: appearance.roofColorHex.map { Palette.color($0) })
        buildingDetails(group, type: type)
        let themedIndex = type == .house ? (appearance.houseSkinIndex ?? appearance.layoutIndex) : appearance.layoutIndex
        themedDetails(group, type: type, index: themedIndex)
        professionSign(group, type: type)
    }

    private func plantFarm(_ group: SCNNode, appearance: BuildingAppearance, farmType: FarmType?) {
        let soil = Palette.color(snapshot.season.hasSnowCover ? "#cbd2c8" : "#805b3c")
        let furrow = Palette.color(snapshot.season.hasSnowCover ? "#a8b8a8" : "#a87b50")
        let plants = Palette.color(snapshot.season.hasSnowCover ? "#8ba88a" : "#69a44f")
        let border = Palette.color(appearance.wallColorHex)
        box(group, 1.48, 0.12, 1.48, 0, 0.06, 0, border).name = "plantFarmBorder"
        box(group, 1.34, 0.06, 1.34, 0, 0.14, 0, soil).name = "plantFarmSoil"

        let rows = SCNNode()
        rows.name = "plantFarmRows"
        if !appearance.layoutIndex.isMultiple(of: 2) { rows.eulerAngles.y = .pi / 2 }
        group.addChildNode(rows)
        for z: Float in [-0.48, -0.16, 0.16, 0.48] {
            box(rows, 1.2, 0.045, 0.18, 0, 0.19, z, furrow)
            for x: Float in [-0.45, -0.15, 0.15, 0.45] {
                let plant: SCNNode
                if let farmType {
                    plant = FarmVisuals.crop(farmType, scale: 0.28)
                    plant.position = SCNVector3(x, 0.22, z)
                } else {
                    plant = SCNNode(geometry: SCNSphere(radius: 0.105))
                    plant.geometry?.firstMaterial?.diffuse.contents = plants
                    plant.scale = SCNVector3(1, 0.7, 1)
                    plant.position = SCNVector3(x, 0.27, z)
                }
                plant.name = "plantFarmCrop"
                rows.addChildNode(plant)
            }
        }
        farmShed(group, appearance: appearance)
    }

    private func animalFarm(_ group: SCNNode, appearance: BuildingAppearance, farmType: FarmType?) {
        box(group, 1.48, 0.12, 1.48, 0, 0.06, 0, Palette.color(appearance.wallColorHex))
        box(group, 1.3, 0.06, 1.3, 0, 0.14, 0, Palette.color(snapshot.season.hasSnowCover ? "#d6e5dc" : "#91bd72"))
        for x: Float in [-0.66, 0.66] {
            box(group, 0.06, 0.25, 1.4, x, 0.27, 0, Palette.color("#98724c"))
        }
        for z: Float in [-0.66, 0.66] {
            box(group, 1.4, 0.25, 0.06, 0, 0.27, z, Palette.color("#98724c"))
        }
        if let farmType {
            for (x, z): (Float, Float) in [(-0.3, -0.25), (0.3, 0.2), (-0.25, 0.35)] {
                let animal = FarmVisuals.animal(farmType, scale: 0.35)
                animal.position = SCNVector3(x, 0.18, z)
                group.addChildNode(animal)
            }
        }
        farmShed(group, appearance: appearance)
    }

    private func farmShed(_ group: SCNNode, appearance: BuildingAppearance) {
        let shed = SCNNode()
        shed.name = "farmShed"
        shed.position = SCNVector3(-0.49, 0.18, -0.48)
        group.addChildNode(shed)
        box(shed, 0.42, 0.38, 0.35, 0, 0.19, 0, Palette.color(appearance.wallColorHex))
        roof(shed, radius: 0.34, height: 0.24, x: 0, y: 0.49, z: 0,
             color: Palette.color(snapshot.season.hasSnowCover ? "#f0f7f7" : (appearance.roofColorHex ?? "#8b3a2f")))
        box(shed, 0.14, 0.25, 0.025, 0, 0.125, 0.19, Palette.color("#714b33"))
    }

    private func schoolPlayground(_ root: SCNNode) {
        guard let school = snapshot.school,
              let building = snapshot.buildings.first(where: { $0.id == school.buildingID && $0.type == .school }) else { return }

        let occupied = Set(snapshot.roads + snapshot.houses.map(\.position) +
                           snapshot.buildings.map(\.position) +
                           snapshot.gatherables.map(\.position) + [snapshot.castle.position])
        let offsets = [(0, 1), (1, 0), (0, -1), (-1, 0),
                       (1, 1), (1, -1), (-1, -1), (-1, 1)]
        guard let offset = offsets.first(where: { offset in
            let x = building.position.x + offset.0
            let y = building.position.y + offset.1
            return !occupied.contains(where: { $0.x == x && $0.y == y })
        }) else { return }

        let yard = SCNNode()
        yard.name = "schoolPlayground"
        yard.position = SCNVector3(Float(building.position.x + offset.0), 0, Float(building.position.y + offset.1))
        root.addChildNode(yard)
        box(yard, 0.82, 0.035, 0.82, 0, 0.02, 0, Palette.color(snapshot.season.hasSnowCover ? "#e5e9d8" : "#b9d994"))
        let wood = Palette.color("#8a6546")
        for side: Float in [-1, 1] {
            for along: Float in [-0.36, 0, 0.36] {
                box(yard, 0.055, 0.3, 0.055, side * 0.42, 0.17, along, wood)
                box(yard, 0.055, 0.3, 0.055, along, 0.17, side * 0.42, wood)
            }
            box(yard, 0.05, 0.08, 0.78, side * 0.42, 0.24, 0, wood)
            box(yard, 0.78, 0.08, 0.05, 0, 0.24, side * 0.42, wood)
        }

        // A swing and slide make this clearly a playground without adding
        // simulated children or placing anything on a road cell.
        let frame = Palette.color("#d66d73")
        for side: Float in [-1, 1] {
            let support = box(yard, 0.045, 0.62, 0.045, -0.22 + side * 0.12, 0.34, -0.12, frame)
            support.eulerAngles.z = CGFloat(side) * 0.18
        }
        box(yard, 0.46, 0.055, 0.055, -0.22, 0.66, -0.12, frame)
        for x: Float in [-0.29, -0.15] {
            box(yard, 0.025, 0.36, 0.025, x, 0.45, -0.12, Palette.color("#d9bd77"))
        }
        box(yard, 0.2, 0.045, 0.14, -0.22, 0.27, -0.12, Palette.color("#e8a84a"))

        box(yard, 0.055, 0.45, 0.055, 0.2, 0.25, 0.12, Palette.color("#4e9bb5"))
        box(yard, 0.055, 0.45, 0.055, 0.38, 0.25, 0.12, Palette.color("#4e9bb5"))
        let slide = box(yard, 0.26, 0.055, 0.48, 0.29, 0.2, 0.36, Palette.color("#e47d67"))
        slide.eulerAngles.x = -0.34
    }

    private func chickenCoop(_ group: SCNNode, buildingID: ID?, wall: NSColor, roofColor: NSColor?, light: Double) {
        let wood = Palette.color("#76543d")
        let darkWood = Palette.color("#573e30")
        let floor = Palette.color("#d9c18c")

        // Low, broad walls and a steep two-plane roof distinguish the coop
        // from the village's ordinary gable-roofed houses.
        box(group, 1.18, 0.78, 1.06, 0, 0.4, 0, wall)
        box(group, 1.08, 0.045, 0.96, 0, 0.045, 0, floor)
        if let roofColor {
            let leftRoof = box(group, 0.82, 0.11, 1.28, -0.3, 0.99, 0, roofColor)
            leftRoof.eulerAngles.z = 0.62
            let rightRoof = box(group, 0.82, 0.11, 1.28, 0.3, 0.99, 0, roofColor)
            rightRoof.eulerAngles.z = -0.62
        }

        // Main entrance, small chicken pop-hole, and ramp.
        box(group, 0.31, 0.48, 0.035, 0, 0.26, 0.55, wood)
        box(group, 0.22, 0.19, 0.035, 0.39, 0.18, 0.55, darkWood)
        let ramp = box(group, 0.25, 0.045, 0.3, 0.39, 0.08, 0.6, wood)
        ramp.eulerAngles.x = -0.24
        for rung: Float in [0.52, 0.61, 0.7] {
            box(group, 0.27, 0.025, 0.035, 0.39, 0.12 - (rung - 0.52) * 0.22, rung, Palette.color("#c19a67"))
        }

        // A cross-barred window and visible nest boxes read as coop fixtures;
        // no decorative animal or stockpile is fabricated.
        let windowColor = Palette.color(light < 0.1 ? "#252d31" : "#a8d3dd")
        box(group, 0.32, 0.26, 0.04, -0.4, 0.51, 0.55, windowColor)
        for x: Float in [-0.5, -0.4, -0.3] {
            box(group, 0.025, 0.28, 0.025, x, 0.51, 0.58, wood)
        }
        box(group, 0.34, 0.025, 0.025, -0.4, 0.51, 0.58, wood)
        if let buildingID,
           let coop = snapshot.coops.first(where: { $0.buildingID == buildingID }) {
            // Foraging birds appear in animals; birds inside the coop do not.
            // Use the coop's actual membership instead of looking for nil
            // positions in an array that omits indoor chickens altogether.
            let outdoorIDs = Set(snapshot.animals.map(\.id))
            let indoorBirds = coop.animals.filter {
                guard let id = $0.id else { return false }
                return !outdoorIDs.contains(id)
            }
            for (index, animal) in indoorBirds.prefix(3).enumerated() {
                let x = -0.48 + Float(index) * 0.08
                let birdColor = Palette.color(animal.isChick ? "#f8d85c" :
                                              animal.isRooster ? "#c87853" : "#efe1be")
                let body = SCNNode(geometry: SCNSphere(radius: animal.isChick ? 0.055 : 0.07))
                body.name = "coopAnimalDisplay"
                body.geometry?.firstMaterial?.diffuse.contents = birdColor
                body.scale = SCNVector3(1, 0.78, 0.55)
                body.position = SCNVector3(x, 0.48, 0.61)
                group.addChildNode(body)
                let head = SCNNode(geometry: SCNSphere(radius: 0.045))
                head.name = "coopAnimalDisplay"
                head.geometry?.firstMaterial?.diffuse.contents = birdColor
                head.position = SCNVector3(x + 0.025, 0.55, 0.62)
                group.addChildNode(head)
                if animal.isRooster {
                    let comb = SCNNode(geometry: SCNSphere(radius: 0.025))
                    comb.name = "coopAnimalDisplay"
                    comb.geometry?.firstMaterial?.diffuse.contents = Palette.color("#d94949")
                    comb.position = SCNVector3(x + 0.025, 0.59, 0.62)
                    group.addChildNode(comb)
                }
            }
        }
        box(group, 0.28, 0.2, 0.22, -0.46, 0.2, -0.25, wood)
        box(group, 0.2, 0.09, 0.12, -0.46, 0.35, -0.25, Palette.color("#cfad70"))
        cylinder(group, 0.035, 0.62, 0.35, 0.45, -0.36, wood)

        // A compact fenced run stays within the coop's grid cell.
        let fence = Palette.color("#9b7049")
        for side: Float in [-1, 1] {
            box(group, 0.045, 0.3, 0.045, side * 0.57, 0.15, 0.34, fence)
            box(group, 0.045, 0.3, 0.045, 0.3, 0.15, 0.57, fence)
        }
        box(group, 0.045, 0.06, 0.5, -0.57, 0.25, 0.34, fence)
        box(group, 0.5, 0.06, 0.045, 0.3, 0.25, 0.57, fence)

        // The raised sign is attached to the coop itself: no map cell or
        // simulated building position is moved to make it visible.
        let sign = SCNNode()
        sign.name = "chickenCoopSign"
        group.addChildNode(sign)
        for side: Float in [-1, 1] {
            box(sign, 0.045, 0.54, 0.045, side * 0.42, 1.31, 0.57, darkWood)
        }
        let plaque = box(sign, 1.22, 0.3, 0.07, 0, 1.63, 0.57, darkWood)
        plaque.name = "chickenCoopNamePlaque"

        let emblem = SCNNode(geometry: SCNSphere(radius: 0.105))
        emblem.name = "chickenCoopEmblem"
        emblem.position = SCNVector3(0, 1.64, 0.635)
        emblem.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff2d6")
        sign.addChildNode(emblem)
        box(sign, 0.07, 0.075, 0.06, 0, 1.76, 0.635, Palette.color("#cb5550"))
        box(sign, 0.07, 0.045, 0.06, 0.10, 1.63, 0.64, Palette.color("#e7ad4a"))
    }

    private func market(_ group: SCNNode, layout: Int, color: NSColor) {
        let wood = Palette.color("#80583d")
        let produce = [Palette.color("#d77851"), Palette.color("#e5c25e"), Palette.color("#82a75e")]
        box(group, 1.42, 0.08, 1.28, 0, 0.04, 0, Palette.color("#c7b497")).name = "marketGround"
        // The six arrangements are open-air counters, not a roof or enclosed building.
        let arrangements: [[(Float, Float, Bool)]] = [
            [(-0.4, 0, false), (0.4, 0, false)],
            [(-0.4, -0.25, false), (0.4, 0.25, false)],
            [(-0.35, -0.3, true), (0.35, 0.3, true)],
            [(-0.4, -0.22, false), (0.4, -0.22, false), (0, 0.38, true)],
            [(-0.4, 0, false), (0.4, 0, false), (0, -0.4, true)],
            [(-0.38, -0.28, true), (0.38, -0.28, true), (0, 0.32, true)]
        ]
        let chosen = (0..<arrangements.count).contains(layout) ? layout : 0
        for (index, (x, z, sideways)) in arrangements[chosen].enumerated() {
            let stall = SCNNode(); stall.position = SCNVector3(x, 0, z)
            if sideways { stall.eulerAngles.y = .pi / 2 }
            group.addChildNode(stall)
            box(stall, 0.48, 0.09, 0.28, 0, 0.43, 0, color).name = "marketCounter"
            for side: Float in [-1, 1] {
                box(stall, 0.07, 0.4, 0.07, side * 0.19, 0.21, 0, wood)
            }
            for item in 0..<3 {
                let good = SCNNode(geometry: SCNSphere(radius: 0.065))
                good.geometry?.firstMaterial?.diffuse.contents = produce[(index + item) % produce.count]
                good.position = SCNVector3(-0.14 + Float(item) * 0.14, 0.54, 0)
                stall.addChildNode(good)
            }
        }
    }

    private func buildingLayout(_ group: SCNNode, index: Int, width: CGFloat, wall: NSColor, roofColor: NSColor?) {
        let wood = Palette.color("#80583d")
        let roofTint = snapshot.season.hasSnowCover ? Palette.color("#f0f7f7") : roofColor
        switch index {
        case 1:
            // A covered entrance, with a clear view of the existing door.
            for side: Float in [-1, 1] {
                box(group, 0.08, 0.68, 0.08, side * 0.35, 0.34, 0.84, wall)
            }
            if let roofTint { box(group, 0.86, 0.12, 0.48, 0, 0.73, 0.75, roofTint) }
        case 2:
            box(group, 0.4, 0.68, 0.65, Float(width / 2) + 0.14, 0.34, -0.12, wall)
            if let roofTint {
                roof(group, radius: 0.52, height: 0.35, x: Float(width / 2) + 0.14, y: 0.85, z: -0.12, color: roofTint)
            }
        case 3:
            box(group, 0.4, 0.4, 0.34, 0, 1.22, 0.38, wall)
            if let roofTint { roof(group, radius: 0.36, height: 0.3, x: 0, y: 1.57, z: 0.38, color: roofTint) }
            box(group, 0.18, 0.16, 0.03, 0, 1.25, 0.56, Palette.color("#b4dce6"))
        case 4:
            box(group, 0.3, 0.5, 0.28, -Float(width / 2), 0.55, 0.5, wall)
            if let roofTint { box(group, 0.38, 0.09, 0.36, -Float(width / 2), 0.84, 0.5, roofTint) }
            box(group, 0.2, 0.22, 0.03, -Float(width / 2), 0.57, 0.66, Palette.color("#b4dce6"))
        case 5:
            box(group, 0.86, 0.1, 0.32, 0, 0.94, 0.68, wall)
            for side: Float in [-1, 1] {
                box(group, 0.06, 0.3, 0.06, side * 0.38, 1.12, 0.81, wood)
            }
            box(group, 0.82, 0.06, 0.06, 0, 1.26, 0.81, wood)
        default: break
        }
    }

    private func buildingDetails(_ group: SCNNode, type: BuildingType) {
        let wood = Palette.color("#80583d"), metal = Palette.color("#87939a")
        switch type {
        case .chickenCoop:
            // Coop details are built by chickenCoop() so the fixtures remain
            // visible against its distinct low walls and steep roof.
            break
        case .woodGathererOffice, .woodWorker:
            for y: Float in [0.13, 0.27, 0.41] {
                let log = cylinder(group, 0.11, 0.48, 0.67, y, 0.22, wood)
                log.eulerAngles.x = .pi / 2
            }
            if type == .woodWorker {
                box(group, 0.3, 0.06, 0.22, -0.62, 0.4, 0.35, wood)
                box(group, 0.05, 0.4, 0.05, -0.62, 0.2, 0.35, wood)
            } else {
                let axe = box(group, 0.06, 0.44, 0.06, -0.55, 0.27, 0.61, wood)
                axe.eulerAngles.z = -0.35
                box(group, 0.21, 0.12, 0.06, -0.47, 0.46, 0.61, metal)
            }
        case .ironGathererOffice, .stoneGathererOffice:
            let ore = type == .ironGathererOffice ? metal : Palette.color("#b5aba0")
            for (x, z): (Float, Float) in [(0.56, 0.52), (0.68, 0.36), (0.51, 0.3)] {
                box(group, 0.22, 0.18, 0.2, x, 0.12, z, ore)
            }
            let handle = box(group, 0.06, 0.5, 0.06, -0.55, 0.3, 0.6, wood)
            handle.eulerAngles.z = -0.35
            let pick = box(group, 0.32, 0.07, 0.07, -0.46, 0.52, 0.6, metal)
            pick.eulerAngles.z = 0.2
        case .forge:
            box(group, 0.28, 0.18, 0.22, 0.65, 0.27, 0.35, metal)
            box(group, 0.15, 0.24, 0.15, 0.65, 0.12, 0.35, wood)
            box(group, 0.18, 0.15, 0.12, -0.53, 0.12, 0.7, Palette.color("#e87943"))
        case .stoneMasonry:
            for (x, y): (Float, Float) in [(0.55, 0.12), (0.75, 0.12), (0.65, 0.3)] {
                box(group, 0.19, 0.16, 0.22, x, y, 0.35, Palette.color("#b5aba0"))
            }
            box(group, 0.06, 0.38, 0.06, -0.55, 0.25, 0.62, wood)
            box(group, 0.22, 0.1, 0.08, -0.55, 0.44, 0.62, metal)
        case .huntingOffice:
            for side: Float in [-1, 1] {
                let antler = box(group, 0.06, 0.27, 0.06, side * 0.16, 1.0, 0.6, wood)
                antler.eulerAngles.z = CGFloat(side) * -0.55
            }
            box(group, 0.2, 0.12, 0.08, 0, 0.89, 0.6, wood)
        case .farmPlants:
            break
        case .farmAnimals:
            for x: Float in [-0.7, -0.4] {
                box(group, 0.06, 0.4, 0.06, x, 0.2, 0.78, wood)
            }
            box(group, 0.36, 0.06, 0.06, -0.55, 0.28, 0.78, wood)
            box(group, 0.36, 0.06, 0.06, -0.55, 0.13, 0.78, wood)
        case .school:
            box(group, 0.28, 0.24, 0.05, 0, 1.05, 0.58, Palette.color("#597d65"))
            box(group, 0.16, 0.025, 0.02, 0, 1.05, 0.62, Palette.color("#f4e9d3"))
        case .main, .house, .market: break
        }
    }

    private func professionSign(_ group: SCNNode, type: BuildingType) {
        let color: NSColor
        switch type {
        case .woodWorker: color = Palette.color("#64f6a2")
        case .forge: color = Palette.color("#ff9971")
        case .stoneMasonry: color = Palette.color("#8bd5ff")
        default: return
        }
        let sign = SCNNode(); sign.name = "professionSign:\(type.rawValue)"
        sign.position = SCNVector3(0, 1.07, 0.64); group.addChildNode(sign)
        box(sign, 0.65, 0.3, 0.07, 0, 0, 0, Palette.color("#384348"))
        func stroke(_ w: CGFloat, _ h: CGFloat, _ x: Float, _ y: Float, angle: CGFloat = 0) {
            let part = box(sign, w, h, 0.04, x, y, 0.065, color)
            part.eulerAngles.z = angle
            part.geometry?.firstMaterial?.emission.contents = color
        }
        switch type {
        case .woodWorker:
            stroke(0.06, 0.19, 0, 0)
            stroke(0.22, 0.06, 0, 0.07)
            stroke(0.14, 0.06, 0, 0.015)
        case .forge:
            stroke(0.28, 0.07, 0, 0.03)
            stroke(0.10, 0.12, 0, -0.035)
            stroke(0.22, 0.05, 0, -0.1)
        case .stoneMasonry:
            stroke(0.3, 0.05, 0, 0.065)
            stroke(0.3, 0.05, 0, -0.005)
            stroke(0.3, 0.05, 0, -0.075)
            stroke(0.04, 0.08, -0.06, 0.035)
            stroke(0.04, 0.08, 0.07, -0.04)
        default: break
        }
    }

    private func themedDetails(_ group: SCNNode, type: BuildingType, index: Int) {
        guard (1...5).contains(index) else { return }
        let detail = SCNNode()
        detail.name = "themedDesign:\(type.rawValue):\(index)"
        group.addChildNode(detail)
        let wood = Palette.color("#795438")
        let stone = Palette.color("#b5aaa0")
        let green = Palette.color("#6a9857")
        let gold = Palette.color("#e3c677")

        if type == .house {
            switch index {
            case 1:
                for x: Float in [-0.52, 0.52] {
                    box(detail, 0.07, 0.94, 0.03, x, 0.53, 0.6, wood)
                }
                box(detail, 1.08, 0.07, 0.03, 0, 0.95, 0.6, wood)
                for side: Float in [-1, 1] {
                    let beam = box(detail, 0.06, 0.43, 0.03, side * 0.26, 0.28, 0.6, wood)
                    beam.eulerAngles.z = CGFloat(side) * 0.85
                }
            case 2:
                for row in 0..<3 {
                    for column in 0..<4 {
                        let x = -0.46 + Float(column) * 0.29 + (row.isMultiple(of: 2) ? 0 : 0.07)
                        box(detail, 0.23, 0.08, 0.035, x, 0.07 + Float(row) * 0.1, 0.6, stone)
                    }
                }
            case 3:
                for side: Float in [-1, 1] {
                    box(detail, 0.09, 0.3, 0.035, side * 0.54, 0.67, 0.61, green)
                    box(detail, 0.12, 0.4, 0.12, side * 0.73, 0.2, 0.45, wood)
                    let shrub = SCNNode(geometry: SCNSphere(radius: 0.15))
                    shrub.geometry?.firstMaterial?.diffuse.contents = green
                    shrub.position = SCNVector3(side * 0.73, 0.48, 0.45)
                    detail.addChildNode(shrub)
                }
            case 4:
                for side: Float in [-1, 1] {
                    box(detail, 0.3, 0.12, 0.15, side * 0.37, 0.48, 0.65, wood)
                    for offset: Float in [-0.08, 0, 0.08] {
                        let flower = SCNNode(geometry: SCNSphere(radius: 0.045))
                        flower.geometry?.firstMaterial?.diffuse.contents = Palette.color(offset == 0 ? "#f5d477" : "#dc7188")
                        flower.position = SCNVector3(side * 0.37 + offset, 0.58, 0.66)
                        detail.addChildNode(flower)
                    }
                }
            case 5:
                for side: Float in [-1, 1] {
                    box(detail, 0.07, 0.75, 0.07, side * 0.5, 0.38, 0.76, wood)
                }
                box(detail, 1.08, 0.08, 0.12, 0, 0.75, 0.76, wood)
                box(detail, 0.22, 0.18, 0.05, 0, 1.08, 0.59, gold)
            default: break
            }
            return
        }

        let count = index
        switch type {
        case .woodGathererOffice, .woodWorker:
            for i in 0..<count {
                let log = cylinder(detail, 0.065, 0.35, -0.72, 0.08 + Float(i) * 0.13, -0.25, wood)
                log.eulerAngles.x = .pi / 2
            }
        case .ironGathererOffice, .stoneGathererOffice, .stoneMasonry:
            let material = type == .ironGathererOffice ? Palette.color("#78828c") : stone
            for i in 0..<count {
                box(detail, 0.18, 0.14, 0.2, -0.72, 0.08 + Float(i) * 0.14, -0.2, material)
            }
        case .forge:
            for i in 0..<count {
                box(detail, 0.08, 0.28, 0.08, -0.72, 0.15 + Float(i) * 0.14, -0.2,
                    i.isMultiple(of: 2) ? Palette.color("#d97b43") : Palette.color("#8a9297"))
            }
        case .huntingOffice:
            for i in 0..<count {
                let arrow = box(detail, 0.035, 0.42, 0.035, -0.72 + Float(i) * 0.08, 0.28, -0.25, wood)
                arrow.eulerAngles.z = -0.2
                box(detail, 0.08, 0.08, 0.04, -0.68 + Float(i) * 0.08, 0.49, -0.25, gold)
            }
        case .chickenCoop:
            for i in 0..<count {
                cylinder(detail, 0.1, 0.08, -0.7, 0.07 + Float(i) * 0.09, -0.25, gold)
            }
            box(detail, 0.35, 0.07, 0.05, -0.7, 0.18, 0.18, wood)
        case .farmPlants, .farmAnimals:
            switch index {
            case 1:
                cylinder(detail, 0.19, 0.75, -0.72, 0.38, -0.2, stone)
                roof(detail, radius: 0.24, height: 0.22, x: -0.72, y: 0.86, z: -0.2, color: gold, segments: 12)
            case 2:
                cylinder(detail, 0.16, 0.7, -0.72, 0.35, -0.2, stone)
                let blades = SCNNode(); blades.name = "windmillBlades"; blades.position = SCNVector3(-0.72, 0.66, 0.01)
                detail.addChildNode(blades)
                box(blades, 0.65, 0.07, 0.05, 0, 0, 0, wood)
                box(blades, 0.07, 0.65, 0.05, 0, 0, 0, wood)
                cylinder(blades, 0.07, 0.08, 0, 0, 0, gold).eulerAngles.x = .pi / 2
            case 3:
                for row in 0..<3 {
                    for column in 0..<(3 - row) {
                        box(detail, 0.22, 0.16, 0.26, -0.9 + Float(column) * 0.24 + Float(row) * 0.12,
                            0.08 + Float(row) * 0.16, -0.2, gold)
                    }
                }
            case 4:
                for x: Float in [-0.92, -0.65, -0.38] {
                    box(detail, 0.06, 0.34, 0.06, x, 0.17, -0.12, wood)
                }
                box(detail, 0.6, 0.06, 0.06, -0.65, 0.25, -0.12, wood)
                box(detail, 0.6, 0.06, 0.06, -0.65, 0.12, -0.12, wood)
            case 5:
                box(detail, 0.5, 0.55, 0.48, -0.74, 0.275, -0.22, Palette.color("#b77960"))
                roof(detail, radius: 0.43, height: 0.3, x: -0.74, y: 0.69, z: -0.22, color: wood)
                box(detail, 0.18, 0.28, 0.04, -0.74, 0.14, 0.04, wood)
            default: break
            }
        case .school:
            for i in 0..<count {
                box(detail, 0.1, 0.2, 0.12, -0.67 + Float(i) * 0.12, 0.23, 0.6,
                    i.isMultiple(of: 2) ? Palette.color("#d77867") : Palette.color("#6c9bb2"))
            }
            box(detail, 0.7, 0.06, 0.16, -0.42, 0.11, 0.62, wood)
        case .main, .house, .market: break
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
        let index = snapshot.castle.appearance.layoutIndex
        let layoutRoof = snapshot.season.hasSnowCover && roofColor != nil ? Palette.color("#f0f7f7") : roofColor
        switch index {
        case 1:
            for side: Float in [-1, 1] {
                box(group, 0.24, 1.1, 0.24, side * 0.62, 0.55, 1.4, wall)
            }
            if let layoutRoof { box(group, 1.55, 0.18, 0.65, 0, 1.2, 1.35, layoutRoof) }
        case 2:
            cylinder(group, 0.52, 2.0, -1.65, 1.0, -0.7, wall)
            if let layoutRoof { roof(group, radius: 0.65, height: 0.85, x: -1.65, y: 2.42, z: -0.7, color: layoutRoof, segments: 12) }
        case 3:
            box(group, 0.85, 0.8, 0.7, 0, 2.4, 0, wall)
            if let layoutRoof { roof(group, radius: 0.8, height: 0.6, x: 0, y: 3.1, z: 0, color: layoutRoof) }
        case 4:
            for side: Float in [-1, 1] {
                box(group, 0.42, 0.5, 0.3, side * 0.85, 1.75, 1.13, wall)
                if let layoutRoof { box(group, 0.5, 0.1, 0.4, side * 0.85, 2.05, 1.15, layoutRoof) }
            }
        case 5:
            box(group, 1.35, 0.15, 0.5, 0, 1.3, 1.25, wall)
            for side: Float in [-1, 1] {
                box(group, 0.13, 0.45, 0.13, side * 0.6, 1.55, 1.43, wall)
            }
            box(group, 1.3, 0.1, 0.13, 0, 1.8, 1.43, wall)
        default: break
        }
        if index > 0 {
            for side: Float in [-1, 1] {
                let poleX = side * (0.8 + Float(index % 2) * 0.2)
                cylinder(group, 0.045, 0.7, poleX, 2.85, 0.85, Palette.color("#aa8d55"))
                box(group, 0.34, 0.22, 0.04, poleX + 0.16, 3.08, 0.85, Palette.color(index.isMultiple(of: 2) ? "#587fc1" : "#c65c63"))
            }
        }
    }
    private func tree(_ root: SCNNode, x: Float, z: Float, index: Int) {
        cylinder(root, 0.16, 1.2, x, 0.6, z, Palette.color("#8c684c"))
        if snapshot.season.season == .winter {
            for side: Float in [-1, 1] {
                let branch = box(root, 0.1, 0.8, 0.1, x + side * 0.2, 1.2, z, Palette.color("#8c684c"))
                branch.eulerAngles.z = CGFloat(side) * 0.55
            }
        } else {
            let crown = SCNNode(geometry: SCNSphere(radius: 0.7)); crown.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: index)
            crown.position = SCNVector3(x, 1.55, z); root.addChildNode(crown)
            if snapshot.season.hasBirdNests {
                springBirdNest(root, x: x, z: z)
            }
        }
        if snapshot.season.hasFallenLeaves {
            for i in 0..<7 {
                let angle = Float(i) * 2.399 + Float(index) * 0.37
                let distance = 0.48 + Float(i % 3) * 0.18
                let leaf = SCNNode(geometry: SCNSphere(radius: 0.105))
                leaf.name = "autumnLeaf"
                leaf.geometry?.firstMaterial?.diffuse.contents = Palette.foliage(snapshot.season, index: index + i)
                leaf.scale = SCNVector3(1.7, 0.18, 0.72)
                leaf.position = SCNVector3(x + cos(angle) * distance, 0.045, z + sin(angle) * distance)
                leaf.eulerAngles.y = CGFloat(angle)
                root.addChildNode(leaf)
            }
        }
    }

    private func springBirdNest(_ root: SCNNode, x: Float, z: Float) {
        let twig = Palette.color("#8c684c")
        let nestCenter = SCNVector3(x, 2.03, z + 0.22)
        let bowl = SCNNode(geometry: SCNSphere(radius: 0.19))
        bowl.name = "springBirdNest"
        bowl.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9c7245")
        bowl.scale = SCNVector3(1.0, 0.32, 0.78)
        bowl.position = nestCenter
        root.addChildNode(bowl)

        // Interwoven-looking twig rims make the engine-indicated nest legible.
        for index in 0..<6 {
            let twigNode = box(root, 0.28, 0.035, 0.035, Float(nestCenter.x), Float(nestCenter.y) + Float(index % 2) * 0.025,
                               Float(nestCenter.z), twig)
            twigNode.eulerAngles.y = CGFloat(index) * .pi / 6
            twigNode.name = "springNestTwig"
        }
    }

    private func pondReeds(_ root: SCNNode, x: Float, z: Float) {
        let reeds = SCNNode()
        reeds.name = "pondReeds"
        reeds.position = SCNVector3(x, 0, z)
        root.addChildNode(reeds)
        for (index, offset): (Int, Float) in [-0.24 as Float, 0, 0.24].enumerated() {
            let height = 0.48 + CGFloat(index % 2) * 0.13
            cylinder(reeds, 0.025, height, 2.64 + offset, Float(height / 2), 0.42 + offset * 0.5,
                     Palette.color("#719b62"))
            let tip = SCNNode(geometry: SCNCapsule(capRadius: 0.055, height: 0.19))
            tip.geometry?.firstMaterial?.diffuse.contents = Palette.color("#8b6749")
            tip.position = SCNVector3(2.64 + offset, Float(height), 0.42 + offset * 0.5)
            reeds.addChildNode(tip)
        }
    }

    private func pondFish(_ root: SCNNode, x: Float, z: Float) {
        let pondFish = SCNNode()
        pondFish.name = "pondFish"
        pondFish.position = SCNVector3(x, 0, z)
        root.addChildNode(pondFish)
        let colors = ["#f5a66b", "#86c9ed", "#a3d891"]
        for index in 0..<3 {
            let orbit = SCNNode()
            orbit.name = "fishOrbit"
            orbit.eulerAngles.y = CGFloat(index) * 2.1
            pondFish.addChildNode(orbit)

            let fish = SCNNode()
            fish.name = "cosmeticPondFish"
            fish.position = SCNVector3(0.65 + Float(index) * 0.32, 0.12, 0)
            fish.eulerAngles.y = .pi
            orbit.addChildNode(fish)
            let color = Palette.color(colors[index])
            let body = SCNNode(geometry: SCNSphere(radius: 0.14))
            body.geometry?.firstMaterial?.diffuse.contents = color
            body.scale = SCNVector3(0.65, 0.35, 1.3)
            fish.addChildNode(body)
            let tail = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.11, height: 0.19))
            tail.geometry?.firstMaterial?.diffuse.contents = color
            tail.position = SCNVector3(0, 0, -0.22)
            tail.eulerAngles.x = -.pi / 2
            fish.addChildNode(tail)
            let eye = SCNNode(geometry: SCNSphere(radius: 0.018))
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#493d43")
            eye.position = SCNVector3(0.065, 0.03, 0.10)
            fish.addChildNode(eye)

            orbit.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0,
                                                      duration: 8 + Double(index) * 2)))
            if index == 2 {
                fish.runAction(.repeatForever(.sequence([
                    .wait(duration: 3),
                    .moveBy(x: 0, y: 0.36, z: 0, duration: 0.4),
                    .moveBy(x: 0, y: -0.36, z: 0, duration: 0.4)
                ])))
            }
        }
    }

    private func frozenPondSkatingMarks(_ root: SCNNode, x: Float, z: Float) {
        for (index, offset): (Int, Float) in [(-0.48 as Float), (0.48 as Float)].enumerated() {
            let loop = SCNTorus(ringRadius: 0.76, pipeRadius: 0.018)
            loop.firstMaterial?.diffuse.contents = Palette.color("#ffffff")
            loop.firstMaterial?.transparency = 0.42
            let track = SCNNode(geometry: loop)
            track.name = "cosmeticSkatingTrack"
            track.scale = SCNVector3(1.0, 0.72, 0.82)
            track.eulerAngles.x = .pi / 2
            track.eulerAngles.z = CGFloat(index) * 0.28
            track.position = SCNVector3(x + offset, 0.105, z)
            root.addChildNode(track)
        }
    }

    private func winterActivityVignette(_ root: SCNNode, x: Float, z: Float) {
        let snow = Palette.color("#edf5fa")
        let wood = Palette.color("#9a6948")
        let hill = SCNNode(geometry: SCNSphere(radius: 1))
        hill.name = "cosmeticSleddingHill"
        hill.geometry?.firstMaterial?.diffuse.contents = snow
        hill.scale = SCNVector3(1.35, 0.32, 0.9)
        hill.position = SCNVector3(x, 0.08, z)
        root.addChildNode(hill)

        // An empty wooden sled is the only moving prop; no rider/person is
        // fabricated. SceneKit actions pause with `scene.isPaused` from the snapshot.
        let sled = SCNNode()
        sled.name = "cosmeticSled"
        sled.position = SCNVector3(x - 0.42, 0.28, z - 0.12)
        root.addChildNode(sled)
        for side: Float in [-1, 1] {
            let runner = box(sled, 0.065, 0.045, 0.58, side * 0.13, 0, 0, wood)
            runner.eulerAngles.x = -0.035
            box(sled, 0.045, 0.23, 0.045, side * 0.13, 0.12, 0.1, wood)
        }
        for crossbar: Float in [-0.12, 0.12] {
            box(sled, 0.32, 0.04, 0.07, 0, 0.19, crossbar, Palette.color("#bd8b5b"))
        }
        let sledPath = SCNAction.sequence([
            .moveBy(x: 0.68, y: -0.06, z: 0.38, duration: 3.2),
            .moveBy(x: -0.68, y: 0.06, z: -0.38, duration: 0.01)
        ])
        sled.runAction(.repeatForever(sledPath))

        // Snowballs and two low snow forts suggest play without creating
        // participants or any gameplay entities.
        for side: Float in [-1, 1] {
            let fort = SCNNode(geometry: SCNSphere(radius: 0.28))
            fort.name = "cosmeticSnowFort"
            fort.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f8fbfc")
            fort.scale = SCNVector3(1.25, 0.62, 0.85)
            fort.position = SCNVector3(x + side * 1.0, 0.11, z + 0.9)
            root.addChildNode(fort)
        }
        for index in 0..<5 {
            let ball = SCNNode(geometry: SCNSphere(radius: 0.075))
            ball.name = "cosmeticSnowball"
            ball.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffffff")
            ball.position = SCNVector3(x - 0.25 + Float(index) * 0.16, 0.08, z + 0.52 + Float(index % 2) * 0.12)
            root.addChildNode(ball)
        }
    }

    private func gatherableObjects(_ root: SCNNode) {
        for (index, object) in snapshot.gatherables.enumerated() {
            let x = Float(object.position.x)
            let z = Float(object.position.y)
            let marker = SCNNode()
            marker.name = "gatherableID:\(object.id)"
            marker.position = SCNVector3(x, 0, z)
            root.addChildNode(marker)
            let model = SCNNode()
            model.name = "gatherableKind:\(object.kind.rawValue)"
            marker.addChildNode(model)

            switch object.kind {
            case .tree:
                // Map trees now come only from the engine's gatherable list;
                // no second decorative tree scatter can mask or duplicate them.
                tree(model, x: 0, z: 0, index: index)
            case .stone:
                let stone = Palette.color("#aaa9a1")
                for (offset, size): ((Float, Float, Float), CGFloat) in [
                    ((-0.1, 0, 0), 0.19), ((0.09, 0.02, 0.03), 0.15), ((0, 0.11, -0.02), 0.14)
                ] {
                    let rock = SCNPyramid(width: size * 1.4, height: size * 1.35, length: size * 1.3)
                    rock.firstMaterial?.diffuse.contents = stone
                    let node = SCNNode(geometry: rock)
                    node.name = "gatherableStone"
                    node.position = SCNVector3(offset.0, offset.1 + Float(size) * 0.5, offset.2)
                    node.eulerAngles.y = CGFloat(index) * 0.43
                    model.addChildNode(node)
                }
            case .iron:
                let ore = Palette.color("#707b82")
                let glint = Palette.color("#c5d3d5")
                for (offset, radius): ((Float, Float, Float), CGFloat) in [
                    ((-0.09, 0.07, 0), 0.13), ((0.08, 0.08, 0.04), 0.15), ((0, 0.19, -0.02), 0.12)
                ] {
                    let crystal = SCNCone(topRadius: 0, bottomRadius: radius, height: radius * 2.2)
                    crystal.radialSegmentCount = 5
                    crystal.firstMaterial?.diffuse.contents = ore
                    let node = SCNNode(geometry: crystal)
                    node.name = "gatherableIron"
                    node.position = SCNVector3(offset.0, offset.1, offset.2)
                    node.eulerAngles.z = -0.18
                    model.addChildNode(node)
                }
                box(model, 0.035, 0.1, 0.035, 0.025, 0.19, 0.13, glint).name = "gatherableIronGlint"
            case .plant:
                let stem = Palette.color("#527b45")
                let leaf = Palette.color("#79ad5d")
                for side: Float in [-1, 1] {
                    cylinder(model, 0.025, 0.34, side * 0.07, 0.17, 0, stem)
                    let blade = box(model, 0.22, 0.055, 0.09, side * 0.11, 0.23, 0, leaf)
                    blade.eulerAngles.z = CGFloat(side) * 0.42
                }
                let top = SCNSphere(radius: 0.075)
                top.firstMaterial?.diffuse.contents = Palette.color("#e6c86f")
                let flower = SCNNode(geometry: top)
                flower.name = "gatherablePlantFlower"
                flower.position = SCNVector3(0, 0.38, 0)
                model.addChildNode(flower)
            case .wildAnimal:
                // The contract identifies a gatherable wild-animal object, not
                // a species. Use a neutral animal silhouette without implying
                // separate hunt values or creating a second animal entity.
                let coat = Palette.color("#b98c61")
                let body = SCNSphere(radius: 0.18)
                body.firstMaterial?.diffuse.contents = coat
                let torso = SCNNode(geometry: body)
                torso.name = "gatherableWildAnimal"
                torso.scale = SCNVector3(1.35, 0.72, 0.82)
                torso.position = SCNVector3(0, 0.3, 0)
                model.addChildNode(torso)
                let head = SCNSphere(radius: 0.105)
                head.firstMaterial?.diffuse.contents = coat
                let headNode = SCNNode(geometry: head)
                headNode.name = "gatherableWildAnimal"
                headNode.position = SCNVector3(0, 0.38, 0.2)
                model.addChildNode(headNode)
                for side: Float in [-1, 1] {
                    let ear = SCNSphere(radius: 0.055)
                    ear.firstMaterial?.diffuse.contents = coat
                    let earNode = SCNNode(geometry: ear)
                    earNode.name = "gatherableWildAnimal"
                    earNode.scale = SCNVector3(0.7, 1.25, 0.55)
                    earNode.position = SCNVector3(side * 0.075, 0.49, 0.19)
                    model.addChildNode(earNode)

                    let leg = SCNCapsule(capRadius: 0.035, height: 0.2)
                    leg.firstMaterial?.diffuse.contents = Palette.color("#775b45")
                    let legNode = SCNNode(geometry: leg)
                    legNode.name = "gatherableWildAnimal"
                    legNode.position = SCNVector3(side * 0.14, 0.1, 0.02)
                    model.addChildNode(legNode)
                }
            }
        }
    }

    private func weather(_ root: SCNNode, x: Float, z: Float) {
        guard snapshot.season.weather == .rain || snapshot.season.weather == .storm || snapshot.season.weather == .snow else { return }
        let snow = snapshot.season.weather == .snow
        let storm = snapshot.season.weather == .storm
        let particles = SCNParticleSystem()
        particles.birthRate = snow ? 300 : (storm ? 850 : 500)
        particles.particleLifeSpan = snow ? 7 : 2.5
        particles.particleSize = snow ? 0.12 : (storm ? 0.055 : 0.04)
        particles.particleColor = snow ? .white : Palette.color(storm ? "#91acc0" : "#aac9e0")
        particles.emitterShape = SCNBox(width: 35, height: 0.1, length: 35, chamferRadius: 0)
        particles.birthLocation = .volume
        particles.birthDirection = .constant
        particles.emittingDirection = SCNVector3(0, -1, 0)
        particles.particleVelocity = snow ? 2 : 8
        particles.spreadingAngle = snow ? 15 : (storm ? 13 : 4)
        let emitter = SCNNode(); emitter.name = "weather"; emitter.position = SCNVector3(x, 12, z)
        if storm { emitter.eulerAngles.z = -0.12 }
        emitter.addParticleSystem(particles); root.addChildNode(emitter)
    }
    private func animalFigure(_ root: SCNNode, animal: AnimalView, position: GridPoint) {
        let carrier = SCNNode(); carrier.name = "animalID:\(animal.id)"
        carrier.position = SCNVector3(Float(position.x), 0, Float(position.y)); root.addChildNode(carrier)
        let model = SCNNode(); model.name = "animalDirection"; carrier.addChildNode(model)
        if animal.kind == .rooster || animal.kind == .hen || animal.kind == .chick {
            let flock = snapshot.animals.filter {
                $0.position == position && ($0.kind == .rooster || $0.kind == .hen || $0.kind == .chick)
            }.sorted { $0.id < $1.id }
            if flock.count > 1, let index = flock.firstIndex(where: { $0.id == animal.id }) {
                // Birds in a foraging group share a grid cell. Separate their
                // models within that cell without changing the route carrier.
                let angle = Double(index) * 2 * .pi / Double(flock.count)
                model.position = SCNVector3(Float(0.16 * cos(angle)), 0, Float(0.16 * sin(angle)))
            }
        }
        let animalScale: Float = animal.kind == .rooster || animal.kind == .hen || animal.kind == .chick ? 1.3 : 0.9
        model.scale = SCNVector3(animalScale, animalScale, animalScale)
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
        let direction = SCNNode(); direction.name = "villagerDirection"
        carrier.addChildNode(direction)
        // Map figures are visual only; table navigation handles follow (build plan).
        let group = SCNNode(); group.name = "mapFigure:worker:\(worker.id)"
        direction.addChildNode(group)
        // A grid cell is one house-width; figures must fit beside a house or stall.
        let isAtMarket = snapshot.buildings.contains {
            $0.type == .market && $0.position.x == position.x && $0.position.y == position.y
        }
        let scale: Float = isAtMarket
            ? (worker.kind == .child ? 0.24 : 0.32)
            : (worker.kind == .child ? 0.30 : 0.42)
        group.scale = SCNVector3(scale, scale, scale)
        let body = cylinder(group, 0.2, 0.55, 0, 0.28, 0, Palette.color(worker.sex == .female ? "#cb7595" : "#5c88b8"))
        if worker.destination != nil && !snapshot.isPaused {
            let sway = SCNAction.sequence([.rotateBy(x: 0, y: 0, z: 0.12, duration: 0.3), .rotateBy(x: 0, y: 0, z: -0.24, duration: 0.6), .rotateBy(x: 0, y: 0, z: 0.12, duration: 0.3)])
            body.runAction(.repeatForever(sway))
        }
        for side: Float in [-1, 1] {
            let leg = SCNNode(geometry: SCNCapsule(capRadius: 0.055, height: 0.34))
            leg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#65575b")
            leg.position = SCNVector3(side * 0.13, 0.16, 0)
            group.addChildNode(leg)
            box(group, 0.09, 0.06, 0.15, side * 0.13, 0.025, 0.045, Palette.color("#493d43"))
            let arm = SCNNode(geometry: SCNCapsule(capRadius: 0.065, height: 0.34))
            arm.geometry?.firstMaterial?.diffuse.contents = Palette.color(worker.isTanned ? "#c98e65" : "#f2c9a2")
            arm.position = SCNVector3(side * 0.23, 0.37, 0.015)
            arm.eulerAngles.z = CGFloat(side) * 0.16
            let isWorking = [.gatheringWood, .gatheringIron, .gatheringStone, .craftingWood,
                             .craftingIron, .craftingStone, .building, .upgrading, .farming,
                             .hunting, .trading, .buyingFood, .collectingEggs].contains(worker.activity)
            if isWorking && worker.route.count <= 1 { arm.eulerAngles.x = -0.35 }
            group.addChildNode(arm)
            let hand = SCNNode(geometry: SCNSphere(radius: 0.06))
            hand.geometry?.firstMaterial?.diffuse.contents = Palette.color(worker.isTanned ? "#c98e65" : "#f2c9a2")
            hand.position = SCNVector3(side * 0.24, 0.18, 0.015)
            group.addChildNode(hand)
            if worker.route.count > 1 && !worker.isRouteDelayed && !snapshot.isPaused {
                let angle = CGFloat(side) * 0.45
                arm.runAction(.repeatForever(.sequence([
                    .rotateBy(x: angle, y: 0, z: 0, duration: 0.3),
                    .rotateBy(x: -2 * angle, y: 0, z: 0, duration: 0.6),
                    .rotateBy(x: angle, y: 0, z: 0, duration: 0.3)
                ])))
            }
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.19)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color(worker.isTanned ? "#c98e65" : "#f2c9a2")
        head.position = SCNVector3(0, 0.74, 0); group.addChildNode(head)
        let hairColor = Palette.color("#765343")
        let hair = SCNNode(geometry: SCNSphere(radius: 0.18))
        hair.geometry?.firstMaterial?.diffuse.contents = hairColor
        hair.scale = SCNVector3(1, 0.34, 1)
        hair.position = SCNVector3(0, 0.88, -0.025); group.addChildNode(hair)
        for side: Float in [-1, 1] {
            let lock = SCNNode(geometry: SCNSphere(radius: 0.075))
            lock.geometry?.firstMaterial?.diffuse.contents = hairColor
            lock.position = SCNVector3(side * 0.115, 0.84, -0.06)
            group.addChildNode(lock)
        }
        for side: Float in [-1, 1] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.018))
            eye.name = "villagerEye"
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#3a3040")
            eye.position = SCNVector3(side * 0.065, 0.76, 0.175); group.addChildNode(eye)
        }
        for x: Float in [-0.045, 0, 0.045] {
            let smile = SCNNode(geometry: SCNSphere(radius: 0.012))
            smile.geometry?.firstMaterial?.diffuse.contents = Palette.color("#864f4a")
            smile.position = SCNVector3(x, x == 0 ? 0.69 : 0.70, 0.18)
            group.addChildNode(smile)
        }
        if worker.hasUmbrella {
            cylinder(group, 0.03, 0.65, 0.2, 0.85, 0, Palette.color("#735c54"))
            roof(group, radius: 0.5, height: 0.25, x: 0.2, y: 1.22, z: 0, color: Palette.color("#d87783"), segments: 12)
        }
    }
}
