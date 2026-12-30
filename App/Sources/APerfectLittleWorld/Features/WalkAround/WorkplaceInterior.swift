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
    @State private var restaurantFloor = 0
    private var snapshot: WorldSnapshot { controller.snapshot }
    private var building: BuildingView? { snapshot.buildings.first { $0.id == id } }
    private var coop: CoopView? { snapshot.coops.first { $0.buildingID == id } }
    private func text(_ key: String) -> String { preferences.text(key) }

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
                             currentName: building.name ?? preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)),
                             appearance: building.appearance,
                             typeLabel: preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)), close: { dismiss() })
            } else {
                HStack {
                    Text(preferences.text("workplace.detail.title")).font(.title2.bold())
                    Spacer()
                    PopupCloseButton { dismiss() }
                }
            }
            if let building {
                HStack {
                    Text("\(preferences.text("workplace.view.level")) \(building.level) · \(preferences.text(AppLocalization.PresentationKeys.buildingStatus(building.status)))")
                    if [.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice,
                        .woodWorker, .stoneMasonry, .forge].contains(building.type) {
                        let output = building.producedToday.map { amounts in
                            amounts.map { "\(preferences.text($0.resource.rawValue)) \($0.amount)" }.joined(separator: " · ")
                        }
                        let label = [.woodWorker, .stoneMasonry, .forge].contains(building.type)
                            ? text("workplace.view.output")
                            : text("workplace.collected.today")
                        Text("· \(label): \(output.flatMap { $0.isEmpty ? nil : $0 } ?? "—")")
                    }
                    Spacer()
                    if building.type == .farmAnimals {
                        Picker(text("View"), selection: $barn) {
                            Text(text("Pasture")).tag(false)
                            Text(text("Barn")).tag(true)
                        }.pickerStyle(.segmented).frame(width: 220)
                    }
                }.font(.caption)
                if building.type == .restaurant && building.level >= 20 {
                    Picker(text("workplace.floor.label"), selection: $restaurantFloor) {
                        Text(text("workplace.floor.ground")).tag(0)
                        Text("\(text("workplace.floor.label")) 1").tag(1)
                    }
                    .pickerStyle(.segmented)
                }
                WorkplaceInteriorScene(snapshot: snapshot, events: controller.events,
                                       generation: controller.gameGeneration, id: id, barn: barn,
                                       floor: restaurantFloor, style: style) { barn = $0 }
                    .frame(minHeight: 320).clipShape(RoundedRectangle(cornerRadius: 12))
                if building.type == .farmAnimals {
                    Text(text("Animals are illustrative; individual livestock is not tracked in the snapshot."))
                        .font(.caption).foregroundStyle(.secondary)
                } else if building.type == .chickenCoop {
                    Text(text("Trough contents and bird movements are illustrative, not tracked stock or activities."))
                        .font(.caption).foregroundStyle(.secondary)
                } else if [.woodWorker, .stoneMasonry, .forge].contains(building.type) {
                    Text(text("Workshop objects are decorative, not a stock display."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if let coop {
                            Text("\(text("Laid today")): \(coop.eggsLaidToday.map(String.init) ?? "—") · \(text("Uncollected")): \(coop.eggsUncollected) · \(text("Incubating")): \(coop.eggsIncubating.map(String.init) ?? "—")")
                            if let collection = DetailPresentation.recentEggCollection(for: coop, in: snapshot, preferences: preferences) {
                                Text(collection)
                            }
                            if coop.animals.contains(where: \.isBroody) {
                                Text("\(preferences.text("walk.coop.daysUntilHatch")): \(coop.broodyDaysLeft)")
                            }
                            ForEach(Array(coop.animals.enumerated()), id: \.offset) { _, animal in
                                let kind = animal.isChick ? text("coop.list.chick") : (animal.isRooster ? text("coop.list.rooster") : text("coop.list.hen"))
                                let outside = animal.id.flatMap { birdID in snapshot.animals.first { $0.id == birdID && $0.position != nil } } != nil
                                let location = snapshot.schemaVersion < 11 || animal.id == nil || animal.id == 0 ? text("Location unknown") : (outside ? text("coop.list.outside") : text("coop.list.inside"))
                                let states = DetailPresentation.coopAnimalStates(animal, preferences: preferences)
                                Text((["\(kind) \(animal.name)", location] + states).joined(separator: " · "))
                            }
                        } else {
                            let assigned = Set(building.assignedWorkerIDs)
                            let workers = snapshot.workers.filter { assigned.contains($0.id) }
                            if workers.isEmpty { Text(text("No assigned workers")) }
                            ForEach(workers) { worker in
                                Text("\(worker.name) · \(preferences.text(AppLocalization.PresentationKeys.activity(worker.activity)))")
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
    let events: [GameEventView]
    let generation: Int
    let id: ID
    let barn: Bool
    let floor: Int
    let style: VisualStyle
    let onBarn: (Bool) -> Void
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @Environment(\.popupDismiss) private var popupDismiss
    @State private var resetVersion = 0

    init(snapshot: WorldSnapshot, events: [GameEventView], generation: Int, id: ID, barn: Bool,
         floor: Int = 0,
         style: VisualStyle, onBarn: @escaping (Bool) -> Void) {
        self.snapshot = snapshot; self.events = events; self.generation = generation
        self.id = id; self.barn = barn; self.floor = floor; self.style = style; self.onBarn = onBarn
    }

    var body: some View {
        let encoder = JSONEncoder()
        let _ = encoder.outputFormatting = .sortedKeys
        let key = "\(id):\(barn):\(floor):\(style.rawValue):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        let builder = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: barn,
                                               style: style, floorIndex: floor)
        InteriorSceneContainer(key: key, resetVersion: resetVersion, build: { builder.build() },
                               onUpdate: { view, coordinator in
            guard let root = view.scene?.rootNode else { return }
            coordinator.eggCollections.update(root: root, snapshot: snapshot, events: events,
                                               generation: generation, buildingID: id, builder: builder)
        }) { value in
            if value == "exit" {
                if let popupDismiss { popupDismiss() } else { dismiss() }
                return
            }
            if value == "barn:inside" { onBarn(true) }
            if value == "barn:outside" { onBarn(false) }
        }
        .overlay(alignment: .bottomTrailing) {
            InteriorViewControls(language: preferences.language) { resetVersion += 1 }
        }
    }
}

struct WorkplaceInteriorBuilder {
    let snapshot: WorldSnapshot
    let id: ID
    let barn: Bool
    let style: VisualStyle
    var floorIndex: Int = 0

    var floorCount: Int {
        guard let building = snapshot.buildings.first(where: { $0.id == id }),
              building.type == .restaurant, building.level >= 20 else { return 1 }
        return 2
    }

    private enum CoopTrough {
        case feed, water
    }

    func buildMeadow(_ meadow: MeadowView, unavailableHorseIDs: Set<ID> = []) -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        box(root, "floor", 12, 0.3, 8, 0, -0.15, 0, barn ? "#c69b75" : "#9fc886")
        if barn {
            for (x, width): (Float, CGFloat) in [(-5.3, 1.4), (-2, 2.8), (2, 2.8), (5.3, 1.4)] {
                box(root, "backWall", width, 4, 0.2, x, 2, -4, "#ecdcc4")
            }
            box(root, "sideWall", 0.2, 4, 8, -6, 2, 0, "#decbb1")
            for x: Float in [-4, 0, 4] {
                box(root, "backWall", 1.2, 1, 0.2, x, 0.5, -4, "#ecdcc4")
                box(root, "backWall", 1.2, 2, 0.2, x, 3, -4, "#ecdcc4")
                box(root, "window", 1.2, 1, 0.08, x, 1.5, -4, dark ? "#273957" : "#b9e3f5")
            }
            stable(root, farmType: nil)
        } else {
            pasture(root)
        }
        if barn == dark {
            for (index, id) in meadow.horseIDs.enumerated() {
                guard meadow.horseNames.indices.contains(index), !unavailableHorseIDs.contains(id) else { continue }
                let horse = SceneBuilder.meadowHorse(name: meadow.horseNames[index], id: id)
                horse.scale = SCNVector3(3, 3, 3)
                horse.position = SCNVector3(Float(index - 1) * 3, 0, barn ? -2.7 : -0.5 + Float(index % 2))
                root.addChildNode(horse)
            }
        }
        let camera = SCNCamera()
        camera.usesOrthographicProjection = true
        camera.orthographicScale = 7
        camera.zFar = 100
        let node = SCNNode()
        node.name = "mapCamera"
        node.camera = camera
        node.position = SCNVector3(10, 11, 16)
        node.look(at: SCNVector3(0, 0.6, 0))
        root.addChildNode(node)
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        Palette.apply(style: style, weather: barn ? .sunny : snapshot.season.weather, to: scene)
        return scene
    }

    func build() -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        guard let building = snapshot.buildings.first(where: { $0.id == id }) else { return scene }
        let outside = building.type == .farmPlants || (building.type == .farmAnimals && !barn)
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        let wallFinish = Self.wallFinish(for: building.type)
        let interiorHeight: Float = 4
        let backColor = wallFinish == nil ? "#ecdcc4" : building.appearance.wallColorHex
        let sideColor = wallFinish == nil ? "#decbb1" : building.appearance.wallColorHex
        box(root, "floor", 12, 0.3, 8, 0, -0.15, 0, outside ? "#9fc886" : (building.type == .chickenCoop ? "#dfc384" : "#c69b75"))
        if !outside {
            for (x, width): (Float, CGFloat) in [(-5.3, 1.4), (-2, 2.8), (2, 2.8), (5.3, 1.4)] {
                let wall = box(root, "backWall", width, CGFloat(interiorHeight), 0.2,
                               x, interiorHeight / 2, -4, backColor)
                if let wallFinish {
                    Self.finishWall(wall, width: width, height: CGFloat(interiorHeight),
                                    along: x, bottom: 0, side: false, finish: wallFinish, color: backColor)
                }
            }
            let wall = box(root, "sideWall", 0.2, CGFloat(interiorHeight), 8,
                           -6, interiorHeight / 2, 0, sideColor)
            if let wallFinish {
                Self.finishWall(wall, width: 8, height: CGFloat(interiorHeight),
                                along: 0, bottom: 0, side: true, finish: wallFinish, color: sideColor)
            }
            for x: Float in [-4, 0, 4] {
                let lower = box(root, "backWall", 1.2, 1, 0.2, x, 0.5, -4, backColor)
                let upper = box(root, "backWall", 1.2, CGFloat(interiorHeight - 2), 0.2,
                                x, interiorHeight - 1, -4, backColor)
                if let wallFinish {
                    Self.finishWall(lower, width: 1.2, height: 1, along: x, bottom: 0, side: false, finish: wallFinish, color: backColor)
                    Self.finishWall(upper, width: 1.2, height: CGFloat(interiorHeight - 2),
                                    along: x, bottom: 2, side: false, finish: wallFinish, color: backColor)
                }
                box(root, "window", 1.2, 1, 0.08, x, 1.5, -4,
                    dark ? "#273957" : "#b9e3f5")
                let lamp = box(root, "lamp", 0.45, 0.16, 0.45, x, interiorHeight - 0.35, -1.5, dark ? "#ffdc86" : "#eee1c5")
                if dark {
                    lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722")
                    let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 350
                    let node = SCNNode(); node.name = "nightLight"; node.light = light
                    node.position = SCNVector3(x, interiorHeight - 0.6, -1.5); root.addChildNode(node)
                }
            }
        }
        switch building.type {
        case .woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice: office(root, type: building.type)
        case .woodWorker, .stoneMasonry, .forge: workshop(root, type: building.type)
        case .restaurant: restaurant(root, level: building.level, floor: floorIndex)
        case .chickenCoop: chickenCoop(root)
        case .farmPlants: field(root, farmType: building.farmType)
        case .farmAnimals:
            barn ? stable(root, farmType: building.farmType) : pasture(root)
            if let farmType = building.farmType, barn == dark {
                for (index, x): (Int, Float) in [-3.0, 0.0, 3.0].enumerated() {
                    let animal = FarmVisuals.animal(farmType, scale: 0.9)
                    animal.name = "farmAnimal:\(farmType.rawValue):\(index)"
                    animal.position = SCNVector3(x, 0, barn ? -2.7 : -0.5 + Float(index % 2))
                    root.addChildNode(animal)
                }
            }
        default: break
        }
        for item in snapshot.scavengerHunt?.searchItems ?? []
            where !item.isCollected && item.buildingID == id && item.floor == floorIndex {
            guard let position = item.position else { continue }
            let marker = ScavengerSearchPresentationCatalog.marker(for: item)
            marker.position = SCNVector3(Float(position.x), 0, Float(position.y))
            root.addChildNode(marker)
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
        if building.type == .chickenCoop, snapshot.schemaVersion >= 11,
           let coop = snapshot.coops.first(where: { $0.buildingID == id }) {
            // The map list omits birds that are inside; the coop roster retains them.
            let outsideIDs = Set(snapshot.animals.compactMap { $0.position == nil ? nil : $0.id })
            let birds = coop.animals.filter {
                guard let id = $0.id, id != 0 else { return false }
                return !outsideIDs.contains(id)
            }
            let nestingHens = birds.filter {
                ($0.isBroody || $0.isLaying == true) && !$0.isChick && !$0.isRooster
            }
            let perchingAdults = birds.filter { !$0.isChick && !$0.isBroody && $0.isLaying != true }
            var perchIndex = 0, chickIndex = 0, floorIndex = 0
            func nestSlot(for bird: CoopAnimalView) -> Int {
                if let assigned = bird.nestBox, (0..<4).contains(assigned) { return assigned }
                return (nestingHens.firstIndex { $0.id == bird.id } ?? 0) % 4
            }
            func nestOffset(for bird: CoopAnimalView) -> Float {
                let sameNest = nestingHens.filter { nestSlot(for: $0) == nestSlot(for: bird) }
                    .sorted { ($0.id ?? 0) < ($1.id ?? 0) }
                let occupant = sameNest.firstIndex { $0.id == bird.id } ?? 0
                return Float(occupant % 3 - 1) * 0.22
            }
            for bird in birds {
                let position: SCNVector3
                let sitting: Bool
                var trough: CoopTrough?
                if (bird.isBroody || bird.isLaying == true) && !bird.isChick && !bird.isRooster {
                    let nest = nestSlot(for: bird)
                    position = SCNVector3(-4.25 + Float(nest) * 1.65 + nestOffset(for: bird),
                                          0.43, -3.0)
                    sitting = true
                } else if bird.isChick {
                    // Names need not be unique, so only place a chick by a broody
                    // mother when the snapshot identifies her unambiguously.
                    let mothers = coop.animals.filter { !$0.isChick && !$0.isRooster && $0.name == bird.motherName }
                    if mothers.count == 1, let motherID = mothers[0].id,
                       nestingHens.contains(where: { $0.id == motherID }),
                       mothers[0].isBroody || (!dark && mothers[0].isLaying == true) {
                        position = SCNVector3(-4.25 + Float(nestSlot(for: mothers[0])) * 1.65 +
                                              nestOffset(for: mothers[0]) + Float(chickIndex % 3 - 1) * 0.36,
                                              0, -2.0 + Float(chickIndex / 3) * 0.38)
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
                    // This is only a cosmetic pose; D-510 defines no fixed
                    // simulation duration for feeding intervals or transitions.
                    if floorIndex % 3 != 2 && floorIndex / 3 < 3 {
                        let troughX: Float = floorIndex.isMultiple(of: 2) ? -2 : 2
                        let slot = (floorIndex / 3) % 3
                        position = SCNVector3(troughX + Float(slot - 1) * 0.45, 0, 2.15)
                        trough = floorIndex.isMultiple(of: 2) ? .feed : .water
                    } else {
                        position = SCNVector3(-3.5 + Float((floorIndex / 3) % 7) * 1.1, 0, 0.35 + Float(floorIndex / 21) * 0.65)
                    }
                    floorIndex += 1
                    sitting = false
                }
                birdFigure(root, bird: bird, position: position, sitting: sitting, trough: trough)
            }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 7; camera.zFar = 100
        let node = SCNNode(); node.name = "mapCamera"; node.camera = camera
        node.position = SCNVector3(10, 11, 16); node.look(at: SCNVector3(0, 0.6, 0)); root.addChildNode(node)
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        Palette.apply(style: style, weather: outside ? snapshot.season.weather : .sunny, to: scene)
        return scene
    }

    typealias WallFinish = Palette.WallFinish

    static func wallFinish(for type: BuildingType) -> WallFinish? {
        Palette.wallFinish(for: type)
    }

    /// Add the finish to each existing solid wall segment, not over window openings.
    /// The seams are tinted from the chosen wall colour and share the wall's transform.
    static func finishWall(_ wall: SCNNode, width: CGFloat, height: CGFloat,
                           along: Float, bottom: Float, side: Bool,
                           finish: WallFinish, color: String, inward: CGFloat = 1) {
        let base = Palette.color(color)
        let seamColor = base.blended(withFraction: finish == .iron ? 0.42 : 0.28,
                                     of: Palette.color("#302820")) ?? base
        let spacing: CGFloat = finish == .wood ? 0.4 : (finish == .brick ? 0.4 : 1.0)
        let left = CGFloat(along) - width / 2
        let right = CGFloat(along) + width / 2
        let low = CGFloat(bottom)
        let high = low + height

        func seam(_ horizontal: CGFloat, _ vertical: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            let geometry = SCNBox(width: side ? 0.018 : w, height: h,
                                  length: side ? w : 0.018, chamferRadius: 0)
            geometry.firstMaterial?.diffuse.contents = seamColor
            let node = SCNNode(geometry: geometry)
            node.name = finish == .wood ? "woodPlankSeam" : (finish == .brick ? "brickMortar" : "ironPlateSeam")
            let offset = horizontal - CGFloat(along)
            node.position = side
                ? SCNVector3(0.11 * inward, vertical - low - height / 2, offset)
                : SCNVector3(offset, vertical - low - height / 2, 0.11 * inward)
            wall.addChildNode(node)
        }

        let firstRow = Int(floor(low / spacing))
        let lastRow = Int(ceil(high / spacing))
        for row in firstRow...lastRow {
            let y = CGFloat(row) * spacing
            if y > low + 0.025 && y < high - 0.025 {
                seam(CGFloat(along), y, width, finish == .brick ? 0.035 : 0.025)
            }
            guard finish != .wood else { continue }
            let rowBottom = max(low, y)
            let rowTop = min(high, y + spacing)
            guard rowTop - rowBottom > 0.08 else { continue }
            let jointSpacing: CGFloat = finish == .brick ? 0.8 : 1.5
            let offset: CGFloat = finish == .brick && !row.isMultiple(of: 2) ? jointSpacing / 2 : 0
            let firstJoint = Int(floor((left - offset) / jointSpacing))
            let lastJoint = Int(ceil((right - offset) / jointSpacing))
            for joint in firstJoint...lastJoint {
                let x = CGFloat(joint) * jointSpacing + offset
                if x > left + 0.025 && x < right - 0.025 {
                    seam(x, (rowBottom + rowTop) / 2, 0.025, rowTop - rowBottom)
                }
            }
        }
    }

    private func exitDoor(_ root: SCNNode) {
        let door = SCNNode(); door.name = "select:exit"
        door.position = SCNVector3(0, 0, 4); root.addChildNode(door)
        box(door, "doorPanel", 1.15, 2, 0.16, 0, 1, 0, "#a8754d")
        for x: Float in [-0.62, 0.62] {
            box(door, "doorFrame", 0.12, 2.05, 0.22, x, 1.02, 0, "#80583d")
        }
        box(door, "doorFrame", 1.35, 0.12, 0.22, 0, 2.02, 0, "#80583d")
        box(door, "doorWindow", 0.7, 0.6, 0.04, 0, 1.4, 0.1, "#c8e8ed")
        box(door, "doorHandle", 0.1, 0.1, 0.1, 0.4, 0.85, 0.14, "#f4d79a")
        DoorSign.add(to: door, destination: .exit, height: 2.32)
    }

    private func restaurant(_ root: SCNNode, level: Int, floor: Int) {
        if floor > 0 {
            box(root, "restaurantUpperFloorSurface", 11.8, 0.08, 7.8, 0, -0.04, 0, "#cdbb9b")
            restaurantTable(root, x: 0, z: 0)
            if level >= 20 { addRestaurantStaircase(root, targetFloor: 0, up: false) }
            return
        }

        // A walk-through opening separates the kitchen from the dining area.
        // The translucent partition keeps it visible in the overview popup.
        box(root, "restaurantKitchenFloor", 11.6, 0.025, 3.1, 0, 0.015, -2.35, "#d8d1c4")
        for (x, width): (Float, CGFloat) in [(-4.8, 2.4), (2, 8)] {
            let wall = box(root, "restaurantKitchenPartition", width, 2.4, 0.12,
                           x, 1.2, -0.8, "#e4d7c4")
            wall.geometry?.firstMaterial?.transparency = 0.35
        }
        CastleInteriorBuilder(snapshot: snapshot, style: style, room: .kitchen,
                              showsIllustrativeStaff: false)
            .addIllustrativeRestaurantKitchen(to: root)

        // Keep the central entrance and the opening at x = -2.8 clear.
        // These are furnishings only; no guests are assigned to a table.
        if level >= 1 { restaurantTable(root, x: 4.6) }
        if level >= 5 { restaurantTable(root, x: -4.6) }
        if level >= 10 {
            let terrace = SCNNode()
            terrace.name = "restaurantTerrace"
            terrace.position = SCNVector3(0, 0, 6.7)
            root.addChildNode(terrace)
            box(terrace, "restaurantTerraceFloor", 10.8, 0.08, 3.8, 0, 0, 0, "#cdbb9b")
            for (x, z, width, depth): (Float, Float, CGFloat, CGFloat) in [
                (0, -1.85, 10.8, 0.1), (-5.35, 0, 0.1, 3.8), (5.35, 0, 0.1, 3.8),
            ] {
                box(terrace, "restaurantTerraceRail", width, 0.35, depth,
                    x, 0.2, z, "#8a684d")
            }
            restaurantTable(terrace, x: -2.7, z: 0.3)
            if level >= 15 { restaurantTable(terrace, x: 2.7, z: 0.3) }
        }
        if level >= 20 {
            addRestaurantStaircase(root, targetFloor: 1, up: true)
        }
    }

    private func addRestaurantStaircase(_ root: SCNNode, targetFloor: Int, up: Bool) {
        let group = SCNNode()
        group.name = "select:floor:\(targetFloor)"
        group.position = SCNVector3(5.1, 0, up ? 2.45 : 3.42)
        root.addChildNode(group)
        let clickTarget = SCNNode(geometry: SCNPlane(width: 1.35, height: 1.8))
        clickTarget.name = "select:floor:\(targetFloor)"
        clickTarget.position = SCNVector3(0, 0.9, -0.25)
        clickTarget.geometry?.firstMaterial?.diffuse.contents = NSColor.clear
        clickTarget.geometry?.firstMaterial?.transparency = 0.001
        clickTarget.geometry?.firstMaterial?.isDoubleSided = true
        group.addChildNode(clickTarget)
        box(group, "stairWell", 1.65, 0.05, 2.15, 0, 0.03, 0, "#b89468")
        for index in 0..<5 {
            let height = CGFloat(up ? index + 1 : 5 - index) * 0.12
            box(group, "stair", 1.35, height, 0.38, 0,
                Float(height / 2) + 0.05, up ? 0.78 - Float(index) * 0.32 : -0.78 + Float(index) * 0.32,
                "#8a684d")
        }
        for side: Float in [-0.72, 0.72] {
            box(group, "stairPost", 0.08, 0.78, 0.08, side, 0.39, 0, "#76543d")
        }
    }

    private func restaurantTable(_ root: SCNNode, x: Float, z: Float = 1.55) {
        let table = SCNNode()
        table.name = "restaurantDiningTable"
        table.position = SCNVector3(x, 0, z)
        root.addChildNode(table)
        box(table, "restaurantTabletop", 1.7, 0.16, 0.95, 0, 0.8, 0, "#a97952")
        box(table, "restaurantTableRunner", 0.4, 0.02, 0.9, 0, 0.89, 0, "#f2ddc7")
        for dx: Float in [-0.68, 0.68] {
            for dz: Float in [-0.32, 0.32] {
                box(table, "restaurantTableLeg", 0.12, 0.72, 0.12, dx, 0.36, dz, "#80583d")
            }
        }
        for dx: Float in [-0.55, 0, 0.55] {
            for side: Float in [-1, 1] {
                let z = side * 0.95
                cylinder(table, "restaurantPlaceSetting", 0.13, 0.025,
                         dx, 0.895, side * 0.28, "#fff9ed")
                box(table, "restaurantChairSeat", 0.43, 0.1, 0.43, dx, 0.44, z, "#c8a879")
                box(table, "restaurantChairBack", 0.43, 0.48, 0.08, dx, 0.72,
                    z + side * 0.19, "#a97952")
                for legX: Float in [-0.16, 0.16] {
                    for legZ: Float in [-0.16, 0.16] {
                        box(table, "restaurantChairLeg", 0.07, 0.4, 0.07,
                            dx + legX, 0.2, z + legZ, "#80583d")
                    }
                }
            }
        }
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
            woodcuttingProps(root)
        case .ironGathererOffice:
            for i in 0..<4 {
                let ore = SCNNode(geometry: SCNSphere(radius: 0.34))
                ore.name = "ironOre"; ore.scale = SCNVector3(1.2, 0.7, 0.8)
                ore.position = SCNVector3(2 + Float(i % 2) * 0.65, 0.25 + Float(i / 2) * 0.3, 1.5)
                ore.geometry?.firstMaterial?.diffuse.contents = Palette.color(i.isMultiple(of: 2) ? "#737e8e" : "#9faabd")
                root.addChildNode(ore)
            }
            officePickaxe(root, x: 4, color: "#8799a6")
            miningHelmets(root)
            miningToolRack(root)
            ironFurnace(root)
        case .stoneGathererOffice:
            stoneMineCart(root, x: 2.05, z: 1.35)
            stoneMineCart(root, x: 4.25, z: 1.85)
            officePickaxe(root, x: 4, color: "#84929b")
            stoneworkingTools(root)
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
            mountedDeerHead(root)
            huntingCageTrap(root, x: 3.7, z: 1.5)
            huntingCageTrap(root, x: 5.1, z: 1.9)
            huntingWeapons(root)
        default: break
        }
    }
    private func woodcuttingProps(_ root: SCNNode) {
        // A compact sawhorse and a partly cut log make this read as a wood
        // gatherer's store, rather than a second general-purpose workbench.
        for x: Float in [0.65, 1.75] {
            let frontLeg = box(root, "sawhorseLeg", 0.12, 0.9, 0.12, x, 0.48, 1.8, "#80583d")
            frontLeg.eulerAngles.z = x < 1 ? -0.32 : 0.32
            let backLeg = box(root, "sawhorseLeg", 0.12, 0.9, 0.12, x, 0.48, 2.35, "#80583d")
            backLeg.eulerAngles.z = x < 1 ? 0.32 : -0.32
        }
        box(root, "sawhorseCrossbar", 1.45, 0.16, 0.16, 1.2, 0.82, 2.08, "#a57950")
        let cutLog = cylinder(root, "partlyCutTimber", 0.25, 1.5, 1.2, 1.05, 2.08, "#b48250")
        cutLog.eulerAngles.z = .pi / 2
        for x: Float in [0.46, 1.96] {
            cylinder(root, "timberEndGrain", 0.19, 0.025, x, 1.05, 2.08, "#dfbd86")
        }
        let choppingBlock = cylinder(root, "choppingBlock", 0.46, 0.62, -4.25, 0.31, 1.35, "#9a6b45")
        choppingBlock.geometry?.firstMaterial?.diffuse.contents = Palette.color("#9a6b45")
        cylinder(root, "blockEndGrain", 0.4, 0.025, -4.25, 0.63, 1.35, "#d0a578")
        let wedge = box(root, "woodSplittingWedge", 0.14, 0.48, 0.18, -4.25, 0.92, 1.35, "#9aa7ad")
        wedge.eulerAngles.z = 0.25
        for i in 0..<3 {
            let billet = cylinder(root, "splitFirewood", 0.13, 0.72, -3.05 + Float(i) * 0.3, 0.14, 2.35, "#bb8b59")
            billet.eulerAngles.z = .pi / 2
        }
        box(root, "measuringStick", 0.1, 1.25, 0.08, -5.72, 1.75, 0.8, "#c8a572")
        for i in 0..<5 {
            box(root, "measuringMark", 0.22, 0.035, 0.025, -5.65, 1.28 + Float(i) * 0.2, 0.86, "#70513a")
        }
    }

    private func miningHelmets(_ root: SCNNode) {
        miningHelmet(root, x: 4.45, y: 0.84, z: 0.02)
        miningHelmet(root, x: 3.35, y: 0.02, z: 0.65)
        miningHelmet(root, x: 4.45, y: 0.02, z: 1.05)
    }

    private func miningHelmet(_ root: SCNNode, x: Float, y: Float, z: Float) {
        box(root, "hardHatBrim", 0.76, 0.09, 0.58, x, y, z, "#d9a83e")
        let shell = SCNNode(geometry: SCNSphere(radius: 0.31))
        shell.name = "hardHatShell"
        shell.scale = SCNVector3(1.15, 0.72, 0.94)
        shell.position = SCNVector3(x, y + 0.15, z)
        shell.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c64c")
        root.addChildNode(shell)
        box(root, "helmetLamp", 0.2, 0.14, 0.09, x, y + 0.2, z + 0.28, "#e5e9e9")
        let glow = box(root, "helmetLampLens", 0.11, 0.09, 0.035, x, y + 0.2, z + 0.34, "#fff0a0")
        glow.geometry?.firstMaterial?.emission.contents = Palette.color("#8a7135")
    }

    private func miningToolRack(_ root: SCNNode) {
        box(root, "miningRack", 0.12, 1.4, 2.1, -5.82, 1.8, -1.65, "#8c6748")
        for z: Float in [-2.25, -1.65, -1.05] {
            let handle = box(root, "miningToolHandle", 0.1, 0.95, 0.1, -5.68, 1.55, z, "#9a6b42")
            handle.eulerAngles.z = -0.18
            box(root, "miningToolHead", 0.1, 0.18, 0.52, -5.62, 2.08, z, "#8b969d")
        }
        box(root, "oreSampleShelf", 1.35, 0.12, 0.5, 4.6, 1.2, -1.45, "#98704c")
        for i in 0..<3 {
            let sample = SCNNode(geometry: SCNSphere(radius: 0.17))
            sample.name = "oreSample"
            sample.scale = SCNVector3(1.1, 0.75, 0.85)
            sample.position = SCNVector3(4.15 + Float(i) * 0.42, 1.38, -1.42)
            sample.geometry?.firstMaterial?.diffuse.contents = Palette.color(i.isMultiple(of: 2) ? "#77828e" : "#9faabd")
            root.addChildNode(sample)
        }
    }

    private func ironFurnace(_ root: SCNNode) {
        box(root, "oreFurnaceBody", 1.55, 1.55, 1.2, 4.55, 0.78, -2.35, "#645c57")
        box(root, "oreFurnaceFoot", 1.8, 0.18, 1.35, 4.55, 0.09, -2.35, "#4e4946")
        box(root, "oreFurnaceMouth", 0.88, 0.78, 0.08, 4.55, 0.55, -1.72, "#302d2d")
        box(root, "furnaceLintel", 1.02, 0.13, 0.16, 4.55, 1.0, -1.67, "#84766d")
        for x: Float in [4.1, 5.0] {
            box(root, "furnaceSideStone", 0.18, 0.9, 0.22, x, 0.52, -1.68, "#8c8178")
        }
        for x: Float in [4.3, 4.55, 4.8] {
            let ember = box(root, "furnaceGlow", 0.19, 0.26, 0.07, x, 0.34, -1.62, "#ff8a37")
            ember.geometry?.firstMaterial?.emission.contents = Palette.color("#c64c16")
        }
        box(root, "furnaceChimney", 0.72, 1.25, 0.72, 4.55, 2.12, -2.55, "#514b48")
        box(root, "furnaceChimneyCap", 0.98, 0.16, 0.96, 4.55, 2.82, -2.55, "#403b38")
        let light = SCNLight()
        light.type = .omni
        light.color = Palette.color("#ff9a4f")
        light.intensity = 260
        let glowNode = SCNNode()
        glowNode.name = "furnaceGlowLight"
        glowNode.light = light
        glowNode.position = SCNVector3(4.55, 0.75, -1.2)
        root.addChildNode(glowNode)
    }

    private func stoneMineCart(_ root: SCNNode, x: Float, z: Float) {
        box(root, "mineCartBase", 1.35, 0.16, 0.92, x, 0.55, z, "#80583d")
        box(root, "mineCartFront", 1.35, 0.5, 0.12, x, 0.83, z + 0.4, "#a57950")
        box(root, "mineCartBack", 1.35, 0.5, 0.12, x, 0.83, z - 0.4, "#8e6748")
        for sideX: Float in [x - 0.62, x + 0.62] {
            box(root, "mineCartSide", 0.12, 0.5, 0.82, sideX, 0.83, z, "#98704c")
            for slatY: Float in [0.7, 0.9, 1.1] {
                box(root, "mineCartSlat", 0.04, 0.045, 0.74, sideX + (sideX < x ? -0.07 : 0.07), slatY, z, "#c39a6b")
            }
        }
        for wheelX: Float in [x - 0.58, x + 0.58] {
            for wheelZ: Float in [z - 0.34, z + 0.34] {
                let wheel = cylinder(root, "mineCartWheel", 0.24, 0.13, wheelX, 0.28, wheelZ, "#51473e")
                wheel.eulerAngles.z = .pi / 2
                let hub = cylinder(root, "mineCartHub", 0.08, 0.15, wheelX + (wheelX < x ? -0.01 : 0.01), 0.28, wheelZ, "#b39a79")
                hub.eulerAngles.z = .pi / 2
            }
        }
        for i in 0..<6 {
            let stone = SCNNode(geometry: SCNSphere(radius: 0.27))
            stone.name = "cartStone"
            stone.scale = SCNVector3(1.15, 0.75, 0.95)
            stone.position = SCNVector3(x - 0.42 + Float(i % 3) * 0.38, 0.98 + Float(i / 3) * 0.2, z - 0.22 + Float((i % 2)) * 0.3)
            stone.geometry?.firstMaterial?.diffuse.contents = Palette.color(i.isMultiple(of: 2) ? "#b7b3aa" : "#d1c9ba")
            root.addChildNode(stone)
        }
        for railX: Float in [x - 0.76, x + 0.76] {
            let handle = box(root, "mineCartHandle", 0.09, 0.12, 1.15, railX, 0.54, z + 0.9, "#80583d")
            handle.eulerAngles.x = 0.12
        }
    }

    private func stoneworkingTools(_ root: SCNNode) {
        box(root, "stoneToolBoard", 1.75, 1.2, 0.1, -0.25, 2.0, -3.76, "#a57b55")
        for i in 0..<3 {
            let chisel = box(root, "masonryChisel", 0.1, 0.95, 0.12, -0.8 + Float(i) * 0.5, 1.95, -3.62, "#89949a")
            chisel.eulerAngles.z = (CGFloat(i) - 1) * 0.12
            box(root, "chiselGrip", 0.14, 0.25, 0.16, -0.8 + Float(i) * 0.5, 2.3, -3.6, "#a8794e")
        }
        let malletHandle = box(root, "stoneMalletHandle", 0.12, 0.85, 0.12, 0.9, 1.9, -3.62, "#8a6040")
        malletHandle.eulerAngles.z = -0.12
        box(root, "stoneMalletHead", 0.62, 0.24, 0.28, 0.95, 2.28, -3.62, "#8e8176")
        box(root, "stoneSampleBlock", 0.78, 0.5, 0.62, -0.15, 0.28, 1.35, "#bcb7aa")
        box(root, "stoneSampleCut", 0.38, 0.07, 0.66, -0.15, 0.55, 1.35, "#d1c9ba")
    }

    private func mountedDeerHead(_ root: SCNNode) {
        box(root, "trophyMount", 1.75, 0.12, 0.16, 0.05, 2.0, -3.78, "#79563d")
        let head = SCNNode(geometry: SCNSphere(radius: 0.42))
        head.name = "mountedDeerHead"
        head.scale = SCNVector3(0.9, 1.15, 0.72)
        head.position = SCNVector3(0.05, 2.52, -3.56)
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#a87950")
        root.addChildNode(head)
        let muzzle = SCNNode(geometry: SCNSphere(radius: 0.2))
        muzzle.name = "deerMuzzle"
        muzzle.scale = SCNVector3(0.9, 0.7, 0.72)
        muzzle.position = SCNVector3(0.05, 2.28, -3.27)
        muzzle.geometry?.firstMaterial?.diffuse.contents = Palette.color("#d3b38d")
        root.addChildNode(muzzle)
        for side: Float in [-1, 1] {
            let ear = box(root, "deerEar", 0.22, 0.42, 0.13, 0.05 + side * 0.38, 2.75, -3.56, "#b98c65")
            ear.eulerAngles.z = CGFloat(side) * 0.48
            let antlerStem = box(root, "deerAntler", 0.1, 0.85, 0.1, 0.05 + side * 0.34, 3.13, -3.6, "#e1c99f")
            antlerStem.eulerAngles.z = CGFloat(side) * -0.2
            for tine: Int in 0..<3 {
                let branch = box(root, "deerAntlerTine", 0.08, 0.36, 0.08,
                                 0.05 + side * (0.25 + Float(tine) * 0.11), 3.0 + Float(tine) * 0.25, -3.6, "#e1c99f")
                branch.eulerAngles.z = CGFloat(side) * (0.55 - CGFloat(tine) * 0.13)
            }
        }
        let nose = box(root, "deerNose", 0.13, 0.1, 0.08, 0.05, 2.22, -3.18, "#5f4438")
        nose.eulerAngles.z = .pi / 2
    }

    private func huntingCageTrap(_ root: SCNNode, x: Float, z: Float) {
        let metal = "#69757b"
        box(root, "cageTrapBase", 1.15, 0.1, 0.82, x, 0.14, z, "#8b6948")
        box(root, "cageTrapTop", 1.15, 0.08, 0.82, x, 0.94, z, metal)
        for sideX: Float in [x - 0.56, x + 0.56] {
            for sideZ: Float in [z - 0.39, z + 0.39] {
                box(root, "cageTrapCorner", 0.07, 0.78, 0.07, sideX, 0.54, sideZ, metal)
            }
        }
        for i in 0..<5 {
            let barX = x - 0.42 + Float(i) * 0.21
            box(root, "cageTrapBar", 0.04, 0.72, 0.04, barX, 0.54, z + 0.39, "#89959a")
            box(root, "cageTrapBar", 0.04, 0.72, 0.04, barX, 0.54, z - 0.39, "#89959a")
        }
        for i in 0..<3 {
            let barZ = z - 0.24 + Float(i) * 0.24
            box(root, "cageTrapSideBar", 0.04, 0.72, 0.04, x - 0.56, 0.54, barZ, "#89959a")
            box(root, "cageTrapSideBar", 0.04, 0.72, 0.04, x + 0.56, 0.54, barZ, "#89959a")
        }
        box(root, "cageTrapTriggerPlate", 0.32, 0.06, 0.28, x, 0.25, z, "#c7a773")
        box(root, "cageTrapDoor", 0.09, 0.7, 0.12, x - 0.5, 0.55, z + 0.02, "#6b777d")
        let latch = cylinder(root, "cageTrapLatch", 0.06, 0.48, x - 0.37, 1.03, z, "#c1c5c4")
        latch.eulerAngles.z = .pi / 2
    }

    private func huntingWeapons(_ root: SCNNode) {
        for index in 0..<2 {
            let x = 2.9 + Float(index) * 0.42
            let shaft = box(root, "huntingSpearShaft", 0.09, 1.65, 0.09, x, 0.95, -2.85, "#8f6239")
            shaft.eulerAngles.z = index == 0 ? -0.16 : 0.16
            let point = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 0.16, height: 0.42))
            point.name = "huntingSpearPoint"
            point.position = SCNVector3(x, 1.98, -2.85)
            point.geometry?.firstMaterial?.diffuse.contents = Palette.color("#aeb8bd")
            root.addChildNode(point)
        }
        box(root, "huntingKnifeRack", 0.9, 0.12, 0.12, 4.65, 1.42, -3.72, "#79563d")
        for x: Float in [4.38, 4.82] {
            let blade = box(root, "huntingKnifeBlade", 0.12, 0.62, 0.08, x, 1.78, -3.65, "#bdc5c7")
            blade.eulerAngles.z = 0.12
            box(root, "huntingKnifeGrip", 0.14, 0.22, 0.12, x, 1.35, -3.65, "#77513a")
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
        WalkStorageChest.add(to: root, name: "select:coopStorage:chest",
                             position: SCNVector3(-5.35, 0, 2.8), rotation: .pi / 2)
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
            let outsideIDs = Set(snapshot.animals.compactMap { $0.position == nil ? nil : $0.id })
            let nestingHens = coop.animals.filter {
                guard let birdID = $0.id, birdID != 0, !outsideIDs.contains(birdID) else { return false }
                return ($0.isBroody || $0.isLaying == true) && !$0.isChick && !$0.isRooster
            }
            func nestSlot(for bird: CoopAnimalView) -> Int {
                if let assigned = bird.nestBox, (0..<4).contains(assigned) { return assigned }
                return (nestingHens.firstIndex { $0.id == bird.id } ?? 0) % 4
            }
            var displayedIncubating = 0
            for hen in nestingHens.filter(\.isBroody).sorted(by: { ($0.id ?? 0) < ($1.id ?? 0) }) {
                let eggCount = min(max(0, hen.broodyEggCount ?? 0), 12 - displayedIncubating)
                for i in 0..<eggCount {
                    let egg = SCNNode(geometry: SCNSphere(radius: 0.1))
                    egg.name = "incubatingEgg"; egg.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff4d8")
                    egg.scale = SCNVector3(0.8, 1.1, 0.8)
                    let nest = nestSlot(for: hen)
                    egg.position = SCNVector3(-4.48 + Float(nest) * 1.65 + Float(i % 3 - 1) * 0.12,
                                               0.45, -2.9)
                    root.addChildNode(egg)
                }
                displayedIncubating += eggCount
                if displayedIncubating >= 12 { break }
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
        for x: Float in [-5.7, -4.3] {
            box(root, "fieldShed", 0.1, 2.5, 1.1, x, 1.25, -3.1, "#b6855e")
        }
        box(root, "fieldShed", 1.5, 2.5, 0.1, -5, 1.25, -3.65, "#b6855e")
        for x: Float in [-5.5375, -4.4625] {
            box(root, "fieldShed", 0.425, 2.5, 0.08, x, 1.25, -2.55, "#b6855e")
        }
        box(root, "fieldShed", 0.65, 0.5, 0.08, -5, 2.25, -2.55, "#b6855e")
        box(root, "fieldShedRoof", 1.7, 0.2, 1.3, -5, 2.58, -3.1, "#895241")
        let door = box(root, "select:exit", 0.65, 2, 0.1, -5, 1, -2.52, "#765039")
        box(door, "doorHandle", 0.09, 0.09, 0.09, 0.2, 0, 0.08, "#f4d79a")
        DoorSign.add(to: door, destination: .exit, height: 1.27, z: 0.08)
    }
    private func pasture(_ root: SCNNode) {
        // The barn facade closes the rear edge between x=2 and x=5.
        // Keep its door unobstructed rather than drawing a rail through it.
        for z: Float in [-3.3, 3.3] {
            let spans: [(Float, CGFloat)] = z < 0 ? [(-1.75, 7.5), (5.25, 0.5)] : [(0, 11)]
            for (center, width) in spans {
                for y: Float in [0.42, 0.86] {
                    box(root, "pastureFenceRail", width, 0.12, 0.12, center, y, z, "#b38c5d")
                }
            }
        }
        for x: Float in [-5.5, 5.5] {
            for y: Float in [0.42, 0.86] {
                box(root, "pastureFenceRail", 0.12, 0.12, 6.6, x, y, 0, "#b38c5d")
            }
            for z: Float in [-3.3, -1.65, 0, 1.65, 3.3] {
                box(root, "pastureFencePost", 0.16, 1.15, 0.16, x, 0.575, z, "#9d784f")
            }
        }
        for x: Float in [-3.5, -1.5, 0.5, 2, 5] {
            box(root, "pastureFencePost", 0.16, 1.15, 0.16, x, 0.575, -3.3, "#9d784f")
        }
        for x: Float in [2, 5] {
            for y: Float in [0.42, 0.86] {
                box(root, "pastureFenceRail", 0.12, 0.12, 0.3, x, y, -3.15, "#b38c5d")
            }
        }
        for x: Float in [-3.5, -1.5, 0.5, 2.5, 4.5] {
            box(root, "pastureFencePost", 0.16, 1.15, 0.16, x, 0.575, 3.3, "#9d784f")
        }
        for x: Float in [2.525, 4.475] {
            box(root, "barnExterior", 1.05, 2.3, 1, x, 1.15, -3.5, "#b86f5c")
        }
        box(root, "barnDoorLintel", 0.9, 0.3, 1, 3.5, 2.15, -3.5, "#b86f5c")
        box(root, "barnRoof", 3.3, 0.25, 1.4, 3.5, 2.42, -3.5, "#814e3e")
        let door = box(root, "barnDoor", 0.9, 2, 0.12, 3.5, 1, -2.95, "#80583d")
        door.name = "select:barn:inside"
        box(door, "doorBrace", 0.75, 0.1, 0.05, 0, 0, 0.09, "#c6a37a")
        trough(root, name: "pastureFeedTrough", x: 1.4, z: 2.7, contents: "#d7ba6f")
        trough(root, name: "pastureWaterTrough", x: 3.6, z: 2.7, contents: "#87bfd1")
    }
    private func stable(_ root: SCNNode, farmType: FarmType?) {
        // Three individual stalls: the back wall and closed front gates join
        // the dividers, leaving the central aisle outside the pens.
        for x: Float in [-4.5, -1.5, 1.5, 4.5] {
            for z: Float in [-3.9, -1.3] {
                box(root, "stablePost", 0.17, 1.35, 0.17, x, 0.675, z, "#80583d")
            }
            for y: Float in [0.4, 0.9] {
                box(root, "stableDividerRail", 0.12, 0.12, 2.6, x, y, -2.6, "#b6946e")
            }
        }
        for x: Float in [-3, 0, 3] {
            for y: Float in [0.4, 0.9] {
                box(root, "stableGateRail", 2.85, 0.12, 0.12, x, y, -1.3, "#b6946e")
            }
            for offset: Float in [-0.95, -0.48, 0, 0.48, 0.95] {
                box(root, "stableGatePicket", 0.08, 0.7, 0.1, x + offset, 0.65, -1.3, "#c5a17a")
            }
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
        let door = box(root, "select:barn:outside", 1.2, 2, 0.2, 3.5, 1, 4, "#80583d")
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
    @discardableResult
    func figure(_ root: SCNNode, person: WorkerView, index: Int, farmer: Bool) -> SCNNode {
        let group = SCNNode(); group.name = "occupant:\(person.id)"; group.position = SCNVector3(Float(index % 8) * 0.7 - 2.5, 0, 1.5 + Float(index / 8) * 0.6); root.addChildNode(group)
        let scale = WorkerFigureAppearance.interiorAdultScale * WorkerFigureAppearance.childScale(for: person)
        group.scale = SCNVector3(scale, scale, scale)
        let clothing = WorkerFigureAppearance.clothingHex(for: person)
        let skin = WorkerFigureAppearance.skinHex(for: person)
        if farmer {
            for x: Float in [-0.13, 0.13] {
                box(group, "farmerLeg", 0.16, 0.35, 0.2, x, 0.18, 0, "#5d6951")
                box(group, "farmerBoot", 0.19, 0.12, 0.3, x, 0.06, 0.05, "#624633")
                box(group, "farmerArm", 0.14, 0.43, 0.17, x * 2.15, 0.6, 0, skin)
            }
            box(group, "farmerBody", 0.46, 0.48, 0.3, 0, 0.58, 0, clothing)
            box(group, "farmerApron", 0.3, 0.4, 0.04, 0, 0.52, 0.17, "#d0ae77")
            if person.fairSouvenir != .partyHat {
                cylinder(group, "strawHatBrim", 0.34, 0.06, 0, 1.16, 0, "#d7b76c")
                cylinder(group, "strawHatCrown", 0.2, 0.15, 0, 1.25, 0, "#e5cb85")
                box(group, "hatBand", 0.38, 0.045, 0.39, 0, 1.19, 0, "#866a43")
            }
        } else {
            box(group, "body", 0.4, 0.7, 0.3, 0, 0.35, 0, clothing)
            for x: Float in [-1, 1] {
                box(group, "arm", 0.14, 0.45, 0.16, x * 0.28, 0.48, 0, clothing)
                box(group, "hand", 0.13, 0.12, 0.14, x * 0.28, 0.19, 0, skin)
                box(group, "leg", 0.15, 0.29, 0.19, x * 0.11, 0.15, 0, "#665d70")
                box(group, "shoe", 0.17, 0.09, 0.26, x * 0.11, 0.05, 0.04, "#493d43")
            }
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color(skin)
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
        if !farmer {
            let hair = SCNNode(geometry: SCNSphere(radius: 0.22))
            hair.name = "hair"; hair.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.hairHex)
            hair.scale = SCNVector3(1, 0.4, 1)
            hair.position = SCNVector3(0, 1.08, -0.03); group.addChildNode(hair)
            for side: Float in [-1, 1] {
                let lock = SCNNode(geometry: SCNSphere(radius: 0.09))
                lock.name = "hairLock"
                lock.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.hairHex)
                lock.position = SCNVector3(side * 0.14, 1.0, -0.07)
                group.addChildNode(lock)
            }
        }
        for x: Float in [-0.08, 0.08] {
            box(group, "eye", 0.045, 0.05, 0.025, x, 0.93, 0.2, "#41352d")
        }
        box(group, "smile", 0.1, 0.025, 0.025, 0, 0.84, 0.216, "#ad7065")
        FairSouvenirScenery.add(to: group, kind: person.fairSouvenir, partyHatCenterY: 1.27)
        return group
    }
    private func birdFigure(_ root: SCNNode, bird: CoopAnimalView, position: SCNVector3, sitting: Bool, trough: CoopTrough?) {
        guard let id = bird.id else { return }
        let group = SCNNode(); group.name = "bird:\(id)"
        group.position = position
        let minute = VisualMovement.minute(snapshot)
        let phase = minute * 0.3 + Double(id % 31)
        let travelPhase = VisualMovement.phase(minute: minute, rate: 0.3, offset: Double(id % 31))
        let onFloor = !sitting && position.y == 0
        // Snapshot time, not wall time: pause freezes the pose and speed changes
        // take effect through the engine clock. These motions never alter state.
        let jumpPhase = (minute / VisualMovement.slowdown + Double(id % 29) * 3)
            .truncatingRemainder(dividingBy: 64)
        let jump = onFloor && trough == nil && jumpPhase < 14 ? sin(.pi * jumpPhase / 14) : 0
        if trough != nil {
            group.eulerAngles.y = .pi // face the trough behind the bird
        } else if onFloor {
            group.position.x += CGFloat(0.18 * sin(travelPhase * 0.7))
            group.position.z += CGFloat(0.18 * sin(travelPhase))
            group.eulerAngles.y = CGFloat(atan2(0.7 * cos(travelPhase * 0.7), cos(travelPhase)))
            group.position.y += CGFloat(jump * 0.38)
        }
        if bird.isChick { group.scale = SCNVector3(0.65, 0.65, 0.65) }
        root.addChildNode(group)
        let color = bird.isChick ? "#f8d85c" : (bird.isRooster ? "#c87853" : "#efe1be")
        let body = SCNNode(geometry: SCNSphere(radius: 0.36))
        body.name = "birdBody"; body.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        body.scale = SCNVector3(0.86, sitting ? 0.65 : 0.9, 1.15)
        body.position = SCNVector3(0, sitting ? 0.26 : 0.43, 0); group.addChildNode(body)
        let head = SCNNode(geometry: SCNSphere(radius: 0.2))
        head.name = "birdHead"
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        let headY: Float = sitting ? 0.49 : 0.69
        // Water birds dip and lift their heads, rather than pecking like
        // the birds at the feed trough. This is illustrative, not an activity
        // reported by the simulation; both poses follow snapshot time.
        let headMovement: Float
        if !onFloor {
            headMovement = 0
        } else if trough == .water {
            let wave = sin(phase * 1.8)
            headMovement = Float(0.2 * wave + 0.1 * max(0, wave))
        } else {
            headMovement = Float(max(0, sin(phase * 1.8)) * (trough == .feed ? 0.3 : 0.12))
        }
        head.position = SCNVector3(0, headY - headMovement, 0.32); group.addChildNode(head)
        box(group, "beak", 0.14, 0.1, 0.16, 0, headY - 0.04 - headMovement, 0.53, "#e9a43e")
        for x: Float in [-0.15, 0.15] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.035)); eye.name = "eye"
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#302a27")
            eye.position = SCNVector3(x, headY + 0.035 - headMovement, 0.44); group.addChildNode(eye)
            let wing = SCNNode(geometry: SCNSphere(radius: 0.19)); wing.name = "wing"
            wing.geometry?.firstMaterial?.diffuse.contents = Palette.color(bird.isChick ? "#f4cc58" : "#e4d3bc")
            wing.scale = SCNVector3(0.35, 0.8, 1.25)
            let flap = jump * (0.45 + 0.55 * abs(sin(phase * 3)))
            wing.position = SCNVector3(x * 1.9, (sitting ? 0.27 : 0.43) + Float(flap * 0.17), -0.05)
            wing.eulerAngles.z = CGFloat((x < 0 ? 1 : -1) * flap * 1.1)
            group.addChildNode(wing)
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
