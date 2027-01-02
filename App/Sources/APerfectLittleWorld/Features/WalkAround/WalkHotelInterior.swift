import AppKit
import GameCore
import SceneKit
import SwiftUI

/// The host owns the generation and controller calls. Only show this view in Walk
/// mode after move(.lounge) succeeds; dismiss it after move(.outside) succeeds.
struct WalkHotelInterior: View {
    let snapshot: WorldSnapshot
    let generation: Int
    let style: VisualStyle
    let isSleeping: Bool
    let floorCount: Int
    let isRemote: Bool
    let requestPending: Bool
    let requestFailure: String?
    let language: Preferences.Language
    @Binding var fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    let inputEnabled: Bool
    let book: (Int) -> Bool
    let move: (VisitorHotelLocation, Int) -> Bool
    let sleep: (Int) -> Bool
    let leave: () -> Void
    @EnvironmentObject private var preferences: Preferences
    @State private var receptionist = false
    @State private var floor = 1
    @State private var message: String?
    @State private var leaving = false
    @State private var leaveStep: VisitorHotelLocation?

    init(snapshot: WorldSnapshot, generation: Int, style: VisualStyle, isSleeping: Bool,
         floorCount: Int, isRemote: Bool, requestPending: Bool, requestFailure: String?,
         language: Preferences.Language, fieldOfView: Binding<Double>, walk: WalkModeState,
         inputEnabled: Bool, book: @escaping (Int) -> Bool,
         move: @escaping (VisitorHotelLocation, Int) -> Bool,
         sleep: @escaping (Int) -> Bool, leave: @escaping () -> Void) {
        self.snapshot = snapshot
        self.generation = generation
        self.style = style
        self.isSleeping = isSleeping
        self.floorCount = floorCount
        self.isRemote = isRemote
        self.requestPending = requestPending
        self.requestFailure = requestFailure
        self.language = language
        self._fieldOfView = fieldOfView
        self.walk = walk
        self.inputEnabled = inputEnabled
        self.book = book
        self.move = move
        self.sleep = sleep
        self.leave = leave
    }

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: language)
    }

    var body: some View {
        ZStack {
            if let hotel = snapshot.hotel, hotel.location != .outside {
                WalkHotelScene(snapshot: snapshot, style: style, fieldOfView: fieldOfView,
                               walk: walk, appearance: preferences.walkInteractionAppearance,
                               isSleeping: isSleeping, language: language, floor: floor,
                               floorCount: floorCount,
                               inputEnabled: inputEnabled && !receptionist && !isSleeping && !leaving,
                               select: select)
                if hotel.forcedCheckout {
                    VStack {
                        Text(text("hotel.booking.evicted")).padding(10)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                        Spacer()
                    }.padding()
                }
                VStack {
                    Spacer()
                    WalkControls(walk: walk, language: language, zoom: $fieldOfView,
                                 exit: back, leaveBuilding: leaveHotel, hotelInterior: true)
                        .disabled(!inputEnabled || receptionist || isSleeping || leaving)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if receptionist {
                    VStack(spacing: 12) {
                        HStack {
                            Text(text("hotel.reception.title")).font(.headline)
                            Spacer()
                            PopupCloseButton {
                                receptionist = false
                                message = nil
                                walk.requestInputFocus()
                            }
                        }
                        if let booking = hotel.booking {
                            Text(AppLocalization.format("hotel.booking.info", language: language,
                                                        booking.room, booking.checkoutDay,
                                                        booking.checkoutMinute / 60,
                                                        booking.checkoutMinute % 60))
                        } else {
                            Text(text("hotel.booking.offer"))
                            Button(text("hotel.booking.action")) {
                                if !book(generation) { message = text("hotel.action.unavailable") }
                            }
                            .disabled(!inputEnabled)
                        }
                        if let message { Text(message).foregroundStyle(.secondary) }
                    }
                    .frame(width: 360)
                    .padding(20)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .shadow(radius: 10)
                }
                if let message, !receptionist {
                    VStack {
                        Spacer()
                        Text(message).padding(10)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    }.padding(.bottom, 110).allowsHitTesting(false)
                }
                if hotel.location == .hall, floorCount > 1 {
                    Menu {
                        ForEach(1...floorCount, id: \.self) { value in
                            Button(floorLabel(value)) { floor = value }
                        }
                    } label: {
                        Label(floorLabel(floor), systemImage: "stairs")
                            .padding(8)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    }
                    .disabled(!inputEnabled || receptionist || isSleeping || leaving)
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
        }
        .onChange(of: snapshot.hotel?.location) { _, _ in continueRemoteLeave() }
        .onChange(of: requestPending) { _, _ in continueRemoteLeave() }
        .onChange(of: requestFailure) { _, failure in
            if failure != nil {
                leaving = false
                leaveStep = nil
            }
        }
    }

    private func floorLabel(_ value: Int) -> String {
        value == 1
            ? text("hotel.floor.ground")
            : "\(text("hotel.floor.label")) \(value - 1)"
    }

    private func back() {
        guard let hotel = snapshot.hotel else { return }
        switch hotel.location {
        case .outside, .lounge: leaveHotel()
        case .hall:
            if floor > 1 { floor -= 1 }
            else { transition(.lounge) }
        case .room(let room):
            floor = (room - 1) / 3 + 1
            transition(.hall)
        }
    }

    private func transition(_ location: VisitorHotelLocation) {
        if move(location, generation) { message = nil }
        else { message = text("hotel.passage.locked") }
    }

    private func leaveHotel() {
        guard inputEnabled, !isSleeping, let hotel = snapshot.hotel else { return }
        if isRemote {
            leaving = true
            leaveStep = nil
            continueRemoteLeave()
            return
        }
        let route: [VisitorHotelLocation]
        switch hotel.location {
        case .room: route = [.hall, .lounge, .outside]
        case .hall: route = [.lounge, .outside]
        case .lounge: route = [.outside]
        case .outside: route = []
        }
        for location in route {
            guard move(location, generation) else {
                message = text("hotel.action.unavailable")
                return
            }
        }
        message = nil
        leave()
    }

    private func continueRemoteLeave() {
        guard isRemote, leaving, !requestPending, (leaveStep == nil || requestFailure == nil),
              let hotel = snapshot.hotel else { return }
        if let leaveStep, hotel.location != leaveStep { return }
        let next: VisitorHotelLocation
        switch hotel.location {
        case .room: next = .hall
        case .hall: next = .lounge
        case .lounge: next = .outside
        case .outside:
            leaving = false
            leaveStep = nil
            leave()
            return
        }
        leaveStep = next
        if !move(next, generation) {
            leaving = false
            leaveStep = nil
            message = text("hotel.action.unavailable")
        }
    }

    private func select(_ target: String) {
        switch target {
        case "reception": receptionist = true; message = nil
        case "stairs_up":
            if snapshot.hotel?.location == .lounge {
                floor = 1
                transition(.hall)
            } else if floor < floorCount {
                floor += 1
            }
        case "stairs_down":
            if floor > 1 { floor -= 1 }
            else { transition(.lounge) }
        case "hall": transition(.hall)
        case "exit": leaveHotel()
        case "bed":
            message = sleep(generation) ? nil : text("hotel.sleep.unavailable")
        default:
            if target.hasPrefix("room:"), let room = Int(target.dropFirst(5)) {
                guard (room - 1) / 3 + 1 == floor else { return }
                transition(.room(room))
            }
        }
    }
}

enum WalkHotelDoorThreshold {
    static func crossed(location: VisitorHotelLocation?, floor: Int,
                        from: SCNVector3, to: SCNVector3) -> String? {
        switch location {
        case .lounge, .room:
            guard from.z < 3.35, to.z >= 3.35, abs(to.x) < 0.5 else { return nil }
            return location == .lounge ? "exit" : "hall"
        case .hall:
            guard floor > 0, from.z > -1.9, to.z <= -1.9 else { return nil }
            for slot in 0..<3 where abs(to.x - CGFloat(slot - 1) * 2.6) < 0.5 {
                return "room:\((floor - 1) * 3 + slot + 1)"
            }
            return nil
        case .outside, nil:
            return nil
        }
    }
}

private struct WalkHotelScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let fieldOfView: Double
    @ObservedObject var walk: WalkModeState
    let appearance: WalkInteractionAppearance
    let isSleeping: Bool
    let language: Preferences.Language
    let floor: Int
    let floorCount: Int
    let inputEnabled: Bool
    let select: (String) -> Void
    @Environment(\.lanInterior) private var lanInterior

    func makeNSView(context: Context) -> WalkHotelSceneView {
        let view = WalkHotelSceneView()
        view.isPlaying = true
        view.antialiasingMode = .multisampling4X
        return view
    }

    func updateNSView(_ view: WalkHotelSceneView, context: Context) {
        view.select = select
        view.apply(snapshot: snapshot, style: style, fieldOfView: fieldOfView,
                   walk: walk, appearance: appearance, isSleeping: isSleeping,
                   inputEnabled: inputEnabled, language: language,
                   floor: floor, floorCount: floorCount)
        view.updateLANPresence(environment: lanInterior)
    }

    static func dismantleNSView(_ view: WalkHotelSceneView, coordinator: ()) {
        view.stopPresentation()
    }
}

private final class WalkHotelSceneView: SCNView {
    var select: ((String) -> Void)?
    private let held = WalkHeldKeys()
    private let interiorCamera = WalkInteriorCamera()
    private let lanPresence = LANInteriorPresence()
    private let windowVillage = WalkWindowVillage()
    private var drag = WalkInteriorLookDrag()
    private var location: VisitorHotelLocation?
    private var forcedCheckout = false
    private var sleeping = false
    private var sleepingAppearanceKey: String?
    private struct CheckoutPresentation {
        let room: Int
        var elapsed: TimeInterval
        var lastUpdate: TimeInterval
    }
    private var checkout: CheckoutPresentation?
    private var checkoutTimer: Timer?
    private var baseEnabled = true
    private var visualStyle: VisualStyle?
    private var interiorWeather: Weather?
    private var position = SCNVector3(0, 1.58, 2.8)
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var seat: WalkSeat?
    private var obstacles: [WalkInteriorBounds] = []
    private var commandVersion = -1
    private var focusVersion = -1
    private var enabled = true
    private var perspective: WalkPerspective = .firstPerson
    private var visitorAppearance = WalkInteractionAppearance(skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    private var look = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)
    private var floorIndex = 1
    private var floorCount = 1

    override var acceptsFirstResponder: Bool { true }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { $0.enabled && $0.scene != nil }
    }

    func stopInput() { held.stop(); drag.cancel() }

    func stopPresentation() {
        lanPresence.stop()
        stopInput()
        checkoutTimer?.invalidate()
        checkoutTimer = nil
        checkout = nil
    }

    func updateLANPresence(environment: LANInteriorEnvironment?) {
        guard let location, location != .outside else { return }
        lanPresence.update(root: scene?.rootNode, environment: environment,
                           place: .hotel(location: location, floor: floorIndex)) { [weak self] in
            guard let self, let root = self.scene?.rootNode else { return nil }
            if self.sleeping, case .room = self.location {
                return (SCNVector3(-1.8, 0.85 + 1.58, -0.75), 0, .sleeping)
            }
            return (self.seat?.eye(in: root) ?? self.position, self.yaw, self.seat == nil ? nil : .seated)
        }
        scene?.rootNode.childNode(withName: "hotelSleepDuvet", recursively: false)?.isHidden =
            !sleeping && !lanPresence.hasSleepingFigure
    }

    func apply(snapshot: WorldSnapshot, style: VisualStyle, fieldOfView: Double,
               walk: WalkModeState, appearance: WalkInteractionAppearance,
               isSleeping: Bool, inputEnabled: Bool, language: Preferences.Language,
               floor: Int, floorCount: Int) {
        guard let hotel = snapshot.hotel else { return }
        baseEnabled = inputEnabled && walk.isActive && !snapshot.isGameOver
        enabled = baseEnabled && checkout == nil
        if !enabled { stopInput() }
        perspective = walk.effectivePerspective
        visitorAppearance = appearance
        look = walk.avatarLook
        var rebuiltScene = false
        // Weather only affects the interior material tint. Defer that rebuild
        // while asleep so accelerated clock/weather updates cannot replace the
        // scene underneath the sleeping camera and its window stencil.
        let weatherChanged = interiorWeather != snapshot.season.weather && !isSleeping
        if location != hotel.location || visualStyle != style || weatherChanged ||
            floorIndex != floor || self.floorCount != floorCount ||
            forcedCheckout != hotel.forcedCheckout {
            let changedPlace = location != hotel.location
            let changedFloor = floorIndex != floor
            let previousLocation = location
            location = hotel.location
            floorIndex = floor
            self.floorCount = floorCount
            forcedCheckout = hotel.forcedCheckout
            visualStyle = style
            interiorWeather = snapshot.season.weather
            if changedPlace || (changedFloor && hotel.location == .hall) {
                seat = nil
                switch hotel.location {
                case .hall: position = SCNVector3(0, 1.58, 1.55)
                case .room: position = SCNVector3(0, 1.58, 2.8)
                default: position = SCNVector3(0, 1.58, 2.8)
                }
                yaw = 0
                pitch = 0
            }
            let scene = HotelInteriorBuilder(snapshot: snapshot, style: style,
                                             floorIndex: floor, floorCount: floorCount).build()
            rebuiltScene = true
            self.scene = scene
            windowVillage.invalidate()
            sleepingAppearanceKey = nil
            pointOfView = scene.rootNode.childNode(withName: "mapCamera", recursively: false)
            // Cartoon outlines are visual shells, not extra furniture. In
            // particular, they must not block WalkSeating's approach path.
            obstacles = WalkInteriorBounds.obstacles(in: scene.rootNode).filter {
                $0.node?.renderingOrder != -1
            }
            if hotel.forcedCheckout, case .room(let room) = previousLocation {
                position = SCNVector3(CGFloat(room - 2) * 2.6, 1.58, 0.9)
                startCheckout(room: room)
            } else if hotel.location != .hall || !hotel.forcedCheckout {
                finishCheckout()
            }
        }
        if let scene {
            Palette.updateLighting(scene: scene, snapshot: snapshot, style: style)
            HotelInteriorBuilder.updateLamps(in: scene, snapshot: snapshot)
            SceneKitPresentationSupport.setPaused(snapshot.isPaused && !isSleeping, on: scene)
        }
        sleeping = isSleeping
        updateSleepingAvatar()
        let windowFloor = hotel.location == .lounge ? 0 : floor
        // The sleeping camera cannot see a window. Avoid rebuilding the full
        // village on every accelerated simulation update; reconcile on waking.
        if !isSleeping || rebuiltScene {
            windowVillage.updateHotel(view: self, snapshot: snapshot, floor: windowFloor,
                                      style: style, language: language)
        }
        updateCheckoutFrame()
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        if commandVersion != walk.commandVersion {
            let wasInitialized = commandVersion >= 0
            commandVersion = walk.commandVersion
            if enabled && wasInitialized { step(walk.command, elapsed: WalkMovement.commandDuration) }
        }
        if focusVersion != walk.inputFocusVersion {
            focusVersion = walk.inputFocusVersion
            if enabled { window?.makeFirstResponder(self) }
        }
        camera()
    }

    private func camera() {
        guard let camera = pointOfView, let root = scene?.rootNode else { return }
        if checkout != nil {
            root.childNode(withName: WalkAvatar.nodeName, recursively: false)?.isHidden = true
            camera.position = position
            camera.eulerAngles = SCNVector3(0, 0, 0)
            return
        }
        if sleeping {
            root.childNode(withName: WalkAvatar.nodeName, recursively: false)?.isHidden = true
            camera.position = SCNVector3(0.8, 2.35, 1.2)
            camera.look(at: SCNVector3(-1.8, 0.9, -1.0))
            return
        }
        let eye = seat?.eye(in: root) ?? position
        interiorCamera.apply(camera: camera, root: root, eye: eye, yaw: yaw, pitch: pitch,
                             perspective: perspective, appearance: visitorAppearance, look: look,
                             forceFirstPerson: seat != nil)
    }

    private func updateSleepingAvatar() {
        guard let root = scene?.rootNode else { return }
        guard sleeping, case .room = location else {
            root.childNode(withName: "hotelSleepingVisitor", recursively: false)?.removeFromParentNode()
            sleepingAppearanceKey = nil
            return
        }
        let key = "\(visitorAppearance.skin.hashValue):\(visitorAppearance.clothes.hashValue):\(look.hair.hashValue):\(look.longHair)"
        if sleepingAppearanceKey == key,
           root.childNode(withName: "hotelSleepingVisitor", recursively: false) != nil { return }
        root.childNode(withName: "hotelSleepingVisitor", recursively: false)?.removeFromParentNode()
        sleepingAppearanceKey = key
        let bedPose = SCNNode()
        bedPose.name = "hotelSleepingVisitor"
        bedPose.scale = SCNVector3(4.94, 4.94, 4.94)
        bedPose.eulerAngles.x = -.pi / 2
        bedPose.position = SCNVector3(-1.8, 0.85, -0.75)
        let figure = WalkAvatar.build(appearance: visitorAppearance, look: look)
        figure.eulerAngles.y = .pi
        bedPose.addChildNode(figure)
        root.addChildNode(bedPose)
    }

    /// Presentation-only replay of the already completed engine transition.
    /// A wall-clock timer keeps it visible even if the simulation is paused.
    private func startCheckout(room: Int) {
        checkoutTimer?.invalidate()
        checkout = CheckoutPresentation(room: room, elapsed: 0, lastUpdate: ProcessInfo.processInfo.systemUptime)
        enabled = false
        stopInput()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateCheckoutFrame()
            }
        }
        checkoutTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func finishCheckout() {
        checkoutTimer?.invalidate()
        checkoutTimer = nil
        checkout = nil
        enabled = baseEnabled
    }

    private func updateCheckoutFrame() {
        guard var checkout, let root = scene?.rootNode,
              let employee = root.childNode(withName: "hotelAngryNPC", recursively: false) else { return }
        let now = ProcessInfo.processInfo.systemUptime
        // Do not skip the replay during a scene rebuild or while a popup or
        // another application obscures it. Game pause itself does not gate it.
        if NSApp.isActive, window?.isVisible == true, baseEnabled {
            checkout.elapsed += min(0.1, max(0, now - checkout.lastUpdate))
        }
        checkout.lastUpdate = now
        self.checkout = checkout
        let elapsed = checkout.elapsed
        let progress = min(1, elapsed / 1.3)
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        employee.position = SCNVector3(CGFloat(checkout.room - 2) * 2.6, 0,
                                       -1.8 + CGFloat(progress) * 0.85)
        let swing = CGFloat(sin(elapsed * 9)) * CGFloat(1 - progress)
        employee.childNode(withName: "walkAvatarLeg:left", recursively: true)?.eulerAngles.x = swing * 0.38
        employee.childNode(withName: "walkAvatarLeg:right", recursively: true)?.eulerAngles.x = -swing * 0.38
        employee.childNode(withName: "walkAvatarArm:left", recursively: true)?.eulerAngles.x = -.pi / 2 + swing * 0.2
        SCNTransaction.commit()
        if elapsed >= 2.8 {
            finishCheckout()
            camera()
        } else {
            camera()
        }
    }

    private func step(_ direction: WalkModeState.Direction, elapsed: TimeInterval) {
        guard enabled else { return }
        if let seat {
            self.seat = nil
            yaw = seat.previousYaw
            pitch = seat.previousPitch
        }
        switch direction {
        case .left: yaw += .pi / 24
        case .right: yaw -= .pi / 24
        case .forward, .backward:
            for point in WalkMovement.positions(fromX: position.x, fromZ: position.z, yaw: yaw,
                                                direction: direction, elapsedSeconds: elapsed, indoors: true) {
                let width: CGFloat = { if case .room = location { return 3.5 }; return 5.5 }()
                let depth: CGFloat = location == .hall ? 2.05 : 3.5
                guard abs(point.x) < width, abs(point.z) < depth,
                      !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) else { break }
                if let target = WalkHotelDoorThreshold.crossed(location: location, floor: floorIndex,
                                                               from: position, to: point) {
                    held.stop()
                    select?(target)
                    camera()
                    return
                }
                let stairZ: CGFloat? = location == .lounge ? -0.7 : (location == .hall ? -0.3 : nil)
                if let stairZ, position.x > -WalkHouseStairs.thresholdX,
                   point.x <= -WalkHouseStairs.thresholdX, abs(point.z - stairZ) < 0.23 {
                    position.x = point.x
                    position.z = point.z
                    held.stop()
                    select?(location == .lounge ? "stairs_up" : "stairs_down")
                    camera()
                    return
                }
                if let stairZ, location == .hall, floorIndex < floorCount,
                   position.x < WalkHouseStairs.thresholdX,
                   point.x >= WalkHouseStairs.thresholdX, abs(point.z - stairZ) < 0.23 {
                    position.x = point.x
                    position.z = point.z
                    held.stop()
                    select?("stairs_up")
                    camera()
                    return
                }
                position.x = point.x
                position.z = point.z
            }
            interiorCamera.animateMovement(isPaused: scene?.isPaused == true)
        }
        camera()
    }

    override func keyDown(with event: NSEvent) {
        guard enabled, WalkModeState.Direction.key(event.keyCode) != nil else { super.keyDown(with: event); return }
        held.down(event.keyCode) { [weak self] direction, elapsed in self?.step(direction, elapsed: elapsed) }
    }
    override func keyUp(with event: NSEvent) {
        if WalkModeState.Direction.key(event.keyCode) != nil { held.up(event.keyCode) }
        else { super.keyUp(with: event) }
    }
    override func resignFirstResponder() -> Bool { stopInput(); return super.resignFirstResponder() }
    override func mouseDown(with event: NSEvent) {
        guard enabled else { return }
        drag.begin(at: convert(event.locationInWindow, from: nil))
    }
    override func mouseDragged(with event: NSEvent) {
        guard enabled else { return }
        rotate(drag.move(to: convert(event.locationInWindow, from: nil)))
    }
    override func mouseUp(with event: NSEvent) {
        guard enabled, let root = scene?.rootNode else { drag.cancel(); return }
        let point = convert(event.locationInWindow, from: nil)
        let result = drag.end(at: point)
        rotate(result.rotation)
        guard result.isClick else { return }
        // The real village is visible through the stencil, but must never
        // intercept clicks intended for interior furniture.
        let village = root.childNode(withName: WalkWindowVillage.nodeName, recursively: false)
        let wasHidden = village?.isHidden
        village?.isHidden = true
        let hit = interiorCamera.withoutAvatar {
            hitTest(point, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
                .first { $0.node.renderingOrder != -1 }
        }
        if let wasHidden { village?.isHidden = wasHidden }
        guard let hit else { return }
        if let (seat, facing) = WalkSeating.select(hit: hit, root: root, visitor: position,
                                                    yaw: yaw, pitch: pitch, obstacles: obstacles) {
            held.stop()
            self.seat = seat
            yaw = facing; pitch = 0; camera()
            return
        }
        var node: SCNNode? = hit.node
        while let current = node {
            if let name = current.name, name.hasPrefix("hotel:") {
                let p = root.convertPosition(hit.worldCoordinates, from: nil)
                let reach = name.hasPrefix("hotel:stairs_") ? WalkHouseStairs.clickReach : 1.8
                guard name == "hotel:exit" || hypot(p.x - position.x, p.z - position.z) <= reach else { return }
                held.stop()
                select?(String(name.dropFirst(6)))
                return
            }
            node = current.parent
        }
    }
    private func rotate(_ delta: (yaw: CGFloat, pitch: CGFloat)) {
        yaw -= delta.yaw
        pitch = min(1.1, max(-1.1, pitch - delta.pitch))
        camera()
    }
}

/// Read-only, house-style overview. A room's contents are never built into
/// this scene unless the current snapshot grants the visitor that room.
struct HotelOverview: View {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    let language: Preferences.Language
    @State private var floor = 0
    @State private var resetVersion = 0

    var body: some View {
        if let hotel = snapshot.hotel {
            VStack(alignment: .leading, spacing: 10) {
                Picker(AppLocalization.string("hotel.floor.label", language: language), selection: $floor) {
                    Text(AppLocalization.string("hotel.floor.ground", language: language)).tag(0)
                    Text("\(AppLocalization.string("hotel.floor.label", language: language)) 1").tag(1)
                }.pickerStyle(.segmented)
                if floor == 1 {
                    Text(AppLocalization.string("hotel.passage.locked", language: language))
                        .font(.caption).foregroundStyle(.secondary)
                    if let booking = hotel.booking {
                        Text(AppLocalization.format("hotel.booking.info", language: language,
                                                    booking.room, booking.checkoutDay,
                                                    booking.checkoutMinute / 60,
                                                    booking.checkoutMinute % 60))
                            .font(.caption)
                    }
                }
                let key = "\(floor):\(style.rawValue):\(snapshot.season.hashValue):\(hotel.booking?.room ?? 0)"
                InteriorSceneContainer(key: key, resetVersion: resetVersion, build: {
                    overviewScene(bookedRoom: hotel.booking?.room)
                }, onUpdate: { view, _ in
                    if let scene = view.scene {
                        Palette.updateLighting(scene: scene, snapshot: snapshot, style: style)
                        HotelInteriorBuilder.updateLamps(in: scene, snapshot: snapshot)
                        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
                    }
                }, onSelect: { value in
                    if value == "hotel:stairs_up" { floor = 1 }
                    if value == "hotel:stairs_down" { floor = 0 }
                })
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(alignment: .bottomTrailing) {
                    InteriorViewControls(language: language) { resetVersion += 1 }
                }
            }
        }
    }

    private func overviewScene(bookedRoom: Int?) -> SCNScene {
        let place: VisitorHotelLocation = floor == 0 ? .lounge : .hall
        let scene = HotelInteriorBuilder(snapshot: snapshot, style: style, locationOverride: place).build()
        // Match the house overview's open front and right side.
        let front: CGFloat = floor == 0 ? 4 : 2.5
        for node in scene.rootNode.childNodes {
            let frontWall = abs(node.position.z - front) < 0.02
            let rightWall = abs(node.position.x - 6) < 0.02
            if (node.name == "wall" && (frontWall || rightWall)) ||
                (floor == 1 && frontWall && (node.name == "walkWindow" || node.name == "windowFrame")) ||
                node.name == "hotel:exit" {
                node.removeFromParentNode()
            }
        }
        if floor == 1 {
            for room in 1...3 {
                let x = CGFloat(room - 2) * 2.6
                if bookedRoom == room {
                    let roomScene = HotelInteriorBuilder(snapshot: snapshot, style: style,
                                                         locationOverride: .room(room)).build()
                    let model = SCNNode()
                    model.position = SCNVector3(x, 0, -4.1)
                    model.scale = SCNVector3(0.3, 0.3, 0.3)
                    let furniture = Set(["floor", "hotel:bed", "desk", "chairSeat", "chairBack",
                                         "chairLeg", "hotelPlant", "hotelPlantLeaf", "lamp",
                                         "hotelLampShade", "rug"])
                    for child in roomScene.rootNode.childNodes where furniture.contains(child.name ?? "") {
                        child.removeFromParentNode()
                        model.addChildNode(child)
                    }
                    scene.rootNode.addChildNode(model)
                } else {
                    let block = SCNNode(geometry: SCNBox(width: 2.4, height: 0.9, length: 2.4,
                                                         chamferRadius: 0.02))
                    block.name = "hotelLockedRoom"
                    block.position = SCNVector3(x, 0.45, -4.1)
                    block.geometry?.firstMaterial?.diffuse.contents = Palette.color("#25232a")
                    scene.rootNode.addChildNode(block)
                }
            }
        }
        if let camera = scene.rootNode.childNode(withName: "mapCamera", recursively: false) {
            camera.camera?.usesOrthographicProjection = true
            camera.camera?.orthographicScale = InteriorSceneView.homeScale
            camera.position = InteriorSceneView.homePosition
            camera.look(at: InteriorSceneView.homeTarget)
        }
        return scene
    }
}

private struct HotelInteriorBuilder {
    let snapshot: WorldSnapshot
    let style: VisualStyle
    var floorIndex = 1
    var floorCount = 1
    var locationOverride: VisitorHotelLocation? = nil

    func build() -> SCNScene {
        let scene = SCNScene()
        let root = scene.rootNode
        let location = locationOverride ?? snapshot.hotel?.location ?? .outside
        _ = Palette.configureLighting(scene: scene, snapshot: snapshot, style: style)
        let width: CGFloat = { if case .room = location { return 8 }; return 12 }()
        let depth: CGFloat = location == .hall ? 5 : 8
        box(root, "floor", width, 0.1, depth, 0, -0.05, 0, "#bd9b73")
        if locationOverride == nil {
            WalkInteriorShell.addCeiling(to: root, width: width, depth: depth, height: 3.2, color: "#e8d8ba")
        }
        box(root, "wall", 0.16, 3.2, depth, -width / 2, 1.6, 0, "#e8d8ba")
        box(root, "wall", 0.16, 3.2, depth, width / 2, 1.6, 0, "#e8d8ba")
        // Windows are genuine wall openings, with a landscape behind them.
        let windowCenters: [CGFloat] = location == .hall ? [-3.1, 0, 3.1] :
            (width == 8 ? [1.5] : [-3, 3])
        windowWall(root, width: width, z: location == .hall ? depth / 2 : -depth / 2,
                   centers: windowCenters, facingFront: location == .hall)
        if location == .hall {
            box(root, "wall", width, 3.2, 0.16, 0, 1.6, -depth / 2, "#e8d8ba")
        } else {
            box(root, "wall", width, 3.2, 0.16, 0, 1.6, depth / 2, "#e8d8ba")
        }
        switch location {
        case .outside: break
        case .lounge:
            ceilingLamp(root, x: -2.8, z: 0)
            ceilingLamp(root, x: 2.8, z: 0)
            box(root, "hotel:reception", 2.8, 1.0, 0.6, 0, 0.5, -2.0, "#79563d")
            box(root, "hotel:reception", 3, 0.12, 0.8, 0, 1.04, -2, "#b18a62")
            person(root, name: "hotel:reception", x: 0, z: -2.6, angry: false)
            door(root, target: "exit", x: 0, z: 3.86)
            InteriorStaircase.add(to: root,
                                  name: locationOverride == nil ? "hotel:stairs_up" : "select:hotel:stairs_up",
                                  x: -4.8, up: true)
            loungeCorner(root, x: 2.5, z: -0.15)
            loungeCorner(root, x: -2.5, z: 1.25)
            bookshelf(root, x: 5.3, z: -3.55)
            plant(root, x: 5.2, z: 2.9)
            plant(root, x: -5.3, z: 3)
        case .hall:
            ceilingLamp(root, x: -2.5, z: 0)
            ceilingLamp(root, x: 2.5, z: 0)
            if locationOverride == nil {
                box(root, "hotelStairShaftBottom", 1.4, 0.1, 0.8, -5.1, -0.75, -0.3, "#78664f")
                for z: CGFloat in [-0.72, 0.12] {
                    box(root, "hotelStairShaftSide", 1.4, 0.7, 0.04, -5.1, -0.35, z, "#bd9b73")
                }
                for x: CGFloat in [-5.82, -4.38] {
                    box(root, "hotelStairShaftEnd", 0.04, 0.7, 0.8, x, -0.35, -0.3, "#bd9b73")
                }
            }
            InteriorStaircase.add(to: root,
                                  name: locationOverride == nil ? "hotel:stairs_down" : "select:hotel:stairs_down",
                                  x: -4.8, up: false)
            if floorIndex < floorCount {
                InteriorStaircase.add(to: root,
                                      name: locationOverride == nil ? "hotel:stairs_up" : "select:hotel:stairs_up",
                                      x: 4.8, up: true)
            }
            let firstRoom = (floorIndex - 1) * 3 + 1
            for room in firstRoom...(firstRoom + 2) {
                let slot = (room - 1) % 3
                let x = CGFloat(slot - 1) * 2.6
                door(root, target: "room:\(room)", x: x, z: -2.38)
                number(root, room, x: x, y: 1.8, z: -2.29)
            }
            if snapshot.hotel?.forcedCheckout == true {
                person(root, name: "hotelAngryNPC", x: 1.3, z: -0.8, angry: true)
            }
            plant(root, x: 5.25, z: -1.8)
            plant(root, x: -5.25, z: 1.7)
        case .room:
            door(root, target: "hall", x: 0, z: 3.86)
            box(root, "hotel:bed", 2.2, 0.45, 3, -1.8, 0.25, -1.5, "#a87c55")
            box(root, "hotel:bed", 2, 0.18, 2.6, -1.8, 0.56, -1.5, "#f2ede1")
            box(root, "hotel:bed", 2, 0.12, 1.55, -1.8, 0.7, -0.92, "#829c91")
            box(root, "hotel:bed", 1.2, 0.12, 0.55, -1.8, 0.71, -2.35, "#ffffff")
            box(root, "hotelSleepDuvet", 1.9, 0.34, 1.65, -1.8, 0.93, -1.18, "#829c91")
            root.childNode(withName: "hotelSleepDuvet", recursively: false)?.isHidden = true
            box(root, "desk", 1.6, 0.8, 0.8, 2.75, 0.4, -2.7, "#916847")
            chair(root, x: 2.75, z: -1.5)
            plant(root, x: 3.35, z: 2.9)
            lamp(root, x: -3.25, z: -2.8)
            box(root, "rug", 2.1, 0.02, 1.5, 0.6, 0.02, 0.5, "#cba78b")
        }
        let camera = SCNNode()
        camera.name = "mapCamera"
        camera.camera = SCNCamera()
        camera.camera?.zNear = 0.03
        camera.camera?.zFar = 100
        root.addChildNode(camera)
        Palette.apply(style: style, weather: snapshot.season.weather, to: scene)
        Self.updateLamps(in: scene, snapshot: snapshot)
        if locationOverride == nil {
            for name in ["hotel:stairs_up", "hotel:stairs_down"] {
                guard let stair = root.childNode(withName: name, recursively: false) else { continue }
                let isUp = name == "hotel:stairs_up"
                InteriorStaircase.orientForWalk(stair, in: root,
                                                z: location == .lounge ? -0.7 : -0.3,
                                                descending: !isUp,
                                                side: isUp && location == .hall ? 1 : -1)
            }
        }
        SceneKitPresentationSupport.setPaused(snapshot.isPaused, on: scene)
        return scene
    }

    private func box(_ root: SCNNode, _ name: String, _ w: CGFloat, _ h: CGFloat, _ d: CGFloat,
                     _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ color: String) {
        let node = SCNNode(geometry: SCNBox(width: w, height: h, length: d, chamferRadius: 0.02))
        node.name = name
        node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        node.position = SCNVector3(x, y, z)
        root.addChildNode(node)
    }
    private func windowWall(_ root: SCNNode, width: CGFloat, z: CGFloat,
                            centers: [CGFloat], facingFront: Bool) {
        var left = -width / 2
        let outward: CGFloat = facingFront ? 1 : -1
        for x in centers {
            let opening: CGFloat = 1.4
            let segment = x - opening / 2 - left
            if segment > 0 {
                box(root, "wall", segment, 3.2, 0.16, left + segment / 2, 1.6, z, "#e8d8ba")
            }
            box(root, "wall", opening, 1, 0.16, x, 0.5, z, "#e8d8ba")
            box(root, "wall", opening, 0.9, 0.16, x, 2.75, z, "#e8d8ba")
            let mask = SCNNode(geometry: SCNPlane(width: opening, height: 1.3))
            mask.name = "walkWindow"
            mask.position = SCNVector3(x, 1.65, z + outward * 0.01)
            mask.geometry?.firstMaterial?.isDoubleSided = true
            mask.geometry?.firstMaterial?.diffuse.contents = Palette.color("#b7dce5")
            root.addChildNode(mask)
            box(root, "windowFrame", 0.06, 1.3, 0.12, x, 1.65, z, "#f5ebd6")
            box(root, "windowFrame", 1.4, 0.06, 0.12, x, 1.65, z, "#f5ebd6")
            for dx: CGFloat in [-0.7, 0.7] {
                box(root, "windowFrame", 0.09, 1.4, 0.18, x + dx, 1.65, z, "#f5ebd6")
            }
            box(root, "windowFrame", 1.5, 0.09, 0.22, x, 1.0, z, "#f5ebd6")
            box(root, "windowFrame", 1.5, 0.09, 0.22, x, 2.3, z, "#f5ebd6")
            left = x + opening / 2
        }
        let segment = width / 2 - left
        if segment > 0 {
            box(root, "wall", segment, 3.2, 0.16, left + segment / 2, 1.6, z, "#e8d8ba")
        }
    }

    private func door(_ root: SCNNode, target: String, x: CGFloat, z: CGFloat) {
        let name = "hotel:\(target)"
        box(root, name, 1.3, 2.3, 0.14, x, 1.15, z, "#80583e")
        let sign: CGFloat = z < 0 ? 1 : -1
        box(root, name, 0.1, 0.1, 0.12, x + 0.43, 1.05, z + sign * 0.12, "#e9c779")
        box(root, name, 0.9, 0.06, 0.03, x, 1.5, z + sign * 0.09, "#a77a53")
    }

    private func loungeCorner(_ root: SCNNode, x: CGFloat, z: CGFloat) {
        box(root, "rug", 2.6, 0.02, 2.1, x, 0.02, z, "#c8a58d")
        box(root, "table", 0.85, 0.12, 0.7, x, 0.48, z, "#a87850")
        box(root, "table", 0.12, 0.42, 0.12, x, 0.23, z, "#805d41")
        chair(root, x: x - 0.8, z: z + 0.8)
        chair(root, x: x + 0.8, z: z + 0.8)
        box(root, "book", 0.28, 0.05, 0.2, x, 0.57, z, "#8d6856")
    }

    private func bookshelf(_ root: SCNNode, x: CGFloat, z: CGFloat) {
        box(root, "bookcase", 1.1, 2, 0.35, x, 1, z, "#805b3d")
        for shelf in 0..<3 {
            for book in 0..<5 {
                box(root, "book", 0.13, 0.4, 0.12, x - 0.36 + CGFloat(book) * 0.18,
                    0.43 + CGFloat(shelf) * 0.55, z + 0.22,
                    ["#a9584c", "#718c7a", "#c5a15e", "#6f7e99", "#be8061"][book])
            }
        }
    }

    private func plant(_ root: SCNNode, x: CGFloat, z: CGFloat) {
        let pot = SCNNode(geometry: SCNCone(topRadius: 0.25, bottomRadius: 0.17, height: 0.4))
        pot.name = "hotelPlant"
        pot.geometry?.firstMaterial?.diffuse.contents = Palette.color("#bd8b59")
        pot.position = SCNVector3(x, 0.2, z)
        root.addChildNode(pot)
        for index in 0..<7 {
            let angle = CGFloat(index) * 2.4
            let leaf = SCNNode(geometry: SCNSphere(radius: 0.23))
            leaf.name = "hotelPlantLeaf"
            leaf.geometry?.firstMaterial?.diffuse.contents = Palette.color(index.isMultiple(of: 2) ? "#4e8753" : "#79aa69")
            leaf.scale = SCNVector3(0.55, 1.15, 0.4)
            leaf.position = SCNVector3(x + cos(angle) * 0.19, 0.62 + CGFloat(index % 3) * 0.13,
                                       z + sin(angle) * 0.19)
            leaf.eulerAngles.z = cos(angle) * 0.45
            root.addChildNode(leaf)
        }
    }

    private func lamp(_ root: SCNNode, x: CGFloat, z: CGFloat) {
        box(root, "lamp", 0.55, 0.5, 0.55, x, 0.25, z, "#9d734d")
        box(root, "lamp", 0.07, 0.45, 0.07, x, 0.72, z, "#c49b5b")
        let shade = SCNNode(geometry: SCNCone(topRadius: 0.13, bottomRadius: 0.28, height: 0.32))
        shade.name = "hotelLampShade"
        shade.position = SCNVector3(x, 1.02, z)
        shade.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f5dfb1")
        root.addChildNode(shade)
        addLampLight(root, x: x, y: 1.18, z: z)
    }

    private func ceilingLamp(_ root: SCNNode, x: CGFloat, z: CGFloat) {
        let shade = SCNNode(geometry: SCNCone(topRadius: 0.15, bottomRadius: 0.38, height: 0.28))
        shade.name = "hotelLampShade"
        shade.position = SCNVector3(x, 2.95, z)
        shade.geometry?.firstMaterial?.diffuse.contents = Palette.color("#f5dfb1")
        root.addChildNode(shade)
        addLampLight(root, x: x, y: 2.75, z: z)
    }

    private func addLampLight(_ root: SCNNode, x: CGFloat, y: CGFloat, z: CGFloat) {
        let light = SCNLight()
        light.type = .omni
        light.color = Palette.color("#ffdb98")
        light.castsShadow = false
        let node = SCNNode()
        node.name = "hotelLampLight"
        node.light = light
        node.position = SCNVector3(x, y, z)
        root.addChildNode(node)
    }

    static func updateLamps(in scene: SCNScene, snapshot: WorldSnapshot) {
        let dark = snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        for node in scene.rootNode.childNodes {
            if node.name == "hotelLampLight" { node.light?.intensity = dark ? 350 : 0 }
            if node.name == "hotelLampShade" {
                node.geometry?.firstMaterial?.emission.contents = Palette.color(dark ? "#9c6722" : "#000000")
            }
        }
        SCNTransaction.commit()
    }
    private func chair(_ root: SCNNode, x: CGFloat, z: CGFloat) {
        box(root, "chairSeat", 0.75, 0.2, 0.7, x, 0.5, z, "#ad7f70")
        box(root, "chairBack", 0.75, 0.8, 0.18, x, 0.9, z + 0.28, "#ad7f70")
        for dx: CGFloat in [-0.36, 0.36] {
            box(root, "chairBack", 0.12, 0.32, 0.65, x + dx, 0.7, z, "#987064")
        }
        for dx: CGFloat in [-0.25, 0.25] {
            for dz: CGFloat in [-0.25, 0.25] {
                box(root, "chairLeg", 0.1, 0.45, 0.1, x + dx, 0.23, z + dz, "#6e4a32")
            }
        }
    }
    private func person(_ root: SCNNode, name: String, x: CGFloat, z: CGFloat, angry: Bool) {
        let figure = WalkAvatar.build(
            appearance: WalkInteractionAppearance(skin: Palette.color("#dba77d"),
                                                   clothes: Palette.color(angry ? "#ac493d" : "#547892")),
            look: WalkAvatar.Look(hair: Palette.color("#533b31"), longHair: !angry))
        figure.name = name
        figure.scale = SCNVector3(4.94, 4.94, 4.94)
        figure.position = SCNVector3(x, 0, z)
        figure.eulerAngles.y = .pi
        root.addChildNode(figure)
        if angry {
            for side: CGFloat in [-1, 1] {
                let brow = SCNNode(geometry: SCNBox(width: 0.032, height: 0.006, length: 0.005, chamferRadius: 0))
                brow.geometry?.firstMaterial?.diffuse.contents = Palette.color("#44302b")
                brow.position = SCNVector3(side * 0.021, 0.333, -0.049)
                brow.eulerAngles.z = -side * 0.35
                figure.addChildNode(brow)
            }
            if let arm = figure.childNode(withName: "walkAvatarArm:left", recursively: true) {
                arm.eulerAngles.x = -.pi / 2
            }
        }
    }
    private func number(_ root: SCNNode, _ value: Int, x: CGFloat, y: CGFloat, z: CGFloat) {
        box(root, "hotel:room:\(value)", 0.62, 0.4, 0.04, x, y + 0.12, z + 0.04, "#f5d485")
        let text = SCNText(string: "\(value)", extrusionDepth: 0)
        text.font = NSFont.boldSystemFont(ofSize: 24)
        text.firstMaterial?.diffuse.contents = Palette.color("#503826")
        text.firstMaterial?.lightingModel = .constant
        let node = SCNNode(geometry: text)
        let bounds = text.boundingBox
        let width = bounds.max.x - bounds.min.x
        let height = bounds.max.y - bounds.min.y
        let scale = min(0.42 / max(width, 0.01), 0.25 / max(height, 0.01))
        node.scale = SCNVector3(scale, scale, scale)
        node.position = SCNVector3(x - (bounds.min.x + width / 2) * scale,
                                   y + 0.12 - (bounds.min.y + height / 2) * scale, z + 0.07)
        node.name = "hotel:room:\(value)"
        root.addChildNode(node)
    }
}
