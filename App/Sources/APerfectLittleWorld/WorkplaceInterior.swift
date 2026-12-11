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
            if let building {
                EntityEditor(controller: controller, id: building.id, isWorker: false,
                             currentName: building.name ?? preferences.text(building.type.rawValue),
                             appearance: building.appearance,
                             typeLabel: preferences.text(building.type.rawValue), close: { dismiss() })
            } else {
                HStack {
                    Text(preferences.text("Details")).font(.title2.bold())
                    Spacer()
                    PopupCloseButton { dismiss() }
                }
            }
            if let building {
                HStack {
                    Text("\(preferences.text("Level")) \(building.level) · \(preferences.text(building.status.rawValue))")
                    if [.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice,
                        .woodWorker, .stoneMasonry, .forge].contains(building.type) {
                        let output = building.producedToday.map { amounts in
                            amounts.map { "\(preferences.text($0.resource.rawValue)) \($0.amount)" }.joined(separator: " · ")
                        }
                        let label = [.woodWorker, .stoneMasonry, .forge].contains(building.type)
                            ? text("Produced today", "Vandaag geproduceerd")
                            : text("Collected today", "Vandaag verzameld")
                        Text("· \(label): \(output.flatMap { $0.isEmpty ? nil : $0 } ?? "—")")
                    }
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
                if building.type == .farmAnimals {
                    Text(text("Animals are illustrative; individual livestock is not tracked in the snapshot.",
                              "De dieren zijn illustratief; individuele boerderijdieren staan niet in de snapshot."))
                        .font(.caption).foregroundStyle(.secondary)
                } else if [.woodWorker, .stoneMasonry, .forge].contains(building.type) {
                    Text(text("Workshop objects are decorative, not a stock display.",
                              "Werkplaatsvoorwerpen zijn decoratief en tonen geen voorraad."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if let coop {
                            Text("\(text("Laid today", "Vandaag gelegd")): \(coop.eggsLaidToday.map(String.init) ?? "—") · \(text("Uncollected", "Niet verzameld")): \(coop.eggsUncollected) · \(text("Incubating", "Worden uitgebroed")): \(coop.eggsIncubating.map(String.init) ?? "—")")
                            ForEach(Array(coop.animals.enumerated()), id: \.offset) { _, animal in
                                let kind = animal.isChick ? text("Chick", "Kuiken") : (animal.isRooster ? text("Rooster", "Haan") : text("Hen", "Hen"))
                                let outside = animal.id.flatMap { birdID in snapshot.animals.first { $0.id == birdID && $0.position != nil } } != nil
                                let location = animal.id == nil || animal.id == 0 ? text("Location unknown", "Locatie onbekend") : (outside ? text("Outside", "Buiten") : text("Inside", "Binnen"))
                                Text("\(kind) \(animal.name) · \(location)" + (animal.isBroody ? " · " + text("Broody", "Broedt") : ""))
                            }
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

struct WorkplaceInteriorScene: View {
    let snapshot: WorldSnapshot
    let id: ID
    let barn: Bool
    let style: VisualStyle
    let onBarn: (Bool) -> Void
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @Environment(\.popupDismiss) private var popupDismiss
    @State private var resetVersion = 0

    init(snapshot: WorldSnapshot, id: ID, barn: Bool, style: VisualStyle, onBarn: @escaping (Bool) -> Void) {
        self.snapshot = snapshot; self.id = id; self.barn = barn; self.style = style; self.onBarn = onBarn
    }

    var body: some View {
        let encoder = JSONEncoder()
        let _ = encoder.outputFormatting = .sortedKeys
        let key = "\(id):\(barn):\(style.rawValue):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        let builder = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: barn, style: style)
        InteriorSceneContainer(key: key, resetVersion: resetVersion, build: { builder.build() }) { value in
            if value == "exit" {
                if let popupDismiss { popupDismiss() } else { dismiss() }
                return
            }
            if value == "barn:inside" { onBarn(true) }
            if value == "barn:outside" { onBarn(false) }
        }
        .overlay(alignment: .bottomTrailing) {
            InteriorViewControls(dutch: preferences.language == .nl) { resetVersion += 1 }
        }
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
            for (x, width): (Float, CGFloat) in [(-5.3, 1.4), (-2, 2.8), (2, 2.8), (5.3, 1.4)] {
                box(root, "backWall", width, 4, 0.2, x, 2, -4, "#ecdcc4")
            }
            box(root, "sideWall", 0.2, 4, 8, -6, 2, 0, "#decbb1")
            for x: Float in [-4, 0, 4] {
                box(root, "backWall", 1.2, 2.3, 0.2, x, 1.15, -4, "#ecdcc4")
                box(root, "backWall", 1.2, 0.7, 0.2, x, 3.65, -4, "#ecdcc4")
                box(root, "window", 1.2, 1, 0.08, x, 2.8, -4, dark ? "#273957" : "#b9e3f5")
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
        case .farmPlants: field(root, farmType: building.farmType)
        case .farmAnimals:
            barn ? stable(root, farmType: building.farmType) : pasture(root)
            if let farmType = building.farmType, barn == dark {
                for (index, x): (Int, Float) in [-3.0, 0.0, 3.0].enumerated() {
                    let animal = FarmVisuals.animal(farmType, scale: 0.9)
                    animal.position = SCNVector3(x, 0, barn ? -2.7 : -0.5 + Float(index % 2))
                    root.addChildNode(animal)
                }
            }
        default: break
        }
        if !outside && building.type != .farmAnimals { exitDoor(root) }
        if !outside {
            let people = snapshot.workers.filter { !$0.isDead && $0.position == nil && $0.insideBuildingID == id }
            for (index, person) in people.enumerated() {
                figure(root, person: person, index: index, farmer: building.type == .farmAnimals)
            }
        }
        if outside && (building.type == .farmPlants || building.type == .farmAnimals) {
            let farmers = snapshot.workers.filter {
                !$0.isDead && $0.workplaceID == id && $0.activity == .farming &&
                    $0.position == building.position && $0.route.isEmpty
            }
            for (index, farmer) in farmers.enumerated() { figure(root, person: farmer, index: index, farmer: true) }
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
            let broodyHens = birds.filter { $0.isBroody && !$0.isChick && !$0.isRooster }
            let perchingAdults = birds.filter { !$0.isChick && !$0.isBroody }
            var nestIndex = 0, perchIndex = 0, chickIndex = 0, floorIndex = 0
            for bird in birds {
                let position: SCNVector3
                let sitting: Bool
                if bird.isBroody && !bird.isChick && !bird.isRooster {
                    position = SCNVector3(-4.25 + Float(nestIndex % 4) * 1.65, 0.43 + Float(nestIndex / 4) * 0.32, -3.0)
                    nestIndex += 1
                    sitting = true
                } else if bird.isChick {
                    // Names need not be unique, so only place a chick by a broody
                    // mother when the snapshot identifies her unambiguously.
                    let mothers = coop.animals.filter { !$0.isChick && !$0.isRooster && $0.name == bird.motherName }
                    if mothers.count == 1, let motherID = mothers[0].id,
                       let motherNest = broodyHens.firstIndex(where: { $0.id == motherID }) {
                        position = SCNVector3(-4.25 + Float(motherNest % 4) * 1.65 + Float(chickIndex % 3 - 1) * 0.36, 0, -2.0 + Float(chickIndex / 3) * 0.38)
                    } else if dark, mothers.count == 1, let motherID = mothers[0].id,
                              let motherPerch = perchingAdults.firstIndex(where: { $0.id == motherID }) {
                        position = SCNVector3(-4.45 + Float(motherPerch % 8) * 1.27 + Float(chickIndex % 3 - 1) * 0.3,
                                              0, -0.15 + Float(chickIndex / 3) * 0.32)
                    } else {
                        position = SCNVector3(-1.4 + Float(chickIndex % 7) * 0.45, 0, 0.5 + Float(chickIndex / 7) * 0.5)
                    }
                    chickIndex += 1
                    sitting = dark
                } else if dark {
                    position = SCNVector3(-4.45 + Float(perchIndex % 8) * 1.27, 1.4 + Float(perchIndex / 8) * 0.8, -0.75)
                    perchIndex += 1
                    sitting = false
                } else {
                    position = SCNVector3(-3.5 + Float(floorIndex % 7) * 1.1, 0, 0.4 + Float(floorIndex / 7) * 0.8)
                    floorIndex += 1
                    sitting = false
                }
                birdFigure(root, bird: bird, position: position, sitting: sitting)
            }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 7; camera.zFar = 100
        let node = SCNNode(); node.name = "mapCamera"; node.camera = camera
        node.position = SCNVector3(10, 11, 16); node.look(at: SCNVector3(0, 0.6, 0)); root.addChildNode(node)
        scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: outside ? snapshot.season.weather : .sunny, to: scene)
        return scene
    }
    private func exitDoor(_ root: SCNNode) {
        let door = SCNNode(); door.name = "select:exit"
        door.position = SCNVector3(0, 0, 3.5); root.addChildNode(door)
        box(door, "doorPanel", 1.15, 1.9, 0.16, 0, 0.95, 0, "#a8754d")
        for x: Float in [-0.62, 0.62] {
            box(door, "doorFrame", 0.12, 2.05, 0.22, x, 1.02, 0, "#80583d")
        }
        box(door, "doorFrame", 1.35, 0.12, 0.22, 0, 2.02, 0, "#80583d")
        box(door, "doorWindow", 0.7, 0.6, 0.04, 0, 1.4, 0.1, "#c8e8ed")
        box(door, "doorHandle", 0.1, 0.1, 0.1, 0.4, 0.85, 0.14, "#f4d79a")
        DoorSign.add(to: door, destination: .exit, height: 2.32)
    }
    private func office(_ root: SCNNode, type: BuildingType) {
        box(root, "desk", 2.2, 0.2, 1, -2, 0.8, -2, "#ad805b")
        for x: Float in [-2.8, -1.2] { box(root, "deskLeg", 0.15, 0.8, 0.15, x, 0.4, -2, "#80583d") }
        box(root, "paperwork", 0.7, 0.05, 0.45, -2, 0.93, -2, "#f5ecd7")
        for i in 0..<3 {
            box(root, "writing", 0.48, 0.012, 0.025, -2, 0.96, -2.13 + Float(i) * 0.1, "#a89377")
        }
        box(root, "ledger", 0.55, 0.12, 0.42, -1.35, 0.96, -2, "#52677b")
        box(root, "chairSeat", 0.8, 0.12, 0.7, -2, 0.48, -0.9, "#926647")
        box(root, "chairBack", 0.8, 0.85, 0.12, -2, 0.87, -0.53, "#926647")
        for x: Float in [-2.3, -1.7] {
            for z: Float in [-1.15, -0.65] { box(root, "chairLeg", 0.09, 0.45, 0.09, x, 0.22, z, "#765039") }
        }
        box(root, "wallMap", 2, 1.1, 0.08, 2, 2.1, -3.85, "#bbcf9c")
        box(root, "mapFrameTop", 2.15, 0.09, 0.12, 2, 2.69, -3.8, "#8c6748")
        box(root, "mapFrameBottom", 2.15, 0.09, 0.12, 2, 1.51, -3.8, "#8c6748")
        for i in 0..<5 {
            box(root, "mapRoad", 0.3, 0.035, 0.04, 1.3 + Float(i) * 0.3, 1.83 + Float(i % 2) * 0.16, -3.78, "#d4b77a")
        }
        box(root, "mapMarker", 0.12, 0.12, 0.05, 2.35, 2.23, -3.77, "#ce6d58")
        box(root, "shelf", 2, 0.15, 0.5, -4.4, 2, -3.6, "#98704c")
        for i in 0..<4 {
            box(root, "book", 0.22, 0.4, 0.28, -5 + Float(i) * 0.3, 2.27, -3.55,
                i.isMultiple(of: 2) ? "#9b5b4b" : "#6e8d75")
        }
        box(root, "supplyCrate", 1, 0.8, 0.8, 4.5, 0.4, 0, "#a77a4e")
        for y: Float in [0.2, 0.6] {
            box(root, "crateSlat", 1.02, 0.07, 0.06, 4.5, y, 0.43, "#d0a578")
        }
        switch type {
        case .woodGathererOffice:
            for i in 0..<3 {
                let log = cylinder(root, "woodLog", 0.24, 1.5, 2.2 + Float(i % 2) * 0.5, 0.25 + Float(i / 2) * 0.42, 1.4, "#a57950")
                log.eulerAngles.z = .pi / 2
            }
            let handle = box(root, "axeHandle", 0.12, 1.4, 0.12, 4.0, 0.75, -3.1, "#986b42")
            handle.eulerAngles.z = -0.25
            box(root, "axeHead", 0.65, 0.35, 0.15, 4.18, 1.4, -3.1, "#aab7bf")
            box(root, "sawBlade", 1.3, 0.18, 0.08, 3.8, 1.9, -3.75, "#aab7bf")
            box(root, "sawHandle", 0.25, 0.3, 0.12, 3.2, 1.9, -3.7, "#80583d")
        case .ironGathererOffice:
            for i in 0..<4 {
                let ore = SCNNode(geometry: SCNSphere(radius: 0.34))
                ore.name = "ironOre"; ore.scale = SCNVector3(1.2, 0.7, 0.8)
                ore.position = SCNVector3(2 + Float(i % 2) * 0.65, 0.25 + Float(i / 2) * 0.3, 1.5)
                ore.geometry?.firstMaterial?.diffuse.contents = Palette.color(i.isMultiple(of: 2) ? "#737e8e" : "#9faabd")
                root.addChildNode(ore)
            }
            officePickaxe(root, x: 4, color: "#8799a6")
        case .stoneGathererOffice:
            for i in 0..<4 {
                let stone = SCNNode(geometry: SCNSphere(radius: 0.36))
                stone.name = "stonePile"; stone.scale = SCNVector3(1.15, 0.65, 0.85)
                stone.position = SCNVector3(2 + Float(i % 2) * 0.65, 0.25 + Float(i / 2) * 0.3, 1.5)
                stone.geometry?.firstMaterial?.diffuse.contents = Palette.color(i.isMultiple(of: 2) ? "#aaa9a1" : "#d1c9ba")
                root.addChildNode(stone)
            }
            officePickaxe(root, x: 4, color: "#84929b")
        case .huntingOffice:
            for i in 0..<5 {
                let segment = box(root, "bow", 0.12, 0.32, 0.12, 3.5 + abs(Float(i) - 2) * 0.12, 0.8 + Float(i) * 0.29, -3.7, "#745037")
                segment.eulerAngles.z = (CGFloat(i) - 2) * 0.22
            }
            box(root, "bowString", 0.025, 1.3, 0.025, 3.74, 1.38, -3.7, "#e1d3b9")
            cylinder(root, "quiver", 0.22, 0.7, 4.1, 0.4, -2, "#a3764c")
            for i in 0..<3 {
                box(root, "arrow", 0.04, 0.95, 0.04, 3.98 + Float(i) * 0.12, 0.85, -2, "#d9c19a")
                box(root, "arrowFeather", 0.14, 0.16, 0.04, 3.98 + Float(i) * 0.12, 1.3, -2, "#f0e2c6")
            }
            let target = cylinder(root, "target", 0.55, 0.09, 4.7, 2.1, -3.74, "#f4ead8")
            target.eulerAngles.x = .pi / 2
            let bullseye = cylinder(root, "bullseye", 0.2, 0.1, 4.7, 2.1, -3.67, "#cb7466")
            bullseye.eulerAngles.x = .pi / 2
        default: break
        }
    }
    private func officePickaxe(_ root: SCNNode, x: Float, color: String) {
        let handle = box(root, "pickaxeHandle", 0.12, 1.5, 0.12, x, 0.8, -3.2, "#a7794d")
        handle.eulerAngles.z = -0.22
        let head = box(root, "pickaxeHead", 1.0, 0.14, 0.16, x + 0.16, 1.5, -3.2, color)
        head.eulerAngles.z = -0.12
    }
    private func workshop(_ root: SCNNode, type: BuildingType) {
        box(root, "workbench", 3.2, 0.18, 1.25, -1, 0.85, -2, "#a97952")
        for x: Float in [-2.3, 0.3] {
            for z: Float in [-2.45, -1.55] {
                box(root, "benchLeg", 0.16, 0.8, 0.16, x, 0.4, z, "#795138")
            }
        }
        box(root, "benchBrace", 2.7, 0.12, 0.12, -1, 0.28, -1.55, "#795138")
        box(root, "toolBoard", 2.5, 1.25, 0.12, -3.8, 2.05, -3.75, "#a57b55")
        box(root, "toolShelf", 2.6, 0.14, 0.45, -3.8, 1.35, -3.55, "#80583d")
        for x: Float in [-4.6, -3.9, -3.2] {
            box(root, "toolHandle", 0.1, 0.68, 0.1, x, 2.02, -3.58, "#795138")
            box(root, "toolHead", 0.34, 0.12, 0.14, x, 2.35, -3.54, "#687784")
        }
        box(root, "workshopCrate", 1, 0.8, 0.8, 4.7, 0.4, 1.5, "#a77a4e")
        for y: Float in [0.2, 0.6] {
            box(root, "crateSlat", 1.02, 0.07, 0.06, 4.7, y, 1.92, "#d0a578")
        }
        switch type {
        case .woodWorker:
            for i in 0..<4 {
                box(root, "timberPlank", 1.8, 0.16, 0.45, 3.8, 0.1 + Float(i) * 0.18, -2.6, "#bf9567")
            }
            box(root, "chairSeat", 0.75, 0.12, 0.65, -1, 1.18, -2, "#d2ad71")
            for x: Float in [-1.28, -0.72] {
                for z: Float in [-2.22, -1.78] {
                    box(root, "chairLeg", 0.1, 0.4, 0.1, x, 0.98, z, "#aa7949")
                }
                box(root, "chairBackPost", 0.1, 0.65, 0.1, x, 1.48, -2.22, "#aa7949")
            }
            box(root, "chairBack", 0.65, 0.2, 0.1, -1, 1.7, -2.22, "#d2ad71")
            box(root, "handSawBlade", 0.9, 0.07, 0.25, -2, 0.99, -1.75, "#b4c0c2")
            box(root, "handSawGrip", 0.18, 0.16, 0.3, -2.5, 1.02, -1.75, "#744d32")
            box(root, "woodPlane", 0.48, 0.17, 0.25, 0.05, 1.03, -1.85, "#674b38")
            box(root, "finishedStoolSeat", 0.85, 0.13, 0.7, 3.1, 0.72, 0.25, "#d2ad71")
            for x: Float in [2.8, 3.4] {
                for z: Float in [0.02, 0.48] {
                    box(root, "finishedStoolLeg", 0.1, 0.65, 0.1, x, 0.34, z, "#a8794e")
                }
            }
        case .stoneMasonry:
            for i in 0..<4 {
                box(root, "stoneBlock", 0.85, 0.45, 0.7, 3.5 + Float(i % 2) * 0.9,
                    0.23 + Float(i / 2) * 0.47, -2.5, i.isMultiple(of: 2) ? "#bcb7aa" : "#a8a89f")
            }
            box(root, "kilnBody", 1.7, 2, 1.25, 1.6, 1, -3.05, "#b47d67")
            box(root, "kilnOpening", 0.95, 0.9, 0.06, 1.6, 0.64, -2.4, "#4f3832")
            box(root, "kilnEmbers", 0.75, 0.18, 0.06, 1.6, 0.32, -2.36, "#e78947")
            box(root, "kilnChimney", 0.65, 0.75, 0.65, 1.6, 2.3, -3.05, "#8e6456")
            for row in 0..<2 {
                for col in 0..<3 {
                    box(root, "finishedBrick", 0.46, 0.22, 0.36, -1.65 + Float(col) * 0.49,
                        1.05 + Float(row) * 0.23, -2.1, "#bd6f5f")
                }
            }
            box(root, "stoneChisel", 0.1, 0.1, 0.7, 0.05, 1.0, -1.85, "#96a1a1")
            box(root, "masonMalletHandle", 0.12, 0.09, 0.55, -2.15, 1.0, -1.8, "#8a6040")
            box(root, "masonMalletHead", 0.35, 0.2, 0.18, -2.15, 1.05, -2.05, "#775441")
        case .forge:
            for i in 0..<3 {
                box(root, "ironIngot", 0.95, 0.2, 0.45, 3.8, 0.12 + Float(i) * 0.22, -2.6, "#777f87")
            }
            box(root, "forgeHearth", 1.7, 0.9, 1.3, 1.6, 0.45, -3.0, "#77736e")
            box(root, "forgeCoals", 1.25, 0.12, 0.85, 1.6, 0.94, -2.95, "#4e3530")
            for x: Float in [1.2, 1.6, 2.0] {
                let ember = box(root, "forgeEmber", 0.24, 0.18, 0.22, x, 1.04, -2.9, "#f18a43")
                ember.geometry?.firstMaterial?.emission.contents = Palette.color("#7d2814")
            }
            box(root, "forgeHood", 1.8, 0.45, 1.3, 1.6, 2.15, -3.0, "#595e63")
            box(root, "forgeChimney", 0.65, 1, 0.65, 1.6, 2.85, -3.0, "#595e63")
            box(root, "anvilBase", 0.65, 0.26, 0.5, -1, 1.03, -2, "#586676")
            box(root, "anvilWaist", 0.55, 0.25, 0.42, -1, 1.25, -2, "#586676")
            box(root, "anvilFace", 1.15, 0.16, 0.6, -1, 1.45, -2, "#8d9ba4")
            let horn = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.23, height: 0.55))
            horn.name = "anvilHorn"; horn.position = SCNVector3(-1.83, 1.4, -2)
            horn.eulerAngles.z = -.pi / 2; horn.geometry?.firstMaterial?.diffuse.contents = Palette.color("#8d9ba4")
            root.addChildNode(horn)
            box(root, "hammerHandle", 0.1, 0.1, 0.55, 0.1, 1.0, -1.8, "#a2764c")
            box(root, "hammerHead", 0.35, 0.2, 0.16, 0.1, 1.05, -2.05, "#85939c")
            for x: Float in [3.0, 3.3, 3.6] {
                box(root, "finishedIronTool", 0.12, 0.65, 0.12, x, 0.35, 0.25, "#8a969d")
                box(root, "finishedIronToolHead", 0.3, 0.12, 0.15, x, 0.7, 0.25, "#abb8bd")
            }
        default: break
        }
    }
    private func chickenCoop(_ root: SCNNode) {
        for i in 0..<15 {
            box(root, "coopWallPlankSeam", 0.035, 3.8, 0.025, -5.6 + Float(i) * 0.8, 2, -3.87, "#cfb895")
        }
        for i in 0..<100 {
            let x = Float((i * 37) % 114) / 10 - 5.7
            let z = Float((i * 53) % 76) / 10 - 3.8
            let straw = box(root, "straw", 0.38, 0.025, 0.035, x, 0.025 + Float(i % 3) * 0.008, z, i.isMultiple(of: 3) ? "#c39a4e" : "#f2db99")
            straw.eulerAngles.y = CGFloat(i % 7) * 0.43
        }
        for i in 0..<4 {
            let x = -4.25 + Float(i) * 1.65
            box(root, "nestBase:\(i)", 1.4, 0.18, 1.1, x, 0.17, -3, "#a77548")
            box(root, "nestBack", 1.4, 0.6, 0.12, x, 0.48, -3.5, "#b58a54")
            for side: Float in [-0.65, 0.65] { box(root, "nestSide", 0.1, 0.5, 1, x + side, 0.4, -3, "#b58a54") }
            box(root, "nestStraw", 1.16, 0.08, 0.85, x, 0.3, -2.97, "#edcf83")
        }
        if let coop = snapshot.coops.first(where: { $0.buildingID == id }) {
            let incubating = min(coop.eggsUncollected, max(0, coop.eggsIncubating ?? 0))
            for i in 0..<min(coop.eggsUncollected - incubating, 12) {
                let egg = SCNNode(geometry: SCNSphere(radius: 0.1))
                egg.name = "egg"; egg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff9e9")
                egg.scale = SCNVector3(0.8, 1.1, 0.8)
                let nestX = -4.6 + Float(i % 4) * 1.65
                let offset = Float(i / 4) * 0.2
                egg.position = SCNVector3(nestX + offset, 0.45, -2.9)
                root.addChildNode(egg)
            }
            let broodyCount = coop.animals.filter { $0.isBroody && !$0.isChick && !$0.isRooster }.count
            if broodyCount > 0 {
                for i in 0..<min(incubating, 12) {
                    let egg = SCNNode(geometry: SCNSphere(radius: 0.1))
                    egg.name = "incubatingEgg"; egg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff4d8")
                    egg.scale = SCNVector3(0.8, 1.1, 0.8)
                    let nest = i % min(broodyCount, 4)
                    egg.position = SCNVector3(-4.48 + Float(nest) * 1.65 + Float(i / min(broodyCount, 4)) * 0.16, 0.45, -2.9)
                    root.addChildNode(egg)
                }
            }
        }
        for y: Float in [1.4, 2.2] { box(root, "roost", 10.1, 0.14, 0.16, 0, y, -0.75, "#795339") }
        for x: Float in [-5.1, 5.1] { box(root, "roostPost", 0.18, 2.25, 0.18, x, 1.12, -0.75, "#96744f") }
        trough(root, name: "feedTrough", x: -2, z: 1.5, contents: "#e8c66d")
        trough(root, name: "waterTrough", x: 2, z: 1.5, contents: "#d5eff6")
        box(root, "hayBale", 1.4, 0.65, 0.8, 4.7, 0.33, -2.75, "#e4c274")
        for dx: Float in [-0.38, 0.38] {
            box(root, "hayBaleTie", 0.06, 0.68, 0.83, 4.7 + dx, 0.34, -2.75, "#ad884e")
        }
    }
    private func field(_ root: SCNNode, farmType: FarmType?) {
        box(root, "fieldSoil", 10.8, 0.1, 6.7, 0.4, 0.05, 0.3, "#a17b4e")
        for row in 0..<4 {
            let z = Float(row) * 1.5 - 2.2
            box(root, "cropRow", 9.8, 0.12, 0.6, 0.4, 0.16, z, "#79563d")
            for column in 0..<8 {
                let plant: SCNNode
                if let farmType {
                    plant = FarmVisuals.crop(farmType, scale: 0.8)
                    plant.position = SCNVector3(Float(column) * 1.2 - 3.8, 0.22, z)
                } else {
                    plant = SCNNode(geometry: SCNSphere(radius: 0.22))
                    plant.geometry?.firstMaterial?.diffuse.contents = Palette.color("#6fa556")
                    plant.scale = SCNVector3(1, 0.65, 1)
                    plant.position = SCNVector3(Float(column) * 1.2 - 3.8, 0.34, z)
                }
                plant.name = "fieldPlant"
                root.addChildNode(plant)
            }
        }
        box(root, "fieldShed", 1.5, 1.5, 1.1, -5, 0.75, -3.1, "#b6855e")
        box(root, "fieldShedRoof", 1.7, 0.2, 1.3, -5, 1.58, -3.1, "#895241")
        let door = box(root, "select:exit", 0.65, 1, 0.1, -5, 0.5, -2.52, "#765039")
        box(door, "doorHandle", 0.09, 0.09, 0.09, 0.2, 0, 0.08, "#f4d79a")
        DoorSign.add(to: door, destination: .exit, height: 0.77, z: 0.08)
    }
    private func pasture(_ root: SCNNode) {
        for x: Float in [-5.5, 5.5] { box(root, "fence", 0.14, 1, 7, x, 0.5, 0, "#c3a478") }
        box(root, "pastureFence", 10.8, 0.12, 0.12, 0, 0.65, -3.3, "#b38c5d")
        for x: Float in [-5, -3, -1, 1, 3, 5] {
            box(root, "fencePost", 0.16, 1, 0.16, x, 0.5, -3.3, "#9d784f")
        }
        box(root, "barnExterior", 3, 2.3, 1, 3.5, 1.15, -3.5, "#b86f5c")
        box(root, "barnRoof", 3.3, 0.25, 1.4, 3.5, 2.42, -3.5, "#814e3e")
        let door = box(root, "barnDoor", 0.9, 1.5, 0.12, 3.5, 0.75, -2.95, "#80583d")
        door.name = "select:barn:inside"
        box(door, "doorBrace", 0.75, 0.1, 0.05, 0, 0, 0.09, "#c6a37a")
        trough(root, name: "pastureFeedTrough", x: 1.4, z: 2.7, contents: "#d7ba6f")
        trough(root, name: "pastureWaterTrough", x: 3.6, z: 2.7, contents: "#87bfd1")
    }
    private func stable(_ root: SCNNode, farmType: FarmType?) {
        for x: Float in [-4.5, -1.5, 1.5, 4.5] {
            box(root, "stableDivider", 0.15, 1.2, 2.4, x, 0.6, -2.5, "#b6946e")
            box(root, "stableRail", 0.1, 0.12, 2.4, x, 0.95, -2.5, "#80583d")
        }
        for x: Float in [3.8, 5.0] {
            box(root, "hayBale", 1, 0.7, 0.9, x, 0.35, 0, "#e2c47c")
            box(root, "hayBaleTwine", 0.06, 0.72, 0.92, x, 0.35, 0, "#b49657")
        }
        trough(root, name: "stableFeedTrough", x: -2, z: 1.5, contents: "#d7ba6f")
        trough(root, name: "stableWaterTrough", x: 1, z: 1.5, contents: "#87bfd1")
        if farmType == .cows || farmType == .goats {
            cylinder(root, "milkBucket", 0.3, 0.48, 4.5, 0.24, 1.4, "#abb1aa")
            cylinder(root, "milkBucketRim", 0.32, 0.05, 4.5, 0.5, 1.4, "#e0e1d7")
        } else if farmType == .chickens {
            for x: Float in [-3.5, -2.7] {
                let nest = cylinder(root, "farmChickenNest", 0.42, 0.18, x, 0.1, 0.4, "#c8a05e")
                for offset: Float in [-0.12, 0.12] {
                    let egg = SCNNode(geometry: SCNSphere(radius: 0.09))
                    egg.name = "decorativeNestEgg"
                    egg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f8f2de")
                    egg.scale = SCNVector3(0.8, 1.2, 0.8)
                    egg.position = SCNVector3(offset, 0.15, 0)
                    nest.addChildNode(egg)
                }
            }
        }
        let handle = box(root, "pitchforkHandle", 0.08, 1.5, 0.08, -5, 0.8, -3.6, "#80583d")
        handle.eulerAngles.z = -0.15
        for x: Float in [-5.22, -5.08, -4.94] {
            box(root, "pitchforkTine", 0.04, 0.3, 0.05, x, 1.62, -3.6, "#8a9295")
        }
        let door = box(root, "select:barn:outside", 1.2, 2, 0.2, 3.5, 1, 3, "#80583d")
        box(door, "doorHandle", 0.1, 0.1, 0.1, 0.4, 0, 0.15, "#f4d79a")
        DoorSign.add(to: door, destination: .outdoorArea, height: 1.27)
        exitDoor(root)
    }

    private func trough(_ root: SCNNode, name: String, x: Float, z: Float, contents: String) {
        let trough = SCNNode(); trough.name = name; trough.position = SCNVector3(x, 0.24, z); root.addChildNode(trough)
        box(trough, "troughBottom", 1.6, 0.1, 0.7, 0, -0.15, 0, "#a8794e")
        for side: Float in [-0.3, 0.3] {
            box(trough, "troughSide", 1.6, 0.4, 0.1, 0, 0, side, "#a8794e")
        }
        for end: Float in [-0.75, 0.75] {
            box(trough, "troughEnd", 0.1, 0.4, 0.7, end, 0, 0, "#a8794e")
        }
        box(trough, "contents", 1.4, 0.05, 0.5, 0, 0.06, 0, contents)
        for offset: Float in [-0.6, 0.6] {
            box(trough, "troughLeg", 0.13, 0.23, 0.13, offset, -0.23, 0, "#80583d")
        }
    }
    private func figure(_ root: SCNNode, person: WorkerView, index: Int, farmer: Bool) {
        let group = SCNNode(); group.name = "occupant:\(person.id)"; group.position = SCNVector3(Float(index % 8) * 0.7 - 2.5, 0, 1.5 + Float(index / 8) * 0.6); root.addChildNode(group)
        if person.kind == .child { group.scale = SCNVector3(0.75, 0.75, 0.75) }
        if farmer {
            for x: Float in [-0.13, 0.13] {
                box(group, "farmerLeg", 0.16, 0.35, 0.2, x, 0.18, 0, "#5d6951")
                box(group, "farmerBoot", 0.19, 0.12, 0.3, x, 0.06, 0.05, "#624633")
                box(group, "farmerArm", 0.14, 0.43, 0.17, x * 2.15, 0.6, 0, "#e9c39d")
            }
            box(group, "farmerBody", 0.46, 0.48, 0.3, 0, 0.58, 0, "#698e59")
            box(group, "farmerApron", 0.3, 0.4, 0.04, 0, 0.52, 0.17, "#d0ae77")
            cylinder(group, "strawHatBrim", 0.34, 0.06, 0, 1.16, 0, "#d7b76c")
            cylinder(group, "strawHatCrown", 0.2, 0.15, 0, 1.25, 0, "#e5cb85")
            box(group, "hatBand", 0.38, 0.045, 0.39, 0, 1.19, 0, "#866a43")
        } else {
            box(group, "body", 0.4, 0.7, 0.3, 0, 0.35, 0, "#5b8def")
            for x: Float in [-1, 1] {
                box(group, "arm", 0.14, 0.45, 0.16, x * 0.28, 0.48, 0, "#5b8def")
                box(group, "hand", 0.13, 0.12, 0.14, x * 0.28, 0.19, 0, "#f0c9a6")
                box(group, "leg", 0.15, 0.29, 0.19, x * 0.11, 0.15, 0, "#665d70")
                box(group, "shoe", 0.17, 0.09, 0.26, x * 0.11, 0.05, 0.04, "#493d43")
            }
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
        if !farmer {
            let hair = SCNNode(geometry: SCNSphere(radius: 0.22))
            hair.name = "hair"; hair.geometry?.firstMaterial?.diffuse.contents = Palette.color("#765343")
            hair.scale = SCNVector3(1, 0.4, 1)
            hair.position = SCNVector3(0, 1.08, -0.03); group.addChildNode(hair)
        }
        for x: Float in [-0.08, 0.08] {
            box(group, "eye", 0.045, 0.05, 0.025, x, 0.93, 0.2, "#41352d")
        }
        box(group, "smile", 0.1, 0.025, 0.025, 0, 0.84, 0.216, "#ad7065")
    }
    private func birdFigure(_ root: SCNNode, bird: CoopAnimalView, position: SCNVector3, sitting: Bool) {
        guard let id = bird.id else { return }
        let group = SCNNode(); group.name = "bird:\(id)"
        group.position = position
        let minute = Double(snapshot.day) * 1440 + snapshot.dayProgress * 1440
        let phase = minute * 0.3 + Double(id % 31)
        if !sitting && position.y == 0 {
            group.position.x += CGFloat(0.18 * sin(phase * 0.7))
            group.position.z += CGFloat(0.18 * sin(phase))
            group.eulerAngles.y = CGFloat(atan2(0.7 * cos(phase * 0.7), cos(phase)))
        }
        if bird.isChick { group.scale = SCNVector3(0.65, 0.65, 0.65) }
        root.addChildNode(group)
        let color = bird.isChick ? "#ffdf70" : (bird.isRooster ? "#fff6e8" : "#f8eee0")
        let body = SCNNode(geometry: SCNSphere(radius: 0.36))
        body.name = "birdBody"; body.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        body.scale = SCNVector3(0.86, sitting ? 0.65 : 0.9, 1.15)
        body.position = SCNVector3(0, sitting ? 0.26 : 0.43, 0); group.addChildNode(body)
        let head = SCNNode(geometry: SCNSphere(radius: 0.2))
        head.name = "birdHead"
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        let headY: Float = sitting ? 0.49 : 0.69
        let headMovement: Float = !sitting && position.y == 0 ? Float(max(0, sin(phase * 1.8)) * 0.12) : 0
        head.position = SCNVector3(0, headY - headMovement, 0.32); group.addChildNode(head)
        box(group, "beak", 0.14, 0.1, 0.16, 0, headY - 0.04 - headMovement, 0.53, "#e9a43e")
        for x: Float in [-0.15, 0.15] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.035)); eye.name = "eye"
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#302a27")
            eye.position = SCNVector3(x, headY + 0.035 - headMovement, 0.44); group.addChildNode(eye)
            let wing = SCNNode(geometry: SCNSphere(radius: 0.19)); wing.name = "wing"
            wing.geometry?.firstMaterial?.diffuse.contents = Palette.color(bird.isChick ? "#f4cc58" : "#e4d3bc")
            wing.scale = SCNVector3(0.35, 0.8, 1.25)
            wing.position = SCNVector3(x * 1.9, sitting ? 0.27 : 0.43, -0.05); group.addChildNode(wing)
            if !sitting { box(group, "leg", 0.06, 0.23, 0.06, x * 0.7, 0.12, 0, "#dfa34b") }
        }
        if !bird.isChick {
            for i in 0..<(bird.isRooster ? 3 : 2) {
                let comb = SCNNode(geometry: SCNSphere(radius: bird.isRooster ? 0.09 : 0.055))
                comb.name = "comb"; comb.geometry?.firstMaterial?.diffuse.contents = Palette.color(bird.isRooster ? "#d8463d" : "#e98578")
                comb.position = SCNVector3(0, headY - headMovement + 0.2 + Float(i % 2) * 0.04, 0.22 + Float(i) * 0.1); group.addChildNode(comb)
            }
            let tail = box(group, "tail", 0.2, bird.isRooster ? 0.5 : 0.25, 0.22, 0, sitting ? 0.43 : 0.62, -0.36, bird.isRooster ? "#36835b" : "#e9d8c0")
            tail.eulerAngles.x = -0.5
        } else {
            // A small tuft and warm beak keep chicks legible against the straw.
            for dx: Float in [-0.08, 0, 0.08] {
                let tuft = SCNNode(geometry: SCNSphere(radius: 0.07))
                tuft.name = "chickTuft"; tuft.position = SCNVector3(dx, headY - headMovement + 0.18, 0.32)
                tuft.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f4c84f"); group.addChildNode(tuft)
            }
        }
    }
    @discardableResult private func cylinder(_ parent: SCNNode, _ name: String, _ radius: CGFloat, _ height: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNCylinder(radius: radius, height: height))
        node.name = name; node.position = SCNVector3(x, y, z); node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node); return node
    }
    @discardableResult private func box(_ parent: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.04))
        node.name = name; node.position = SCNVector3(x, y, z); node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node); return node
    }
}
