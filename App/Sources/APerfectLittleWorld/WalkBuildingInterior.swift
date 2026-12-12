import AppKit
import GameCore
import SceneKit
import SwiftUI

struct WalkBuildingInterior: View {
    let snapshot: WorldSnapshot
    let buildingID: ID
    let style: VisualStyle
    let fieldOfView: Double
    let inputEnabled: Bool
    let dutch: Bool
    @ObservedObject var walk: WalkModeState
    let selectResident: (ID) -> Void
    @State private var floor = 0
    @State private var barn = false
    @EnvironmentObject private var preferences: Preferences

    private var isHouse: Bool { snapshot.houses.contains { $0.id == buildingID } }
    private var building: BuildingView? { snapshot.buildings.first { $0.id == buildingID } }
    private var isSchool: Bool { building?.type == .school }

    var body: some View {
        WalkBuildingScene(snapshot: snapshot, buildingID: buildingID, isHouse: isHouse,
                          isSchool: isSchool, floor: floor, barn: barn, style: style,
                          fieldOfView: fieldOfView, inputEnabled: inputEnabled, dutch: dutch,
                          classroomTitle: { preferences.text($0) }, walk: walk,
                          unavailable: {
                              walk.leaveBuilding()
                              walk.showNotice(dutch ? "Geen vrije plek in dit gebouw."
                                                    : "No free position in this building.")
                          },
                          select: select)
            .overlay(alignment: .topLeading) {
                if isHouse || isSchool {
                    Text(dutch ? "Kamerindeling en plaatsen zijn illustratief."
                               : "Room layout and occupant positions are illustrative.")
                        .font(.caption)
                        .padding(8)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        .padding(10)
                }
            }
            .onChange(of: isHouse || building != nil) { _, exists in
                if !exists { walk.leaveBuilding() }
            }
    }

    private func select(_ value: String) {
        if value == "exit" {
            walk.leaveBuilding()
        } else if value == "barn:inside", building?.type == .farmAnimals {
            barn = true
        } else if value == "barn:outside", building?.type == .farmAnimals {
            barn = false
        } else if value.hasPrefix("floor:"), let target = Int(value.dropFirst("floor:".count)),
                  isHouse || isSchool {
            let builder = BuildingInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                  isSchool: isSchool, floor: floor, style: style)
            if target >= -1 && target < builder.floorCount && abs(target - floor) == 1 {
                floor = target
            }
        } else if value.hasPrefix("occupant:") {
            let parts = value.split(separator: ":")
            guard parts.count >= 2, let id = ID(parts[1]),
                  snapshot.workers.contains(where: {
                      !$0.isDead && $0.id == id &&
                          ($0.insideBuildingID == buildingID ||
                           (isSchool && floor == -1 &&
                            snapshot.school?.playgroundIDs.contains(id) == true) ||
                           (building?.type == .farmPlants || building?.type == .farmAnimals) &&
                           $0.workplaceID == buildingID && $0.position == building?.position &&
                           $0.activity == .farming && $0.route.isEmpty)
                  }) else { return }
            selectResident(id)
        }
    }
}

private struct WalkBuildingScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let buildingID: ID
    let isHouse: Bool
    let isSchool: Bool
    let floor: Int
    let barn: Bool
    let style: VisualStyle
    let fieldOfView: Double
    let inputEnabled: Bool
    let dutch: Bool
    let classroomTitle: (String) -> String
    @ObservedObject var walk: WalkModeState
    let unavailable: () -> Void
    let select: (String) -> Void

    func makeNSView(context: Context) -> WalkBuildingSceneView {
        let view = WalkBuildingSceneView()
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: WalkBuildingSceneView, context: Context) {
        view.select = select
        view.unavailable = unavailable
        view.apply(snapshot: snapshot, buildingID: buildingID, isHouse: isHouse,
                   isSchool: isSchool, floor: floor, barn: barn, style: style,
                   fieldOfView: fieldOfView, inputEnabled: inputEnabled, dutch: dutch,
                   classroomTitle: classroomTitle,
                   commandVersion: walk.commandVersion, command: walk.command)
    }
}

final class WalkBuildingSceneView: SCNView {
    var select: ((String) -> Void)?
    var unavailable: (() -> Void)?
    private var sceneKey = ""
    private var previousFloor: Int?
    private var previousBarn = false
    private var position = SCNVector3(0, 1.58, 2)
    private var yaw: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var lastCommandVersion = -1
    private var inputEnabled = true
    private var mouseStart: NSPoint?
    private var dragged = false

    func apply(snapshot: WorldSnapshot, buildingID: ID, isHouse: Bool, isSchool: Bool,
               floor: Int, barn: Bool, style: VisualStyle, fieldOfView: Double,
               inputEnabled: Bool, dutch: Bool, classroomTitle: (String) -> String,
               commandVersion: Int, command: WalkModeState.Direction) {
        let restoreFocus = inputEnabled && !self.inputEnabled
        self.inputEnabled = inputEnabled
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let key = "\(buildingID):\(floor):\(barn):\(style.rawValue):\(dutch):" +
            ((try? encoder.encode(snapshot).base64EncodedString()) ?? "")
        if key != sceneKey {
            let firstScene = sceneKey.isEmpty
            let newScene: SCNScene
            if isHouse || isSchool {
                newScene = BuildingInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                  isSchool: isSchool, floor: floor, style: style)
                    .build(classroomTitle: classroomTitle, isDutch: dutch)
            } else {
                newScene = WorkplaceInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                    barn: barn, style: style).build()
            }
            guard let camera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false) else { return }
            obstacles = WalkInteriorBounds.obstacles(in: newScene.rootNode)
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = 100
            if let previousFloor, previousFloor != floor {
                if floor == -1 {
                    position = SCNVector3(0, 1.58, -2.5)
                    yaw = .pi
                } else if previousFloor == -1 {
                    position = SCNVector3(2.5, 1.58, 2)
                    yaw = 0
                } else {
                    position = SCNVector3(previousFloor < floor ? -4.8 : 4.8, 1.58, 2.1)
                    yaw = 0
                }
            } else if !firstScene && previousBarn != barn {
                position = SCNVector3(3.5, 1.58, barn ? 2 : -1.8)
                yaw = barn ? 0 : .pi
            }
            if firstScene || previousFloor != floor || previousBarn != barn {
                guard let openPosition = nearestOpenPosition(to: position) else {
                    DispatchQueue.main.async { [weak self] in self?.unavailable?() }
                    return
                }
                position = openPosition
            }
            previousFloor = floor
            previousBarn = barn
            scene = newScene
            pointOfView = camera
            sceneKey = key
            applyCamera()
            if firstScene {
                lastCommandVersion = commandVersion
                window?.makeFirstResponder(self)
            }
        }
        if restoreFocus { window?.makeFirstResponder(self) }
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        if inputEnabled { step(command) }
    }

    private func step(_ direction: WalkModeState.Direction) {
        guard inputEnabled else { return }
        switch direction {
        case .left: yaw += .pi / 24
        case .right: yaw -= .pi / 24
        case .forward, .backward:
            let distance: CGFloat = direction == .forward ? 0.18 : -0.18
            let x = position.x - sin(yaw) * distance
            let z = position.z - cos(yaw) * distance
            if x >= -5.7 && x <= 5.7 && z >= -3.7 && z <= 3.7 &&
                !obstacles.contains(where: { $0.contains(x: x, z: z, radius: 0.14) }) {
                position.x = x
                position.z = z
            }
        }
        applyCamera()
    }

    private func applyCamera() {
        pointOfView?.position = position
        pointOfView?.eulerAngles = SCNVector3(0, yaw, 0)
    }

    private func nearestOpenPosition(to desired: SCNVector3) -> SCNVector3? {
        var best: SCNVector3?
        var bestDistance = CGFloat.infinity
        for x in -28...28 {
            for z in -18...18 {
                let point = SCNVector3(CGFloat(x) * 0.2, 1.58, CGFloat(z) * 0.2)
                let distance = hypot(point.x - desired.x, point.z - desired.z)
                if distance < bestDistance &&
                    !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) {
                    best = point
                    bestDistance = distance
                }
            }
        }
        return best
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard inputEnabled, event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        if let direction = WalkModeState.Direction.key(event.keyCode) { step(direction) }
        else { super.keyDown(with: event) }
    }

    override func mouseDown(with event: NSEvent) {
        mouseStart = convert(event.locationInWindow, from: nil)
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let mouseStart else { return }
        let point = convert(event.locationInWindow, from: nil)
        if hypot(point.x - mouseStart.x, point.y - mouseStart.y) > 3 { dragged = true }
    }

    override func mouseUp(with event: NSEvent) {
        defer { mouseStart = nil }
        guard inputEnabled, !dragged, let root = scene?.rootNode else { return }
        let point = convert(event.locationInWindow, from: nil)
        guard let hit = hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first else { return }
        let hitPosition = root.convertPosition(hit.worldCoordinates, from: nil)
        guard hypot(hitPosition.x - position.x, hitPosition.z - position.z) <= 1.6 else { return }
        var node: SCNNode? = hit.node
        while let current = node, current !== root {
            if let name = current.name {
                if name.hasPrefix("select:") {
                    select?(String(name.dropFirst("select:".count)))
                    return
                }
                if name.hasPrefix("occupant:") {
                    select?(name)
                    return
                }
            }
            node = current.parent
        }
    }
}
