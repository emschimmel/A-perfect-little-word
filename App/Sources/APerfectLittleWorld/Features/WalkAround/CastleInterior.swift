import AppKit
import SwiftUI
import SceneKit
import GameCore

struct CastleLink {
    let target: CastleRoom
    let stair: Bool
}

enum CastlePlace: Hashable {
    case room(CastleRoom)
    case courtyard
    case stable

    var key: String {
        switch self {
        case .room(let room): return room.rawValue
        case .courtyard: return "courtyard"
        case .stable: return "stable"
        }
    }

    init?(key: String) {
        if key == "courtyard" { self = .courtyard }
        else if key == "stable" { self = .stable }
        else if let room = CastleRoom(rawValue: key) { self = .room(room) }
        else { return nil }
    }
}

struct CastlePlaceLink {
    let target: CastlePlace
    let stair: Bool
}

struct CastlePortalAnchor {
    enum Wall {
        case left, right, back
    }

    let wall: Wall
    let x: Float
    let z: Float

    var rotation: CGFloat {
        switch wall {
        case .left: return .pi / 2
        case .right: return -.pi / 2
        case .back: return 0
        }
    }

    /// Arrival is just inside the destination, facing away from its portal.
    var arrival: SCNVector3 {
        switch wall {
        case .left: return SCNVector3(-4.95, 1.58, z)
        case .right: return SCNVector3(4.95, 1.58, z)
        case .back: return SCNVector3(x, 1.58, -2.95)
        }
    }

    var arrivalYaw: CGFloat {
        switch wall {
        case .left: return -.pi / 2
        case .right: return .pi / 2
        case .back: return .pi
        }
    }
}

enum CastleRooms {
    /// Portals have a position on each end, not one shared scene coordinate.
    /// The graph remains the authority for which links exist.
    static func portalAnchor(from source: CastlePlace, to target: CastlePlace) -> CastlePortalAnchor? {
        func left(_ z: Float) -> CastlePortalAnchor { .init(wall: .left, x: -5.9, z: z) }
        func right(_ z: Float) -> CastlePortalAnchor { .init(wall: .right, x: 5.9, z: z) }
        func back(_ x: Float) -> CastlePortalAnchor { .init(wall: .back, x: x, z: -3.9) }
        switch (source, target) {
        case (.room(.kitchen), .room(.diningHall)): return right(1.5)
        case (.room(.diningHall), .room(.kitchen)): return left(1.5)
        case (.room(.diningHall), .room(.throneRoom)): return right(1.5)
        case (.room(.throneRoom), .room(.diningHall)): return left(1.5)
        case (.room(.throneRoom), .courtyard): return right(1.5)
        case (.room(.throneRoom), .room(.balcony)): return left(-1.5)
        case (.room(.throneRoom), .room(.bedroom)): return back(-3)
        case (.room(.throneRoom), .room(.treasury)): return back(3)
        case (.courtyard, .room(.throneRoom)): return left(1.5)
        case (.courtyard, .room(.kitchen)): return right(1.5)
        case (.courtyard, .stable): return left(-1.5)
        case (.courtyard, .room(.staffQuarters)): return right(-1.5)
        case (.courtyard, .room(.dungeon)): return back(-3)
        case (.room(.kitchen), .courtyard): return left(1.5)
        // The stable's cross-aisle and the staff quarters' hallway are the
        // unobstructed approaches to their respective perimeter doors.
        case (.stable, .courtyard): return left(2.7)
        case (.room(.staffQuarters), .courtyard): return left(-0.15)
        case (.room(.dungeon), .courtyard): return right(1.5)
        case (.room(.balcony), .room(.throneRoom)): return back(0)
        case (.room(.bedroom), .room(.throneRoom)),
             (.room(.treasury), .room(.throneRoom)): return left(1.5)
        default: return nil
        }
    }

    static func title(_ room: CastleRoom) -> String {
        switch room {
        case .throneRoom: return "Troonzaal"
        case .kitchen: return "castle.room.kitchen"
        case .diningHall: return "Eetzaal"
        case .balcony: return "castle.room.balcony"
        case .dungeon: return "Kerker"
        case .treasury: return "Schatkamer"
        case .bedroom: return "Slaapkamer"
        case .staffQuarters: return "Personeelsruimte"
        }
    }
    static func links(_ room: CastleRoom) -> [CastleLink] {
        switch room {
        case .throneRoom:
            return [CastleLink(target: .diningHall, stair: false), CastleLink(target: .balcony, stair: true),
                    CastleLink(target: .treasury, stair: true), CastleLink(target: .bedroom, stair: true)]
        case .kitchen: return [CastleLink(target: .diningHall, stair: false)]
        case .diningHall:
            return [CastleLink(target: .throneRoom, stair: false), CastleLink(target: .kitchen, stair: false)]
        case .staffQuarters, .dungeon: return []
        default: return [CastleLink(target: .throneRoom, stair: true)]
        }
    }

    static func title(_ place: CastlePlace, language: Preferences.Language) -> String {
        switch place {
        case .room(let room): return title(room)
        case .courtyard: return AppLocalization.string("Binnenhof", language: language)
        case .stable: return AppLocalization.string("Stal", language: language)
        }
    }

    static func localizedTitle(_ place: CastlePlace, language: Preferences.Language) -> String {
        switch place {
        case .room(let room): return AppLocalization.string(title(room), language: language)
        case .courtyard, .stable: return title(place, language: language)
        }
    }

    static func links(_ place: CastlePlace) -> [CastlePlaceLink] {
        switch place {
        case .courtyard:
            return [CastlePlaceLink(target: .room(.throneRoom), stair: false),
                    CastlePlaceLink(target: .room(.kitchen), stair: false),
                    CastlePlaceLink(target: .stable, stair: false),
                    CastlePlaceLink(target: .room(.staffQuarters), stair: false),
                    CastlePlaceLink(target: .room(.dungeon), stair: true)]
        case .stable:
            return [CastlePlaceLink(target: .courtyard, stair: false)]
        case .room(let room):
            var result = links(room).map { CastlePlaceLink(target: .room($0.target), stair: $0.stair) }
            switch room {
            case .throneRoom:
                result.append(CastlePlaceLink(target: .courtyard, stair: false))
            case .kitchen, .staffQuarters, .dungeon:
                result.append(CastlePlaceLink(target: .courtyard, stair: room == .dungeon))
            default:
                break
            }
            return result
        }
    }
}

enum CastleStaffPresentation {
    static func groomPlace(snapshot: WorldSnapshot) -> CastlePlace {
        guard let keeper = snapshot.castle.stable?.keeper else { return .room(.staffQuarters) }
        return keeper.location == .stable ? .stable : .room(keeper.bedroomRoom)
    }

    static func carriageHorsesAtHome(snapshot: WorldSnapshot) -> Bool {
        guard let horses = snapshot.castle.stable?.horses.filter({ $0.homeStall <= 2 }), horses.count == 2 else {
            return false
        }
        return horses.allSatisfy { $0.location == .stable }
    }

    struct Person {
        let role: StaffRole
        let index: Int
    }

    static func staff(in room: CastleRoom, snapshot: WorldSnapshot) -> [Person] {
        let queenInside = snapshot.castle.queenPosition == nil &&
            (snapshot.castle.queenTargetBuildingID == nil || snapshot.castle.queenTargetBuildingID == snapshot.castle.id)
        let queenRoom = queenInside ? snapshot.castle.queenRoom : CastleRoom.throneRoom
        let guardRooms: [CastleRoom] = [queenRoom, .throneRoom, .balcony, .treasury]
        let servantRooms: [CastleRoom] = [.kitchen, .diningHall, .throneRoom]
        var counts: [StaffRole: Int] = [:]
        var result: [Person] = []
        for roomData in snapshot.castle.rooms {
            for group in roomData.staff {
                for _ in 0..<max(0, group.count) {
                    let index = counts[group.role, default: 0]
                    counts[group.role] = index + 1
                    let destination: CastleRoom
                    switch group.role {
                    case .guardDuty: destination = guardRooms[index % guardRooms.count]
                    case .servant: destination = servantRooms[index % servantRooms.count]
                    case .chef, .prisoner: destination = roomData.room
                    }
                    if destination == room { result.append(Person(role: group.role, index: index)) }
                }
            }
        }
        return result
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
    @Environment(\.popupDismiss) private var popupDismiss
    let openQueenDestination: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                EditableTableName(name: controller.snapshot.queen.name, enabled: controller.canRenameVillage) {
                    controller.renameQueen($0).message
                }.font(.title2.bold()).frame(width: 200, alignment: .leading)
                Spacer()
                PopupCloseButton {
                    if let popupDismiss { popupDismiss() } else { dismiss() }
                }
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
    @Environment(\.popupDismiss) private var popupDismiss
    @State private var room: CastleRoom
    @State private var showingStable = false
    @State private var showingCourtyard = false
    @State private var cameraReset = 0

    init(controller: EngineController, style: VisualStyle, initialRoom: CastleRoom = .throneRoom,
         openQueenDestination: @escaping (QueenNavigationDestination) -> Void) {
        self.controller = controller
        self.style = style
        self.openQueenDestination = openQueenDestination
        _room = State(initialValue: initialRoom)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            EntityEditor(controller: controller, id: snapshot.castle.id, isWorker: false,
                         currentName: snapshot.castle.name, appearance: snapshot.castle.appearance,
                         typeLabel: preferences.text("main"),
                         close: { if let popupDismiss { popupDismiss() } else { dismiss() } })
                .fixedSize(horizontal: false, vertical: true)
            Text(placeTitle(place))
                .foregroundStyle(.secondary)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    interior
                    overview
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(18).frame(minWidth: 760, idealWidth: 800, minHeight: 550, idealHeight: 750)
    }

    private var place: CastlePlace {
        if showingStable { return .stable }
        if showingCourtyard { return .courtyard }
        return .room(room)
    }

    private func placeTitle(_ place: CastlePlace) -> String {
        preferences.text(CastleRooms.title(place, language: preferences.language))
    }

    private func navigate(_ target: CastlePlace) {
        guard CastleRooms.links(place).contains(where: { $0.target == target }) else { return }
        switch target {
        case .stable: showingStable = true; showingCourtyard = false
        case .courtyard: showingStable = false; showingCourtyard = true
        case .room(let targetRoom):
            room = targetRoom
            showingStable = false
            showingCourtyard = false
        }
    }

    private var interior: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(preferences.text("ui.castle.navigationHint")).font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                HStack {
                    ForEach(CastleRooms.links(place), id: \.target) { link in
                        Button("\(preferences.text(link.stair ? "Trap" : "Deur")): \(placeTitle(link.target))") { navigate(link.target) }
                    }
                }
            }
            CastleRoomScene(snapshot: snapshot, style: style, place: place, onNavigate: navigate)
            .id("inside-\(place.key)-\(cameraReset)")
            .overlay(alignment: .bottomTrailing) {
                InteriorViewControls(language: preferences.language) { cameraReset += 1 }
            }
            .frame(height: 360).clipShape(RoundedRectangle(cornerRadius: 12))
            if place == .room(.treasury), let treasury = snapshot.castle.rooms.first(where: { $0.room == .treasury }) {
                Text("\(preferences.text("Schatkisten")): \(treasury.chestCount) · \(preferences.text("castle.treasury.income")): \(AppLocalization.format("castle.treasury.coins", language: preferences.language, snapshot.queen.moneyEarnedTotal))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if place == .room(.throneRoom) {
                Text(AppLocalization.string("Het publiek is decoratief en bestaat niet uit gesimuleerde bewoners.", language: preferences.language))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if place == .stable, let stable = snapshot.castle.stable {
                let keeperLocation = stable.keeper.location == .stable
                    ? (AppLocalization.string("stal", language: preferences.language))
                    : preferences.text(CastleRooms.title(stable.keeper.bedroomRoom))
                Text(AppLocalization.format("castle.stable.summary",
                                            language: preferences.language,
                                            stable.horses.count, keeperLocation))
                    .font(.caption).foregroundStyle(.secondary)
            } else if place == .stable {
                Text(AppLocalization.string("Stalgegevens ontbreken in deze oudere opslag.", language: preferences.language))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 8) {
            BuildingDetailTables {
                DetailTablePanel(AppLocalization.string("Personen", language: preferences.language)) {
                    peopleTable
                }
            } trailing: {
                DetailTablePanel(AppLocalization.string("Inkomsten, uitgaven en voorraad", language: preferences.language)) {
                    financesTable
                }
            }
            strictnessControl
            Text(AppLocalization.string("Alleen de voedselvoorraad van de koningin is beschikbaar; personeel is illustratief.", language: preferences.language))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private var strictnessControl: some View {
        let levels = QueenStrictness.allCases
        let level = snapshot.queen.strictness
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(preferences.text("castle.strictness.label")): \(preferences.text(level.rawValue))")
                .font(.headline)
            Slider(value: Binding(
                get: { Double(levels.firstIndex(of: snapshot.queen.strictness) ?? 0) },
                set: { controller.setQueenStrictness(levels[min(levels.count - 1, max(0, Int($0.rounded())))]) }
            ), in: 0...Double(levels.count - 1), step: 1)
                .disabled(!controller.canEditRisk)
                .accessibilityLabel(preferences.text("castle.strictness.label"))
                .accessibilityValue(preferences.text(level.rawValue))
            HStack {
                Text(preferences.text(levels.first!.rawValue))
                Spacer()
                Text(preferences.text(levels.last!.rawValue))
            }.font(.caption).foregroundStyle(.secondary)
        }
    }

    private var financesTable: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Text(preferences.text("castle.finance.income"))
                Text(AppLocalization.format("castle.finance.coins", language: preferences.language, snapshot.queen.moneyEarnedTotal))
            }
            GridRow {
                Text(AppLocalization.string("Totale uitgaven", language: preferences.language))
                Text(AppLocalization.format("castle.finance.coins", language: preferences.language, snapshot.queen.moneySpentTotal))
            }
            GridRow {
                Text(AppLocalization.string("Uitgaven vandaag", language: preferences.language))
                Text(AppLocalization.format("castle.finance.coins", language: preferences.language, snapshot.queen.spentToday))
            }
            GridRow {
                Text(preferences.text("castle.queen.food"))
                Text("\(snapshot.queen.food)")
            }
        }
    }

    private var peopleTable: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 8) {
            GridRow {
                Label(preferences.text("castle.queen.label"), systemImage: "crown.fill")
                Button {
                    guard let destination = QueenNavigationDestination.resolve(in: snapshot) else { return }
                    if case let .castle(targetRoom) = destination {
                        room = targetRoom
                        showingStable = false
                        showingCourtyard = false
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
                    Label(preferences.text("castle.jester.label"), systemImage: "theatermasks")
                    Button(preferences.text(CastleRooms.title(jester.room))) {
                        room = jester.room
                        showingStable = false
                        showingCourtyard = false
                    }
                }
            }
            GridRow {
                Label(AppLocalization.string("Paardenverzorger", language: preferences.language), systemImage: "figure.equestrian.sports")
                Button(placeTitle(CastleStaffPresentation.groomPlace(snapshot: snapshot))) {
                    switch CastleStaffPresentation.groomPlace(snapshot: snapshot) {
                    case .stable: showingStable = true; showingCourtyard = false
                    case .courtyard: showingStable = false; showingCourtyard = true
                    case .room(let targetRoom):
                        room = targetRoom
                        showingStable = false
                        showingCourtyard = false
                    }
                }
            }
            ForEach(snapshot.workers.filter { !$0.isDead && $0.insideBuildingID == snapshot.castle.id }) { worker in
                GridRow {
                    Label(worker.name, systemImage: "person.fill")
                    Text(AppLocalization.string("In het kasteel · kamer onbekend", language: preferences.language))
                        .foregroundStyle(.secondary)
                }
            }
            ForEach(snapshot.castle.rooms) { roomData in
                let staff = CastleStaffPresentation.staff(in: roomData.room, snapshot: snapshot)
                ForEach([StaffRole.chef, .guardDuty, .servant, .prisoner], id: \.rawValue) { role in
                    let count = staff.filter { $0.role == role }.count
                    if count > 0 {
                        GridRow {
                            Label("\(count) × \(staffTitle(role))", systemImage: staffIcon(role))
                            Button(preferences.text(CastleRooms.title(roomData.room))) {
                                room = roomData.room
                                showingStable = false
                            }
                        }
                    }
                }
            }
        }
    }

    private func staffTitle(_ role: StaffRole) -> String {
        switch role {
        case .chef: return AppLocalization.string("koks", language: preferences.language)
        case .guardDuty: return AppLocalization.string("bewakers", language: preferences.language)
        case .servant: return AppLocalization.string("bedienden", language: preferences.language)
        case .prisoner: return AppLocalization.string("gevangenen", language: preferences.language)
        }
    }

    private func staffIcon(_ role: StaffRole) -> String {
        switch role {
        case .chef: return "fork.knife"
        case .guardDuty: return "shield.fill"
        case .servant: return "person.fill"
        case .prisoner: return "lock.fill"
        }
    }
}

struct CastleRoomScene: NSViewRepresentable {
    @EnvironmentObject private var preferences: Preferences
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let place: CastlePlace
    var showingStable: Bool { place == .stable }
    var showingCourtyard: Bool { place == .courtyard }
    let onNavigate: (CastlePlace) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var key = "" }
    func makeNSView(context: Context) -> MapSceneView {
        let view = MapSceneView(); view.allowsCameraControl = false; view.isPlaying = true; view.antialiasingMode = .multisampling4X
        view.minimumZoom = 3; view.maximumZoom = 20
        return view
    }
    func updateNSView(_ view: MapSceneView, context: Context) {
        view.onSelect = { value in
            if let value, let target = CastlePlace(key: value) { onNavigate(target) }
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let key = place.key + style.rawValue + preferences.language.rawValue + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        guard key != context.coordinator.key else { return }
        context.coordinator.key = key
        let previous = view.pointOfView
        let room: CastleRoom = { if case .room(let room) = place { return room }; return .kitchen }()
        let newScene = CastleInteriorBuilder(snapshot: snapshot, style: style, room: room,
            roomTitle: preferences.text(CastleRooms.title(place, language: preferences.language)),
            language: preferences.language,
            showingStable: place == .stable, showingCourtyard: place == .courtyard).build()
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
    var roomTitle: String? = nil
    var language: Preferences.Language = .defaultLanguage
    var showsIllustrativeStaff = true
    var showingStable = false
    var showingCourtyard = false
    var isWalkMode = false

    private var place: CastlePlace {
        if showingStable { return .stable }
        if showingCourtyard { return .courtyard }
        return .room(room)
    }

    private var isSleepTime: Bool {
        snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 22.0 / 24
    }

    private var isTowerRoom: Bool {
        !showingStable && !showingCourtyard && (room == .bedroom || room == .treasury)
    }

    private func descends(to target: CastlePlace) -> Bool {
        switch (place, target) {
        case (.courtyard, .room(.dungeon)),
             (.room(.bedroom), .room(.throneRoom)),
             (.room(.treasury), .room(.throneRoom)):
            return true
        default:
            return false
        }
    }

    private var queenIsSittingOnThrone: Bool {
        // Snapshot activity values are canonical English keys; Preferences.text
        // translates them for display. Unknown values must not imply a pose.
        snapshot.castle.queenActivityText == "Sitting on the throne" &&
            snapshot.castle.queenRoom == .throneRoom &&
            snapshot.castle.queenPosition == nil &&
            (snapshot.castle.queenTargetBuildingID == nil ||
             snapshot.castle.queenTargetBuildingID == snapshot.castle.id)
    }

    func build() -> SCNScene {
        let scene = SCNScene(); let root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        scene.background.contents = Palette.color(dark ? "#263b60" : "#b4d9e8")
        let links = CastleRooms.links(place)
        let anchors = links.compactMap { CastleRooms.portalAnchor(from: place, to: $0.target) }
        let descendingAnchor = links.first(where: { $0.stair && descends(to: $0.target) })
            .flatMap { CastleRooms.portalAnchor(from: place, to: $0.target) }
        roomFloor(root, descendingAnchor: descendingAnchor)
        roomWalls(root, anchors: anchors)
        if showingCourtyard { courtyardGate(root) }
        if isWalkMode && (place == .courtyard || place == .stable ||
                          place == .room(.kitchen) || place == .room(.diningHall) ||
                          place == .room(.throneRoom) || place == .room(.staffQuarters) ||
                          place == .room(.dungeon) || isTowerRoom) {
            box(root, 12, 4, 0.2, 0, 2, 4, portalWallColor).name = "castlePerimeterWall"
        }
        if isTowerRoom { decorateTowerArchitecture(root, dark: dark) }
        if isWalkMode && isTowerRoom {
            let ceiling = SCNCylinder(radius: 5.7, height: 0.18)
            ceiling.radialSegmentCount = 8
            ceiling.firstMaterial?.diffuse.contents = Palette.color(portalWallColor)
            let node = SCNNode(geometry: ceiling)
            node.name = "towerCeiling"
            node.position = SCNVector3(0, 4.09, 0)
            node.scale = SCNVector3(1.5, 1, 1)
            root.addChildNode(node)
        }
        if isWalkMode && [.stable, .room(.kitchen), .room(.diningHall),
                          .room(.throneRoom), .room(.staffQuarters), .room(.dungeon)].contains(place) {
            box(root, 12, 0.18, 8, 0, 4.09, 0, portalWallColor).name = "castleCeiling"
        }
        if room != .balcony && room != .dungeon && !showingStable && !showingCourtyard {
            if isTowerRoom {
                let rug = SCNNode(geometry: SCNCylinder(radius: 2.5, height: 0.04))
                rug.name = "towerRug"
                rug.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b84f56")
                rug.scale = SCNVector3(1.25, 1, 0.6)
                rug.position = SCNVector3(0, 0.03, -0.5)
                root.addChildNode(rug)
            } else {
                box(root, 10.8, 0.04, 3.2, 0, 0.03, -0.5, "#b84f56")
                for x: Float in [-4.5, 4.5] {
                    box(root, 0.8, 1.5, 0.07, x, 2.6, -3.86, "#ba6577")
                    box(root, 0.08, 3.8, 0.09, x + 0.52, 1.9, -3.86, "#d8b15e")
                }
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
        if showingStable {
            decorateStable(root)
        } else if showingCourtyard {
            decorateCourtyard(root, dark: dark)
        } else {
            decorate(root, dark: dark)
        }
        roomSign(root, title: roomTitle ?? CastleRooms.title(place, language: .defaultLanguage))
        for link in links {
            guard let anchor = CastleRooms.portalAnchor(from: place, to: link.target) else { continue }
            navigation(root, anchor: anchor, link: link)
        }
        let queenIsHere = !showingStable && !showingCourtyard &&
            snapshot.castle.queenPosition == nil && snapshot.castle.queenRoom == room &&
            (snapshot.castle.queenTargetBuildingID == nil || snapshot.castle.queenTargetBuildingID == snapshot.castle.id)
        if queenIsHere {
            let queen = figure(root, x: room == .diningHall ? -3.2 : -0.6,
                               z: -1.0, clothes: "#9772bf", crown: true)
            queen.name = "queen"
            if room == .throneRoom && queenIsSittingOnThrone {
                seatQueen(queen, at: SCNVector3(0, 0.5, -2.6))
            } else if room == .diningHall && snapshot.castle.queenActivityText == "Eating" {
                seatQueen(queen, at: SCNVector3(0, 0.34, -0.1))
                queen.eulerAngles.y = .pi
                animateQueenMeal(queen)
                let food = SCNNode(geometry: SCNSphere(radius: 0.13))
                food.name = "queenMeal"
                food.geometry?.firstMaterial?.diffuse.contents = Palette.color("#bd875a")
                food.scale = SCNVector3(1, 0.45, 0.8)
                food.position = SCNVector3(0, 1.15, -0.85)
                root.addChildNode(food)
            } else if room == .bedroom && isSleepTime {
                queen.position = SCNVector3(0, 0.93, -1.5)
                queen.eulerAngles.x = -.pi / 2
            }
        }
        if !showingStable && !showingCourtyard && snapshot.castle.jester?.room == room {
            let jester = figure(root, x: room == .diningHall ? 3.2 : 0.7,
                                z: -1.0, clothes: "#cf6584", crown: false)
            jester.name = "jester"
            if showsIllustrativeStaff && snapshot.castle.jester?.animation != nil && !queenIsHere,
               let staff = CastleStaffPresentation.staff(in: room, snapshot: snapshot).first {
                let position = staffPosition(index: staff.index, role: staff.role)
                jester.position = staff.role == .prisoner && room == .dungeon
                    ? SCNVector3(position.x, 0, -0.7)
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
                    // Illustrative placement on one of the back-row beds.
                    jester.position = SCNVector3(4.5, 0.58, -2.15)
                    jester.eulerAngles.x = -.pi / 2
                }
            }
        }
        for staff in showsIllustrativeStaff && !showingStable && !showingCourtyard
            ? CastleStaffPresentation.staff(in: room, snapshot: snapshot) : [] {
            let position = staffPosition(index: staff.index, role: staff.role)
            let person = figure(root, x: Float(position.x), z: Float(position.z),
                                clothes: staff.role == .guardDuty ? "#66819e" : (staff.role == .chef ? "#eee9dc" : "#d0b595"),
                                crown: false)
            person.name = "staff:\(staff.role.rawValue)"
            decorateStaff(person, role: staff.role, index: staff.index)
        }
        if showsIllustrativeStaff && place == CastleStaffPresentation.groomPlace(snapshot: snapshot) {
            let inStable = showingStable
            let groom = figure(root, x: inStable ? 2.2 : 4.5, z: inStable ? -0.65 : 2.25,
                               clothes: "#728252", crown: false)
            groom.name = "staff:horseGroom"
            if !inStable {
                groom.position.y = 0.58
                groom.eulerAngles.x = -.pi / 2
            } else {
                groom.eulerAngles.y = .pi
                groom.childNode(withName: "arm:1", recursively: false)?.eulerAngles.x = -0.55
            }
        }
        let camera = SCNCamera(); camera.usesOrthographicProjection = true; camera.orthographicScale = room == .balcony ? 8.5 : 7; camera.zFar = 100
        let cameraNode = SCNNode(); cameraNode.name = "mapCamera"; cameraNode.camera = camera
        cameraNode.position = SCNVector3(10, 11, 16); cameraNode.look(at: SCNVector3(0, 0.6, room == .balcony ? 1.4 : 0))
        root.addChildNode(cameraNode)
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        Palette.apply(style: style, weather: .sunny, to: scene)
        return scene
    }
    private func staffPosition(index: Int, role: StaffRole) -> SCNVector3 {
        if role == .prisoner && room == .dungeon {
            let cell: Float = index % 2 == 0 ? -2.65 : 2.65
            return SCNVector3(cell + Float(index / 2 % 3 - 1) * 0.45, 0, -2.3)
        }
        if role == .chef && room == .kitchen {
            return SCNVector3(Float(index % 3 - 1) * 0.8, 0, -2.0)
        }
        if role == .guardDuty {
            return SCNVector3(index.isMultiple(of: 2) ? -3.8 : 3.8, 0, 0.4 + Float(index / 2) * 0.8)
        }
        if role == .servant {
            let phase = VisualMovement.phase(minute: VisualMovement.minute(snapshot),
                                             rate: 0.08, offset: Double(index) * 2.1)
            return SCNVector3(Float(sin(phase)) * 2.6, 0, 1.1 + Float(index % 2) * 0.5)
        }
        return SCNVector3(Float(index % 8) * 1.25 - 4.375, 0, 0.2 + Float(index / 8) * 0.6)
    }

    /// Restaurant kitchens reuse the castle furnishings and three illustrative
    /// cooks. They are scene decoration, not residents or production state.
    func addIllustrativeRestaurantKitchen(to root: SCNNode) {
        guard room == .kitchen else { return }
        decorate(root, dark: false)
        for index in 0..<3 {
            let position = staffPosition(index: index, role: .chef)
            let cook = figure(root, x: Float(position.x), z: Float(position.z),
                              clothes: "#eee9dc", crown: false)
            cook.name = "staff:\(StaffRole.chef.rawValue)"
            decorateStaff(cook, role: .chef, index: index)
        }
    }

    private func decorateStaff(_ person: SCNNode, role: StaffRole, index: Int) {
        switch role {
        case .chef:
            box(person, 0.43, 0.20, 0.36, 0, 1.18, 0, "#f7f4e8").name = "chefHat"
            if let arm = person.childNode(withName: "arm:1", recursively: false) {
                box(arm, 0.08, 0.55, 0.08, 0.02, 0.08, 0.36, "#a16c40").name = "cookingSpoon"
                arm.eulerAngles.x = -0.9
                let stir = SCNAction.repeatForever(.sequence([
                    .rotateBy(x: -0.3, y: 0, z: 0.12, duration: 0.45),
                    .rotateBy(x: 0.3, y: 0, z: -0.12, duration: 0.45)
                ]))
                stir.speed = CGFloat(snapshot.speed)
                arm.runAction(stir, forKey: "chefStir")
            }
            person.eulerAngles.y = .pi
            if let arm = person.childNode(withName: "arm:-1", recursively: false) {
                arm.eulerAngles.x = -0.5
                let work = SCNAction.repeatForever(.sequence([
                    .rotateBy(x: -0.2, y: 0, z: 0, duration: 0.6),
                    .rotateBy(x: 0.2, y: 0, z: 0, duration: 0.6)
                ]))
                work.speed = CGFloat(snapshot.speed)
                arm.runAction(work, forKey: "chefWork")
            }
        case .guardDuty:
            box(person, 0.10, 0.95, 0.10, 0.35, 0.55, 0, "#a7b3bd").name = "guardSword"
            box(person, 0.35, 0.08, 0.12, 0.35, 0.35, 0, "#d5ad50")
            box(person, 0.46, 0.13, 0.36, 0, 1.1, 0, "#879cac").name = "guardHelmet"
        case .servant:
            let walkPhase = VisualMovement.phase(minute: VisualMovement.minute(snapshot),
                                                 rate: 0.24, offset: Double(index) * 1.7)
            let step = sin(walkPhase)
            person.childNode(withName: "leg:1", recursively: false)?.eulerAngles.x = CGFloat(step * 0.35)
            person.childNode(withName: "leg:-1", recursively: false)?.eulerAngles.x = CGFloat(-step * 0.35)
            person.childNode(withName: "arm:1", recursively: false)?.eulerAngles.x = CGFloat(-step * 0.25)
            person.childNode(withName: "arm:-1", recursively: false)?.eulerAngles.x = CGFloat(step * 0.25)
            let travelPhase = VisualMovement.phase(minute: VisualMovement.minute(snapshot),
                                                   rate: 0.08, offset: Double(index) * 2.1)
            person.eulerAngles.y = cos(travelPhase) >= 0 ? .pi / 2 : -.pi / 2
        case .prisoner:
            break
        }
    }
    private func seatQueen(_ queen: SCNNode, at position: SCNVector3) {
        queen.position = position
        for side: Float in [-1, 1] {
            if let leg = queen.childNode(withName: side < 0 ? "leg:-1" : "leg:1", recursively: false) {
                leg.position = SCNVector3(side * 0.11, 0.14, 0.26)
                leg.eulerAngles.x = .pi / 2
            }
            box(queen, 0.14, 0.34, 0.16, side * 0.11, -0.06, 0.39, "#64564e").name = "seatedShin"
            if let shoe = queen.childNode(withName: side < 0 ? "shoe:-1" : "shoe:1", recursively: false) {
                shoe.position = SCNVector3(side * 0.11, -0.24, 0.43)
            }
            if let arm = queen.childNode(withName: side < 0 ? "arm:-1" : "arm:1", recursively: false) {
                arm.eulerAngles.z = CGFloat(side) * -0.4
            }
        }
    }

    private func animateQueenMeal(_ queen: SCNNode) {
        guard let arm = queen.childNode(withName: "arm:1", recursively: false),
              let hand = queen.childNode(withName: "hand:1", recursively: false) else { return }
        let shoulder = SCNNode()
        shoulder.position = SCNVector3(0.27, 0.70, 0)
        queen.addChildNode(shoulder)
        arm.removeFromParentNode()
        arm.position = SCNVector3(0, -0.22, 0)
        arm.eulerAngles = SCNVector3Zero
        shoulder.addChildNode(arm)
        hand.removeFromParentNode()
        hand.position = SCNVector3(0, -0.27, 0)
        arm.addChildNode(hand)
        let movement = SCNAction.repeatForever(.sequence([
            .rotateTo(x: -1.65, y: 0, z: 0, duration: 1.0),
            .rotateTo(x: -0.45, y: 0, z: 0, duration: 1.0)
        ]))
        movement.speed = CGFloat(snapshot.speed)
        shoulder.runAction(movement)
    }
    @discardableResult private func box(_ parent: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ x: Float, _ y: Float, _ z: Float, _ hex: String) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.04))
        node.geometry?.firstMaterial?.diffuse.contents = Palette.color(hex)
        node.position = SCNVector3(x, y, z); parent.addChildNode(node); return node
    }

    private var portalWallColor: String {
        if showingCourtyard { return "#b9a784" }
        if showingStable { return "#9d784f" }
        if room == .dungeon { return "#77757b" }
        if isTowerRoom { return "#c9bba3" }
        return "#e6d5b8"
    }

    private func roomFloor(_ root: SCNNode, descendingAnchor: CastlePortalAnchor?) {
        let front: Float = isWalkMode && place == .room(.balcony) ? 1.7 : 4
        func floor(_ minX: Float, _ maxX: Float, _ minZ: Float, _ maxZ: Float) {
            guard maxX > minX, maxZ > minZ else { return }
            box(root, CGFloat(maxX - minX), 0.3, CGFloat(maxZ - minZ),
                (minX + maxX) / 2, -0.15, (minZ + maxZ) / 2, "#aa8560")
        }
        guard let anchor = descendingAnchor else {
            floor(-6, 6, -4, front)
            return
        }
        switch anchor.wall {
        case .left:
            floor(-4.55, 6, -4, front)
            floor(-6, -4.55, -4, anchor.z - 0.7)
            floor(-6, -4.55, anchor.z + 0.7, front)
        case .right:
            floor(-6, 4.55, -4, front)
            floor(4.55, 6, -4, anchor.z - 0.7)
            floor(4.55, 6, anchor.z + 0.7, front)
        case .back:
            floor(-6, 6, -2.55, front)
            floor(-6, anchor.x - 0.7, -4, -2.55)
            floor(anchor.x + 0.7, 6, -4, -2.55)
        }
    }

    private func decorateTowerArchitecture(_ root: SCNNode, dark: Bool) {
        // Angled upper corners suggest the inside of a polygonal tower while
        // keeping the existing floor, furnishings and portal approaches clear.
        for side: Float in [-1, 1] {
            let corner = box(root, 2.5, 2.0, 0.2, side * 4.95, 3, -3.05, "#c9bba3")
            corner.name = "towerAngledWall"
            corner.eulerAngles.y = CGFloat(side) * -.pi / 4
            let rim = box(root, 2.5, 0.16, 0.27, side * 4.95, 3.83, -3.05, "#a99a82")
            rim.name = "towerStoneRim"
            rim.eulerAngles.y = corner.eulerAngles.y
            let frame = box(root, 0.75, 1.55, 0.10, side * 3.0, 1.225, -3.84, "#8f806d")
            frame.name = "towerWindowFrame"
            let glass = box(root, 0.53, 1.28, 0.08, side * 3.0, 1.36, -3.76,
                            dark ? "#e5ba76" : "#86afcf")
            glass.name = "towerWindow"
            if dark { glass.geometry?.firstMaterial?.emission.contents = Palette.color("#8a5c25") }
            box(root, 0.06, 1.28, 0.07, side * 3.0, 1.36, -3.69, "#8f806d")
            box(root, 0.53, 0.06, 0.07, side * 3.0, 1.36, -3.69, "#8f806d")
        }
        box(root, 8.5, 0.16, 0.14, 0, 3.85, -3.85, "#a99a82").name = "towerStoneRim"
    }

    private func roomWalls(_ root: SCNNode, anchors: [CastlePortalAnchor]) {
        let walls: [CastlePortalAnchor.Wall] = isWalkMode && place == .room(.balcony)
            ? [.back] : [.back, .left, .right]
        for wall in walls {
            let horizontal = wall == .back
            let limit: Float = horizontal ? 6 : 4
            var openings = anchors.filter { $0.wall == wall }
                .map { (center: horizontal ? $0.x : $0.z, halfWidth: Float(0.7), height: CGFloat(2.05)) }
            if showingCourtyard && wall == .back {
                openings.append((center: 0, halfWidth: 1.4, height: 2.8))
            }
            openings.sort { $0.center < $1.center }
            var start = -limit
            func segment(_ lower: Float, _ upper: Float, height: CGFloat, y: Float) {
                guard upper > lower else { return }
                let center = (lower + upper) / 2
                let length = CGFloat(upper - lower)
                let node = horizontal
                    ? box(root, length, height, 0.2, center, y, -4, portalWallColor)
                    : box(root, 0.2, height, length, wall == .left ? -6 : 6, y, center, portalWallColor)
                node.name = "castlePerimeterWall"
                // This is the camera-facing cutaway wall. It still blocks Walk,
                // but does not hide the furnishings in the popup overview.
                if wall == .right && !isWalkMode {
                    node.geometry?.firstMaterial?.transparency = 0.28
                }
            }
            for opening in openings {
                segment(start, opening.center - opening.halfWidth, height: 4, y: 2)
                segment(opening.center - opening.halfWidth, opening.center + opening.halfWidth,
                        height: 4 - opening.height, y: Float((4 + opening.height) / 2))
                start = opening.center + opening.halfWidth
            }

            segment(start, limit, height: 4, y: 2)
        }
    }
    private func courtyardGate(_ root: SCNNode) {
        let gate = SCNNode()
        gate.name = "castleCourtyardExit"
        gate.position = SCNVector3(0, 0, -3.9)
        root.addChildNode(gate)
        for side: Float in [-1, 1] {
            box(gate, 1.4, 2.8, 0.12, side * 0.7, 1.4, 0.04, "#93643f").name = "courtyardGateLeaf"
            for y: Float in [0.5, 1.4, 2.3] {
                box(gate, 1.32, 0.09, 0.08, side * 0.7, y, 0.13, "#cfad6d")
            }
            box(gate, 0.12, 0.18, 0.08, side * 0.16, 1.4, 0.16, "#e5c46e")
        }
        box(gate, 2.85, 0.2, 0.25, 0, 2.7, 0, "#b49771")
        destinationSign(gate, title: AppLocalization.string("castle.exit.outside", language: language), y: 3.02)
    }

    private func roomSign(_ root: SCNNode, title: String) {
        let sign = box(root, 3.65, 0.64, 0.1, 0, 3.64, -3.84, "#fff3d4")
        sign.name = "castleRoomSign"
        sign.geometry?.firstMaterial?.lightingModel = .constant
        let text = SCNText(string: title, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .bold)
        text.firstMaterial?.diffuse.contents = Palette.color("#26213a")
        text.firstMaterial?.lightingModel = .constant
        let (minPoint, maxPoint) = text.boundingBox
        let width = maxPoint.x - minPoint.x
        let height = maxPoint.y - minPoint.y
        guard width > 0, height > 0 else { return }
        let scale = Swift.min(3.35 / width, 0.4 / height)
        let label = SCNNode(geometry: text)
        label.name = "castleRoomSignText"
        label.scale = SCNVector3(scale, scale, scale)
        label.position = SCNVector3(-(minPoint.x + maxPoint.x) * scale / 2,
                                    -(minPoint.y + maxPoint.y) * scale / 2, 0.06)
        sign.addChildNode(label)
    }
    private func navigation(_ root: SCNNode, anchor: CastlePortalAnchor, link: CastlePlaceLink) {
        let group = SCNNode(); group.name = "select:" + link.target.key
        group.position = SCNVector3(anchor.x, 0, anchor.z)
        group.eulerAngles.y = anchor.rotation
        root.addChildNode(group)
        let hitTarget = SCNNode(geometry: SCNPlane(width: 1.3, height: 2.0))
        hitTarget.name = "castlePortalHitTarget"
        hitTarget.position = SCNVector3(0, 1, 0.31)
        hitTarget.geometry?.firstMaterial?.diffuse.contents = NSColor.clear
        hitTarget.geometry?.firstMaterial?.transparency = 0.001
        hitTarget.geometry?.firstMaterial?.isDoubleSided = true
        hitTarget.geometry?.firstMaterial?.writesToDepthBuffer = false
        group.addChildNode(hitTarget)
        destinationSign(group, title: CastleRooms.localizedTitle(link.target, language: language))
        if link.stair {
            let down = descends(to: link.target)
            let bottom: Float = down ? -0.82 : 0
            let height = CGFloat(2.05 - bottom)
            let centerY = (2.05 + bottom) / 2
            box(group, 1.5, height, 0.12, 0, centerY, -0.2, portalWallColor)
                .name = "castleStairBackWall"
            if isWalkMode {
                // Above the floor, close only the recess behind the room-facing
                // wall plane (local z = 0), not the stairs out in the room.
                for side: Float in [-0.75, 0.75] {
                    box(group, 0.1, 2.05, 0.26, side, 1.025, -0.13, portalWallColor)
                        .name = "castleStairSideWall"
                    if down {
                        // Keep the full-depth lining inside the floor cutout.
                        box(group, 0.1, CGFloat(-bottom), 1.6, side, bottom / 2, 0.6, portalWallColor)
                            .name = "castleStairSideWall"
                    }
                }
                box(group, 1.5, 0.12, 0.26, 0, 2.11, -0.13, portalWallColor)
                    .name = "castleStairCeiling"
            }
            if down {
                box(group, 1.38, 0.08, 1.45, 0, -0.75, 0.625, "#655a50").name = "descendingStairWell"
            }
            for i in 0..<4 {
                let y = down ? -0.375 + Float(i) * 0.15 : Float(3 - i) * 0.15 + 0.075
                let z = Float(i) * 0.25 + (down ? 0.4 : 0)
                box(group, 1.3, 0.15, 0.4, 0, y, z, "#d2ad71").name =
                    down ? "descendingStairStep" : "ascendingStairStep"
            }
            box(group, 0.1, 0.9, 1, -0.72, down ? 0.25 : 0.5, 0.35, "#e4c47d")
        } else {
            for side: Float in [-0.59, 0.59] {
                box(group, 0.12, 1.9, 0.24, side, 0.95, 0, "#b49771")
            }
            box(group, 1.3, 0.16, 0.24, 0, 1.84, 0, "#b49771")
            box(group, 1.34, 2.0, 0.08, 0, 1.0, 0.18, "#75513c")
                .name = "castlePortalDoorLeaf"
            for y: Float in [0.5, 1.0, 1.5] {
                box(group, 1.24, 0.07, 0.035, 0, y, 0.24, "#b49771")
            }
            box(group, 0.08, 0.08, 0.08, 0.3, 0.85, 0.27, "#eac862")
        }
    }

    private func destinationSign(_ door: SCNNode, title: String, y: Float = 2.13) {
        let plaque = box(door, 1.15, 0.32, 0.06, 0, y, 0.2, "#fff3d4")
        plaque.name = "castleDoorSign"
        plaque.geometry?.firstMaterial?.lightingModel = .constant
        let text = SCNText(string: title, extrusionDepth: 0)
        text.font = .systemFont(ofSize: 24, weight: .bold)
        text.firstMaterial?.diffuse.contents = Palette.color("#26213a")
        text.firstMaterial?.lightingModel = .constant
        let (lower, upper) = text.boundingBox
        let width = upper.x - lower.x
        let height = upper.y - lower.y
        guard width > 0, height > 0 else { return }
        let scale = min(1.02 / width, 0.22 / height)
        let label = SCNNode(geometry: text)
        label.name = "castleDoorSignText"
        label.scale = SCNVector3(scale, scale, scale)
        label.position = SCNVector3(-(lower.x + upper.x) * scale / 2,
                                    -(lower.y + upper.y) * scale / 2, 0.04)
        plaque.addChildNode(label)
    }

    /// Decorative horses use the same queen-location interpretation as castle navigation.
    private func decorateCourtyard(_ root: SCNNode, dark: Bool) {
        let dungeonStair = CastleRooms.portalAnchor(from: .courtyard, to: .room(.dungeon))
        for x: Float in stride(from: -5.0, through: 5.0, by: 1.0) {
            for z: Float in stride(from: -3.0, through: 3.0, by: 1.0) {
                if let stair = dungeonStair, abs(x - stair.x) < 1.18, z - 0.48 < -2.55 {
                    continue
                }
                let tile = box(root, 0.96, 0.025, 0.96, x, 0.12, z,
                               (Int(x + z).isMultiple(of: 2) ? "#c9b998" : "#b9a784"))
                tile.name = "courtyardPaving"
            }
        }
        for x: Float in [-5.2, 5.2] {
            for z: Float in [-2.7, 0.0, 2.7] {
                box(root, 0.32, 3.1, 0.32, x, 1.55, z, "#d5c098").name = "courtyardColumn"
                box(root, 0.6, 0.18, 0.6, x, 3.15, z, "#a98559").name = "courtyardCapital"
            }
        }
        for x: Float in [-4.25, 4.25] {
            let planter = SCNNode()
            planter.name = "courtyardPlanter"
            planter.position = SCNVector3(x, 0, -2.0)
            root.addChildNode(planter)
            box(planter, 0.8, 0.42, 0.8, 0, 0.21, 0, "#9a704d")
            for offset: Float in [-0.2, 0.2] {
                let shrub = SCNNode(geometry: SCNSphere(radius: 0.28))
                shrub.name = "courtyardShrub"
                shrub.position = SCNVector3(offset, 0.58, offset)
                shrub.geometry?.firstMaterial?.diffuse.contents = Palette.color("#618553")
                planter.addChildNode(shrub)
            }
        }
        for x: Float in [-2.5, 2.5] {
            let lantern = box(root, 0.24, 0.55, 0.24, x, 2.7, -3.2, dark ? "#f5d783" : "#d6c9a9")
            lantern.name = "courtyardLamp"
            if dark {
                lantern.geometry?.firstMaterial?.emission.contents = Palette.color("#b07a32")
                let light = SCNLight()
                light.type = .omni
                light.color = Palette.color("#ffdfa1")
                light.intensity = 180
                let node = SCNNode()
                node.name = "courtyardLampLight"
                node.light = light
                node.position = SCNVector3(x, 2.4, -3.2)
                root.addChildNode(node)
            }
        }
        if WalkCarriageRideState.isParked(snapshot.castle) {
            let carriage = RoyalCarriageVisual.make()
            carriage.name = "courtyardCarriage"
            carriage.scale = SCNVector3(2.7, 2.7, 2.7)
            carriage.position = SCNVector3(0, 0, 1.4)
            root.addChildNode(carriage)
        }
    }

    private func decorateStable(_ root: SCNNode) {
        box(root, 11.6, 0.06, 7.6, 0, 0.03, 0, "#b89464").name = "stableFloor"
        box(root, 11.2, 0.18, 0.18, 0, 3.12, -3.72, "#755239").name = "stableBeam"
        for x: Float in [-4.3, -1.45, 1.45, 4.3] {
            let lamp = box(root, 0.35, 0.16, 0.35, x, 3.25, -0.8, "#f5d783")
            lamp.name = "stableLamp"
            lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#b07a32")
            let light = SCNLight()
            light.type = .omni
            light.color = Palette.color("#ffdfa1")
            light.intensity = 230
            let node = SCNNode()
            node.name = "stableLampLight"
            node.light = light
            node.position = SCNVector3(x, 3.05, -0.8)
            root.addChildNode(node)
        }
        for (index, x): (Int, Float) in [-3.35, 0, 3.35].enumerated() {
            let stall = SCNNode()
            stall.name = "stableStall:\(index)"
            stall.position = SCNVector3(x, 0, -1.0)
            root.addChildNode(stall)
            if let horseView = snapshot.castle.stable?.horses.first(where: { $0.homeStall == index + 1 }),
               horseView.location == .stable {
                let horse = RoyalCarriageVisual.makeHorse()
                horse.name = "stableHorse:\(horseView.id)"
                horse.scale = SCNVector3(1, 1, 1)
                horse.position = SCNVector3(0, 0, 0.25)
                stall.addChildNode(horse)
            }
            for side: Float in [-1, 1] {
                box(stall, 0.12, 1.45, 5.25, side * 1.5, 0.725, 0, "#8d5f3d").name = "stableStallWall"
            }
            if index == 1 {
                // Keep a clear visitor aisle through the central stall gate.
                // The other two stalls retain their closed illustrative rails.
                for side: Float in [-1, 1] {
                    for y: Float in [1.35, 0.55] {
                        box(stall, 0.6, 0.12, 0.12, side * 1.2, y, 2.55, "#a77346")
                    }
                }
            } else {
                box(stall, 3.0, 0.12, 0.12, 0, 1.35, 2.55, "#a77346")
                box(stall, 3.0, 0.12, 0.12, 0, 0.55, 2.55, "#a77346")
            }
            for offset: Float in [-1.4, 1.4] {
                box(stall, 0.16, 1.55, 0.16, offset, 0.775, 2.55, "#704c35")
            }
            let hay = box(stall, 1.05, 0.35, 0.65, -0.75, 0.25, -0.6, "#d5b654")
            hay.name = "stableHay:\(index)"
            for (strawIndex, position): (Int, (Float, Float)) in
                [(-1.0, -1.9), (0.25, -2.3), (0.9, -1.25), (-0.3, 0.5), (0.95, 1.1)].enumerated() {
                let straw = box(stall, 0.44, 0.025, 0.045, position.0, 0.07, position.1,
                                strawIndex.isMultiple(of: 2) ? "#e1c36d" : "#c9a754")
                straw.name = "stableFloorHay:\(index):\(strawIndex)"
                straw.eulerAngles.y = CGFloat(strawIndex) * 0.65
            }
            let water = SCNNode(geometry: SCNCylinder(radius: 0.32, height: 0.44))
            water.name = "stableWater:\(index)"
            water.geometry?.firstMaterial?.diffuse.contents = Palette.color("#7d8990")
            water.position = SCNVector3(0.85, 0.22, -0.55)
            stall.addChildNode(water)
            let surface = SCNNode(geometry: SCNCylinder(radius: 0.27, height: 0.025))
            surface.geometry?.firstMaterial?.diffuse.contents = Palette.color("#83bed0")
            surface.position = SCNVector3(0, 0.225, 0)
            water.addChildNode(surface)
            let saddle = box(stall, 0.75, 0.22, 0.38, 0, 2.0, -1.24, "#75462e")
            saddle.name = "stableSaddle:\(index)"
            box(stall, 0.45, 0.20, 0.34, 0, 2.18, -1.24, "#a56c3c")
        }
        let tackRack = SCNNode()
        tackRack.name = "stableTackRack"
        tackRack.position = SCNVector3(5.15, 0, 1.5)
        root.addChildNode(tackRack)
        box(tackRack, 1.15, 1.8, 0.12, 0, 1.0, 0, "#80583d")
        for y: Float in [0.55, 1.15, 1.7] {
            box(tackRack, 0.95, 0.07, 0.28, 0, y, 0.16, "#bd9664")
        }
        for x: Float in [-0.34, 0, 0.34] {
            let bridle = SCNTorus(ringRadius: 0.16, pipeRadius: 0.025)
            bridle.firstMaterial?.diffuse.contents = Palette.color("#563d2f")
            let loop = SCNNode(geometry: bridle)
            loop.name = "stableBridle"
            loop.position = SCNVector3(x, 1.35, 0.21)
            tackRack.addChildNode(loop)
        }
        let fork = SCNNode()
        fork.name = "stablePitchfork"
        fork.position = SCNVector3(5.1, 0, -3.55)
        fork.eulerAngles.z = -0.16
        root.addChildNode(fork)
        box(fork, 0.09, 1.65, 0.09, 0, 0.85, 0, "#805839")
        box(fork, 0.55, 0.08, 0.09, 0, 1.68, 0, "#71767a")
        for x: Float in [-0.23, 0, 0.23] {
            box(fork, 0.07, 0.42, 0.07, x, 1.88, 0, "#71767a")
        }
    }
    @discardableResult private func figure(_ root: SCNNode, x: Float, z: Float, clothes: String, crown: Bool) -> SCNNode {
        let group = SCNNode(); group.position = SCNVector3(x, 0, z); root.addChildNode(group)
        let scale = WorkerFigureAppearance.interiorAdultScale
        group.scale = SCNVector3(scale, scale, scale)
        box(group, 0.4, 0.55, 0.3, 0, 0.48, 0, clothes)
        for side: Float in [-1, 1] {
            box(group, 0.13, 0.45, 0.15, side * 0.27, 0.48, 0, clothes).name = side < 0 ? "arm:-1" : "arm:1"
            box(group, 0.14, 0.27, 0.18, side * 0.11, 0.14, 0, "#64564e").name = side < 0 ? "leg:-1" : "leg:1"
            let hand = SCNNode(geometry: SCNSphere(radius: 0.075))
            hand.name = side < 0 ? "hand:-1" : "hand:1"
            hand.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
            hand.position = SCNVector3(side * 0.27, 0.24, 0); group.addChildNode(hand)
            box(group, 0.16, 0.09, 0.25, side * 0.11, 0.05, 0.05, "#4a3e3a").name = side < 0 ? "shoe:-1" : "shoe:1"
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f0c9a6")
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
        let hair = SCNNode(geometry: SCNSphere(radius: 0.22))
        hair.geometry?.firstMaterial?.diffuse.contents = Palette.color("#765343")
        hair.scale = SCNVector3(1, 0.4, 1); hair.position = SCNVector3(0, 1.08, -0.035); group.addChildNode(hair)
        box(group, 0.38, 0.06, 0.04, 0, 0.37, 0.17, "#9d7657")
        for side: Float in [-1, 1] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.025))
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#47382f")
            eye.position = SCNVector3(side * 0.075, 0.94, 0.20); group.addChildNode(eye)
        }
        box(group, 0.12, 0.025, 0.025, 0, 0.84, 0.215, "#a9645e")
        if crown {
            box(group, 0.35, 0.15, 0.32, 0, 1.13, 0, "#eecb58")
            for x: Float in [-0.12, 0, 0.12] { box(group, 0.06, 0.12, 0.08, x, 1.23, 0, "#eecb58") }
        }
        return group
    }
    private func castlePlant(_ root: SCNNode, x: Float, z: Float) {
        let pot = SCNNode(geometry: SCNCone(topRadius: 0.28, bottomRadius: 0.19, height: 0.46))
        pot.name = "castlePlantPot"
        pot.geometry?.firstMaterial?.diffuse.contents = Palette.color("#bd8b59")
        pot.position = SCNVector3(x, 0.23, z)
        root.addChildNode(pot)
        for index in 0..<7 {
            let angle = Float(index) * 2.4
            let leaf = SCNNode(geometry: SCNSphere(radius: 0.26))
            leaf.name = "castlePlantLeaf"
            leaf.geometry?.firstMaterial?.diffuse.contents = Palette.color(index.isMultiple(of: 2) ? "#4e8753" : "#79aa69")
            leaf.scale = SCNVector3(0.55, 1.15, 0.35)
            leaf.position = SCNVector3(x + cos(angle) * 0.2, 0.68 + Float(index % 3) * 0.15, z + sin(angle) * 0.2)
            leaf.eulerAngles.z = CGFloat(cos(angle)) * 0.45
            root.addChildNode(leaf)
        }
    }
    private func decorate(_ root: SCNNode, dark: Bool) {
        switch room {
        case .throneRoom:
            box(root, 2.3, 0.22, 1.4, 0, 0.12, -2.6, "#d3ad61")
            box(root, 0.9, 1.5, 0.25, 0, 1.0, -2.9, "#c39248").name = "castleThroneBack"
            box(root, 0.8, 0.3, 0.65, 0, 0.55, -2.55, "#9e4059").name = "castleThroneSeat"
            for x: Float in [-0.55, 0.55] {
                box(root, 0.13, 0.6, 0.85, x, 0.7, -2.55, "#d5ad50").name = "castleThroneArm"
                box(root, 0.16, 0.16, 0.16, x, 1.08, -2.85, "#efd279").name = "castleThroneArm"
            }
            box(root, 2.7, 0.09, 3.2, 0, 0.07, -0.5, "#a23956").name = "throneCarpet"
            for x: Float in [-3.6, 3.6] {
                castlePlant(root, x: x, z: -3.1)
                box(root, 0.75, 1.65, 0.08, x, 2.7, -3.82, "#923c59").name = "throneBanner"
                box(root, 0.9, 0.1, 0.12, x, 3.57, -3.76, "#e5bf61")
            }
            if queenIsSittingOnThrone {
                for (index, x): (Int, Float) in [-3.0, -2.1, 2.1, 3.0].enumerated() {
                    let guest = figure(root, x: x, z: 0.1, clothes: ["#6b729f", "#9d647c", "#668678", "#aa8459"][index], crown: false)
                    guest.name = "decorativeAudience"
                    guest.eulerAngles.y = .pi
                }
            }
        case .kitchen:
            box(root, 3.4, 0.8, 1.0, 0, 0.4, -2.8, "#95745b")
            for x: Float in [-0.8, 0, 0.8] { box(root, 0.55, 0.2, 0.5, x, 0.9, -2.8, "#b5b4aa") }
            // Cabinets, stove and pantry are furnishings, not stock values.
            box(root, 2.0, 0.85, 0.4, -3.3, 2.65, -3.7, "#a8744e")
            for x: Float in [-3.8, -2.8] {
                box(root, 0.08, 0.08, 0.08, x, 2.65, -3.46, "#e8c66b")
            }
            box(root, 1.35, 1.0, 0.9, 3.3, 0.5, -2.85, "#4a4b50").name = "kitchenOven"
            box(root, 1.05, 0.55, 0.05, 3.3, 0.48, -2.37, "#292a30")
            box(root, 0.8, 0.08, 0.08, 3.3, 0.83, -2.32, "#c8b38a")
            box(root, 1.1, 1.8, 0.9, -4.7, 0.9, -3.0, "#dce6e9").name = "kitchenPantry"
            box(root, 0.08, 1.6, 0.08, -4.3, 0.9, -2.49, "#9aa9ab")
            for x: Float in [-0.8, 0, 0.8] {
                let pot = SCNNode(geometry: SCNCylinder(radius: 0.2, height: 0.22))
                pot.name = "kitchenCookingPot"
                pot.geometry?.firstMaterial?.diffuse.contents = Palette.color("#62666a")
                pot.position = SCNVector3(x, 1.12, -2.8)
                root.addChildNode(pot)
                box(root, 0.56, 0.06, 0.08, x, 1.19, -2.8, "#45494d")
            }
            for x: Float in [2.4, 2.8, 3.2] {
                box(root, 0.07, 0.55, 0.07, x, 2.4, -3.72, "#a6abb0").name = "kitchenUtensil"
                box(root, 0.18, 0.16, 0.08, x, 2.1, -3.7, "#c1c6c7")
            }
        case .diningHall:
            for (x, z): (Float, Float) in [(-5.1, -3.0), (-4.2, -3.15), (4.2, -3.15), (5.1, -3.0),
                                            (-5.1, -0.3), (5.1, -0.3)] {
                let pot = SCNNode(geometry: SCNCone(topRadius: 0.32, bottomRadius: 0.22, height: 0.5))
                pot.name = "diningPlantPot"
                pot.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b77958")
                pot.position = SCNVector3(x, 0.25, z)
                root.addChildNode(pot)
                for leaf in 0..<7 {
                    let angle = Float(leaf) * 2.4
                    let foliage = SCNNode(geometry: SCNSphere(radius: 0.26))
                    foliage.name = "diningPlantLeaf"
                    foliage.geometry?.firstMaterial?.diffuse.contents = Palette.color(leaf.isMultiple(of: 2) ? "#5d9458" : "#7bae67")
                    foliage.scale = SCNVector3(0.55, 1.15, 0.35)
                    foliage.position = SCNVector3(x + cos(angle) * 0.2, 0.7 + Float(leaf % 3) * 0.16, z + sin(angle) * 0.2)
                    foliage.eulerAngles.z = CGFloat(cos(angle)) * 0.45
                    root.addChildNode(foliage)
                }
            }
            box(root, 5.2, 0.22, 1.8, 0, 0.9, -1.4, "#8e6246")
            box(root, 4.8, 0.04, 1.45, 0, 1.03, -1.4, "#f5e8ce")
            box(root, 4.5, 0.03, 0.32, 0, 1.06, -1.4, "#b64e5f")
            for x: Float in [-2, 2] {
                for z: Float in [-2.05, -0.75] {
                    box(root, 0.18, 0.85, 0.18, x, 0.43, z, "#724936")
                }
            }
            for x: Float in [-1.7, -0.85, 0, 0.85, 1.7] {
                for z: Float in [-2.7, -0.1] {
                    box(root, 0.55, 0.12, 0.55, x, 0.48, z, "#9d704d").name = "castleDiningChair"
                    box(root, 0.55, 0.85, 0.12, x, 0.86, z + (z < -1 ? -0.23 : 0.23), "#9d704d").name = "castleDiningChairBack"
                    let plate = SCNNode(geometry: SCNCylinder(radius: 0.22, height: 0.035))
                    plate.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f9f4e4")
                    plate.position = SCNVector3(x, 1.1, z < -1 ? -1.95 : -0.85)
                    root.addChildNode(plate)
                }
            }
            for x: Float in [-1.25, 0, 1.25] {
                let candle = box(root, 0.09, 0.35, 0.09, x, 1.25, -1.4, "#f6e8c1")
                candle.name = "diningCandle"
                let flame = SCNNode(geometry: SCNSphere(radius: 0.07))
                flame.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffbf55")
                flame.position = SCNVector3(x, 1.47, -1.4); root.addChildNode(flame)
            }
            for x: Float in [-3.15, 3.15] {
                box(root, 1.2, 0.95, 0.12, x, 2.65, -3.82, "#d5ad50")
                box(root, 1.0, 0.75, 0.08, x, 2.65, -3.73, x < 0 ? "#8fb7d9" : "#c98487")
            }
            for x: Float in [-1.7, -0.85, 0, 0.85, 1.7] {
                for z: Float in [-1.75, -1.05] {
                    let goblet = SCNNode(geometry: SCNCylinder(radius: 0.09, height: 0.2))
                    goblet.geometry?.firstMaterial?.diffuse.contents = Palette.color("#d5ad50")
                    goblet.position = SCNVector3(x + 0.25, 1.2, z); root.addChildNode(goblet)
                }
            }
            let platter = SCNNode(geometry: SCNCylinder(radius: 0.3, height: 0.05))
            platter.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e8d4a0")
            platter.position = SCNVector3(0.6, 1.11, -1.4); root.addChildNode(platter)
            for (index, color) in ["#ba5452", "#e7b958", "#83a65e"].enumerated() {
                let fruit = SCNNode(geometry: SCNSphere(radius: 0.11))
                fruit.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
                fruit.position = SCNVector3(0.45 + Float(index) * 0.15, 1.23, -1.4)
                root.addChildNode(fruit)
            }
            box(root, 0.08, 0.65, 0.08, 0, 3.42, -0.7, "#b18a42")
            box(root, 1.35, 0.12, 0.18, 0, 3.08, -0.7, "#d5ad50").name = "diningChandelier"
            for x: Float in [-0.5, 0, 0.5] {
                box(root, 0.09, 0.25, 0.09, x, 3.25, -0.7, "#f6e8c1")
                let flame = SCNNode(geometry: SCNSphere(radius: 0.07))
                flame.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffbf55")
                flame.position = SCNVector3(x, 3.42, -0.7); root.addChildNode(flame)
            }
        case .balcony:
            balconyVillage(root, dark: dark)
            box(root, 12, 0.25, 0.28, 0, 1.2, 1.7, "#d5bc8e").name = "balconyRail"
            for x: Float in [-5.5, -4.5, -3.5, -2.5, -1.5, -0.5, 0.5, 1.5, 2.5, 3.5, 4.5, 5.5] {
                box(root, 0.14, 1.2, 0.18, x, 0.6, 1.7, "#e6d3ac")
            }
            for x: Float in [-5.85, 5.85] {
                let railLength: CGFloat = isWalkMode ? 5.7 : 3.4
                let railCenter: Float = isWalkMode ? -1.15 : 0
                box(root, 0.28, 0.25, railLength, x, 1.2, railCenter, "#d5bc8e").name = "balconySideRail"
                let posts: [Float] = isWalkMode ? [-3.6, -2.6, -1.6, -0.6, 0.4, 1.4] : [-1.2, -0.2, 0.8]
                for z in posts {
                    box(root, 0.18, 1.2, 0.14, x, 0.6, z, "#e6d3ac")
                }
            }
            for x: Float in [-4.7, 4.7] {
                box(root, 2.1, 4.8, 0.8, x, 2.4, -3.6, "#c9b9a2")
                let roof = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: 1.45, height: 1.4))
                roof.geometry?.firstMaterial?.diffuse.contents = Palette.color("#805344")
                roof.position = SCNVector3(x, 5.5, -3.6); root.addChildNode(roof)
                let window = box(root, 0.52, 1, 0.08, x, 1.5, -3.14, dark ? "#ffd78a" : "#86afcf")
                if dark { window.geometry?.firstMaterial?.emission.contents = Palette.color("#8a5c25") }
            }
            for x: Float in [-3.1, -2.3, -1.5, -0.7, 0.1, 0.9, 1.7, 2.5, 3.3] {
                box(root, 0.48, 0.45, 0.3, x, 4.15, -3.7, "#c9b9a2")
            }
            for x: Float in [-2.25, 2.25] {
                box(root, 0.82, 1.25, 0.1, x, 1.375, -3.83, "#b39a79")
                let window = box(root, 0.62, 1.03, 0.08, x, 1.485, -3.72, dark ? "#ffd78a" : "#86afcf")
                if dark { window.geometry?.firstMaterial?.emission.contents = Palette.color("#8a5c25") }
                box(root, 0.06, 1.03, 0.06, x, 1.485, -3.65, "#b39a79")
                box(root, 0.62, 0.06, 0.06, x, 1.485, -3.65, "#b39a79")
            }
            for x: Float in [-3.45, 3.45] {
                box(root, 0.55, 1.15, 0.08, x, 2.35, -3.82, x < 0 ? "#b5464a" : "#5b7fd4")
                box(root, 0.65, 0.09, 0.1, x, 2.95, -3.77, "#d5ad50")
            }
        case .dungeon:
            for y: Float in [0.7, 1.4, 2.1, 2.8, 3.5] {
                box(root, 11.8, 0.04, 0.04, 0, y, -3.87, "#5e5d64")
            }
            for x: Float in [-5, -3.7, -2.4, -1.1, 0.2, 1.5, 2.8, 4.1, 5.4] {
                for y: Float in [0.35, 1.75, 3.15] {
                    box(root, 0.04, 0.65, 0.04, x, y, -3.87, "#5e5d64")
                }
                for y: Float in [1.05, 2.45] {
                    box(root, 0.04, 0.65, 0.04, x + 0.65, y, -3.87, "#5e5d64")
                }
            }
            for center: Float in [-2.65, 2.65] {
                let cell = SCNNode(); cell.name = "dungeonCell"
                cell.position = SCNVector3(center, 0, 0); root.addChildNode(cell)
                for x: Float in [-1.9, 1.9] {
                    box(cell, 0.22, 3.1, 2.45, x, 1.55, -2.75, "#77757b").name = "cellSideWall"
                }
                box(cell, 4.0, 0.3, 2.45, 0, 3.0, -2.75, "#77757b").name = "cellCeiling"
                for x: Float in [-1.75, -1.25, -0.75, -0.25, 0.25, 0.75, 1.25, 1.75] {
                    box(cell, 0.1, 2.8, 0.12, x, 1.4, -1.5, "#4e5056").name = "cellBar"
                }
                for y: Float in [0.2, 2.6] {
                    box(cell, 3.8, 0.12, 0.16, 0, y, -1.5, "#4e5056")
                }
                for x: Float in [-0.65, 0.65] {
                    box(cell, 0.12, 2.8, 0.2, x, 1.4, -1.5, "#34373d")
                }
                box(cell, 0.22, 0.15, 0.22, 0.48, 1.25, -1.35, "#c4a259").name = "cellLock"
                box(cell, 1.0, 0.18, 0.65, 0, 0.35, -3.5, "#8b6b50")
                box(cell, 0.9, 0.14, 0.55, 0, 0.52, -3.5, "#bcae8c")
            }
            for x: Float in [-4, 4] {
                box(root, 0.16, 0.7, 0.16, x, 2.25, -3.8, "#6d4a36")
                let flame = SCNNode(geometry: SCNSphere(radius: 0.2))
                flame.geometry?.firstMaterial?.diffuse.contents = Palette.color("#ffae4f")
                flame.geometry?.firstMaterial?.emission.contents = Palette.color("#b86920")
                flame.position = SCNVector3(x, 2.7, -3.7); root.addChildNode(flame)
            }
            let rat = SCNNode(); rat.name = "dungeonRat"
            rat.position = SCNVector3(3.6, 0.12, -0.4); root.addChildNode(rat)
            let body = SCNNode(geometry: SCNSphere(radius: 0.2))
            body.geometry?.firstMaterial?.diffuse.contents = Palette.color("#6f6560")
            body.scale = SCNVector3(1.5, 0.65, 0.8); rat.addChildNode(body)
            let head = SCNNode(geometry: SCNSphere(radius: 0.11))
            head.geometry?.firstMaterial?.diffuse.contents = Palette.color("#6f6560")
            head.position = SCNVector3(0.34, 0.02, 0); rat.addChildNode(head)
            box(rat, 0.48, 0.045, 0.045, -0.48, -0.04, 0, "#806d66")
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
            for x: Float in [-1.25, 1.25] {
                for z: Float in [-3.15, -0.85] {
                    box(root, 0.14, 2.6, 0.14, x, 1.3, z, "#d5ad50")
                }
            }
            box(root, 2.65, 0.14, 2.45, 0, 2.55, -2, "#b45c72").name = "bedCanopy"
            for x: Float in [-2.5, 2.5] {
                box(root, 0.7, 0.65, 0.65, x, 0.33, -2.6, "#8f5b50")
                box(root, 0.12, 0.35, 0.12, x, 0.83, -2.6, "#ecd6a5")
            }
            for (x, z): (Float, Float) in [(-4.6, -3.0), (4.6, -3.0), (-4.6, 0.1), (4.6, 0.1)] {
                castlePlant(root, x: x, z: z)
            }
        case .staffQuarters:
            // Twelve illustrative rooms, six on either side of a shared hall.
            // The low, partly transparent hallway walls keep the beds visible.
            for index in 0..<12 {
                let backRow = index < 6
                let column = index % 6
                let x = Float(column) * 1.9 - 4.75
                let z: Float = backRow ? -2.55 : 2.25
                let hallWall: Float = backRow ? -1.15 : 0.85
                let bedroom = SCNNode(); bedroom.name = "staffRoom:\(index)"
                root.addChildNode(bedroom)
                if index == 11 {
                    // A designated illustrative room; no staff assignment exists in the contract.
                    bedroom.name = "staffRoom:horseGroom"
                    box(bedroom, 0.56, 0.35, 0.07, x, 1.7, 3.5, "#728252").name = "horseGroomRoomSign"
                }
                box(bedroom, 0.72, 0.3, 1.35, x - 0.25, 0.16, z, "#8f725a").name = "staffBed:\(index)"
                box(bedroom, 0.62, 0.12, 1.18, x - 0.25, 0.37, z, "#d0c6ae")
                box(bedroom, 0.53, 0.1, 0.27, x - 0.25, 0.48, z - 0.43, "#f5f0e2").name = "staffPillow"
                box(bedroom, 0.55, 0.5, 0.44, x + 0.52, 0.25, z - 0.45, "#956a49").name = "staffChest"
                box(bedroom, 0.1, 0.1, 0.04, x + 0.52, 0.3, z - 0.21, "#d8b15e")

                // Each hallway-facing wall has a real opening and a glazed door.
                for side: Float in [-1, 1] {
                    let wall = box(bedroom, 0.62, 2.25, 0.09, x + side * 0.64, 1.125, hallWall, "#cbbba3")
                    wall.name = "staffRoomHallWall"
                    wall.geometry?.firstMaterial?.transparency = 0.5
                }
                let lintel = box(bedroom, 0.65, 0.25, 0.09, x, 2.125, hallWall, "#cbbba3")
                lintel.name = "staffRoomHallWall"
                lintel.geometry?.firstMaterial?.transparency = 0.5
                let door = box(bedroom, 0.58, 2, 0.06, x, 1, hallWall, "#dff4ff")
                door.name = "staffRoomDoor:\(index)"
                door.geometry?.firstMaterial?.transparency = 0.35
                door.geometry?.firstMaterial?.isDoubleSided = true
                box(bedroom, 0.07, 0.07, 0.1, x + 0.2, 1, hallWall, "#d8b15e")
                if column < 5 {
                    let partition = box(bedroom, 0.08, 2.25, 2.7, x + 0.95, 1.125, z, "#cbbba3")
                    partition.name = "staffRoomPartition"
                }
                if column == 0 || column == 5 {
                    let sideWall = box(bedroom, 0.08, 2.25, 2.7,
                                       x + (column == 0 ? -0.95 : 0.95), 1.125, z, "#cbbba3")
                    sideWall.name = "staffRoomPartition"
                }
                if !backRow {
                    let outerWall = box(bedroom, 1.9, 1.45, 0.08, x, 0.725, 3.6, "#cbbba3")
                    outerWall.name = "staffRoomOuterWall"
                    outerWall.geometry?.firstMaterial?.transparency = 0.5
                }
            }
            // Guard equipment is decorative; staff assignments remain engine-owned.
            box(root, 2.4, 0.15, 0.18, -3.7, 2.45, -3.8, "#8d6948")
            for x: Float in [-4.5, -3.7, -2.9] {
                box(root, 0.1, 1.2, 0.1, x, 1.85, -3.7, "#b7c1c6")
                box(root, 0.45, 0.1, 0.12, x, 1.4, -3.65, "#d5ad50")
            }
        }
    }

    /// A small, snapshot-based view beyond the railing; no invented buildings or roads.
    private func balconyVillage(_ root: SCNNode, dark: Bool) {
        let points = snapshot.houses.map(\.position) + snapshot.buildings.map(\.position) +
            snapshot.roads + (snapshot.trainStation.map { [$0.position] } ?? [])
        guard !points.isEmpty else { return }
        let minX = points.map(\.x).min() ?? 0, maxX = points.map(\.x).max() ?? 0
        let minY = points.map(\.y).min() ?? 0, maxY = points.map(\.y).max() ?? 0
        let spanX = max(1, Double(maxX) - Double(minX) + 1)
        let spanY = max(1, Double(maxY) - Double(minY) + 1)
        let scale = Float(min(0.55, 9.0 / spanX, 4.0 / spanY))
        let midX = (Double(minX) + Double(maxX)) / 2
        let midY = (Double(minY) + Double(maxY)) / 2
        func position(_ point: GridPoint) -> (Float, Float) {
            (Float(Double(point.x) - midX) * scale, 5.3 + Float(Double(point.y) - midY) * scale)
        }
        let village = SCNNode(); village.name = "balconyVillage"; root.addChildNode(village)
        box(village, 11, 0.15, isWalkMode ? 6.3 : 5.4, 0, -1.85, isWalkMode ? 4.85 : 5.3,
            snapshot.season.hasSnowCover ? "#e5f0f3" : (dark ? "#405d46" : "#91c77d"))
        @discardableResult
        func miniBox(_ parent: SCNNode, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat,
                     _ x: Float, _ y: Float, _ z: Float, _ color: String) -> SCNNode {
            let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0))
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            node.position = SCNVector3(x, y, z); parent.addChildNode(node)
            return node
        }
        for road in snapshot.roads {
            let (x, z) = position(road)
            miniBox(village, CGFloat(scale * 1.02), 0.03, CGFloat(scale * 1.02),
                    x, -1.76, z, dark ? "#887b69" : "#d5bd90")
        }
        func building(_ point: GridPoint, _ appearance: BuildingAppearance, _ isHouse: Bool) {
            let (x, z) = position(point)
            let size = CGFloat(scale * 0.72)
            let height = CGFloat(scale * (isHouse ? 0.7 : 1.0))
            let model = SCNNode(); model.name = "balconyVillageBuilding"
            model.position = SCNVector3(x, -1.75, z); village.addChildNode(model)
            miniBox(model, size, height, size, 0, Float(height / 2), 0, appearance.wallColorHex)
            let roof = SCNNode(geometry: SCNCone(topRadius: 0, bottomRadius: size * 0.75, height: size * 0.55))
            roof.geometry?.firstMaterial?.diffuse.contents = Palette.color(appearance.roofColorHex ?? "#9a5c4d")
            roof.position = SCNVector3(0, Float(height + size * 0.275), 0); model.addChildNode(roof)
            let window = miniBox(model, size * 0.22, height * 0.25, 0.02, 0, Float(height * 0.58),
                                 Float(size / 2 + 0.02), dark ? "#ffdf94" : "#8fb7d9")
            if dark { window.geometry?.firstMaterial?.emission.contents = Palette.color("#8a5c25") }
        }
        for house in snapshot.houses { building(house.position, house.appearance, true) }
        for item in snapshot.buildings { building(item.position, item.appearance, false) }
        if let station = snapshot.trainStation {
            building(station.position, station.appearance, true)
        }
        for worker in snapshot.workers where !worker.isDead {
            guard let point = worker.position else { continue }
            let (x, z) = position(point)
            guard abs(x) <= 5.3, z >= 2.7, z <= 7.9 else { continue }
            let height = CGFloat(scale) * (worker.kind == .child ? 0.49 : 0.7)
            let resident = SCNNode()
            resident.name = "balconyVillageResident:\(worker.id)"
            resident.position = SCNVector3(x, -1.75, z)
            village.addChildNode(resident)
            miniBox(resident, height * 0.36, height * 0.55, height * 0.24,
                    0, Float(height * 0.275), 0, "#7660a9")
            miniBox(resident, height * 0.25, height * 0.25, height * 0.25,
                    0, Float(height * 0.675), 0, "#e3b997")
            if let souvenir = worker.fairSouvenir {
                let holder = SCNNode()
                let souvenirScale = height / 0.8
                holder.scale = SCNVector3(souvenirScale, souvenirScale, souvenirScale)
                FairSouvenirScenery.add(to: holder, kind: souvenir, partyHatCenterY: 0.79)
                resident.addChildNode(holder)
            }
        }
    }
}
