import SwiftUI
import SceneKit
import GameCore

// MARK: - Shared interior view: grab-pan, zoom, click and reset

/// SceneKit view for building interiors. Dragging keeps the floor point under the
/// cursor under the cursor (both axes follow the mouse), scroll/pinch zooms and a
/// click reports the nearest `select:` node, looking through glass walls.
final class InteriorSceneView: SCNView {
    static let homePosition = SCNVector3(10, 11, 16)
    static let homeTarget = SCNVector3(0, 0.6, 0)
    static let homeScale = 7.0
    var onSelect: ((String) -> Void)?
    var minimumZoom = 3.0
    var maximumZoom = 16.0
    private var mouseStart: NSPoint?
    private var lastMouse: NSPoint?
    private var dragged = false
    private var tracking: NSTrackingArea?

    func resetCamera() {
        guard let camera = pointOfView else { return }
        camera.position = Self.homePosition
        camera.look(at: Self.homeTarget)
        camera.camera?.orthographicScale = Self.homeScale
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        (selection(at: point) == nil ? NSCursor.arrow : NSCursor.pointingHand).set()
    }
    override func mouseExited(with event: NSEvent) { NSCursor.arrow.set() }
    override func mouseDown(with event: NSEvent) {
        mouseStart = convert(event.locationInWindow, from: nil)
        lastMouse = mouseStart
        dragged = false
    }
    override func mouseDragged(with event: NSEvent) {
        guard let lastMouse, let camera = pointOfView else { return }
        let point = convert(event.locationInWindow, from: nil)
        if let mouseStart, hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
        guard dragged else { return }
        if let from = floorPoint(lastMouse), let to = floorPoint(point) {
            let home = Self.homePosition
            let x = min(home.x + 9, max(home.x - 9, camera.position.x - (to.x - from.x)))
            let z = min(home.z + 9, max(home.z - 9, camera.position.z - (to.z - from.z)))
            camera.position = SCNVector3(x, camera.position.y, z)
        }
        self.lastMouse = point
    }
    override func mouseUp(with event: NSEvent) {
        defer { mouseStart = nil; lastMouse = nil }
        guard !dragged else { return }
        if let value = selection(at: convert(event.locationInWindow, from: nil)) { onSelect?(value) }
    }
    override func scrollWheel(with event: NSEvent) {
        let step = event.hasPreciseScrollingDeltas ? 0.01 : 0.06
        zoom(by: exp(-Double(event.scrollingDeltaY) * step))
    }
    override func magnify(with event: NSEvent) { zoom(by: exp(-Double(event.magnification))) }

    private func zoom(by factor: Double) {
        guard let lens = pointOfView?.camera else { return }
        lens.orthographicScale = min(maximumZoom, max(minimumZoom, lens.orthographicScale * factor))
    }
    /// Intersection of the view ray through `point` with the floor plane y = 0.
    private func floorPoint(_ point: NSPoint) -> SCNVector3? {
        let near = unprojectPoint(SCNVector3(point.x, point.y, 0))
        let far = unprojectPoint(SCNVector3(point.x, point.y, 1))
        let dy = far.y - near.y
        guard abs(dy) > 0.0001 else { return nil }
        let t = -near.y / dy
        return SCNVector3(near.x + (far.x - near.x) * t, 0, near.z + (far.z - near.z) * t)
    }
    /// The `select:` value of the nearest non-glass hit, if any.
    func selection(at point: NSPoint) -> String? {
        let options: [SCNHitTestOption: Any] = [.searchMode: SCNHitTestSearchMode.all.rawValue]
        hits: for hit in hitTest(point, options: options) {
            var node: SCNNode? = hit.node
            while let current = node {
                if let name = current.name {
                    if name.hasPrefix("select:") { return String(name.dropFirst(7)) }
                    if name.hasPrefix("glass") { continue hits }
                }
                node = current.parent
            }
            return nil
        }
        return nil
    }
}

/// Hosts an `InteriorSceneView`, rebuilding the scene only when `key` changes and
/// keeping the player's pan/zoom across rebuilds until reset.
struct InteriorSceneContainer: NSViewRepresentable {
    let key: String
    let resetVersion: Int
    let build: () -> SCNScene
    var onUpdate: ((InteriorSceneView, Coordinator) -> Void)? = nil
    let onSelect: (String) -> Void

    final class Coordinator {
        var key = ""
        var resetVersion = 0
        let eggCollections = CoopCollectionPresentation()
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> InteriorSceneView {
        let view = InteriorSceneView()
        view.allowsCameraControl = false
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        return view
    }
    func updateNSView(_ view: InteriorSceneView, context: Context) {
        view.onSelect = onSelect
        if key != context.coordinator.key {
            context.coordinator.key = key
            let previous = view.pointOfView
            let scene = build()
            let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
            if let previous, let camera {
                camera.position = previous.position
                camera.orientation = previous.orientation
                camera.camera?.orthographicScale = previous.camera?.orthographicScale ?? InteriorSceneView.homeScale
            }
            view.scene = scene
            view.pointOfView = camera
        }
        onUpdate?(view, context.coordinator)
        if resetVersion != context.coordinator.resetVersion {
            context.coordinator.resetVersion = resetVersion
            view.resetCamera()
        }
    }
}

/// Small overlay with the reset button for the interior's pan and zoom.
struct InteriorViewControls: View {
    let language: Preferences.Language
    let reset: () -> Void
    var body: some View {
        HStack(spacing: 8) {
            Text(AppLocalization.string("ui.interior.panZoomHint", language: language))
                .font(.caption2).foregroundStyle(.secondary)
            Button(action: reset) {
                Label(AppLocalization.string("Herstel weergave", language: language), systemImage: "arrow.counterclockwise")
            }.controlSize(.small)
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .padding(8)
    }
}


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
    private var floors: Int { interior.floorCount }
    private var interior: BuildingInteriorBuilder {
        BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: isSchool, floor: floor, style: style)
    }
    private var people: [WorkerView] { interior.listedPeople }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let name = house?.name ?? building?.name {
                EntityEditor(controller: controller, id: id, isWorker: false, currentName: name,
                             appearance: house?.appearance ?? building?.appearance,
                             typeLabel: preferences.text(AppLocalization.PresentationKeys.buildingType(isSchool ? .school : .house)), close: { dismiss() })
            } else {
                HStack {
                    Text(preferences.text("school")).font(.title2.bold())
                    Spacer()
                    PopupCloseButton { dismiss() }
                }
            }
            if house != nil || building != nil {
                Picker(preferences.text("house.floor.label"), selection: $floor) {
                    Text(preferences.text(isSchool ? "school.view.playground" : "house.interior.garden")).tag(-1)
                    ForEach(0..<floors, id: \.self) { index in
                        Text(index == 0 ? preferences.text("house.floor.ground") : "\(preferences.text("house.floor.label")) \(index)").tag(index)
                    }
                }.pickerStyle(.segmented)
                HStack {
                    Button(AppLocalization.string("Vorige verdieping", language: preferences.language)) { floor -= 1 }
                        .keyboardShortcut(.downArrow, modifiers: []).disabled(floor <= -1)
                    Button(AppLocalization.string("Volgende verdieping", language: preferences.language)) { floor += 1 }
                        .keyboardShortcut(.upArrow, modifiers: []).disabled(floor >= floors - 1)
                }.font(.caption)
                if let house {
                    HStack {
                        Text("\(preferences.text("house.interior.cats")): \(DetailPresentation.value(DetailPresentation.catCount(in: house, snapshot: snapshot), preferences: preferences))")
                        AddCatButton(controller: controller, houseID: house.id)
                    }
                    if floor > 0 {
                        Text(AppLocalization.string("Kamerindeling en slaapweergave zijn illustratief.", language: preferences.language))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                BuildingInteriorScene(snapshot: snapshot, id: id, isSchool: isSchool, floor: max(-1, min(floor, floors - 1)), style: style) { target in
                    if (-1..<floors).contains(target) { floor = target }
                }.frame(minHeight: 300).clipShape(RoundedRectangle(cornerRadius: 12))
                ScrollView {
                  if isSchool {
                    SchoolPeopleCards(builder: interior) { _, target in floor = target }
                  } else {
                    VStack(alignment: .leading, spacing: 4) {
                        if people.isEmpty { Text(preferences.text("Niemand binnen")) }
                        ForEach(people) { person in
                            Button {
                                if let target = interior.displayFloor(for: person) { floor = target }
                            } label: {
                                HStack {
                                    Text(person.name).bold()
                                    Text(preferences.text(AppLocalization.PresentationKeys.activity(person.activity)))
                                    if let skill = person.studyingSkill, person.activity == .studying {
                                        Text("· \(preferences.text(AppLocalization.PresentationKeys.skill(skill)))")
                                    }
                                    Spacer()
                                    Text(interior.displayFloor(for: person).map {
                                        if $0 == -1 { return preferences.text(isSchool ? "school.person.playground" : "house.person.garden") }
                                        if person.dinnerLocation == .diningRoom {
                                            return AppLocalization.string("Eetkamer", language: preferences.language)
                                        }
                                        return AppLocalization.format("house.person.floorDemo", language: preferences.language, $0)
                                    } ?? preferences.text(person.insideBuildingID == id ? "Kamer onbekend" : "Niet binnen"))
                                        .foregroundStyle(.secondary)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }.font(.caption)
                  }
                }.frame(maxHeight: isSchool ? 180 : 100)
            } else {
                Text(preferences.text("Dit object is niet meer beschikbaar."))
            }
        }.padding(18).frame(minWidth: 760, minHeight: 550)
    }
}

/// Cards show only people whose presence is supplied by the snapshot. Classroom
/// placement is illustrative; the snapshot does not contain room assignments.
struct SchoolPeopleCards: View {
    let builder: BuildingInteriorBuilder
    let select: (WorkerView, Int) -> Void
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(AppLocalization.string("Aanwezig op school", language: preferences.language))
                .font(.headline)
            if builder.listedPeople.isEmpty {
                Text(AppLocalization.string("Niemand aanwezig", language: preferences.language))
                    .foregroundStyle(.secondary)
            } else {
                LazyVStack(alignment: .leading, spacing: 6) {
                    ForEach(builder.listedPeople.sorted {
                        if isTeacher($0) != isTeacher($1) { return isTeacher($0) }
                        return $0.id < $1.id
                    }) { person in
                        let target = builder.displayFloor(for: person)
                        Button {
                            if let target { select(person, target) }
                        } label: {
                            HStack(alignment: .top, spacing: 9) {
                                Circle().fill(roleColor(person)).frame(width: 11, height: 11).padding(.top, 4)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(person.name).font(.caption.bold())
                                    Text(detail(person, target: target))
                                        .font(.caption).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            .padding(.horizontal, 10).padding(.vertical, 8)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.secondary.opacity(0.25)))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(target == nil)
                    }
                }
            }
        }
    }

    private func isTeacher(_ person: WorkerView) -> Bool {
        if let school = builder.snapshot.school, school.buildingID == builder.id,
           school.teacherIDs.contains(person.id) { return true }
        return person.workplaceID == builder.id && person.activity == .teaching
    }

    private func isPupil(_ person: WorkerView) -> Bool {
        if let school = builder.snapshot.school, school.buildingID == builder.id,
           school.pupilIDs.contains(person.id) || school.playgroundIDs.contains(person.id) { return true }
        return person.workplaceID == builder.id && person.activity == .studying
    }

    private func roleColor(_ person: WorkerView) -> Color {
        isTeacher(person) ? .purple : (isPupil(person) ? .blue : .gray)
    }

    private func detail(_ person: WorkerView, target: Int?) -> String {
        var parts = [preferences.text(AppLocalization.PresentationKeys.activity(person.activity))]
        if person.activity == .studying, let skill = person.studyingSkill {
            parts.append(skillText(skill, person: person))
        }
        if let target { parts.append(location(target)) }
        return parts.joined(separator: " · ")
    }

    private func skillText(_ skill: Skill, person: WorkerView) -> String {
        let name = preferences.text(AppLocalization.PresentationKeys.skill(skill))
        guard let level = person.skills.first(where: { $0.skill == skill })?.level else { return name }
        return AppLocalization.format("house.person.skillLevel", language: preferences.language, name, level)
    }

    private func location(_ target: Int) -> String {
        guard target >= 0 else { return preferences.text("school.person.playground") }
        let floor = target == 0 ? preferences.text("house.floor.ground") : "\(preferences.text("house.location.floor")) \(target)"
        return AppLocalization.format("school.location.demo", language: preferences.language, floor)
    }
}

struct BuildingInteriorScene: View {
    let snapshot: WorldSnapshot
    let id: ID
    let isSchool: Bool
    let floor: Int
    let style: VisualStyle
    let focusedPersonID: ID?
    let onFloor: (Int) -> Void
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.dismiss) private var dismiss
    @Environment(\.popupDismiss) private var popupDismiss
    @State private var resetVersion = 0

    init(snapshot: WorldSnapshot, id: ID, isSchool: Bool, floor: Int, style: VisualStyle,
         focusedPersonID: ID? = nil, onFloor: @escaping (Int) -> Void) {
        self.snapshot = snapshot; self.id = id; self.isSchool = isSchool
        self.floor = floor; self.style = style; self.focusedPersonID = focusedPersonID; self.onFloor = onFloor
    }

    var body: some View {
        let encoder = JSONEncoder()
        let _ = encoder.outputFormatting = .sortedKeys
        let signLanguage = preferences.language.rawValue
        let key = "\(id):\(isSchool):\(floor):\(style.rawValue):\(signLanguage):\(focusedPersonID.map(String.init) ?? ""):" + ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        let builder = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: isSchool, floor: floor, style: style, focusedPersonID: focusedPersonID)
        let title = preferences.text
        InteriorSceneContainer(key: key, resetVersion: resetVersion, build: {
            builder.build(classroomTitle: title, language: preferences.language)
        }) { value in
            if value == "exit" {
                if let popupDismiss { popupDismiss() } else { dismiss() }
                return
            }
            guard value.hasPrefix("floor:"), let target = Int(value.dropFirst(6)) else { return }
            onFloor(target)
        }
        .overlay(alignment: .bottomTrailing) {
            InteriorViewControls(language: preferences.language) { resetVersion += 1 }
        }
    }
}

struct BuildingInteriorBuilder {
    let snapshot: WorldSnapshot
    let id: ID
    let isSchool: Bool
    let floor: Int
    let style: VisualStyle
    var focusedPersonID: ID? = nil
    private let roomFrontZ: Float = 1.6

    static func houseFloorCount(capacity: Int) -> Int {
        capacity >= 4 ? 3 : 2
    }

    private var houseCapacity: Int {
        snapshot.houses.first { $0.id == id }?.capacity ?? 0
    }

    var floorCount: Int {
        isSchool ? 4 : Self.houseFloorCount(capacity: houseCapacity)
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
    // D-852/D-872: presentation-only, deterministic bedroom assignment.
    private var bedroomExamples: [[WorkerView]] {
        let residents = listedPeople.filter { !$0.isDead }.sorted { $0.id < $1.id }
        let adults = residents.filter { $0.kind == .adult }
        let children = residents.filter { $0.kind == .child }
        let adultIDs = Set(adults.map(\.id))
        let candidates = adults.filter {
            $0.knownFamilyHomeID != id && $0.knownAdoptiveHomeID != id &&
                Set($0.knownParentIDs ?? []).isDisjoint(with: adultIDs)
        }
        func canShare(_ first: WorkerView, _ second: WorkerView) -> Bool {
            let firstParents = Set(first.knownParentIDs ?? [])
            let secondParents = Set(second.knownParentIDs ?? [])
            return !firstParents.contains(second.id) && !secondParents.contains(first.id) &&
                first.knownSiblingID != second.id && second.knownSiblingID != first.id &&
                firstParents.isDisjoint(with: secondParents)
        }
        let confirmedPair = residents.compactMap { person -> [WorkerView]? in
            let parents = candidates.filter { (person.knownParentIDs ?? []).contains($0.id) }
            return parents.count == 2 && canShare(parents[0], parents[1]) ? parents : nil
        }.first
        let first = candidates.first
        let second = first.flatMap { one in candidates.dropFirst().first { canShare(one, $0) } }
        let pair = confirmedPair ?? [first, second].compactMap { $0 }
        let assigned = Set(pair.map(\.id))
        var rooms: [[WorkerView]] = pair.isEmpty ? [] : [pair]
        rooms += adults.filter { !assigned.contains($0.id) }.map { [$0] }
        rooms += children.map { [$0] }
        return rooms
    }
    private var firstFloorBedroomCount: Int {
        houseCapacity == 3 || houseCapacity >= 6 ? 3 : 2
    }

    private func bedroomRange(on floor: Int) -> Range<Int> {
        if floor == 1 { return 0..<firstFloorBedroomCount }
        let start = firstFloorBedroomCount
        return start..<max(start, min(houseCapacity, start + 3))
    }

    private func bedroomCenter(_ index: Int, on floor: Int) -> Float {
        let center = Float(index * 4 - 4)
        return floor == 1 && firstFloorBedroomCount == 3 && index == 2 ? center - 1 : center
    }
    private func bedroomExample(_ index: Int) -> [WorkerView] {
        index < bedroomExamples.count ? bedroomExamples[index] : []
    }
    private func bedroomIndex(for person: WorkerView) -> Int? {
        bedroomExamples.firstIndex { $0.contains(where: { $0.id == person.id }) }
    }
    private func showsSleeping(_ person: WorkerView) -> Bool {
        guard !isSchool, person.dinnerLocation == nil else { return false }
        if person.activity == .sleeping { return true }
        let isNight = snapshot.dayProgress >= 19.0 / 24 || snapshot.dayProgress < 7.0 / 24
        return isNight && person.activity == .idle && bedroomIndex(for: person) != nil
    }

    private enum HouseActivity {
        case sofa(Int)
        case kitchen
        case desk(floor: Int, room: Int)
        case playroom(floor: Int, room: Int)
        case garden(Int)
    }

    private var houseActivities: [ID: HouseActivity] {
        guard !isSchool else { return [:] }
        let people = occupants.filter { $0.dinnerLocation == nil && !showsSleeping($0) }
            .sorted { $0.id < $1.id }
        var result: [ID: HouseActivity] = [:]
        var sofaCount = 0
        var gardenCount = 0
        var kitchenOccupied = false
        for person in people {
            if person.kind == .child {
                if let bedroom = bedroomIndex(for: person),
                   let bedroomFloor = (1..<floorCount).first(where: { bedroomRange(on: $0).contains(bedroom) }) {
                    let room = bedroom - bedroomRange(on: bedroomFloor).lowerBound
                    if (person.age ?? 0) < 5 {
                        result[person.id] = .playroom(floor: bedroomFloor, room: room)
                    } else if person.id.isMultiple(of: 2) {
                        result[person.id] = .desk(floor: bedroomFloor, room: room)
                    } else {
                        result[person.id] = .garden(gardenCount)
                        gardenCount += 1
                    }
                } else {
                    result[person.id] = .garden(gardenCount)
                    gardenCount += 1
                }
            } else if sofaCount < 2 {
                result[person.id] = .sofa(sofaCount)
                sofaCount += 1
            } else if !kitchenOccupied {
                result[person.id] = .kitchen
                kitchenOccupied = true
            } else {
                result[person.id] = .garden(gardenCount)
                gardenCount += 1
            }
        }
        return result
    }

    // Classroom and bed placement are illustrative; the snapshot has no room or bed assignment.
    func displayFloor(for person: WorkerView) -> Int? {
        if isSchool && playgroundPeople.contains(where: { $0.id == person.id }) { return -1 }
        guard occupants.contains(where: { $0.id == person.id }) else { return nil }
        if !isSchool && person.dinnerLocation == .garden { return -1 }
        if isSchool, person.activity == .studying, let skill = person.studyingSkill,
           let index = Self.schoolSkills.firstIndex(where: { $0.contains(skill) }) { return index }
        if showsSleeping(person) {
            guard let index = bedroomIndex(for: person) else { return 1 }
            return (1..<floorCount).first(where: { bedroomRange(on: $0).contains(index) }) ?? 1
        }
        if let activity = houseActivities[person.id] {
            switch activity {
            case .garden: return -1
            case .desk(let bedroomFloor, _), .playroom(let bedroomFloor, _): return bedroomFloor
            case .sofa, .kitchen: return 0
            }
        }
        // The snapshot confirms the building, but not a room. Place remaining
        // occupants on the ground floor as an explicitly illustrative fallback.
        return 0
    }
    static let schoolSkills: [[Skill?]] = [
        [.woodWorking, .ironWorking, .stoneWorking],
        [.buildingEfficiency, .woodGathering, .ironGathering],
        [.stoneGathering, .hunting, .farming],
        [.trading, .teaching, .cooking]
    ]
    static func roomDoorCenter(_ index: Int) -> CGFloat {
        CGFloat(index * 4 - 4) + (index == 2 ? -0.2 : 0.9)
    }
    private static func pupilDeskOffsets(room: Int) -> [Float] {
        room == 2 ? [0.4, 0.8, 1.2, 1.6] : [-1.55, -1.05, -0.55, -0.05]
    }
    private static let pupilDeskRows: [Float] = [-0.55, 0.2, 0.95]
    private static let backWindowCenters: [Float] = [-4, -1.3, 4]
    // Shared by chair geometry and diner placement; independent of house capacity.
    private static let diningSeats: [(x: Float, z: Float)] = [-3.05, -1.15].flatMap { z in
        [Float(-0.95), 0, 0.95].map { (x: $0, z: Float(z)) }
    }

    func build(classroomTitle: (String) -> String = { $0 }, language: Preferences.Language = .defaultLanguage) -> SCNScene {
        let scene = SCNScene(), root = scene.rootNode
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        if floor == -1 {
            exterior(root)
            if isSchool {
                for (index, person) in playgroundPeople.enumerated() { figure(root, person: person, index: index) }
            } else {
                let diners = occupants.filter { $0.dinnerLocation == .garden }.sorted { $0.id < $1.id }
                let visible = occupants.filter { displayFloor(for: $0) == -1 }.sorted { $0.id < $1.id }
                for (index, person) in visible.enumerated() {
                    figure(root, person: person, index: index,
                           diningIndex: diners.firstIndex(where: { $0.id == person.id }))
                }
                for index in diners.indices.prefix(Self.diningSeats.count) {
                    let x = -4.75 + Float(index % 3) * 0.95
                    addDinnerFood(to: root, x: x, z: index < 3 ? -0.3 : 0.3)
                }
            }
            camera(root)
            SceneKitPresentationSupport.setPaused(snapshot.isPaused || (isSchool && snapshot.isGameOver), on: scene)
            Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
            return scene
        }
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        box(root, "floor", 12, 0.3, 8, 0, -0.15, 0, isSchool ? "#dfd5ed" : "#c69b75")
        windowedBackWall(root, color: isSchool ? "#f4effb" : "#f4e3ce")
        box(root, "sideWall", 0.2, 4, 8, -6, 2, 0, "#eadcc8")
        for (index, x) in Self.backWindowCenters.enumerated() {
            box(root, "window:\(index)", 1.25, 1, 0.08, x, 1.5, -4, dark ? "#273957" : "#b9e3f5")
            box(root, "windowFrame", 0.08, 1, 0.1, x, 1.5, -3.8, "#fff8ed")
            box(root, "windowFrame", 1.3, 0.08, 0.1, x, 1.5, -3.8, "#fff8ed")
            let lamp = box(root, "lamp:\(index)", 0.65, 0.16, 0.65, x, 3.65, -1.5, dark ? "#ffdc86" : "#eee1c5")
            if dark { lamp.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722") }
            if dark {
                let light = SCNLight(); light.type = .omni; light.color = Palette.color("#ffdb98"); light.intensity = 350
                let node = SCNNode(); node.name = "nightLight"; node.light = light; node.position = SCNVector3(x, 3.4, -1.5); root.addChildNode(node)
            }
        }
        if isSchool { school(root, classroomTitle: classroomTitle) } else { house(root, language: language) }
        if floor == 0 {
            door(root, x: 0)
            exteriorDoor(root, target: -1, x: 2.5)
        }
        if floor > 0 { InteriorStaircase.add(to: root, name: "select:floor:\(floor - 1)", x: -4.8, up: false) }
        if floor + 1 < floorCount {
            InteriorStaircase.add(to: root, name: "select:floor:\(floor + 1)", x: 4.8, up: true)
        }
        if !isSchool {
            for item in snapshot.scavengerHunt?.searchItems ?? []
                where !item.isCollected && item.buildingID == id && item.floor == floor {
                guard let position = item.position else { continue }
                let marker = ScavengerSearchPresentationCatalog.marker(for: item)
                marker.position = SCNVector3(Float(position.x), 0, Float(position.y))
                root.addChildNode(marker)
            }
        }
        let visible = occupants.filter { person in displayFloor(for: person) == floor && !playgroundPeople.contains(where: { $0.id == person.id }) }
        let diners = visible.filter { $0.dinnerLocation == .diningRoom }.sorted { $0.id < $1.id }
        for (index, person) in visible.enumerated() {
            figure(root, person: person, index: index,
                   diningIndex: diners.firstIndex(where: { $0.id == person.id }))
        }
        for index in diners.indices.prefix(Self.diningSeats.count) {
            let seat = Self.diningSeats[index]
            addDinnerFood(to: root, x: seat.x, z: index < 3 ? -2.45 : -1.75)
        }
        if floor == 0 && QueenNavigationDestination.isInside(id, in: snapshot) {
            Self.addVisitingQueen(to: root)
        }
        camera(root)
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        Palette.apply(style: style, weather: .sunny, to: scene)
        return scene
    }

    static func addVisitingQueen(to root: SCNNode) {
        let queen = SCNNode()
        queen.name = "queen"
        queen.position = SCNVector3(3.5, 0, 1.5)
        let scale = WorkerFigureAppearance.interiorAdultScale
        queen.scale = SCNVector3(scale, scale, scale)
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
    private func windowedBackWall(_ root: SCNNode, color: String) {
        var left: Float = -6
        for x in Self.backWindowCenters {
            let right = x - 0.625
            box(root, "backWall", CGFloat(right - left), 4, 0.2, (left + right) / 2, 2, -4, color)
            box(root, "backWall", 1.25, 1, 0.2, x, 0.5, -4, color)
            box(root, "backWall", 1.25, 2, 0.2, x, 3, -4, color)
            left = x + 0.625
        }
        box(root, "backWall", CGFloat(6 - left), 4, 0.2, (left + 6) / 2, 2, -4, color)
    }
    private func exteriorFloors() -> Int {
        if isSchool { return 4 }
        if snapshot.houses.contains(where: { $0.id == id }) {
            return floorCount
        }
        if let building = snapshot.buildings.first(where: { $0.id == id }) {
            if building.type == .restaurant { return building.level >= 20 ? 2 : 1 }
            let level = building.level
            switch level {
            case ...1: return 1
            case 2...3: return 2
            default: return 3
            }
        }
        return 2
    }

    private func exterior(_ root: SCNNode) {
        let floors = exteriorFloors()
        let facadeHeight = max(4.0, CGFloat(floors) * 2.0)
        box(root, "exteriorGround", 12, 0.3, 8, 0, -0.15, 0, "#9fc886")
        box(root, "exteriorFacade", 12, facadeHeight, 0.3, 0, Float(facadeHeight / 2), -4, isSchool ? "#f4effb" : "#f4e3ce")
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        let doorLevel: Int = 0
        for floorIndex in 0..<floors {
            let y: Float = 1.5 + Float(floorIndex) * 2.0
            for (index, x) in Self.backWindowCenters.enumerated() {
                if floorIndex == doorLevel && abs(x) < 1.0 { continue }
                let window = box(root, "exteriorWindow:\(floorIndex):\(index)", 1.25, 1, 0.1, x, y, -3.8, dark ? "#ffd889" : "#b9e3f5")
                if dark { window.geometry?.firstMaterial?.emission.contents = Palette.color("#9c6722") }
            }
        }
        // Simple roof silhouette.
        let roofY = Float(facadeHeight)
        box(root, "exteriorRoof", 12.4, 0.25, 0.5, 0, roofY + 0.12, -3.95, isSchool ? "#8a7a9a" : "#a86a54")
        box(root, "exteriorRoofTop", 10.5, 0.2, 0.35, 0, roofY + 0.35, -4.0, isSchool ? "#7a6a8a" : "#965a46")
        exteriorDoor(root, target: 0, x: 0, z: -3.8)
        if isSchool {
            schoolBell(root, x: 4.8, z: -3.7)
            swing(root, x: -4)
            box(root, "seesawBase", 0.4, 0.6, 0.6, 0, 0.3, 0, "#9b7955")
            let plank = box(root, "walkYard:seesaw:\(id)", 2.4, 0.15, 0.5, 0, 0.7, 0, "#e4ad55")
            plank.eulerAngles.z = 0.15
            slide(root, x: 3.5)
        } else {
            box(root, "gardenPath", 1.25, 0.03, 7.5, 0, 0.02, 0, "#decbb0")
            for x: Float in [-5.7, 5.7] {
                for z: Float in [-3, -1.5, 0, 1.5, 3] {
                    box(root, "fencePost", 0.12, 0.85, 0.12, x, 0.42, z, "#b08d65")
                }
                for y: Float in [0.3, 0.7] {
                    box(root, "fenceRail", 0.1, 0.1, 6.2, x, y, 0, "#d0ad7d")
                }
            }
            for x: Float in [-5, -3.5, -2, 2, 3.5, 5] {
                box(root, "gardenBackFencePost", 0.12, 0.85, 0.12, x, 0.42, 3.75, "#b08d65")
            }
            for y: Float in [0.3, 0.7] {
                box(root, "gardenBackFenceRail", 11.4, 0.1, 0.1, 0, y, 3.75, "#d0ad7d")
            }
            box(root, "patio", 4.3, 0.04, 3.2, -3.5, 0.03, 0, "#e5d7c0")
            box(root, "gardenTable", 2.8, 0.15, 1, -3.8, 0.8, 0, "#a97952")
            for x: Float in [-4.9, -2.7] {
                for z: Float in [-0.35, 0.35] { box(root, "tableLeg", 0.1, 0.75, 0.1, x, 0.4, z, "#936944") }
            }
            for z: Float in [-1, 1] {
                box(root, "gardenBench", 2.8, 0.14, 0.45, -3.8, 0.48, z, "#c49b71")
                for x: Float in [-4.9, -2.7] { box(root, "benchLeg", 0.1, 0.45, 0.1, x, 0.24, z, "#936944") }
            }
            box(root, "barbecue", 0.9, 0.5, 0.7, -1.6, 0.75, -1, "#44494b")
            box(root, "barbecueGrill", 0.95, 0.07, 0.75, -1.6, 1.02, -1, "#707779")
            for x: Float in [-1.95, -1.25] { box(root, "barbecueLeg", 0.1, 0.55, 0.1, x, 0.28, -1, "#555b5d") }
            for z: Float in [-1.25, -1.08, -0.91, -0.74] {
                box(root, "barbecueGrillBar", 0.8, 0.035, 0.035, -1.6, 1.07, z, "#d5d9d4")
            }
            box(root, "gardenTableCloth", 1.2, 0.025, 0.65, -3.8, 0.89, 0, "#f7e9d4")
            for x: Float in [-4.75, -3.8, -2.85] {
                for z: Float in [-0.3, 0.3] {
                    let plate = SCNNode(geometry: SCNCylinder(radius: 0.16, height: 0.03))
                    plate.name = "gardenPlate"; plate.position = SCNVector3(x, 0.92, z)
                    plate.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff9eb"); root.addChildNode(plate)
                }
            }
            for (index, x) in [Float(-5), -4, -3, -2, 2, 3, 4, 5].enumerated() {
                let bloom = SCNNode(geometry: SCNSphere(radius: 0.13))
                bloom.name = "gardenFlower"
                bloom.position = SCNVector3(x, 0.2, 3.5)
                bloom.geometry?.firstMaterial?.diffuse.contents = Palette.color(index.isMultiple(of: 2) ? "#eb83a6" : "#f2c65c")
                root.addChildNode(bloom)
                box(root, "flowerStem", 0.04, 0.22, 0.04, x, 0.1, 3.5, "#6a9c5d")
            }
            if let house = snapshot.houses.first(where: { $0.id == id }),
               snapshot.workers.contains(where: { house.residentIDs.contains($0.id) && !$0.isDead && $0.kind == .child }) {
                swing(root, x: 1.2)
                slide(root, x: 4)
                box(root, "sandbox", 1.8, 0.18, 1.4, 2.8, 0.09, 2.2, "#e6c994")
                for z: Float in [1.5, 2.9] { box(root, "sandboxEdge", 1.95, 0.24, 0.12, 2.8, 0.12, z, "#b58b5f") }
                for x: Float in [1.85, 3.75] { box(root, "sandboxEdge", 0.12, 0.24, 1.4, x, 0.12, 2.2, "#b58b5f") }
                box(root, "sandboxToy", 0.28, 0.22, 0.28, 2.5, 0.25, 2.2, "#efae58")
                box(root, "sandboxToy", 0.22, 0.15, 0.3, 3.1, 0.22, 2.35, "#73b5c9")
            }
        }
    }
    private func exteriorDoor(_ root: SCNNode, target: Int, x: Float, z: Float = 4) {
        let group = SCNNode(); group.name = "select:floor:\(target)"; group.position = SCNVector3(x, 0, z); root.addChildNode(group)
        for dx: Float in [-0.55, 0.55] { box(group, "exteriorDoorFrame", 0.12, 2, 0.2, dx, 1, 0, "#b07d4f") }
        box(group, "exteriorDoorFrame", 1.2, 0.12, 0.2, 0, 1.95, 0, "#b07d4f")
        let pane = box(group, "exteriorDoorPane", 1, 2, 0.08, 0, 1, 0, "#c8e8ed")
        pane.geometry?.firstMaterial?.transparency = 0.32
        box(group, "doorHandle", 0.12, 0.12, 0.12, 0.4, 0.9, 0.18, "#f4d79a")
        DoorSign.add(to: group, destination: target == -1 ? .outdoorArea : .inside, height: 2.26)
    }
    private func swing(_ root: SCNNode, x: Float) {
        let group = SCNNode(); group.name = "walkYard:swing:\(id)"; group.position = SCNVector3(x, 0, 0); root.addChildNode(group)
        for dx: Float in [-1, 1] { box(group, "swingPost", 0.15, 2.2, 0.15, dx, 1.1, 0, "#997b5e") }
        box(group, "swingBeam", 2.2, 0.15, 0.15, 0, 2.2, 0, "#997b5e")
        let moving = SCNNode(); moving.name = "yardSwingMoving"
        moving.position = SCNVector3(0, 2.2, 0); group.addChildNode(moving)
        for dx: Float in [-0.35, 0.35] { box(moving, "swingRope", 0.05, 1.3, 0.05, dx, -0.75, 0, "#eae0ca") }
        box(moving, "swingSeat", 0.9, 0.12, 0.5, 0, -1.4, 0, "#d88b78")
    }
    private func slide(_ root: SCNNode, x: Float) {
        let group = SCNNode(); group.name = "walkYard:slide:\(id)"; group.position = SCNVector3(x, 0, 0); root.addChildNode(group)
        box(group, "slidePlatform", 1, 0.15, 0.8, 0, 1.6, -0.5, "#d9aa67")
        let slope = box(group, "slideSlope", 1, 0.12, 2.6, 0, 0.8, 0.6, "#e48b71")
        slope.eulerAngles.x = -0.55
        for dx: Float in [-0.4, 0.4] { box(group, "slidePost", 0.12, 1.6, 0.12, dx, 0.8, -0.5, "#997b5e") }
    }
    private func house(_ root: SCNNode, language: Preferences.Language) {
        func text(_ key: String) -> String {
            AppLocalization.string(key, language: language)
        }
        for x: Float in [-2, 2] {
            let wall = box(root, "glassPartition", 0.12, 2.4, 5.6, x, 1.2, -1.2, "#e4d7c8")
            wall.geometry?.firstMaterial?.transparency = 0.30
            box(root, "partitionTrim", 0.14, 0.1, 5.6, x, 2.4, -1.2, "#bca78d")
        }
        roomFrontWalls(root, color: "#e4d7c8", trim: "#b08d72")
        if floor == 0 {
            classroomSign(root, index: 0, x: -4, title: text("house.room.kitchen"))
            classroomSign(root, index: 1, x: 0, title: text("Eetkamer"))
            classroomSign(root, index: 2, x: 4, title: text("Woonkamer"))
            for (x, width): (Float, CGFloat) in [(-4.925, 0.35), (-3.375, 1.75)] {
                box(root, "kitchen", width, 0.16, 0.8, x, 0.86, -2.7, "#d8b49a")
            }
            for z: Float in [-3.02, -2.38] {
                box(root, "counterSinkEdge", 0.7, 0.16, 0.16, -4.4, 0.86, z, "#d8b49a")
            }
            for x: Float in [-4.6, -3.8, -3] { box(root, "cupboard", 0.6, 0.65, 0.6, x, 0.45, -2.6, "#ead5b4") }
            box(root, "sink", 0.7, 0.12, 0.48, -4.4, 0.78, -2.7, "#add0dc")
            box(root, "kitchenTap", 0.08, 0.3, 0.08, -4.5, 1.14, -2.95, "#a9b5b7")
            box(root, "kitchenTapSpout", 0.08, 0.08, 0.23, -4.5, 1.27, -2.85, "#a9b5b7")
            box(root, "stove", 0.7, 0.08, 0.48, -3.2, 0.97, -2.7, "#60666c")
            let fridge = SCNNode(); fridge.name = "houseFridge"; root.addChildNode(fridge)
            box(fridge, "fridge", 0.75, 1.85, 0.09, -5.35, 0.925, -3.755, "#c8d5d3")
            for x: Float in [-5.68, -5.02] {
                box(fridge, "fridge", 0.09, 1.85, 0.62, x, 0.925, -3.4, "#e5eeec")
            }
            for y: Float in [0.05, 0.65, 1.25, 1.8] {
                box(fridge, "fridge", 0.66, 0.08, 0.62, -5.35, y, -3.4, "#e5eeec")
            }
            let fridgeHinge = SCNNode(); fridgeHinge.name = "houseFridgeHinge"
            fridgeHinge.position = SCNVector3(-5.725, 0, -3.08); fridge.addChildNode(fridgeHinge)
            box(fridgeHinge, "fridge", 0.75, 1.85, 0.1, 0.375, 0.925, 0, "#e5eeec")
            box(fridgeHinge, "fridgeHandle", 0.08, 0.38, 0.08, 0.64, 1.15, 0.09, "#91a5a4")
            box(fridgeHinge, "fridgeDivider", 0.7, 0.035, 0.035, 0.375, 1.3, 0.07, "#abbcba")
            WalkStorageChest.add(to: root, name: "select:houseStorage:chest",
                                 position: SCNVector3(-5.58, 0, 3.05), rotation: .pi / 2)
            for dx: Float in [-0.18, 0.18] {
                let burner = SCNNode(geometry: SCNCylinder(radius: 0.12, height: 0.025))
                burner.name = "stoveBurner"; burner.position = SCNVector3(-3.2 + dx, 1.03, -2.7)
                burner.geometry?.firstMaterial?.diffuse.contents = Palette.color("#333b3d"); root.addChildNode(burner)
            }
            box(root, "diningTable", 2.8, 0.18, 1.1, 0, 0.8, -2.1, "#a97952")
            box(root, "tableRunner", 0.55, 0.025, 1.0, 0, 0.91, -2.1, "#f2ddc7")
            for x: Float in [-0.95, 0, 0.95] {
                for z: Float in [-2.45, -1.75] {
                    let plate = SCNNode(geometry: SCNCylinder(radius: 0.16, height: 0.03))
                    plate.name = "diningPlate"; plate.position = SCNVector3(x, 0.91, z)
                    plate.geometry?.firstMaterial?.diffuse.contents = Palette.color("#fff9ed")
                    root.addChildNode(plate)
                }
            }
            for x: Float in [-1.15, 1.15] { box(root, "tableLeg", 0.14, 0.8, 0.14, x, 0.4, -2.1, "#936944") }
            for seat in Self.diningSeats {
                box(root, "diningChair", 0.45, 0.4, 0.45, seat.x, 0.2, seat.z, "#c8a879")
            }
            box(root, "sofa", 0.8, 0.6, 2.3, 5.15, 0.35, -1.4, "#a8b7d4")
            box(root, "sofaBack", 0.2, 0.6, 2.3, 5.45, 0.75, -1.4, "#8d9fbd")
            for z: Float in [-2.1, -0.7] { box(root, "sofaCushion", 0.18, 0.4, 0.5, 5.27, 0.76, z, "#e5c4ba") }
            box(root, "televisionStand", 0.45, 0.45, 1.65, 2.4, 0.225, -1.4, "#9d7657")
            box(root, "television", 0.12, 1.05, 1.65, 2.4, 1.05, -1.4, "#303a42")
            box(root, "televisionScreen", 0.025, 0.85, 1.4, 2.48, 1.05, -1.4, "#7293a3")
            box(root, "livingRoomRug", 2.3, 0.035, 2.5, 3.85, 0.025, -1.4, "#dfb7a5")
            box(root, "coffeeTable", 0.6, 0.12, 1.1, 4, 0.45, -1.4, "#b99370")
            box(root, "livingRoomBook", 0.25, 0.08, 0.35, 4, 0.56, -1.4, "#7999bc")
            if snapshot.animals.contains(where: { $0.kind == .cat && $0.homeID == id }) {
                box(root, "catBasketBase", 0.9, 0.15, 0.65, 5.2, 0.1, 0.35, "#b58b63")
                for z: Float in [0.05, 0.65] {
                    box(root, "catBasketSide", 0.9, 0.23, 0.1, 5.2, 0.23, z, "#b58b63")
                }
                for x: Float in [4.8, 5.6] {
                    box(root, "catBasketEnd", 0.1, 0.23, 0.65, x, 0.23, 0.35, "#b58b63")
                }
                box(root, "catBasketCushion", 0.68, 0.08, 0.43, 5.2, 0.2, 0.35, "#e5c4ba")
            }
        } else {
            let range = bedroomRange(on: floor)
            let count = range.count
            for index in 0..<count {
                let x = bedroomCenter(index, on: floor)
                let slot = range.lowerBound + index
                let example = bedroomExample(slot)
                let child = example.first(where: { $0.kind == .child })
                let isBaby = child?.age.map { $0 < 5 } == true
                let isOlderChild = child?.age.map { $0 >= 5 } == true
                let accent = child.map { $0.sex == .female ? "#e5a9c5" : "#9bbce7" } ?? "#c5b4db"
                let double = slot == 0
                let width: CGFloat = double ? 2.0 : 1.1
                let label = example.isEmpty
                    ? text("Gastenkamer")
                    : example.map(\.name).joined(separator: ", ")
                classroomSign(root, index: index, x: x, title: label)
                if isBaby {
                    box(root, "cribMattress", 1.05, 0.3, 1.55, x, 0.4, -2, "#fff8ed")
                    box(root, "cribBlanket", 0.9, 0.12, 0.85, x, 0.61, -1.75, accent)
                    box(root, "pillow", 0.65, 0.1, 0.32, x, 0.6, -2.47, "#fff8ed")
                    for dx: Float in [-0.57, 0.57] {
                        box(root, "cribRail", 0.1, 0.8, 1.65, x + dx, 0.65, -2, "#d9b794")
                    }
                    for z: Float in [-2.8, -1.2] {
                        box(root, "cribEnd", 1.25, 0.8, 0.1, x, 0.65, z, "#d9b794")
                    }
                } else {
                    box(root, double ? "doubleBed" : "singleBed", width, 0.4, 2.2, x, 0.25, -2, "#a57d65")
                    box(root, "blanket", width - 0.15, 0.2, 1.6, x, 0.55, -1.8, accent)
                    if double {
                        for dx: Float in [-0.47, 0.47] { box(root, "pillow", 0.75, 0.16, 0.45, x + dx, 0.65, -2.6, "#fff8ed") }
                    } else {
                        box(root, "pillow", 0.75, 0.16, 0.45, x, 0.65, -2.6, "#fff8ed")
                    }
                }
                box(root, "curtain", 0.25, 1.15, 0.1, x - 0.7, 2.8, -3.8, accent)
                box(root, "curtain", 0.25, 1.15, 0.1, x + 0.7, 2.8, -3.8, accent)
                if child != nil {
                    box(root, "childRoomRug", 2.4, 0.035, 1.0, x, 0.025, 0.1, accent)
                    box(root, "childPoster", 0.65, 0.65, 0.08, x + 1.35, 2.3, -3.82, accent)
                    box(root, "posterStar", 0.24, 0.24, 0.08, x + 1.35, 2.3, -3.75, "#ffed9a")
                    box(root, "toyBox", 0.65, 0.4, 0.48, x - 1.25, 0.22, -1.2, accent)
                    if isBaby {
                        let rattle = SCNNode(geometry: SCNSphere(radius: 0.15))
                        rattle.name = "babyRattle"; rattle.position = SCNVector3(x - 1.15, 0.17, -0.5)
                        rattle.geometry?.firstMaterial?.diffuse.contents = Palette.color(accent); root.addChildNode(rattle)
                        box(root, "rattleHandle", 0.07, 0.07, 0.34, x - 1.15, 0.09, -0.25, "#f1d786")
                    } else if isOlderChild {
                        box(root, "childDesk", 0.75, 0.12, 0.5, x + 1.35, 0.7, -2.8, "#d7b68f")
                        box(root, "childDeskLeg", 0.1, 0.65, 0.1, x + 1.35, 0.34, -2.8, "#ad8868")
                        box(root, "childDeskChair", 0.42, 0.1, 0.4, x + 1.35, 0.4, -2.05, "#c8a47a")
                        box(root, "childDeskChairBack", 0.42, 0.55, 0.08, x + 1.35, 0.68, -1.87, "#ac835f")
                        for dx: Float in [-0.15, 0.15] {
                            for dz: Float in [-0.13, 0.13] {
                                box(root, "childDeskChairLeg", 0.06, 0.38, 0.06, x + 1.35 + dx, 0.19, -2.05 + dz, "#92704f")
                            }
                        }
                        box(root, "toyBlock", 0.28, 0.28, 0.28, x - 1.15, 0.16, -0.5, "#efb85e")
                        box(root, "toyBlock", 0.28, 0.28, 0.28, x - 0.82, 0.16, -0.5, accent)
                    }
                } else {
                    box(root, "wardrobe", 0.6, 1.8, 0.55, x + 1.5, 0.9, -3.35, "#d1b598")
                }
            }
            if floor == 1 {
                let bathroom = SCNNode()
                if count == 3 {
                    bathroom.position.x = 4
                    bathroom.scale.x = 0.35
                } else {
                    classroomSign(root, index: 2, x: 4, title: text("Badkamer"))
                }
                root.addChildNode(bathroom)
                box(bathroom, "bathBase", 2.2, 0.15, 1.1, 4, 0.125, -2.1, "#e9f4f4")
                for z: Float in [-2.6, -1.6] { box(bathroom, "bathSide", 2.2, 0.45, 0.1, 4, 0.4, z, "#e9f4f4") }
                for x: Float in [2.95, 5.05] { box(bathroom, "bathEnd", 0.1, 0.45, 1.1, x, 0.4, -2.1, "#e9f4f4") }
                box(bathroom, "bathWater", 1.95, 0.04, 0.85, 4, 0.43, -2.1, "#b9e3f5")
                box(bathroom, "bathroomSink", 0.55, 0.22, 0.45, 5.2, 0.7, -3.1, "#f5ffff")
            } else if count < 3 {
                for index in count..<3 {
                    classroomSign(root, index: index, x: Float(index * 4 - 4), title: text("Zolder"))
                }
            }
        }
    }
    private func school(_ root: SCNNode, classroomTitle: (String) -> String) {
        // The bell belongs to the ground-floor entrance, not a classroom.
        if floor == 0 { schoolBell(root, x: 1.15, z: 2.85) }
        for (index, x) in [Float(-4), 0, 4].enumerated() {
            box(root, "blackboard:\(index)", 2.3, 1.2, 0.1, x, 1.7, -3.8, "#3c5a46")
            for line in 0..<3 {
                box(root, "chalkWriting", line == 2 ? 1.0 : 1.55, 0.035, 0.03,
                    x - 0.15, 1.95 - Float(line) * 0.25, -3.73, "#d5e8ce")
            }
            box(root, "desk", 1.8, 0.16, 0.8, x, 0.75, -1.8, "#b88962")
            for dx: Float in [-0.72, 0.72] {
                for dz: Float in [-0.28, 0.28] {
                    box(root, "deskLeg", 0.12, 0.7, 0.12, x + dx, 0.35, -1.8 + dz, "#8f6239")
                }
            }
            box(root, "schoolChairSeat", 0.65, 0.1, 0.55, x - 0.45, 0.43, -0.85, "#c8a47a")
            box(root, "schoolChairBack", 0.65, 0.65, 0.1, x - 0.45, 0.73, -0.55, "#ac835f")
            for dx: Float in [-0.24, 0.24] {
                for dz: Float in [-0.2, 0.2] {
                    box(root, "schoolChairLeg", 0.07, 0.42, 0.07, x - 0.45 + dx, 0.21, -0.85 + dz, "#92704f")
                }
            }
            box(root, "book", 0.4, 0.08, 0.3, x, 0.87, -1.8, "#5b8def")
            for dx in Self.pupilDeskOffsets(room: index) {
                for z in Self.pupilDeskRows {
                    let deskX = x + dx
                    box(root, "pupilDesk", 0.36, 0.09, 0.36, deskX, 0.55, z, "#d0a578")
                    for legX: Float in [-0.15, 0.15] {
                        for legZ: Float in [-0.12, 0.12] {
                            box(root, "pupilDeskLeg", 0.06, 0.52, 0.06, deskX + legX, 0.26, z + legZ, "#98704e")
                        }
                    }
                    box(root, "pupilChairSeat", 0.32, 0.08, 0.28, deskX, 0.3, z + 0.32, "#bd916a")
                    box(root, "pupilChairBack", 0.32, 0.42, 0.06, deskX, 0.5, z + 0.46, "#a77a57")
                    for legX: Float in [-0.11, 0.11] {
                        for legZ: Float in [-0.1, 0.1] {
                            box(root, "pupilChairLeg", 0.05, 0.29, 0.05, deskX + legX, 0.145, z + 0.32 + legZ, "#98704e")
                        }
                    }
                    box(root, "pupilBook", 0.25, 0.035, 0.2, deskX, 0.62, z, "#eee3cb")
                }
            }
            if index < 2 {
                let dividerX = x + 2
                box(root, "classroomDivider", 0.12, 2.2, 5.6, dividerX, 1.1, -1.2, "#d8c6e4")
            }
            let skill = Self.schoolSkills[floor][index]
            classroomSign(root, index: index, x: x, title: classroomTitle(skill.map(AppLocalization.PresentationKeys.skill) ?? "Leeshoek"))
            schoolAccessory(root, skill: skill, x: x + 0.65, z: -1.8)
        }
        roomFrontWalls(root, color: "#e5dded", trim: "#a98eae")
    }

    private func roomFrontWalls(_ root: SCNNode, color: String, trim: String) {
        let z = roomFrontZ
        for (index, x) in [Float(-4), 0, 4].enumerated() {
            let doorOffset: Float = index == 2 ? -0.2 : 0.9
            let spans: [(CGFloat, Float)] = index == 2
                ? [(1.35, -1.325), (1.75, 1.125)] : [(2.45, -0.775), (0.65, 1.675)]
            for (width, offset) in spans {
                let wall = box(root, "glassFrontWall", width, 2.4, 0.08, x + offset, 1.2, z, color)
                wall.geometry?.firstMaterial?.transparency = 0.5
                wall.geometry?.firstMaterial?.isDoubleSided = true
            }
            let top = box(root, "glassFrontWall", 0.9, 0.35, 0.08, x + doorOffset, 2.225, z, color)
            top.geometry?.firstMaterial?.transparency = 0.5
            top.geometry?.firstMaterial?.isDoubleSided = true
            for offset: Float in [doorOffset - 0.5, doorOffset + 0.5] {
                box(root, "glassRoomDoorFrame", 0.1, 2.05, 0.1, x + offset, 1.025, z, trim)
            }
            box(root, "glassRoomDoorFrame", 1.1, 0.1, 0.1, x + doorOffset, 2.05, z, trim)
            let door = box(root, "glassRoomDoor", 0.9, 2, 0.06, x + doorOffset, 1, z, "#c8e8ed")
            door.geometry?.firstMaterial?.transparency = 0.5
            door.geometry?.firstMaterial?.isDoubleSided = true
            box(root, "glassRoomDoorHandle", 0.09, 0.09, 0.12, x + doorOffset + 0.3, 0.95, z + 0.08, "#e9c879")
        }
    }
    private func schoolBell(_ root: SCNNode, x: Float, z: Float) {
        box(root, "schoolBellBracket", 0.45, 0.09, 0.4, x, 3.18, z, "#8f6239")
        let bell = SCNNode()
        bell.name = "schoolBell"; bell.position = SCNVector3(x, 3.14, z + 0.12)
        root.addChildNode(bell)
        let cup = SCNNode(geometry: SCNCone(topRadius: 0.10, bottomRadius: 0.26, height: 0.34))
        cup.name = "schoolBellCup"; cup.position = SCNVector3(0, -0.17, 0)
        cup.geometry?.firstMaterial?.diffuse.contents = Palette.color("#e0b84e"); bell.addChildNode(cup)
        let rim = SCNNode(geometry: SCNCylinder(radius: 0.27, height: 0.06))
        rim.name = "bellRim"; rim.position = SCNVector3(0, -0.34, 0)
        rim.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b78732"); bell.addChildNode(rim)
        let clapper = SCNNode(geometry: SCNSphere(radius: 0.06))
        clapper.name = "bellClapper"; clapper.position = SCNVector3(0, -0.4, 0)
        clapper.geometry?.firstMaterial?.diffuse.contents = Palette.color("#a5782d"); bell.addChildNode(clapper)

        // The mockup's bell is a presentation cue during the first and last
        // five minutes of school, not a sound or simulation event.
        let minute = Int(snapshot.dayProgress * 24 * 60)
        let isRinging = (7 * 60 ..< 7 * 60 + 5).contains(minute)
            || (14 * 60 + 10 ..< 14 * 60 + 15).contains(minute)
        guard isRinging, !snapshot.isPaused, !snapshot.isGameOver else { return }

        let swing = SCNAction.sequence([
            .rotateTo(x: 0, y: 0, z: 0.18, duration: 0.12),
            .rotateTo(x: 0, y: 0, z: -0.18, duration: 0.24),
            .rotateTo(x: 0, y: 0, z: 0, duration: 0.12),
            .wait(duration: 0.25)
        ])
        swing.timingMode = .easeInEaseOut
        bell.runAction(.repeatForever(swing), forKey: "schoolBellRinging")
    }
    private func schoolAccessory(_ root: SCNNode, skill: Skill?, x: Float, z: Float) {
        func part(_ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat,
                  _ dx: Float, _ y: Float, _ dz: Float, _ color: String) {
            box(root, name, w, h, d, x + dx, y, z + dz, color)
        }
        switch skill {
        case .woodWorking:
            part("woodworkingBoard", 0.7, 0.08, 0.32, 0, 0.91, 0, "#c59a69")
            part("woodworkingSawBlade", 0.55, 0.12, 0.04, 0.05, 1.03, 0, "#a9b5b7")
            part("woodworkingSawHandle", 0.12, 0.22, 0.08, -0.25, 1.06, 0, "#8f6239")
        case .ironWorking:
            part("anvilBase", 0.55, 0.12, 0.3, 0, 0.93, 0, "#626c76")
            part("anvilTop", 0.68, 0.12, 0.3, 0, 1.15, 0, "#7b8994")
            part("anvilNeck", 0.27, 0.18, 0.22, 0, 1.03, 0, "#626c76")
            part("forgeHearth", 0.55, 0.6, 0.38, -1.2, 0.3, 0.5, "#a6745b")
            part("forgeFire", 0.33, 0.28, 0.05, -1.2, 0.35, 0.72, "#f5a447")
        case .stoneWorking:
            part("masonryBlock", 0.55, 0.3, 0.35, 0, 1.04, 0, "#b2aaa0")
            part("masonryChisel", 0.05, 0.35, 0.05, 0.28, 1.15, 0, "#65717b")
        case .buildingEfficiency:
            part("buildingBricks", 0.6, 0.16, 0.35, 0, 0.97, 0, "#c9795f")
            part("buildingBrick", 0.28, 0.16, 0.35, -0.12, 1.13, 0, "#d99574")
            for dx: Float in [-1.4, -0.85] {
                part("scaffoldPost", 0.08, 1.3, 0.08, dx, 0.65, 0.55, "#a97d50")
            }
            part("scaffoldRail", 0.75, 0.08, 0.08, -1.12, 1.0, 0.55, "#c29a6e")
        case .woodGathering:
            part("log", 0.65, 0.25, 0.3, 0, 1.01, 0, "#a87347")
            part("axeHandle", 0.07, 0.42, 0.07, 0.15, 1.22, 0, "#b48655")
            part("axeHead", 0.3, 0.16, 0.1, 0.08, 1.39, 0, "#8996a1")
        case .ironGathering, .stoneGathering:
            part("sampleRock", 0.55, 0.25, 0.38, 0, 1.01, 0, skill == .ironGathering ? "#7d8c99" : "#b2aaa0")
            part("pickHandle", 0.06, 0.42, 0.06, 0.15, 1.22, 0, "#a7794d")
            part("pickHead", 0.45, 0.08, 0.08, 0.15, 1.42, 0, "#71818a")
            if skill == .stoneGathering {
                part("stoneCartTray", 0.9, 0.2, 0.5, -1.15, 0.4, 0.6, "#b88962")
                for dx: Float in [-1.45, -0.85] {
                    let wheel = SCNNode(geometry: SCNCylinder(radius: 0.17, height: 0.08))
                    wheel.name = "stoneCartWheel"; wheel.position = SCNVector3(x + dx, 0.18, z + 0.9)
                    wheel.eulerAngles.x = .pi / 2
                    wheel.geometry?.firstMaterial?.diffuse.contents = Palette.color("#795339"); root.addChildNode(wheel)
                }
            }
        case .hunting:
            part("targetBoard", 0.6, 0.6, 0.08, 0, 1.2, 0, "#eee1be")
            part("targetCentre", 0.22, 0.22, 0.09, 0, 1.2, 0.05, "#d67464")
            part("targetStand", 0.08, 0.22, 0.08, 0, 0.94, 0, "#8f6239")
        case .farming:
            part("plantPot", 0.42, 0.24, 0.35, 0, 1, 0, "#c48267")
            part("plantStem", 0.06, 0.38, 0.06, 0, 1.29, 0, "#6a9c5d")
            part("plantLeaf", 0.36, 0.09, 0.18, 0, 1.35, 0, "#89b875")
        case .trading:
            part("marketCrate", 0.5, 0.25, 0.35, 0, 1.01, 0, "#c49b71")
            for dx: Float in [-0.16, 0, 0.16] { part("tradeCoin", 0.12, 0.07, 0.12, dx, 1.17, 0, "#e5bd4b") }
        case .teaching:
            part("teachingBook", 0.6, 0.08, 0.38, 0, 0.92, 0, "#927cb8")
            part("teachingPage", 0.53, 0.03, 0.33, 0, 0.98, 0, "#fff5db")
            part("teachingPointer", 0.55, 0.04, 0.04, 0, 1.02, 0, "#a97d50")
        case .cooking:
            part("cookingBoard", 0.65, 0.06, 0.42, 0, 0.92, 0, "#c59a69")
            part("cookingPot", 0.35, 0.22, 0.35, 0, 1.06, 0, "#7b8994")
            part("cookingSpoon", 0.07, 0.35, 0.07, 0.13, 1.28, 0, "#b48655")
            part("readingShelf", 1.0, 1.0, 0.35, -1.2, 0.5, -1.4, "#b88962")
            for i in 0..<4 {
                part("readingShelfBook", 0.15, 0.35, 0.2, -1.53 + Float(i) * 0.2, 0.75, -1.19,
                     i.isMultiple(of: 2) ? "#779bc5" : "#c77f70")
            }
        case nil:
            part("readingBook", 0.55, 0.12, 0.4, 0, 0.94, 0, "#7f99ce")
            part("readingPages", 0.5, 0.04, 0.35, 0, 1.02, 0, "#fff5db")
            part("readingShelf", 1.0, 1.0, 0.35, -1.2, 0.5, -1.4, "#b88962")
            for i in 0..<4 {
                part("readingShelfBook", 0.15, 0.35, 0.2, -1.53 + Float(i) * 0.2, 0.75, -1.19,
                     i.isMultiple(of: 2) ? "#779bc5" : "#c77f70")
            }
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
        let group = SCNNode(); group.name = "select:exit"; group.position = SCNVector3(x, 0, 4); root.addChildNode(group)
        for dx: Float in [-0.6, 0.6] { box(group, "doorFrame", 0.12, 2, 0.22, dx, 1, 0, "#b07d4f") }
        box(group, "doorFrame", 1.3, 0.12, 0.22, 0, 1.95, 0, "#b07d4f")
        let pane = box(group, "doorPane", 1.05, 2, 0.08, 0, 1, 0, "#dff4ff")
        pane.geometry?.firstMaterial?.transparency = 0.32
        box(group, "doorHandle", 0.1, 0.1, 0.1, 0.45, 0.8, 0.23, "#f4d79a")
        DoorSign.add(to: group, destination: .exit, height: 2.26)
    }

    private func addDinnerFood(to root: SCNNode, x: Float, z: Float) {
        let food = SCNNode()
        food.name = "dinnerFood"
        food.position = SCNVector3(x, 0.94, z)
        root.addChildNode(food)
        for (index, color) in ["#bb7851", "#83a65e", "#e7c77f"].enumerated() {
            let piece = SCNNode(geometry: SCNSphere(radius: 0.075))
            piece.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            piece.scale = SCNVector3(1, 0.55, 0.8)
            piece.position = SCNVector3(Float(index - 1) * 0.075, 0.04, 0)
            food.addChildNode(piece)
        }
    }

    private func figure(_ root: SCNNode, person: WorkerView, index: Int, diningIndex: Int? = nil) {
        let group = SCNNode(); group.name = "occupant:\(person.id):\(person.activity.rawValue)"
        let scale = WorkerFigureAppearance.interiorAdultScale * WorkerFigureAppearance.childScale(for: person)
        let homeActivity = houseActivities[person.id]
        var seatedHeight: Float?
        if !isSchool, let diningIndex, diningIndex < Self.diningSeats.count,
           let location = person.dinnerLocation {
            let side: Float = diningIndex < 3 ? -1 : 1
            if location == .garden {
                let x = -4.75 + Float(diningIndex % 3) * 0.95
                group.position = SCNVector3(x, 0.55, side)
                seatedHeight = 0.55
            } else {
                let seat = Self.diningSeats[diningIndex]
                group.position = SCNVector3(seat.x, 0.4, seat.z)
                seatedHeight = 0.4
            }
            group.eulerAngles.y = side < 0 ? 0 : .pi
        } else if isSchool, floor >= 0, person.activity == .studying, let skill = person.studyingSkill,
           let room = Self.schoolSkills[floor].firstIndex(of: skill) {
            let pupils = occupants.filter { $0.activity == .studying && $0.studyingSkill == skill }
                .sorted { $0.id < $1.id }
            let seat = pupils.firstIndex { $0.id == person.id } ?? pupils.count
            let offsets = Self.pupilDeskOffsets(room: room)
            if seat < offsets.count * Self.pupilDeskRows.count {
                let x = Float(room * 4 - 4) + offsets[seat / Self.pupilDeskRows.count]
                let z = Self.pupilDeskRows[seat % Self.pupilDeskRows.count] + 0.32
                group.position = SCNVector3(x, 0.34, z)
                group.eulerAngles.y = .pi
                seatedHeight = 0.34
            } else {
                group.position = SCNVector3(Float(room) * 4 - 4, 0, -0.8)
            }
        } else if showsSleeping(person) {
            let range = bedroomRange(on: floor)
            if let slot = bedroomIndex(for: person), range.contains(slot) {
                let room = slot - range.lowerBound
                let bedX = bedroomCenter(room, on: floor)
                let positionInBed = bedroomExample(slot).firstIndex(where: { $0.id == person.id }) ?? 0
                let offset: Float = slot == 0 ? (positionInBed == 0 ? -0.47 : 0.47) : 0
                let pillowX: Float = bedX + offset
                let pillow = root.childNodes.first { node in
                    node.name == "pillow" && abs(Float(node.position.x) - pillowX) < 0.01
                }
                if let pillow {
                    // The head is a radius-0.22 sphere at local y=0.9.
                    // Rotate the figure lengthwise, face up, then place the
                    // bottom of the scaled head on the actual pillow surface.
                    group.eulerAngles.x = -.pi / 2
                    let pillowTop = Float(pillow.position.y) + Float(pillow.boundingBox.max.y)
                    group.position = SCNVector3(pillowX, pillowTop + 0.22 * scale,
                        Float(pillow.position.z) + 0.9 * scale)
                } else {
                    group.position = SCNVector3(Float(index % 5) * 0.65 - 1.3, 0, 1)
                }
            } else {
                // No represented bed (e.g. a visitor or incomplete snapshot).
                group.position = SCNVector3(Float(index % 5) * 0.65 - 1.3, 0, 1)
            }
        } else if let homeActivity {
            switch homeActivity {
            case .sofa(let seat):
                group.position = SCNVector3(5.1, 0.65, seat == 0 ? -2.05 : -0.75)
                group.eulerAngles.y = -.pi / 2
                seatedHeight = 0.65
            case .kitchen:
                group.position = SCNVector3(-3.2, 0, -1.85)
                group.eulerAngles.y = .pi
            case .desk(_, let room):
                group.position = SCNVector3(bedroomCenter(room, on: floor) + 1.35, 0.45, -2.05)
                group.eulerAngles.y = .pi
                seatedHeight = 0.45
            case .playroom(_, let room):
                group.position = SCNVector3(bedroomCenter(room, on: floor) - 0.8, 0, -0.5)
            case .garden(let place):
                let positions: [(Float, Float)] = [
                    (0.15, 2.6), (1.0, 2.6), (4.2, 2.7),
                    (4.9, 2.7), (0.15, 1.4), (4.8, 1.3)
                ]
                let position = positions[place % positions.count]
                group.position = SCNVector3(position.0, 0, position.1)
            }
        } else {
            let phase = VisualMovement.phase(minute: VisualMovement.minute(snapshot),
                                             rate: 2 * .pi / 10, offset: Double(person.id % 17))
            let step = isSchool ? 0 : Float(sin(phase) * 0.25)
            let x = isSchool ? Float(index % 8) * 0.65 - 2.3 : Float(index % 4) * 0.9 - 1.35
            group.position = SCNVector3(x, 0, min(1.0, Float(index / 8) * 0.25 + 0.5 + step))
            if !isSchool { group.eulerAngles.y = cos(phase) >= 0 ? 0 : .pi }
        }
        group.scale = SCNVector3(scale, scale, scale)
        if case .some = homeActivity { group.isPaused = snapshot.isGameOver }
        root.addChildNode(group)
        if person.id == focusedPersonID {
            let marker = SCNNode(geometry: SCNSphere(radius: 0.14))
            marker.name = "focusedPersonMarker"
            marker.position = SCNVector3(0, 1.5, 0)
            marker.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f4bd35")
            marker.geometry?.firstMaterial?.emission.contents = Palette.color("#b07a05")
            group.addChildNode(marker)
        }
        let clothing = WorkerFigureAppearance.clothingHex(for: person)
        let skin = WorkerFigureAppearance.skinHex(for: person)
        box(group, "body", 0.4, 0.7, 0.3, 0, 0.35, 0, clothing)
        for x: Float in [-0.28, 0.28] {
            let eating = !isSchool && person.dinnerLocation != nil && seatedHeight != nil && x > 0
            let armParent: SCNNode
            if eating {
                let shoulder = SCNNode()
                shoulder.name = "dinnerShoulder"
                shoulder.position = SCNVector3(x, 0.68, 0)
                group.addChildNode(shoulder)
                let movement = SCNAction.repeatForever(.sequence([
                    .rotateTo(x: -1.65, y: 0, z: 0, duration: 1.0),
                    .rotateTo(x: -0.45, y: 0, z: 0, duration: 1.0)
                ]))
                movement.speed = CGFloat(snapshot.speed)
                shoulder.runAction(movement, forKey: "eating")
                armParent = shoulder
            } else {
                armParent = group
            }
            let arm = box(armParent, "arm", 0.13, 0.54, 0.14,
                          eating ? 0 : x, eating ? -0.26 : 0.42, 0, clothing)
            if x > 0, let homeActivity {
                switch homeActivity {
                case .kitchen, .desk, .playroom:
                    let movement = SCNAction.sequence([
                        .rotateTo(x: -1.0, y: 0, z: 0, duration: 0.6),
                        .rotateTo(x: -0.45, y: 0, z: 0, duration: 0.6)
                    ])
                    let action = SCNAction.repeatForever(movement)
                    action.speed = CGFloat(snapshot.speed)
                    arm.runAction(action, forKey: "homeActivityArm")
                case .garden:
                    let movement = SCNAction.sequence([
                        .rotateTo(x: 0, y: 0, z: -0.5, duration: 0.5),
                        .rotateTo(x: 0, y: 0, z: 0.5, duration: 0.5)
                    ])
                    let action = SCNAction.repeatForever(movement)
                    action.speed = CGFloat(snapshot.speed)
                    arm.runAction(action, forKey: "homeActivityArm")
                case .sofa:
                    break
                }
            }
            if isSchool && floor == -1 && person.activity == .playing {
                let angle: CGFloat = x < 0 ? 0.45 : -0.45
                let wave = SCNAction.sequence([
                    .rotateTo(x: 0, y: 0, z: angle, duration: 0.4),
                    .rotateTo(x: 0, y: 0, z: -angle, duration: 0.8),
                    .rotateTo(x: 0, y: 0, z: 0, duration: 0.4)
                ])
                arm.runAction(.repeatForever(wave), forKey: "playArm")
            }
            let hand = SCNNode(geometry: SCNSphere(radius: 0.08))
            hand.name = "hand"; hand.position = SCNVector3(0, -0.3, 0)
            hand.geometry?.firstMaterial?.diffuse.contents = Palette.color(skin); arm.addChildNode(hand)
        }
        for x: Float in [-0.11, 0.11] {
            if let seatedHeight {
                box(group, "leg", 0.14, 0.14, 0.38, x, 0.04, 0.18, "#665d70")
                let shinHeight = seatedHeight / scale + 0.04
                box(group, "leg", 0.14, CGFloat(shinHeight), 0.14,
                    x, 0.04 - shinHeight / 2, 0.34, "#665d70")
            } else {
                box(group, "leg", 0.14, 0.25, 0.17, x, 0.12, 0, "#665d70")
            }
        }
        let head = SCNNode(geometry: SCNSphere(radius: 0.22)); head.name = "head"
        head.geometry?.firstMaterial?.diffuse.contents = Palette.color(skin)
        head.position = SCNVector3(0, 0.9, 0); group.addChildNode(head)
        if let homeActivity, case .sofa = homeActivity {
            let look = SCNAction.sequence([
                .rotateTo(x: 0, y: 0.12, z: 0, duration: 2),
                .rotateTo(x: 0, y: -0.12, z: 0, duration: 2)
            ])
            let action = SCNAction.repeatForever(look)
            action.speed = CGFloat(snapshot.speed)
            head.runAction(action, forKey: "watchTelevision")
        }
        let hair = SCNNode(geometry: SCNSphere(radius: 0.22))
        hair.name = "hair"; hair.scale = SCNVector3(1.02, 0.38, 1.02)
        hair.position = SCNVector3(0, 1.08, -0.03)
        hair.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.hairHex)
        group.addChildNode(hair)
        for side: Float in [-1, 1] {
            let lock = SCNNode(geometry: SCNSphere(radius: 0.09))
            lock.name = "hairLock"
            lock.geometry?.firstMaterial?.diffuse.contents = Palette.color(WorkerFigureAppearance.hairHex)
            lock.position = SCNVector3(side * 0.14, 1.0, -0.07)
            group.addChildNode(lock)
        }
        for x: Float in [-0.075, 0.075] {
            let eye = SCNNode(geometry: SCNSphere(radius: 0.025))
            eye.name = "eye"; eye.position = SCNVector3(x, 0.93, 0.2)
            eye.geometry?.firstMaterial?.diffuse.contents = Palette.color("#44342f"); group.addChildNode(eye)
        }
        box(group, "smile", 0.1, 0.025, 0.025, 0, 0.84, 0.216, "#ad7065")
        if !showsSleeping(person) {
            FairSouvenirScenery.add(to: group, kind: person.fairSouvenir, partyHatCenterY: 1.27)
        }
        let playingAtHome: Bool
        if let homeActivity, case .garden = homeActivity { playingAtHome = person.kind == .child }
        else { playingAtHome = false }
        if (isSchool && floor == -1 && person.activity == .playing) || playingAtHome {
            // Cosmetic movement in place, without assigning a particular piece of equipment.
            let hop = SCNAction.sequence([
                .moveBy(x: 0, y: 0.18, z: 0, duration: 0.3),
                .moveBy(x: 0, y: -0.18, z: 0, duration: 0.3),
                .wait(duration: 0.25 + Double(index % 3) * 0.12)
            ])
            let action = SCNAction.repeatForever(hop)
            if playingAtHome { action.speed = CGFloat(snapshot.speed) }
            group.runAction(action, forKey: "playHop")
        }
        if isSchool && person.activity == .studying {
            box(group, "activityBook", 0.35, 0.08, 0.25, 0.3, 0.5, 0.2, "#e8c35e")
        } else if person.activity == .teaching {
            box(group, "activityPointer", 0.06, 0.8, 0.06, 0.32, 0.55, 0, "#8f6239")
        }
    }
}
