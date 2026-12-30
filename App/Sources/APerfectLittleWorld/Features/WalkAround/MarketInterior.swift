import SwiftUI
import SceneKit
import GameCore

struct MarketInteriorPresentation {
    static func marketID(for selection: String, in snapshot: WorldSnapshot) -> ID? {
        let parts = selection.split(separator: ":")
        guard parts.count == 2, parts[0] == "building", let id = ID(parts[1]),
              snapshot.buildings.contains(where: { $0.id == id && $0.type == .market }) else { return nil }
        return id
    }
    static func market(for id: ID, in snapshot: WorldSnapshot) -> MarketView? {
        snapshot.markets.first { $0.buildingID == id }
    }
    static func presentSeller(_ sellerID: ID, at id: ID, in snapshot: WorldSnapshot) -> WorkerView? {
        guard let market = snapshot.buildings.first(where: { $0.id == id && $0.type == .market }) else { return nil }
        return snapshot.workers.first {
            $0.id == sellerID && !$0.isDead &&
                (($0.position == nil && $0.insideBuildingID == id) ||
                 ($0.position == market.position && $0.destination == nil && $0.route.isEmpty))
        }
    }
    static func sellerNames(for id: ID, in snapshot: WorldSnapshot) -> [String] {
        guard let market = market(for: id, in: snapshot) else { return [] }
        var seen: Set<ID> = []
        return market.workerIDs.filter { seen.insert($0).inserted }.map { id in
            snapshot.workers.first(where: { $0.id == id })?.name ?? "#\(id)"
        }
    }
}

struct MarketInteriorPopup: View {
    @ObservedObject var controller: EngineController
    let id: ID
    let style: VisualStyle
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    private var snapshot: WorldSnapshot { controller.snapshot }
    private var building: BuildingView? { snapshot.buildings.first { $0.id == id && $0.type == .market } }
    private var market: MarketView? { MarketInteriorPresentation.market(for: id, in: snapshot) }
    private func text(_ key: String) -> String { preferences.text(key) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let building {
                EntityEditor(controller: controller, id: building.id, isWorker: false,
                             currentName: building.name ?? preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)), appearance: building.appearance,
                             typeLabel: preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)),
                             close: { dismiss() })
            } else {
                HStack {
                    Text(preferences.text("market.interior.title")).font(.title2.bold())
                    Spacer()
                    PopupCloseButton { dismiss() }
                }
            }
            if building != nil {
                MarketInteriorScene(snapshot: snapshot, id: id, style: style)
                    .frame(minHeight: 340).clipShape(RoundedRectangle(cornerRadius: 12))
                if let market {
                    HStack {
                        Text(text("Priority:"))
                        ForEach(market.stalls.sorted { $0.index < $1.index }, id: \.index) { stall in
                            if let kind = stall.priorityKind {
                                Text(preferences.text(kind.rawValue)).font(.caption.bold()).padding(5)
                                    .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                            }
                        }
                        Text(text("Non-priority stalls:") + " \(market.stalls.filter { $0.priorityKind == nil }.count)")
                        Spacer()
                        Text(market.isOpen ? text("Open") : text("Closed"))
                    }.font(.caption)
                    Text(text("Stall assignments are for today; sellers appear only when present at the market."))
                        .font(.caption).foregroundStyle(.secondary)
                    Text(text("Goods are symbolic; quantities and sales are not available here."))
                        .font(.caption).foregroundStyle(.secondary)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(market.stalls, id: \.index) { stall in
                                let seller = stall.sellerID.map { id in snapshot.workers.first(where: { $0.id == id })?.name ?? "#\(id)" }
                                let goods = stall.item.map { preferences.text($0) } ?? "—"
                                let presence = stall.sellerID.map {
                                    MarketInteriorPresentation.presentSeller($0, at: id, in: snapshot) != nil
                                        ? text("present") : text("away")
                                }
                                Text("\(stall.index + 1). \(seller ?? text("Unused"))\(presence.map { " (\($0))" } ?? "") · \(goods)\(stall.price.map { " · \($0)" } ?? "")")
                            }
                        }.font(.caption)
                    }.frame(maxHeight: 85)
                } else {
                    Text(text("Stall assignments unavailable for this market.")).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text(preferences.text("Dit object is niet meer beschikbaar."))
            }
        }.padding(18).frame(minWidth: 760, minHeight: 550)
    }
}

struct MarketInteriorScene: View {
    let snapshot: WorldSnapshot
    let id: ID
    let style: VisualStyle
    @EnvironmentObject private var preferences: Preferences
    @State private var resetVersion = 0

    var body: some View {
        MarketInteriorSceneContainer(snapshot: snapshot, id: id, style: style, resetVersion: resetVersion)
            .overlay(alignment: .bottomTrailing) {
                InteriorViewControls(language: preferences.language) { resetVersion += 1 }
            }
    }
}

private struct MarketInteriorSceneContainer: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let id: ID
    let style: VisualStyle
    let resetVersion: Int
    final class Coordinator { var key = ""; var resetVersion = 0 }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView()
        view.allowsCameraControl = false; view.isPlaying = true; view.antialiasingMode = .multisampling4X
        view.minimumZoom = 4; view.maximumZoom = 24
        return view
    }
    func updateNSView(_ view: MapSceneView, context: Context) {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let key = "\(id):\(style.rawValue):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        if key != context.coordinator.key {
            context.coordinator.key = key
            let previous = view.pointOfView
            let scene = MarketInteriorBuilder(snapshot: snapshot, id: id, style: style).build()
            let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
            if let previous, let camera {
                camera.position = previous.position
                camera.orientation = previous.orientation
                camera.camera?.orthographicScale = previous.camera?.orthographicScale ?? 9
            }
            view.scene = scene; view.pointOfView = camera
        }
        if resetVersion != context.coordinator.resetVersion {
            context.coordinator.resetVersion = resetVersion
            if let camera = view.pointOfView {
                camera.position = SCNVector3(10, 14, 18)
                camera.look(at: SCNVector3(0, 0, 0))
                camera.camera?.orthographicScale = 9
            }
        }
    }
}

struct MarketInteriorBuilder {
    let snapshot: WorldSnapshot
    let id: ID
    let style: VisualStyle

    func build() -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        let ground = SCNNode(geometry: SCNPlane(width: 200, height: 200))
        ground.name = "ground"
        ground.position.y = -0.23
        ground.eulerAngles.x = -.pi / 2
        ground.geometry?.firstMaterial?.diffuse.contents = Palette.ground(snapshot.season)
        root.addChildNode(ground)
        box(root, "marketSquare", 15, 0.22, 10, 0, -0.11, 0, "#cbb99c")
        for i in -5...5 { box(root, "paving", 0.035, 0.015, 10, Float(i) * 1.3, 0.015, 0, "#b3a184") }
        for row in 0..<2 {
            for column in 0..<5 {
                let index = row * 5 + column
                let stallData = MarketInteriorPresentation.market(for: id, in: snapshot)?.stalls.first { $0.index == index }
                let person = stallData?.sellerID.flatMap { MarketInteriorPresentation.presentSeller($0, at: id, in: snapshot) }
                let state = stallData == nil ? "unknown" : (person == nil ? "empty" : "occupied")
                let group = SCNNode(); group.name = "stall:\(index):\(state)"
                group.position = SCNVector3(Float(column - 2) * 2.7, 0, row == 0 ? -2.6 : 2.6)
                if row == 1 { group.eulerAngles.y = .pi }
                root.addChildNode(group)
                stall(group, index: index, data: stallData)
                if let stallData, let person {
                    seller(group, person: person)
                    if let item = stallData.item { goods(group, item: item) }
                }
            }
        }
        if QueenNavigationDestination.isInside(id, in: snapshot) {
            let queen = SCNNode(); queen.name = "queen"
            queen.position = SCNVector3(0, 0, 0)
            let scale = WorkerFigureAppearance.interiorAdultScale * 1.12
            queen.scale = SCNVector3(scale, scale, scale)
            root.addChildNode(queen)
            figure(queen, prefix: "queen", clothing: "#9772bf", skin: "#f0c9a6")
            box(queen, "queenCrown", 0.24, 0.1, 0.2, 0, 1.06, 0, "#efcb57")
        }
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        // Keep the east-side exit approach clear. The lantern formerly stood
        // directly in front of the gate and was treated as a solid obstacle.
        for (x, z): (Float, Float) in [(-7, 0), (7, -2.5)] {
            box(root, "lanternPost", 0.12, 2.6, 0.12, x, 1.3, z, "#7d604a")
            let lantern = box(root, "lantern", 0.5, 0.6, 0.5, x, 2.8, z, dark ? "#ffd57f" : "#eadcc0")
            if dark {
                lantern.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722")
                let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 500
                let node = SCNNode(); node.name = "nightLight"; node.light = light
                node.position = SCNVector3(x, 2.8, z); root.addChildNode(node)
            }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 9; camera.zFar = 100
        let node = SCNNode(); node.name = "mapCamera"; node.camera = camera
        node.position = SCNVector3(10, 14, 18); node.look(at: SCNVector3(0, 0, 0)); root.addChildNode(node)
        scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
        return scene
    }
    private func stall(_ root: SCNNode, index: Int, data: MarketStallView?) {
        let kind = data?.priorityKind
        let colors = ["#e99b90", "#8db882", "#a9b5b4", "#86a2c3", "#e2bf80"]
        for x: Float in [-0.85, 0.85] {
            for z: Float in [-0.5, 0.5] { box(root, "stallPost", 0.12, 2.1, 0.12, x, 1.05, z, "#886544") }
        }
        box(root, "counter", 1.9, 0.15, 1.1, 0, 0.65, 0, "#bd8e61")
        box(root, "counterFront", 1.72, 0.34, 0.08, 0, 0.39, 0.51, "#d9b98c")
        // Two sloping panels give the stalls the peaked canvas roofs of the reference.
        for side: Float in [-1, 1] {
            let panel = box(root, "awning", 1.19, 0.09, 1.5, side * 0.54, 2.27, 0, colors[index % colors.count])
            panel.eulerAngles.z = CGFloat(-side) * 0.43
            for stripe in 0..<3 {
                let band = box(root, "awningStripe", 1.18, 0.015, 0.2,
                               side * 0.54, 2.33, Float(stripe - 1) * 0.5, "#ffeadc")
                band.eulerAngles.z = CGFloat(-side) * 0.43
            }
        }
        box(root, "sign:\(kind?.rawValue ?? (data == nil ? "unknown" : "free"))", 0.75, 0.3, 0.08, 0, 0.4, 0.58, "#f6d97a")
        if let kind {
            let color: String
            switch kind {
            case .food: color = "#d85e46"
            case .wood: color = "#95633d"
            case .stone: color = "#858d90"
            case .iron: color = "#526c83"
            default: color = "#ffffff"
            }
            let marker = box(root, "prioritySymbol:\(kind.rawValue)", 0.24, 0.17, 0.08, 0, 0.4, 0.65, color)
            if kind == .food { marker.geometry = SCNSphere(radius: 0.1); marker.geometry?.firstMaterial?.diffuse.contents = Palette.color(color) }
            if kind == .wood { marker.eulerAngles.z = .pi / 4 }
            if kind == .stone { marker.eulerAngles.z = .pi / 6 }
        } else if data != nil {
            box(root, "freeSymbol", 0.24, 0.04, 0.08, 0, 0.4, 0.65, "#8e775f")
        }
    }
    private func seller(_ root: SCNNode, person: WorkerView) {
        let group = SCNNode(); group.name = "seller:\(person.id)"; group.position = SCNVector3(0, 0, -0.75); root.addChildNode(group)
        let scale = WorkerFigureAppearance.interiorAdultScale * 1.12 * WorkerFigureAppearance.childScale(for: person)
        group.scale = SCNVector3(scale, scale, scale)
        figure(group, prefix: "seller",
               clothing: WorkerFigureAppearance.clothingHex(for: person),
               skin: WorkerFigureAppearance.skinHex(for: person))
        FairSouvenirScenery.add(to: group, kind: person.fairSouvenir, partyHatCenterY: 1.17)
        box(group, "sellerApron", 0.24, 0.3, 0.035, 0, 0.49, 0.13, "#f1dfbf")
    }
    private func figure(_ root: SCNNode, prefix: String, clothing: String, skin: String) {
        for side: Float in [-1, 1] {
            box(root, "\(prefix)Leg", 0.1, 0.3, 0.13, side * 0.09, 0.15, 0, "#65575b")
            let arm = SCNNode(geometry: SCNCapsule(capRadius: 0.05, height: 0.3))
            arm.name = "\(prefix)Arm"; arm.geometry?.firstMaterial?.diffuse.contents = Palette.color(clothing)
            arm.position = SCNVector3(side * 0.2, 0.48, 0)
            arm.eulerAngles.z = CGFloat(side) * 0.18
            root.addChildNode(arm)
        }
        box(root, "\(prefix)Body", 0.3, 0.42, 0.22, 0, 0.51, 0, clothing)
        let head = SCNNode(geometry: SCNSphere(radius: 0.16))
        head.name = "\(prefix)Head"; head.geometry?.firstMaterial?.diffuse.contents = Palette.color(skin)
        head.position = SCNVector3(0, 0.86, 0); root.addChildNode(head)
        let hair = SCNNode(geometry: SCNSphere(radius: 0.15))
        hair.name = "\(prefix)Hair"; hair.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.hairHex)
        hair.scale = SCNVector3(1, 0.42, 1)
        hair.position = SCNVector3(0, 0.98, -0.02); root.addChildNode(hair)
        for side: Float in [-1, 1] {
            let lock = SCNNode(geometry: SCNSphere(radius: 0.06))
            lock.name = "\(prefix)HairLock"
            lock.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.hairHex)
            lock.position = SCNVector3(side * 0.095, 0.92, -0.055)
            root.addChildNode(lock)
        }
        for side: Float in [-1, 1] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.014))
            eye.name = "\(prefix)Eye"; eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#3a3040")
            eye.position = SCNVector3(side * 0.055, 0.87, 0.15); root.addChildNode(eye)
        }
        for x: Float in [-0.035, 0, 0.035] {
            let smile = SCNNode(geometry: SCNSphere(radius: 0.01))
            smile.name = "\(prefix)Smile"; smile.geometry?.firstMaterial?.diffuse.contents = Palette.color("#864f4a")
            smile.position = SCNVector3(x, x == 0 ? 0.81 : 0.82, 0.15); root.addChildNode(smile)
        }
    }
    private func goods(_ root: SCNNode, item: String) {
        let goods = SCNNode(); goods.name = "goods:\(item)"; root.addChildNode(goods)
        // These shapes identify the offered item, not the quantity on sale.
        switch item {
        case "food":
            box(goods, "basket", 0.72, 0.13, 0.5, 0, 0.79, 0, "#bd8e61")
            for x: Float in [-0.22, 0, 0.22] {
                let fruit = SCNNode(geometry: SCNSphere(radius: 0.12))
                fruit.name = "food"; fruit.position = SCNVector3(x, 0.93, 0)
                fruit.geometry?.firstMaterial?.diffuse.contents = Palette.color(x == 0 ? "#e4bd53" : "#d85e46")
                goods.addChildNode(fruit)
            }
        case "wood":
            for x: Float in [-0.21, 0, 0.21] {
                let log = SCNNode(geometry: SCNCylinder(radius: 0.1, height: 0.48))
                log.name = "woodLog"; log.position = SCNVector3(x, 0.84, 0)
                log.eulerAngles.x = .pi / 2
                log.geometry?.firstMaterial?.diffuse.contents = Palette.color("#95633d")
                goods.addChildNode(log)
            }
        case "stone":
            for x: Float in [-0.22, 0, 0.22] {
                let rock = SCNNode(geometry: SCNPyramid(width: 0.25, height: 0.23, length: 0.28))
                rock.name = "stone"; rock.position = SCNVector3(x, 0.74, 0)
                rock.geometry?.firstMaterial?.diffuse.contents = Palette.color("#929b9b")
                goods.addChildNode(rock)
            }
        case "iron":
            for x: Float in [-0.22, 0, 0.22] {
                box(goods, "ironIngot", 0.18, 0.12, 0.38, x, 0.81, 0, "#71879a")
            }
        case "shovel", "pickaxe", "pencil", "gun":
            let handle = box(goods, "toolHandle", 0.12, 0.07, 0.7, 0, 0.8, 0, "#986b42")
            handle.eulerAngles.y = .pi / 5
            let head = box(goods, "toolHead", item == "pickaxe" ? 0.5 : 0.22, 0.08, 0.18,
                           0.18, 0.85, 0.26, "#71879a")
            head.eulerAngles.y = .pi / 5
        case "fence":
            for x: Float in [-0.24, 0, 0.24] {
                box(goods, "fencePicket", 0.09, 0.35, 0.08, x, 0.92, 0, "#b98757")
            }
            box(goods, "fenceRail", 0.6, 0.07, 0.08, 0, 0.9, 0.05, "#95633d")
        case "grindingStone":
            let stone = SCNNode(geometry: SCNCylinder(radius: 0.25, height: 0.12))
            stone.name = "grindingStone"; stone.position = SCNVector3(0, 0.81, 0)
            stone.geometry?.firstMaterial?.diffuse.contents = Palette.color("#929b9b")
            goods.addChildNode(stone)
        default:
            // Unknown offer names remain visible in the list without inventing their appearance.
            box(goods, "wrappedGoods", 0.55, 0.25, 0.42, 0, 0.85, 0, "#dfb65e")
        }
    }
    @discardableResult private func box(_ parent: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.03))
        node.name = name; node.position = SCNVector3(x, y, z); node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node); return node
    }
}
