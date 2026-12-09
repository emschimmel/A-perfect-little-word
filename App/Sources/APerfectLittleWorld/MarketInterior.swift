import SwiftUI
import SceneKit
import GameCore

struct MarketInteriorPresentation {
    static let priority: [ResourceKind] = [.food, .wood, .stone, .iron]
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
                 ($0.position == market.position && $0.workplaceID == id && $0.destination == nil && $0.route.isEmpty))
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
    private func text(_ english: String, _ dutch: String) -> String { preferences.language == .nl ? dutch : english }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(building?.name ?? preferences.text("market")).font(.title2.bold())
                Spacer()
                Button(preferences.text("Sluit")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let building {
                EntityEditor(controller: controller, id: building.id, isWorker: false,
                             currentName: building.name ?? preferences.text("market"), appearance: building.appearance)
                MarketInteriorScene(snapshot: snapshot, id: id, style: style)
                    .frame(minHeight: 340).clipShape(RoundedRectangle(cornerRadius: 12))
                HStack {
                    Text(text("Priority:", "Voorrang:"))
                    ForEach(MarketInteriorPresentation.priority, id: \.self) { kind in
                        Text(preferences.text(kind.rawValue)).font(.caption.bold()).padding(5)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                    }
                    Text(text("+ 6 free stalls", "+ 6 vrije kramen"))
                    Spacer()
                    if let market { Text(market.isOpen ? text("Open", "Open") : text("Closed", "Gesloten")) }
                }.font(.caption)
                if let market {
                    Text(text("Stall assignments are for today; sellers appear only when present at the market.",
                              "Kraamindeling van vandaag; verkopers verschijnen alleen wanneer zij op de markt aanwezig zijn."))
                        .font(.caption).foregroundStyle(.secondary)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 3) {
                            ForEach(market.stalls, id: \.index) { stall in
                                let seller = stall.sellerID.map { id in snapshot.workers.first(where: { $0.id == id })?.name ?? "#\(id)" }
                                let goods = stall.item.map { preferences.text($0) } ?? "—"
                                Text("\(stall.index + 1). \(seller ?? text("Unused", "Ongebruikt")) · \(goods)\(stall.price.map { " · \($0)" } ?? "")")
                            }
                        }.font(.caption)
                    }.frame(maxHeight: 85)
                } else {
                    Text(text("Stall assignments unavailable for this market.", "Kraamindeling voor deze markt is niet beschikbaar.")).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text(preferences.text("Dit object is niet meer beschikbaar."))
            }
        }.padding(18).frame(minWidth: 760, minHeight: 550)
    }
}

struct MarketInteriorScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let id: ID
    let style: VisualStyle
    final class Coordinator { var key = "" }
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
        guard key != context.coordinator.key else { return }
        context.coordinator.key = key
        let previous = view.pointOfView
        let scene = MarketInteriorBuilder(snapshot: snapshot, id: id, style: style).build()
        let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let previous, let camera {
            camera.position = previous.position
            camera.camera?.orthographicScale = previous.camera?.orthographicScale ?? 9
        }
        view.scene = scene; view.pointOfView = camera
    }
}

struct MarketInteriorBuilder {
    let snapshot: WorldSnapshot
    let id: ID
    let style: VisualStyle

    func build() -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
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
                stall(group, index: index)
                if let stallData, let person {
                    seller(group, person: person)
                    if let item = stallData.item { goods(group, item: item) }
                }
            }
        }
        if QueenNavigationDestination.isInside(id, in: snapshot) {
            let queen = SCNNode(); queen.name = "queen"
            queen.position = SCNVector3(0, 0, 0)
            root.addChildNode(queen)
            box(queen, "queenBody", 0.4, 0.7, 0.3, 0, 0.35, 0, "#9772bf")
            let head = SCNNode(geometry: SCNSphere(radius: 0.22))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
            head.position = SCNVector3(0, 0.9, 0); queen.addChildNode(head)
            box(queen, "queenCrown", 0.35, 0.13, 0.3, 0, 1.15, 0, "#efcb57")
        }
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        for x: Float in [-7, 7] {
            box(root, "lanternPost", 0.12, 2.6, 0.12, x, 1.3, 0, "#7d604a")
            let lantern = box(root, "lantern", 0.5, 0.6, 0.5, x, 2.8, 0, dark ? "#ffd57f" : "#eadcc0")
            if dark {
                lantern.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722")
                let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 500
                let node = SCNNode(); node.name = "nightLight"; node.light = light
                node.position = SCNVector3(x, 2.8, 0); root.addChildNode(node)
            }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 9; camera.zFar = 100
        let node = SCNNode(); node.name = "mapCamera"; node.camera = camera
        node.position = SCNVector3(10, 14, 18); node.look(at: SCNVector3(0, 0, 0)); root.addChildNode(node)
        scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
        return scene
    }
    private func stall(_ root: SCNNode, index: Int) {
        let kind = index < MarketInteriorPresentation.priority.count ? MarketInteriorPresentation.priority[index] : nil
        let colors = ["#d97d68", "#83a975", "#9aa4aa", "#738da7", "#d6b77f"]
        for x: Float in [-0.85, 0.85] {
            for z: Float in [-0.5, 0.5] { box(root, "stallPost", 0.12, 2.1, 0.12, x, 1.05, z, "#886544") }
        }
        box(root, "counter", 1.9, 0.15, 1.1, 0, 0.85, 0, "#bd8e61")
        box(root, "awning", 2.15, 0.18, 1.5, 0, 2.2, 0, colors[index % colors.count])
        box(root, "sign:\(kind?.rawValue ?? "free")", 1.05, 0.48, 0.08, 0, 1.5, 0.58, "#f2dfb6")
        if let kind {
            let color: String
            switch kind {
            case .food: color = "#d85e46"
            case .wood: color = "#95633d"
            case .stone: color = "#858d90"
            case .iron: color = "#526c83"
            default: color = "#ffffff"
            }
            let marker = box(root, "prioritySymbol:\(kind.rawValue)", 0.35, 0.26, 0.12, 0, 1.5, 0.66, color)
            if kind == .food { marker.geometry = SCNSphere(radius: 0.16); marker.geometry?.firstMaterial?.diffuse.contents = Palette.color(color) }
            if kind == .wood { marker.eulerAngles.z = .pi / 4 }
            if kind == .stone { marker.eulerAngles.z = .pi / 6 }
        } else {
            box(root, "freeSymbol", 0.35, 0.04, 0.12, 0, 1.5, 0.66, "#8e775f")
        }
    }
    private func seller(_ root: SCNNode, person: WorkerView) {
        let group = SCNNode(); group.name = "seller:\(person.id)"; group.position = SCNVector3(0, 0, -0.75); root.addChildNode(group)
        if person.kind == .child { group.scale = SCNVector3(0.75, 0.75, 0.75) }
        box(group, "sellerBody", 0.4, 0.7, 0.3, 0, 0.35, 0, "#5b8def")
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
    }
    private func goods(_ root: SCNNode, item: String) {
        let color: String
        switch item {
        case "food": color = "#d85e46"
        case "wood": color = "#95633d"
        case "stone": color = "#858d90"
        case "iron": color = "#526c83"
        default: color = "#dfb65e"
        }
        box(root, "goods:\(item)", 0.55, 0.35, 0.5, 0, 1.1, 0, color)
    }
    @discardableResult private func box(_ parent: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.03))
        node.name = name; node.position = SCNVector3(x, y, z); node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node); return node
    }
}
