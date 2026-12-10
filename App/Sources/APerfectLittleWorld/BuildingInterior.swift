import SwiftUI
import SceneKit
import GameCore

struct BuildingInteriorPopup: View {
    @ObservedObject var controller: EngineController
    let id: ID
    let isSchool: Bool
    let style: VisualStyle
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @State private var floor = 0

    private var snapshot: WorldSnapshot { controller.snapshot }
    private var house: HouseView? { snapshot.houses.first { $0.id == id } }
    private var building: BuildingView? { snapshot.buildings.first { $0.id == id && $0.type == .school } }
    private var floors: Int { isSchool ? 4 : ((house?.capacity ?? 0) > 3 ? 3 : 2) }
    private var interior: BuildingInteriorBuilder {
        BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: isSchool, floor: floor, style: style)
    }
    private var people: [WorkerView] { interior.listedPeople }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(house?.name ?? building?.name ?? preferences.text("school")).font(.title2.bold())
                Spacer()
                Button(preferences.text("Sluit")) { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if house != nil || building != nil {
                Picker(preferences.text("Verdieping"), selection: $floor) {
                    Text(preferences.text(isSchool ? "Speeltuin" : "Tuin")).tag(-1)
                    ForEach(0..<floors, id: \.self) { index in
                        Text(index == 0 ? preferences.text("Begane grond") : "\(preferences.text("Verdieping")) \(index)").tag(index)
                    }
                }.pickerStyle(.segmented)
                HStack {
                    Button(preferences.language == .nl ? "Vorige verdieping" : "Previous floor") { floor -= 1 }
                        .keyboardShortcut(.downArrow, modifiers: []).disabled(floor <= -1)
                    Button(preferences.language == .nl ? "Volgende verdieping" : "Next floor") { floor += 1 }
                        .keyboardShortcut(.upArrow, modifiers: []).disabled(floor >= floors - 1)
                }.font(.caption)
                if isSchool && floor >= 0 {
                    HStack {
                        ForEach(0..<3, id: \.self) { index in
                            let skill = BuildingInteriorBuilder.schoolSkills[min(floor, 3)][index]
                            Text(skill.map { preferences.text($0.rawValue) } ?? preferences.text("Leeshoek"))
                                .frame(maxWidth: .infinity).font(.caption.bold()).foregroundStyle(.secondary)
                        }
                    }
                }
                BuildingInteriorScene(snapshot: snapshot, id: id, isSchool: isSchool, floor: max(-1, min(floor, floors - 1)), style: style) { target in
                    if (-1..<floors).contains(target) { floor = target }
                }.frame(minHeight: 300).clipShape(RoundedRectangle(cornerRadius: 12))
                Text(preferences.text("Kamers en posities zijn illustratief; exacte kamerindeling is niet beschikbaar."))
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 4) {
                        if people.isEmpty { Text(preferences.text("Niemand binnen")) }
                        ForEach(people) { person in
                            Button {
                                if let target = interior.displayFloor(for: person) { floor = target }
                            } label: {
                                HStack {
                                    Text(person.name).bold()
                                    Text(preferences.text(person.activity.rawValue))
                                    if let skill = person.studyingSkill, person.activity == .studying {
                                        Text("· \(preferences.text(skill.rawValue))")
                                    }
                                    Spacer()
                                    Text(interior.displayFloor(for: person).map { $0 == -1 ? preferences.text("Speeltuin") : "\(preferences.text("Verdieping")) \($0) · \(preferences.language == .nl ? "illustratief" : "illustrative")" } ?? preferences.text(person.insideBuildingID == id ? "Kamer onbekend" : "Niet binnen"))
                                        .foregroundStyle(.secondary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }.font(.caption)
                }.frame(maxHeight: 100)
            } else {
                Text(preferences.text("Dit object is niet meer beschikbaar."))
            }
        }.padding(18).frame(minWidth: 760, minHeight: 550)
    }
}

struct BuildingInteriorScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let id: ID
    let isSchool: Bool
    let floor: Int
    let style: VisualStyle
    let onFloor: (Int) -> Void
    @EnvironmentObject private var preferences: Preferences

    final class Coordinator { var key = "" }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView()
        view.allowsCameraControl = false; view.isPlaying = true; view.antialiasingMode = .multisampling4X
        view.minimumZoom = 3; view.maximumZoom = 20
        return view
    }
    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { value in
            guard let value, value.hasPrefix("floor:"), let target = Int(value.dropFirst(6)) else { return }
            onFloor(target)
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let signLanguage = isSchool && floor >= 0 ? preferences.language.rawValue : ""
        let key = "\(id):\(isSchool):\(floor):\(style.rawValue):\(signLanguage):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        guard key != context.coordinator.key else { return }
        context.coordinator.key = key
        let previous = view.pointOfView
        let scene = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: isSchool, floor: floor, style: style)
            .build(classroomTitle: preferences.text)
        let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
        if let previous, let camera {
            camera.position = previous.position
            camera.camera?.orthographicScale = previous.camera?.orthographicScale ?? 7
        }
        view.scene = scene; view.pointOfView = camera
    }
}

struct BuildingInteriorBuilder {
    let snapshot: WorldSnapshot
    let id: ID
    let isSchool: Bool
    let floor: Int
    let style: VisualStyle

    var floorCount: Int {
        isSchool ? 4 : ((snapshot.houses.first { $0.id == id }?.capacity ?? 0) > 3 ? 3 : 2)
    }
    var occupants: [WorkerView] {
        snapshot.workers.filter { !$0.isDead && $0.position == nil && $0.insideBuildingID == id }
    }
    var playgroundPeople: [WorkerView] {
        guard isSchool, let school = snapshot.school, school.buildingID == id else { return [] }
        let ids = Set(school.playgroundIDs)
        return snapshot.workers.filter { !$0.isDead && ids.contains($0.id) }
    }
    var listedPeople: [WorkerView] {
        if isSchool {
            let ids = Set(occupants.map(\.id) + playgroundPeople.map(\.id))
            return snapshot.workers.filter { ids.contains($0.id) }
        }
        guard let house = snapshot.houses.first(where: { $0.id == id }) else { return [] }
        let ids = Set(house.residentIDs)
        return snapshot.workers.filter { ids.contains($0.id) }
    }
    // Classroom and bed placement are illustrative; the snapshot has no room or bed assignment.
    func displayFloor(for person: WorkerView) -> Int? {
        if isSchool && playgroundPeople.contains(where: { $0.id == person.id }) { return -1 }
        guard occupants.contains(where: { $0.id == person.id }) else { return nil }
        if isSchool, person.activity == .studying, let skill = person.studyingSkill,
           let index = Self.schoolSkills.firstIndex(where: { $0.contains(skill) }) { return index }
        if !isSchool && person.activity == .sleeping {
            let sleepers = occupants.filter { $0.activity == .sleeping }
            let index = sleepers.firstIndex(where: { $0.id == person.id }) ?? 0
            return floorCount > 2 && index >= 4 ? 2 : 1
        }
        // The snapshot confirms the building, but not a room. Place remaining
        // occupants on the ground floor as an explicitly illustrative fallback.
        return 0
    }
    static let schoolSkills: [[Skill?]] = [
        [.woodWorking, .ironWorking, .stoneWorking],
        [.buildingEfficiency, .woodGathering, .ironGathering],
        [.stoneGathering, .hunting, .farming],
        [.trading, .teaching, nil]
    ]

    func build(classroomTitle: (String) -> String = { $0 }) -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        if floor == -1 {
            exterior(root)
            if isSchool {
                for (index, person) in playgroundPeople.enumerated() { figure(root, person: person, index: index) }
            }
            camera(root)
            scene.isPaused = snapshot.isPaused
            Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
            return scene
        }
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        box(root, "floor", 12, 0.3, 8, 0, -0.15, 0, isSchool ? "#dfd5ed" : "#c69b75")
        box(root, "backWall", 12, 4, 0.2, 0, 2, -4, isSchool ? "#f4effb" : "#f4e3ce")
        box(root, "sideWall", 0.2, 4, 8, -6, 2, 0, "#eadcc8")
        for (index, x) in [Float(-4), 0, 4].enumerated() {
            box(root, "window:\(index)", 1.25, 0.95, 0.08, x, 2.8, -3.86, dark ? "#273957" : "#b9e3f5")
            box(root, "windowFrame", 0.08, 0.98, 0.1, x, 2.8, -3.8, "#fff8ed")
            box(root, "windowFrame", 1.3, 0.08, 0.1, x, 2.8, -3.8, "#fff8ed")
            let lamp = box(root, "lamp:\(index)", 0.65, 0.16, 0.65, x, 3.65, -1.5, dark ? "#ffdc86" : "#eee1c5")
            if dark { lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722") }
            if dark {
                let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 350
                let node = SCNNode(); node.name = "nightLight"; node.light = light; node.position = SCNVector3(x, 3.4, -1.5); root.addChildNode(node)
            }
        }
        if isSchool { school(root, classroomTitle: classroomTitle) } else { house(root) }
        door(root, x: 0)
        if floor == 0 { exteriorDoor(root, target: -1, x: 2.5) }
        if floor > 0 { stair(root, x: -4.8, target: floor - 1, up: false) }
        if floor + 1 < floorCount { stair(root, x: 4.8, target: floor + 1, up: true) }
        let visible = occupants.filter { person in displayFloor(for: person) == floor && !playgroundPeople.contains(where: { $0.id == person.id }) }
        for (index, person) in visible.enumerated() {
            figure(root, person: person, index: index)
        }
        if floor == 0 && QueenNavigationDestination.isInside(id, in: snapshot) {
            Self.addVisitingQueen(to: root)
        }
        camera(root)
        scene.isPaused = snapshot.isPaused
        Palette.apply(style: style, weather: .sunny, to: scene)
        return scene
    }

    static func addVisitingQueen(to root: SCNNode) {
        let queen = SCNNode()
        queen.name = "queen"
        queen.position = SCNVector3(3.5, 0, 1.5)
        func part(_ name: String, geometry: SCNGeometry, position: SCNVector3, color: String) {
            let node = SCNNode(geometry: geometry)
            node.name = name
            node.position = position
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            queen.addChildNode(node)
        }
        part("queenBody", geometry: SCNBox(width: 0.4, height: 0.7, length: 0.3, chamferRadius: 0.03),
             position: SCNVector3(0, 0.35, 0), color: "#9772bf")
        part("queenHead", geometry: SCNSphere(radius: 0.22),
             position: SCNVector3(0, 0.9, 0), color: "#f0c9a6")
        part("queenCrown", geometry: SCNBox(width: 0.35, height: 0.13, length: 0.3, chamferRadius: 0.03),
             position: SCNVector3(0, 1.15, 0), color: "#efcb57")
        root.addChildNode(queen)
    }
    private func camera(_ root: SCNNode) {
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = 7; camera.zFar = 100
        let node = SCNNode(); node.name = "mapCamera"; node.camera = camera
        node.position = SCNVector3(10, 11, 16); node.look(at: SCNVector3(0, 0.6, 0)); root.addChildNode(node)
    }
    @discardableResult private func box(_ parent: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.04))
        node.name = name; node.position = SCNVector3(x, y, z); node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        parent.addChildNode(node); return node
    }
    private func exterior(_ root: SCNNode) {
        box(root, "exteriorGround", 12, 0.3, 8, 0, -0.15, 0, "#9fc886")
        box(root, "exteriorFacade", 12, 4, 0.3, 0, 2, -4, isSchool ? "#f4effb" : "#f4e3ce")
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        for x: Float in [-4, 0, 4] {
            let window = box(root, "exteriorWindow", 1.25, 1, 0.1, x, 2.8, -3.8, dark ? "#ffd889" : "#b9e3f5")
            if dark { window.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722") }
        }
        exteriorDoor(root, target: 0, x: 0, z: -3.7)
        if isSchool {
            swing(root, x: -4)
            box(root, "seesawBase", 0.4, 0.6, 0.6, 0, 0.3, 0, "#9b7955")
            let plank = box(root, "seesaw", 2.4, 0.15, 0.5, 0, 0.7, 0, "#e4ad55")
            plank.eulerAngles.z = 0.15
            slide(root, x: 3.5)
        } else {
            box(root, "gardenTable", 1.7, 0.15, 1, -3.8, 0.8, 0, "#a97952")
            for x: Float in [-4.6, -3] { box(root, "gardenSeat", 0.55, 0.4, 0.55, x, 0.2, 1, "#c49b71") }
            box(root, "barbecue", 0.9, 0.6, 0.7, -1.6, 0.75, -0.5, "#44494b")
            box(root, "barbecueLeg", 0.16, 0.7, 0.16, -1.6, 0.35, -0.5, "#555b5d")
            if let house = snapshot.houses.first(where: { $0.id == id }),
               snapshot.workers.contains(where: { house.residentIDs.contains($0.id) && !$0.isDead && $0.kind == .child }) {
                swing(root, x: 1.2)
                slide(root, x: 4)
                box(root, "sandbox", 1.8, 0.25, 1.4, 2.8, 0.12, 2.2, "#e6c994")
            }
        }
    }
    private func exteriorDoor(_ root: SCNNode, target: Int, x: Float, z: Float = 3) {
        let group = SCNNode(); group.name = "select:floor:\(target)"; group.position = SCNVector3(x, 0, z); root.addChildNode(group)
        box(group, "exteriorDoor", 1.2, 2, 0.25, 0, 1, 0, "#b07d4f")
        box(group, "doorHandle", 0.12, 0.12, 0.12, 0.4, 0.9, 0.18, "#f4d79a")
    }
    private func swing(_ root: SCNNode, x: Float) {
        let group = SCNNode(); group.name = "swing"; group.position = SCNVector3(x, 0, 0); root.addChildNode(group)
        for dx: Float in [-1, 1] { box(group, "swingPost", 0.15, 2.2, 0.15, dx, 1.1, 0, "#997b5e") }
        box(group, "swingBeam", 2.2, 0.15, 0.15, 0, 2.2, 0, "#997b5e")
        for dx: Float in [-0.35, 0.35] { box(group, "swingRope", 0.05, 1.3, 0.05, dx, 1.45, 0, "#eae0ca") }
        box(group, "swingSeat", 0.9, 0.12, 0.5, 0, 0.8, 0, "#d88b78")
    }
    private func slide(_ root: SCNNode, x: Float) {
        let group = SCNNode(); group.name = "slide"; group.position = SCNVector3(x, 0, 0); root.addChildNode(group)
        box(group, "slidePlatform", 1, 0.15, 0.8, 0, 1.6, -0.5, "#d9aa67")
        let slope = box(group, "slideSlope", 1, 0.12, 2.6, 0, 0.8, 0.6, "#e48b71")
        slope.eulerAngles.x = -0.55
        for dx: Float in [-0.4, 0.4] { box(group, "slidePost", 0.12, 1.6, 0.12, dx, 0.8, -0.5, "#997b5e") }
    }
    private func house(_ root: SCNNode) {
        if floor == 0 {
            box(root, "kitchen", 2.6, 0.16, 0.8, -3.8, 0.86, -2.7, "#d8b49a")
            for x: Float in [-4.6, -3.8, -3] { box(root, "cupboard", 0.6, 0.65, 0.6, x, 0.45, -2.6, "#ead5b4") }
            box(root, "diningTable", 2.1, 0.18, 1.1, 0, 0.8, -2.1, "#a97952")
            for x: Float in [-0.8, 0.8] { box(root, "tableLeg", 0.14, 0.8, 0.14, x, 0.4, -2.1, "#936944") }
            box(root, "sofa", 2.3, 0.6, 0.8, 3.5, 0.35, -2.3, "#a8b7d4")
            box(root, "sofaBack", 2.3, 0.6, 0.2, 3.5, 0.75, -2.6, "#8d9fbd")
        } else {
            let capacity = snapshot.houses.first(where: { $0.id == id })?.capacity ?? 0
            let bedroomXs: [Float] = floor == 1 ? [-4, 0] : Array([Float(-4), 0, 4].prefix(max(0, min(3, capacity - 3))))
            for x in bedroomXs {
                box(root, "bed", 1.8, 0.4, 2.2, x, 0.25, -2, "#a57d65")
                box(root, "blanket", 1.65, 0.2, 1.6, x, 0.55, -1.8, "#c5b4db")
                box(root, "pillow", 1.2, 0.16, 0.45, x, 0.65, -2.6, "#fff8ed")
                box(root, "curtain", 0.25, 1.15, 0.1, x - 0.7, 2.8, -3.8, "#cba6bb")
                box(root, "curtain", 0.25, 1.15, 0.1, x + 0.7, 2.8, -3.8, "#cba6bb")
            }
            if floor == 1 {
                box(root, "bath", 2.2, 0.5, 1.1, 4, 0.3, -2.1, "#e9f4f4")
                box(root, "bathWater", 1.8, 0.06, 0.8, 4, 0.57, -2.1, "#b9e3f5")
            }
        }
    }
    private func school(_ root: SCNNode, classroomTitle: (String) -> String) {
        for (index, x) in [Float(-4), 0, 4].enumerated() {
            box(root, "blackboard:\(index)", 2.3, 1.2, 0.1, x, 1.7, -3.8, "#3c5a46")
            box(root, "desk", 1.8, 0.16, 0.8, x, 0.75, -1.8, "#b88962")
            box(root, "deskLeg", 0.15, 0.7, 0.15, x, 0.35, -1.8, "#8f6239")
            box(root, "book", 0.4, 0.08, 0.3, x, 0.87, -1.8, "#5b8def")
            if index < 2 { box(root, "classroomDivider", 0.12, 2.2, 2.4, x + 2, 1.1, -2.7, "#d8c6e4") }
            let skill = Self.schoolSkills[floor][index]
            classroomSign(root, index: index, x: x, title: classroomTitle(skill?.rawValue ?? "Leeshoek"))
            let color: String
            switch skill {
            case .woodWorking, .woodGathering: color = "#8caa6b"
            case .ironWorking, .ironGathering: color = "#8394b1"
            case .stoneWorking, .stoneGathering: color = "#aaa6a0"
            case .buildingEfficiency: color = "#d4a15f"
            case .hunting, .farming: color = "#81ae78"
            case .trading: color = "#cb8f7e"
            case .teaching: color = "#9c8ac6"
            case nil: color = "#b0a7bb"
            }
            box(root, "classroomAccessory:\(index)", 0.5, 0.42, 0.42, x + 0.65, 1.06, -1.8, color)
        }
    }
    private func classroomSign(_ root: SCNNode, index: Int, x: Float, title: String) {
        // Mount the plaque above the window, clear of the board and furniture.
        let sign = box(root, "classroomSign:\(index)", 3.65, 0.64, 0.1, x, 3.64, -3.84, "#fff3d4")
        sign.geometry?.firstMaterial?.lightingModel = .constant
        let text = SCNText(string: title, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .bold)
        text.firstMaterial?.diffuse.contents = Palette.color("#26213a")
        text.firstMaterial?.lightingModel = .constant
        let (min, max) = text.boundingBox
        let scale = Swift.min(3.35 / (max.x - min.x), 0.4 / (max.y - min.y))
        let label = SCNNode(geometry: text)
        label.name = "classroomSignText"
        label.scale = SCNVector3(scale, scale, scale)
        label.position = SCNVector3(-(min.x + max.x) * scale / 2, -(min.y + max.y) * scale / 2, 0.06)
        sign.addChildNode(label)
    }
    private func door(_ root: SCNNode, x: Float) {
        let group = SCNNode(); group.name = "schoolStyleDoor"; group.position = SCNVector3(x, 0, 3); root.addChildNode(group)
        box(group, "doorFrame", 1.3, 2, 0.22, 0, 1, 0, "#b07d4f")
        box(group, "doorGlass", 0.95, 1.35, 0.08, 0, 1.15, 0.15, "#dff4ff")
        box(group, "doorHandle", 0.1, 0.1, 0.1, 0.45, 0.8, 0.23, "#f4d79a")
    }
    private func stair(_ root: SCNNode, x: Float, target: Int, up: Bool) {
        let group = SCNNode(); group.name = "select:floor:\(target)"; group.position = SCNVector3(x, 0, 2.5); root.addChildNode(group)
        for i in 0..<4 {
            box(group, "stair", 1.3, 0.15, 0.4, 0, Float(i) * 0.15 + 0.075, Float(i) * (up ? -0.25 : 0.25), "#d2ad71")
        }
        box(group, "rail", 0.1, 0.9, 1, -0.62, 0.5, 0, "#e4c47d")
    }
    private func figure(_ root: SCNNode, person: WorkerView, index: Int) {
        let group = SCNNode(); group.name = "occupant:\(person.id):\(person.activity.rawValue)"
        if isSchool, floor >= 0, person.activity == .studying, let skill = person.studyingSkill,
           let room = Self.schoolSkills[floor].firstIndex(of: skill) {
            group.position = SCNVector3(Float(room) * 4 - 4 + Float(index % 3) * 0.55 - 0.55, 0, -0.8 + Float(index / 9) * 0.55)
        } else if !isSchool && person.activity == .sleeping {
            let bedX: Float = floor == 1 ? (index < 2 ? -4 : 0) : (Float(index / 2) * 4 - 4)
            group.position = SCNVector3(bedX + (index % 2 == 0 ? -0.3 : 0.3), 0.8, -2)
        } else {
            group.position = SCNVector3(Float(index % 8) * 0.65 - 2.3, 0, Float(index / 8) * 0.5 + 0.6)
        }
        if person.kind == .child { group.scale = SCNVector3(0.75, 0.75, 0.75) }
        root.addChildNode(group)
        box(group, "body", 0.4, 0.7, 0.3, 0, 0.35, 0, person.activity == .teaching ? "#8b7cf0" : "#5b8def")
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
        if person.activity == .sleeping { group.eulerAngles.z = .pi / 2 }
        if isSchool && person.activity == .studying {
            box(group, "activityBook", 0.35, 0.08, 0.25, 0.3, 0.5, 0.2, "#e8c35e")
        } else if person.activity == .teaching {
            box(group, "activityPointer", 0.06, 0.8, 0.06, 0.32, 0.55, 0, "#8f6239")
        }
    }
}
