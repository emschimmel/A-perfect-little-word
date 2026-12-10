import SwiftUI
import SceneKit
import GameCore

struct WorkplaceInteriorPopup: View {
    @ObservedObject var controller: EngineController
    let id: ID
    let style: VisualStyle
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @State private var barn: Bool
    private var snapshot: WorldSnapshot { controller.snapshot }
    private var building: BuildingView? { snapshot.buildings.first { $0.id == id } }
    private var coop: CoopView? { snapshot.coops.first { $0.buildingID == id } }
    private func text(_ en: String, _ nl: String) -> String { preferences.language == .nl ? nl : en }

    init(controller: EngineController, id: ID, style: VisualStyle, initialBarn: Bool = false) {
        self.controller = controller
        self.id = id
        self.style = style
        _barn = State(initialValue: initialBarn)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(building?.name ?? building.map { preferences.text($0.type.rawValue) } ?? preferences.text("Details")).font(.title2.bold())
                Spacer()
                Button(preferences.text("Sluit")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let building {
                HStack {
                    Text("\(preferences.text("Level")) \(building.level) · \(preferences.text(building.status.rawValue))")
                    Spacer()
                    if building.type == .farmAnimals {
                        Picker(text("View", "Weergave"), selection: $barn) {
                            Text(text("Pasture", "Weide")).tag(false)
                            Text(text("Barn", "Stal")).tag(true)
                        }.pickerStyle(.segmented).frame(width: 220)
                    }
                }.font(.caption)
                WorkplaceInteriorScene(snapshot: snapshot, id: id, barn: barn, style: style) { barn = $0 }
                    .frame(minHeight: 320).clipShape(RoundedRectangle(cornerRadius: 12))
                Text(text("Furnishings are illustrative; workers appear only when the snapshot places them inside.",
                          "Inrichting is illustratief; werkers verschijnen alleen als de snapshot hen binnen plaatst."))
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if let coop {
                            Text("\(text("Uncollected eggs", "Niet verzamelde eieren")): \(coop.eggsUncollected)")
                            ForEach(Array(coop.animals.enumerated()), id: \.offset) { _, animal in
                                Text(animal.name + (animal.isBroody ? " · " + text("Broody", "Broedt") : ""))
                            }
                            Text(text("Bird locations are unavailable.", "Locaties van de dieren zijn niet beschikbaar.")).foregroundStyle(.secondary)
                        } else {
                            let assigned = Set(building.assignedWorkerIDs)
                            let workers = snapshot.workers.filter { assigned.contains($0.id) }
                            if workers.isEmpty { Text(text("No assigned workers", "Geen toegewezen werkers")) }
                            ForEach(workers) { worker in
                                Text("\(worker.name) · \(preferences.text(worker.activity.rawValue))")
                            }
                        }
                    }.font(.caption)
                }.frame(maxHeight: 100)
            } else { Text(preferences.text("Dit object is niet meer beschikbaar.")) }
        }.padding(18).frame(minWidth: 760, minHeight: 550)
    }
}

struct WorkplaceInteriorScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let id: ID
    let barn: Bool
    let style: VisualStyle
    let onBarn: (Bool) -> Void
    final class Coordinator { var key = "" }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView(); view.allowsCameraControl = false; view.isPlaying = true
        view.antialiasingMode = .multisampling4X; view.minimumZoom = 3; view.maximumZoom = 20
        return view
    }
    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { value in
            if value == "barn:inside" { onBarn(true) }
            if value == "barn:outside" { onBarn(false) }
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let key = "\(id):\(barn):\(style.rawValue):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        guard key != context.coordinator.key else { return }
        context.coordinator.key = key
        let previous = view.pointOfView
        let scene = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: barn, style: style).build()
        let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let previous, let camera {
            camera.position = previous.position
            camera.camera?.orthographicScale = previous.camera?.orthographicScale ?? 7
        }
        view.scene = scene; view.pointOfView = camera
    }
}

struct WorkplaceInteriorBuilder {
    let snapshot: WorldSnapshot
    let id: ID
    let barn: Bool
    let style: VisualStyle

    func build() -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        guard let building = snapshot.buildings.first(where: { $0.id == id }) else { return scene }
        let outside = building.type == .farmPlants || (building.type == .farmAnimals && !barn)
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        box(root, "floor", 12, 0.3, 8, 0, -0.15, 0, outside ? "#9fc886" : (building.type == .chickenCoop ? "#dfc384" : "#c69b75"))
        if !outside {
            box(root, "backWall", 12, 4, 0.2, 0, 2, -4, "#ecdcc4")
            box(root, "sideWall", 0.2, 4, 8, -6, 2, 0, "#decbb1")
            for x: Float in [-4, 0, 4] {
                box(root, "window", 1.2, 1, 0.08, x, 2.8, -3.86, dark ? "#273957" : "#b9e3f5")
                let lamp = box(root, "lamp", 0.45, 0.16, 0.45, x, 3.65, -1.5, dark ? "#ffdc86" : "#eee1c5")
                if dark {
                    lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722")
                    let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 350
                    let node = SCNNode(); node.name = "nightLight"; node.light = light
                    node.position = SCNVector3(x, 3.4, -1.5); root.addChildNode(node)
                }
            }
        }
        switch building.type {
        case .woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice: office(root, type: building.type)
        case .woodWorker, .stoneMasonry, .forge: workshop(root, type: building.type)
        case .chickenCoop: chickenCoop(root)
        case .farmPlants: field(root)
        case .farmAnimals: barn ? stable(root) : pasture(root)
        default: break
        }
        if !outside {
            let people = snapshot.workers.filter { !$0.isDead && $0.position == nil && $0.insideBuildingID == id }
            for (index, person) in people.enumerated() { figure(root, person: person, index: index) }
        }
        if (!outside || building.type == .farmPlants) && QueenNavigationDestination.isInside(id, in: snapshot) {
            BuildingInteriorBuilder.addVisitingQueen(to: root)
        }
        if building.type == .chickenCoop, let coop = snapshot.coops.first(where: { $0.buildingID == id }) {
            // The map list omits birds that are inside; the coop roster retains them.
            let outsideIDs = Set(snapshot.animals.compactMap { $0.position == nil ? nil : $0.id })
            let birds = coop.animals.filter {
                guard let id = $0.id, id != 0 else { return false }
                return !outsideIDs.contains(id)
            }
            for (index, bird) in birds.enumerated() { birdFigure(root, bird: bird, index: index) }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 7; camera.zFar = 100
        let node = SCNNode(); node.name = "mapCamera"; node.camera = camera
        node.position = SCNVector3(10, 11, 16); node.look(at: SCNVector3(0, 0.6, 0)); root.addChildNode(node)
        scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: outside ? snapshot.season.weather : .sunny, to: scene)
        return scene
    }
    private func office(_ root: SCNNode, type: BuildingType) {
        box(root, "desk", 2.2, 0.2, 1, -2, 0.8, -2, "#ad805b")
        for x: Float in [-2.8, -1.2] { box(root, "deskLeg", 0.15, 0.8, 0.15, x, 0.4, -2, "#80583d") }
        box(root, "paperwork", 0.7, 0.05, 0.45, -2, 0.93, -2, "#f5ecd7")
        box(root, "wallMap", 2, 1.1, 0.08, 2, 2.1, -3.85, "#bbcf9c")
        box(root, "officeTool:\(type.rawValue)", 0.2, 1.4, 0.2, 4, 0.8, -3, "#7d604a")
        box(root, "shelf", 2, 0.15, 0.5, -4.4, 2, -3.6, "#98704c")
        for i in 0..<4 {
            box(root, "book", 0.22, 0.4, 0.28, -5 + Float(i) * 0.3, 2.27, -3.55,
                i.isMultiple(of: 2) ? "#9b5b4b" : "#6e8d75")
        }
        box(root, "supplyCrate", 1, 0.8, 0.8, 4.5, 0.4, 0, "#a77a4e")
        switch type {
        case .woodGathererOffice:
            box(root, "woodStack", 1.5, 0.5, 0.7, 2.5, 0.25, 1.5, "#a57950")
        case .ironGathererOffice:
            box(root, "ironOre", 1.2, 0.5, 0.8, 2.5, 0.25, 1.5, "#737783")
        case .stoneGathererOffice:
            box(root, "stonePile", 1.2, 0.5, 0.8, 2.5, 0.25, 1.5, "#a9aaa4")
        case .huntingOffice:
            box(root, "bow", 0.12, 1.1, 0.12, 3.5, 1.2, -3.7, "#745037")
            box(root, "quiver", 0.35, 0.65, 0.3, 4.1, 0.4, -2, "#a3764c")
        default: break
        }
    }
    private func workshop(_ root: SCNNode, type: BuildingType) {
        box(root, "workbench", 3, 0.18, 1.1, -1, 0.8, -2, "#a97952")
        box(root, "materialPile", 1.3, 0.6, 1, 3.5, 0.3, -2.5, type == .woodWorker ? "#a67850" : "#999da1")
        box(root, "toolShelf", 2.5, 0.15, 0.45, -3.8, 2.1, -3.6, "#8d6949")
        for i in 0..<3 {
            box(root, "shelfTool", 0.12, 0.55, 0.12, -4.5 + Float(i) * 0.55, 2.45, -3.55, "#687784")
        }
        box(root, "workshopCrate", 1, 0.8, 0.8, 4.4, 0.4, 1.4, "#a77a4e")
        switch type {
        case .woodWorker:
            box(root, "chairInProgress", 0.7, 0.55, 0.7, -1, 1.2, -2, "#d2ad71")
        case .stoneMasonry:
            box(root, "kiln", 1.4, 1.8, 1.1, 1.6, 0.9, -3, "#b47d67")
            box(root, "bricks", 0.8, 0.25, 0.5, -1, 1.1, -2, "#bd6f5f")
        case .forge:
            box(root, "anvil", 1.1, 0.4, 0.6, -1, 1.1, -2, "#586676")
            box(root, "tools", 0.8, 0.1, 0.2, 0, 0.95, -2, "#9ba6ab")
        default: break
        }
    }
    private func chickenCoop(_ root: SCNNode) {
        for i in 0..<4 { box(root, "nest:\(i)", 1.3, 0.7, 0.9, Float(i) * 1.8 - 3, 0.4, -3, "#b58a54") }
        box(root, "roost", 5, 0.15, 0.15, 0, 1.4, -1, "#96744f")
        box(root, "feedTrough", 2, 0.35, 0.6, -2, 0.2, 1.5, "#b88d5e")
        box(root, "waterTrough", 1.3, 0.35, 0.6, 2, 0.2, 1.5, "#8ab5c7")
    }
    private func field(_ root: SCNNode) {
        for row in 0..<4 {
            box(root, "cropRow", 10, 0.12, 0.6, 0, 0.06, Float(row) * 1.5 - 2.2, "#8e6e49")
        }
    }
    private func pasture(_ root: SCNNode) {
        for x: Float in [-5.5, 5.5] { box(root, "fence", 0.14, 1, 7, x, 0.5, 0, "#c3a478") }
        box(root, "barnExterior", 3, 2.3, 1, 3.5, 1.15, -3.5, "#b86f5c")
        let door = box(root, "barnDoor", 0.8, 1.3, 0.12, 3.5, 0.65, -2.95, "#80583d")
        door.name = "select:barn:inside"
    }
    private func stable(_ root: SCNNode) {
        for x: Float in [-3, 0, 3] { box(root, "stableDivider", 0.15, 1.2, 2.4, x, 0.6, -2.5, "#b6946e") }
        box(root, "hayBale", 1.6, 0.8, 1, 4.5, 0.4, 0, "#e2c47c")
        box(root, "feedTrough", 2, 0.35, 0.6, -2, 0.2, 1.5, "#b88d5e")
        box(root, "waterTrough", 1.3, 0.35, 0.6, 1, 0.2, 1.5, "#8ab5c7")
        let door = box(root, "select:barn:outside", 1.2, 2, 0.2, 3.5, 1, 3, "#80583d")
        box(door, "doorHandle", 0.1, 0.1, 0.1, 0.4, 0, 0.15, "#f4d79a")
    }
    private func figure(_ root: SCNNode, person: WorkerView, index: Int) {
        let group = SCNNode(); group.name = "occupant:\(person.id)"; group.position = SCNVector3(Float(index % 8) * 0.7 - 2.5, 0, 1.5 + Float(index / 8) * 0.6); root.addChildNode(group)
        if person.kind == .child { group.scale = SCNVector3(0.75, 0.75, 0.75) }
        box(group, "body", 0.4, 0.7, 0.3, 0, 0.35, 0, "#5b8def")
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
    }
    private func birdFigure(_ root: SCNNode, bird: CoopAnimalView, index: Int) {
        guard let id = bird.id else { return }
        let group = SCNNode(); group.name = "bird:\(id)"
        group.position = SCNVector3(Float(index % 8) * 0.75 - 2.5, 0, Float(index / 8) * 0.7)
        if bird.isChick { group.scale = SCNVector3(0.65, 0.65, 0.65) }
        root.addChildNode(group)
        let color = bird.isChick ? "#f5d477" : "#f2eadc"
        box(group, "birdBody", 0.5, 0.4, 0.65, 0, 0.3, 0, color)
        let head = SCNNode(geometry: SCNSphere(radius: 0.17))
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        head.position = SCNVector3(0, 0.55, 0.25); group.addChildNode(head)
        if bird.isRooster { box(group, "roosterComb", 0.12, 0.2, 0.2, 0, 0.75, 0.25, "#c7544f") }
    }
    @discardableResult private func box(_ parent: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.04))
        node.name = name; node.position = SCNVector3(x, y, z); node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node); return node
    }
}
