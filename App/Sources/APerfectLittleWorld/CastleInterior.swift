import AppKit
import SwiftUI
import SceneKit
import GameCore

struct CastleLink {
    let target: CastleRoom
    let stair: Bool
}

enum CastleRooms {
    static func title(_ room: CastleRoom) -> String {
        switch room {
        case .throneRoom: return "Troonzaal"
        case .kitchen: return "Keuken"
        case .diningHall: return "Eetzaal"
        case .balcony: return "Balkon"
        case .dungeon: return "Kerker"
        case .treasury: return "Schatkamer"
        case .bedroom: return "Slaapkamer"
        case .staffQuarters: return "Personeelsruimte"
        }
    }
    static func links(_ room: CastleRoom) -> [CastleLink] {
        switch room {
        case .throneRoom:
            return [CastleLink(target: .kitchen, stair: false), CastleLink(target: .staffQuarters, stair: false),
                    CastleLink(target: .balcony, stair: true), CastleLink(target: .dungeon, stair: true),
                    CastleLink(target: .treasury, stair: true), CastleLink(target: .bedroom, stair: true)]
        case .kitchen: return [CastleLink(target: .throneRoom, stair: false), CastleLink(target: .diningHall, stair: false)]
        case .diningHall: return [CastleLink(target: .kitchen, stair: false)]
        default: return [CastleLink(target: .throneRoom, stair: room != .staffQuarters)]
        }
    }
}

enum QueenNavigationDestination: Equatable {
    case castle(CastleRoom)
    case outdoors
    case house(ID)
    case school(ID)
    case market(ID)
    case workplace(ID)

    static func resolve(in snapshot: WorldSnapshot) -> Self? {
        if snapshot.castle.queenPosition != nil { return .outdoors }
        guard let id = snapshot.castle.queenTargetBuildingID, id != snapshot.castle.id else {
            return .castle(snapshot.castle.queenRoom)
        }
        if snapshot.houses.contains(where: { $0.id == id }) { return .house(id) }
        guard let building = snapshot.buildings.first(where: { $0.id == id }) else { return nil }
        switch building.type {
        case .school: return .school(id)
        case .market: return .market(id)
        default: return .workplace(id)
        }
    }

    static func isInside(_ id: ID, in snapshot: WorldSnapshot) -> Bool {
        snapshot.castle.queenPosition == nil && snapshot.castle.queenTargetBuildingID == id
    }

    static func mapPosition(in snapshot: WorldSnapshot) -> GridPoint? {
        if let position = snapshot.castle.queenPosition { return position }
        switch resolve(in: snapshot) {
        case .castle: return snapshot.castle.position
        case .house(let id): return snapshot.houses.first { $0.id == id }?.position
        case .school(let id), .market(let id), .workplace(let id):
            return snapshot.buildings.first { $0.id == id }?.position
        case .outdoors, nil: return nil
        }
    }
}

struct QueenPopup: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    let openQueenDestination: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(controller.snapshot.queen.name).font(.title2.bold())
                Spacer()
                Button(preferences.text("Sluit")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            Button(preferences.text(controller.snapshot.castle.queenActivityText), action: openQueenDestination)
                .disabled(QueenNavigationDestination.resolve(in: controller.snapshot) == nil)
        }.padding(20).frame(minWidth: 360)
    }
}

struct CastlePopup: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    private var snapshot: WorldSnapshot { controller.snapshot }
    let style: VisualStyle
    let openQueenDestination: (QueenNavigationDestination) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var room: CastleRoom
    @State private var outside = false

    init(controller: EngineController, style: VisualStyle, initialRoom: CastleRoom = .throneRoom,
         openQueenDestination: @escaping (QueenNavigationDestination) -> Void) {
        self.controller = controller
        self.style = style
        self.openQueenDestination = openQueenDestination
        _room = State(initialValue: initialRoom)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            EntityEditor(controller: controller, id: snapshot.castle.id, isWorker: false,
                         currentName: snapshot.castle.name, appearance: snapshot.castle.appearance)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    interior
                    overview
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(18).frame(minWidth: 760, idealWidth: 800, minHeight: 550, idealHeight: 750)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(snapshot.castle.name).font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("\(preferences.text("main")) · \(preferences.text(CastleRooms.title(room)))")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(preferences.text("Sluit")) { dismiss() }.keyboardShortcut(.cancelAction)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var interior: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(preferences.language == .nl ? "Weergave" : "View", selection: $outside) {
                Text(preferences.language == .nl ? "Binnen" : "Inside").tag(false)
                Text(preferences.language == .nl ? "Buiten" : "Outside").tag(true)
            }.pickerStyle(.segmented).frame(width: 220)
            if outside {
                CastleExteriorScene(snapshot: snapshot, style: style)
                    .frame(height: 360).clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                CastleRoomScene(snapshot: snapshot, style: style, room: room) { target in
                    if CastleRooms.links(room).contains(where: { $0.target == target }) { room = target }
                }
                .frame(height: 360).clipShape(RoundedRectangle(cornerRadius: 12))
                if room == .treasury, let treasury = snapshot.castle.rooms.first(where: { $0.room == .treasury }) {
                    Text("\(preferences.text("Schatkisten")): \(treasury.chestCount) · \(preferences.text("Totale inkomsten")): \(snapshot.queen.moneyEarnedTotal) \(preferences.text("munten"))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text(preferences.text("Klik op een deur of trap, of kies hieronder:")).font(.caption).foregroundStyle(.secondary)
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(CastleRooms.links(room), id: \.target) { link in
                            Button("\(preferences.text(link.stair ? "Trap" : "Deur")): \(preferences.text(CastleRooms.title(link.target)))") { room = link.target }
                        }
                    }
                }
            }
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 8) {
            BuildingDetailTables {
                DetailTablePanel(preferences.language == .nl ? "Inkomsten, uitgaven en voorraad" : "Income, spending and stock") {
                    financesTable
                }
            } trailing: {
                DetailTablePanel(preferences.language == .nl ? "Personen" : "People") {
                    peopleTable
                }
            }
            Text(preferences.language == .nl
                 ? "Alleen de voedselvoorraad van de koningin is beschikbaar; personeel is illustratief."
                 : "Only the queen's food stock is available; staff are illustrative.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var financesTable: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text(preferences.text("Totale inkomsten"))
                Text("\(snapshot.queen.moneyEarnedTotal) \(preferences.text("munten"))")
            }
            GridRow {
                Text(preferences.language == .nl ? "Totale uitgaven" : "Total spending")
                Text("\(snapshot.queen.moneySpentTotal) \(preferences.text("munten"))")
            }
            GridRow {
                Text(preferences.language == .nl ? "Uitgaven vandaag" : "Spent today")
                Text("\(snapshot.queen.spentToday) \(preferences.text("munten"))")
            }
            GridRow {
                Text(preferences.text("Eten koningin"))
                Text("\(snapshot.queen.food)")
            }
        }
    }

    private var peopleTable: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text(preferences.text("queen"))
                Button {
                    guard let destination = QueenNavigationDestination.resolve(in: snapshot) else { return }
                    if case let .castle(targetRoom) = destination {
                        outside = false
                        room = targetRoom
                    } else {
                        openQueenDestination(destination)
                    }
                } label: {
                    Text("\(snapshot.queen.name): \(preferences.text(snapshot.castle.queenActivityText))")
                        .fixedSize(horizontal: false, vertical: true)
                }
                .disabled(QueenNavigationDestination.resolve(in: snapshot) == nil)
            }
            if let jester = snapshot.castle.jester {
                GridRow {
                    Text(preferences.text("Hofnar"))
                    Button(preferences.text(CastleRooms.title(jester.room))) {
                        outside = false
                        room = jester.room
                    }
                }
            }
            ForEach(snapshot.workers.filter { !$0.isDead && $0.insideBuildingID == snapshot.castle.id }) { worker in
                GridRow {
                    Text(worker.name)
                    Text(preferences.language == .nl ? "In het kasteel · kamer onbekend" : "In the castle · room unknown")
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(snapshot.castle.rooms) { roomData in
                ForEach(Array(roomData.staff.enumerated()), id: \.offset) { _, staff in
                    if staff.count > 0 {
                        GridRow {
                            Text("\(staff.count) × \(staffTitle(staff.role))")
                            Button(preferences.text(CastleRooms.title(roomData.room))) {
                                outside = false
                                room = roomData.room
                            }
                        }
                    }
                }
            }
        }
    }

    private func staffTitle(_ role: StaffRole) -> String {
        switch role {
        case .chef: return preferences.language == .nl ? "koks" : "chefs"
        case .guardDuty: return preferences.language == .nl ? "bewakers" : "guards"
        case .servant: return preferences.language == .nl ? "bedienden" : "servants"
        case .prisoner: return preferences.language == .nl ? "gevangenen" : "prisoners"
        }
    }
}

struct CastleExteriorScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    final class Coordinator { var key = "" }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView(); view.allowsCameraControl = false; view.isPlaying = true
        view.antialiasingMode = .multisampling4X; view.minimumZoom = 1; view.maximumZoom = 10
        return view
    }
    func updateNSView(_ view: MapSceneView, context: Context) {
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let key = style.rawValue + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        guard key != context.coordinator.key else { return }
        context.coordinator.key = key
        let old = view.pointOfView
        let scene = CastleExteriorBuilder(snapshot: snapshot, style: style).build()
        let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let old, let camera { camera.position = old.position; camera.camera?.orthographicScale = old.camera?.orthographicScale ?? 2 }
        BridgePresentation.transfer(from: view.scene, to: scene, snapshot: snapshot)
        view.scene = scene; view.pointOfView = camera
    }
}

struct CastleExteriorBuilder {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    func build() -> SCNScene {
        let scene = SceneBuilder(snapshot: snapshot, style: style).build()
        let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
        let position = snapshot.castle.position
        camera?.position = SCNVector3(Float(position.x) + 4, 6, Float(position.y) + 6)
        camera?.look(at: SCNVector3(Float(position.x), 0.5, Float(position.y)))
        camera?.camera?.orthographicScale = 2
        return scene
    }
}

struct CastleRoomScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let room: CastleRoom
    let onNavigate: (CastleRoom) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var key = "" }
    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView(); view.allowsCameraControl = false; view.isPlaying = true; view.antialiasingMode = .multisampling4X
        view.minimumZoom = 3; view.maximumZoom = 20
        return view
    }
    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { value in
            if let value, let target = CastleRoom(rawValue: value) { onNavigate(target) }
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let key = room.rawValue + style.rawValue + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        guard key != context.coordinator.key else { return }
        context.coordinator.key = key
        let previous = view.pointOfView
        let newScene = CastleInteriorBuilder(snapshot: snapshot, style: style, room: room).build()
        let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let previous, let camera {
            camera.position = previous.position
            camera.camera?.orthographicScale = previous.camera?.orthographicScale ?? 7
        }
        view.scene = newScene
        view.pointOfView = camera
    }
}

struct CastleInteriorBuilder {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let room: CastleRoom

    private var isSleepTime: Bool {
        snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 22.0 / 24
    }

    func build() -> SCNScene {
        let scene = SCNScene(); let root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        box(root, 12, 0.3, 8, 0, -0.15, 0, "#aa8560")
        box(root, 12, 4, 0.2, 0, 2, -4, room == .balcony ? (dark ? "#33476e" : "#b4d9e8") : (room == .dungeon ? "#929095" : "#e6d5b8"))
        box(root, 0.2, 4, 8, -6, 2, 0, room == .dungeon ? "#929095" : "#e6d5b8")
        if room != .balcony {
            box(root, 10.8, 0.04, 3.2, 0, 0.03, -0.5, room == .dungeon ? "#77717a" : "#b84f56")
            for x: Float in [-4.5, 4.5] {
                box(root, 0.8, 1.5, 0.07, x, 2.6, -3.86, "#ba6577")
                box(root, 0.08, 3.8, 0.09, x + 0.52, 1.9, -3.86, "#d8b15e")
            }
            for x: Float in [-3, 0, 3] {
                let lamp = box(root, 0.55, 0.18, 0.55, x, 3.65, -1.5, dark ? "#ffdc86" : "#eee1c5")
                lamp.name = "lamp"
                if dark {
                    lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722")
                    let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 350
                    let node = SCNNode(); node.name = "nightLight"; node.light = light
                    node.position = SCNVector3(x, 3.4, -1.5); root.addChildNode(node)
                }
            }
        }
        decorate(root, dark: dark)
        let links = CastleRooms.links(room)
        for (index, link) in links.enumerated() {
            let x = Float(index) * 1.8 - Float(links.count - 1) * 0.9
            navigation(root, x: x, link: link)
        }
        let queenIsHere = snapshot.castle.queenPosition == nil && snapshot.castle.queenRoom == room &&
            (snapshot.castle.queenTargetBuildingID == nil || snapshot.castle.queenTargetBuildingID == snapshot.castle.id)
        if queenIsHere {
            let queen = figure(root, x: -0.6, z: -1.0, clothes: "#9772bf", crown: true)
            queen.name = "queen"
            if room == .bedroom && isSleepTime {
                queen.position = SCNVector3(0, 0.93, -1.5)
                queen.eulerAngles.x = -.pi / 2
            }
        }
        if snapshot.castle.jester?.room == room {
            let jester = figure(root, x: 0.7, z: -1.0, clothes: "#cf6584", crown: false)
            jester.name = "jester"
            if snapshot.castle.jester?.animation != nil && !queenIsHere,
               let staff = snapshot.castle.rooms.first(where: { $0.room == room })?.staff.first(where: { $0.count > 0 }) {
                let position = staffPosition(index: 0, role: staff.role)
                jester.position = staff.role == .prisoner && room == .dungeon
                    ? SCNVector3(position.x, 0, position.z - 0.6)
                    : SCNVector3(position.x + 0.6, 0, position.z)
            }
            switch snapshot.castle.jester?.animation {
            case .handstand:
                jester.position.y = 1.15
                jester.eulerAngles.z = .pi
                jester.runAction(.repeatForever(.sequence([
                    .rotateBy(x: 0, y: 0, z: 0.12, duration: 0.4),
                    .rotateBy(x: 0, y: 0, z: -0.24, duration: 0.8),
                    .rotateBy(x: 0, y: 0, z: 0.12, duration: 0.4)
                ])))
            case .juggling:
                for x: Float in [-0.3, 0, 0.3] {
                    let ball = SCNNode(geometry: SCNSphere(radius: 0.1))
                    ball.geometry?.firstMaterial?.diffuse.contents = Palette.color("#efcb57")
                    ball.position = SCNVector3(x, 1.5, 0); jester.addChildNode(ball)
                    ball.runAction(.repeatForever(.sequence([.moveBy(x: 0, y: 0.3, z: 0, duration: 0.5), .moveBy(x: 0, y: -0.3, z: 0, duration: 0.5)])))
                }
            case .playingWithFood:
                let food = box(jester, 0.2, 0.2, 0.2, 0.3, 0.8, 0, "#e8b75c")
                food.runAction(.repeatForever(.sequence([
                    .moveBy(x: 0, y: 0.3, z: 0, duration: 0.4),
                    .moveBy(x: 0, y: -0.3, z: 0, duration: 0.4)
                ])))
            case nil:
                if room == .staffQuarters && isSleepTime {
                    jester.position = SCNVector3(4.55, 0.68, -1.8)
                    jester.eulerAngles.x = -.pi / 2
                }
            }
        }
        if let roomData = snapshot.castle.rooms.first(where: { $0.room == room }) {
            var index = 0
            for staff in roomData.staff {
                for _ in 0..<max(0, staff.count) {
                    let position = staffPosition(index: index, role: staff.role)
                    let person = figure(root, x: Float(position.x), z: Float(position.z),
                                        clothes: staff.role == .guardDuty ? "#66819e" : "#d0b595", crown: false)
                    person.name = "staff:\(staff.role.rawValue)"
                    index += 1
                }
            }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 7; camera.zFar = 100
        let cameraNode = SCNNode(); cameraNode.name = "mapCamera"; cameraNode.camera = camera
        cameraNode.position = SCNVector3(10, 11, 16); cameraNode.look(at: SCNVector3(0, 0.6, 0))
        root.addChildNode(cameraNode); scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: .sunny, to: scene)
        return scene
    }
    private func staffPosition(index: Int, role: StaffRole) -> SCNVector3 {
        if role == .prisoner && room == .dungeon {
            return SCNVector3(Float(index % 5) * 0.8 - 1.6, 0, -2.2)
        }
        return SCNVector3(Float(index % 8) * 1.25 - 4.375, 0, 0.2 + Float(index / 8) * 0.6)
    }
    @discardableResult private func box(_ parent: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ hex: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.04))
        node.geometry?.firstMaterial?.diffuse.contents = Palette.color(hex)
        node.position = SCNVector3(x, y, z); parent.addChildNode(node); return node
    }
    private func navigation(_ root: SCNNode, x: Float, link: CastleLink) {
        let group = SCNNode(); group.name = "select:" + link.target.rawValue; group.position = SCNVector3(x, 0, 3.0); root.addChildNode(group)
        if link.stair {
            for i in 0..<4 {
                box(group, 1.3, 0.15, 0.4, 0, Float(i) * 0.15 + 0.075, Float(i) * -0.25, "#d2ad71")
            }
            box(group, 0.1, 0.9, 1, -0.62, 0.5, -0.35, "#e4c47d")
        } else {
            box(group, 1.3, 1.9, 0.3, 0, 0.95, 0, "#b49771")
            box(group, 0.95, 1.65, 0.12, 0, 0.85, 0.18, "#755541")
            box(group, 0.08, 0.08, 0.08, 0.3, 0.85, 0.27, "#eac862")
        }
    }
    @discardableResult private func figure(_ root: SCNNode, x: Float, z: Float, clothes: String, crown: Bool) -> SCNNode {
        let group = SCNNode(); group.position = SCNVector3(x, 0, z); root.addChildNode(group)
        box(group, 0.4, 0.7, 0.3, 0, 0.35, 0, clothes)
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
        if crown { box(group, 0.35, 0.15, 0.32, 0, 1.13, 0, "#eecb58") }
        return group
    }
    private func decorate(_ root: SCNNode, dark: Bool) {
        switch room {
        case .throneRoom:
            box(root, 2.3, 0.22, 1.4, 0, 0.12, -2.6, "#d3ad61")
            box(root, 0.9, 1.5, 0.25, 0, 1.0, -2.9, "#c39248")
            box(root, 0.8, 0.3, 0.65, 0, 0.55, -2.55, "#9e4059")
        case .kitchen:
            box(root, 3.4, 0.8, 1.0, 0, 0.4, -2.8, "#95745b")
            for x: Float in [-0.8, 0, 0.8] { box(root, 0.55, 0.2, 0.5, x, 0.9, -2.8, "#b5b4aa") }
        case .diningHall:
            box(root, 4.2, 0.25, 1.3, 0, 0.85, -1.3, "#8e6246")
            for x: Float in [-1.4, 0, 1.4] { box(root, 0.35, 0.8, 0.35, x, 0.4, -1.3, "#8e6246") }
        case .balcony:
            box(root, 9.0, 0.15, 0.2, 0, 1.1, -2.7, "#e2cb98")
            for x: Float in [-4, -3, -2, -1, 0, 1, 2, 3, 4] { box(root, 0.12, 1.1, 0.15, x, 0.55, -2.7, "#e2cb98") }
            box(root, 3.4, 2.6, 0.3, 0, 1.9, -3.6, "#c9a27a")
            box(root, 0.7, 1.2, 0.15, 0, 1.1, -3.4, "#8b3a2f")
        case .dungeon:
            for x: Float in [-2, -1.5, -1, -0.5, 0, 0.5, 1, 1.5, 2] { box(root, 0.1, 2.4, 0.1, x, 1.2, -1.5, "#55545d") }
        case .treasury:
            let count = snapshot.castle.rooms.first(where: { $0.room == .treasury })?.chestCount ?? 0
            let pile = SCNNode(); pile.name = "treasuryCoinPile"; pile.position = SCNVector3(2.6, 0, -0.8)
            root.addChildNode(pile)
            for layer in 0..<4 {
                let width = 4 - layer
                for row in 0..<width {
                    for column in 0..<width {
                        let coin = SCNNode(geometry: SCNCylinder(radius: 0.14, height: 0.06))
                        coin.geometry?.firstMaterial?.diffuse.contents = Palette.color(layer % 2 == 0 ? "#e8c35e" : "#f2d579")
                        coin.position = SCNVector3((Float(column) - Float(width - 1) / 2) * 0.24,
                                                   0.04 + Float(layer) * 0.06,
                                                   (Float(row) - Float(width - 1) / 2) * 0.24)
                        pile.addChildNode(coin)
                    }
                }
            }
            let loose = SCNNode(); loose.name = "treasuryLooseCoins"; root.addChildNode(loose)
            for index in 0..<20 {
                let coin = SCNNode(geometry: SCNCylinder(radius: 0.12, height: 0.045))
                coin.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e8c35e")
                coin.position = SCNVector3(1.3 + Float(index % 5) * 0.55, 0.04, 0.15 + Float(index / 5) * 0.43)
                loose.addChildNode(coin)
            }
            for index in 0..<max(0, min(count, 15)) {
                let chest = SCNNode(); chest.name = "treasuryChest"
                chest.position = SCNVector3(Float(index % 5) * 1.03 - 3.8, Float(index / 5) * 0.69, -2.6)
                root.addChildNode(chest)
                box(chest, 0.9, 0.46, 0.65, 0, 0.23, 0, "#80502f")
                box(chest, 0.96, 0.18, 0.7, 0, 0.55, 0, "#a66b3c")
                for x: Float in [-0.28, 0.28] {
                    box(chest, 0.09, 0.65, 0.72, x, 0.32, 0, "#d5ad50")
                }
                box(chest, 0.18, 0.2, 0.05, 0, 0.42, 0.36, "#f2cf65")
            }
        case .bedroom:
            box(root, 2.4, 0.5, 2.4, 0, 0.3, -2, "#8f5b50").name = "queenBed"
            box(root, 2.1, 0.25, 2.0, 0, 0.65, -2, "#ba8199")
            box(root, 1.6, 0.2, 0.5, 0, 0.85, -2.7, "#f1e8dc")
        case .staffQuarters:
            for index in 0..<8 {
                let x = Float(index) * 1.3 - 4.55
                box(root, 1.1, 0.35, 1.5, x, 0.2, -2.3, "#8f725a").name = "staffBed:\(index)"
                box(root, 0.9, 0.15, 1.25, x, 0.45, -2.3, "#d0c6ae")
            }
        }
    }
}
