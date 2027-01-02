import AppKit
import GameCore
import SceneKit
import SwiftUI

struct WalkBuildingInterior: View {
    @ObservedObject var controller: EngineController
    let generation: Int
    let snapshot: WorldSnapshot
    let buildingID: ID
    let style: VisualStyle
    let unavailableMeadowHorseIDs: Set<ID>
    @Binding var fieldOfView: Double
    let inputEnabled: Bool
    let interactionActive: Bool
    let language: Preferences.Language
    @ObservedObject var walk: WalkModeState
    let remoteParticipantID: String?
    let remoteTake: (RemoteVisitorAcquisition, @escaping () -> Bool) -> Result<Void, WalkCommerceFailure>
    let completeSearchItem: (ID, ID, Int) -> Void
    let selectResident: (ID, WalkInteriorSceneContext, @escaping () -> Bool) -> Void
    let beginInteraction: () -> (WorldSnapshot, () -> Void)?
    let beginStorageInteraction: () -> (WorldSnapshot, () -> Void)?
    let multiplayerConnected: Bool
    let beginSchoolBell: (ID, WalkSchoolBell.Context) -> WalkSchoolBell.Session?
    let onFarmAnimal: (ID, FarmType, Int) -> Void
    let visitorInventory: [VisitorItem]?
    let craftingAvailable: Bool
    let startCrafting: (ID, VisitorCraftingProduct) -> Result<Void, WalkCraftingFailure>
    let stopCrafting: () -> Result<[VisitorItem], WalkCraftingFailure>
    let resumeCrafting: () -> Void
    let exitWalk: () -> Void
    let leaveBuilding: () -> Void
    @State private var floor = 0
    @State private var barn = false
    @State private var craftingMessage: String?
    @State private var selectedCraftProduct: VisitorCraftingProduct?
    @State private var storage: WalkHouseStorageSession?
    @State private var sceneLifetime = WalkInteriorSceneLifetime()
    @State private var storageReactionMood: MoodView?
    @State private var storageReactionCount = 0
    @State private var storageReactionIsFood = false
    @EnvironmentObject private var preferences: Preferences

    private var isHouse: Bool { snapshot.houses.contains { $0.id == buildingID } }
    private var building: BuildingView? { snapshot.buildings.first { $0.id == buildingID } }
    private var meadow: MeadowView? { snapshot.meadows.first { $0.id == buildingID } }
    private var coop: CoopView? { snapshot.coops.first { $0.buildingID == buildingID } }
    private var isSchool: Bool { building?.type == .school }
    private var isRestaurant: Bool { building?.type == .restaurant }
    private var craftProduct: VisitorCraftingProduct? {
        switch building?.type {
        case .woodWorker: .woodDecoration
        case .forge: .ironDecoration
        case .stoneMasonry: .stoneDecoration
        default: nil
        }
    }
    private var currentCraft: VisitorCraftingAction? {
        guard case .crafting(let action) = snapshot.visitorAction,
              action.buildingID == buildingID else { return nil }
        return action
    }
    private func craftingQuote(for product: VisitorCraftingProduct) -> VisitorCraftingQuote? {
        if remoteParticipantID != nil, let building {
            return controller.remoteVisitorCraftingQuote(
                product: product, buildingLevel: building.level,
                castleLevel: snapshot.castle.level
            )
        }
        return controller.visitorCraftingQuote(buildingID: buildingID, product: product)
    }

    var body: some View {
        WalkBuildingScene(snapshot: snapshot,
                          events: remoteParticipantID == nil ? controller.events : snapshot.newEvents.reversed(),
                          generation: generation,
                          buildingID: buildingID, isHouse: isHouse,
                          isSchool: isSchool, floor: floor, barn: barn, style: style,
                          unavailableMeadowHorseIDs: unavailableMeadowHorseIDs,
                          fieldOfView: fieldOfView, inputEnabled: inputEnabled && storage == nil, language: language,
                          audio: preferences.audio,
                          appearance: preferences.walkInteractionAppearance,
                          storageIsFood: storage?.opensFridge,
                          storageReactionMood: storageReactionMood,
                          storageReactionCount: storageReactionCount,
                          craftingPresentationAvailable: craftingAvailable,
                          classroomTitle: { preferences.text($0) }, walk: walk,
                          unavailable: {
                              leaveBuilding()
                              walk.showNotice(AppLocalization.string("Geen vrije plek in dit gebouw.", language: language))
                          },
                          select: select, beginInteraction: beginInteraction,
                          beginSchoolBell: beginSchoolBell, onFarmAnimal: onFarmAnimal)
            .overlay(alignment: .bottomLeading) {
                WalkControls(walk: walk, language: language, zoom: $fieldOfView,
                             exit: exitWalk, leaveBuilding: leaveBuilding)
                    .disabled(interactionActive)
                    .padding(10)
            }
            .overlay(alignment: .topTrailing) {
                if let coop {
                    coopStatus(coop)
                        .padding(10)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .center) {
                // Same place as the outdoor gathering progress popup.
                if let craftProduct, walk.workbenchSelected || currentCraft != nil {
                    craftingPanel(for: craftProduct)
                        .disabled(!inputEnabled || interactionActive)
                }
            }
            .overlay {
                if let storage {
                    WalkHouseStorageView(controller: controller, snapshot: snapshot, houseID: buildingID,
                                         generation: generation, session: storage,
                                         remoteParticipantID: remoteParticipantID,
                                         remoteTake: { acquisition in
                                             remoteTake(acquisition, {
                                                 sceneLifetime.isCurrent && walk.isActive &&
                                                 walk.buildingID == buildingID && floor == 0 && self.storage != nil
                                             })
                                         },
                                         contextIsValid: {
                                             sceneLifetime.isCurrent && walk.isActive &&
                                             walk.buildingID == buildingID && floor == 0
                                         },
                                         onReaction: { mood, remoteCount in
                                             let housePosition = snapshot.houses.first(where: { $0.id == buildingID })?.position
                                             let count = snapshot.workers.filter {
                                                 !$0.isDead && $0.homeID == buildingID && ($0.position == nil || $0.position == housePosition)
                                             }.count
                                             storageReactionMood = mood
                                             storageReactionCount = remoteCount ?? max(1, count)
                                             storageReactionIsFood = storage.isFood
                                         },
                                         dismiss: closeStorage)
                }
            }
            .onChange(of: isHouse || building != nil || meadow != nil) { _, exists in
                if !exists { leaveBuilding() }
            }
            .onChange(of: storageReactionMood != nil) { _, active in
                if active { DispatchQueue.main.async { storageReactionMood = nil } }
            }
            .onAppear {
                sceneLifetime = WalkInteriorSceneLifetime()
                guard !snapshot.isGameOver else {
                    walk.isActive = false
                    return
                }
                if case .crafting(let action) = snapshot.visitorAction,
                   action.buildingID == buildingID {
                    selectedCraftProduct = action.product
                    resumeCrafting()
                }
            }
            .onChange(of: currentCraft?.product) { _, product in
                if let product { selectedCraftProduct = product }
            }
            .onChange(of: multiplayerConnected) { _, _ in
                if storage != nil { closeStorage() }
            }
            .onChange(of: snapshot.isGameOver) { _, isGameOver in
                if isGameOver { walk.isActive = false }
            }
            .onDisappear {
                sceneLifetime.isCurrent = false
                closeStorage()
            }
    }

    private func closeStorage() {
        storage?.finish()
        storage = nil
        walk.requestInputFocus()
    }

    private func coopStatus(_ coop: CoopView) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(detailText("Eggs laid today", preferences)): \(DetailPresentation.value(coop.eggsLaidToday, preferences: preferences))")
            Text("\(detailText("Uncollected eggs", preferences)): \(coop.eggsUncollected)")
            Text("\(detailText("Eggs incubating", preferences)): \(DetailPresentation.value(coop.eggsIncubating, preferences: preferences))")
            if let collection = DetailPresentation.recentEggCollection(for: coop, in: snapshot, preferences: preferences) {
                Text(collection)
            }
            if coop.animals.contains(where: \.isBroody) {
                Text("\(AppLocalization.string("walk.coop.daysUntilHatch", language: language)): \(coop.broodyDaysLeft)")
            }
            let birdStates = coop.animals.compactMap { animal -> String? in
                let states = DetailPresentation.coopAnimalStates(animal, preferences: preferences)
                return states.isEmpty ? nil : "\(animal.name): \(states.joined(separator: " · "))"
            }
            if !birdStates.isEmpty {
                Text(birdStates.joined(separator: "\n")).lineLimit(5)
            }
        }
        .font(.caption)
        .padding(8)
        .frame(maxWidth: 250, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder
    private func craftingPanel(for product: VisitorCraftingProduct) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(AppLocalization.string("Werkbank", language: language)).font(.headline)
                Spacer()
                if currentCraft == nil {
                    Button(AppLocalization.string("action.closeWorkbench", language: language)) {
                        walk.workbenchSelected = false
                        craftingMessage = nil
                    }
                }
            }
            if let currentCraft {
                Text(craftProductName(currentCraft.product, language: language))
                    .font(.caption)
                Text(AppLocalization.format(
                    "walk.crafting.progress", language: language,
                    currentCraft.elapsedWorkMinutes, currentCraft.durationMinutes ?? Balance.visitorCraftingBatchMinutes))
                    .font(.caption)
                    .monospacedDigit()
                Button(AppLocalization.string("walk.crafting.stopLoseMaterials", language: language)) {
                    switch stopCrafting() {
                    case .success:
                        craftingMessage = nil
                    case .failure(let failure):
                        craftingMessage = craftFailureText(failure)
                    }
                }
            } else {
                let choices = VisitorCraftingProduct.allCases.filter {
                    $0.buildingType == product.buildingType &&
                        ![.woodDecoration, .ironDecoration, .stoneDecoration, .furniture].contains($0)
                }
                let selected = selectedCraftProduct.flatMap { choices.contains($0) ? $0 : nil } ?? choices.first ?? product
                Picker(AppLocalization.string("walk.crafting.item", language: language),
                       selection: Binding(
                        get: { selected },
                        set: { selectedCraftProduct = $0; craftingMessage = nil }
                       )) {
                    ForEach(choices, id: \.self) { choice in
                        Text(craftProductName(choice, language: language)).tag(choice)
                    }
                }
                Text(AppLocalization.format("walk.crafting.requiredSkill", language: language, selected.minimumSkill)).font(.caption)
                let inputKind = selected.inputKind
                let inputCount = visitorInventory?.filter { $0.kind == inputKind }.count ?? 0
                let nailCount = visitorInventory?.filter { $0.kind == .nails }.count ?? 0
                let quote = craftingQuote(for: selected)
                if let quote {
                    Text(AppLocalization.format(
                        "walk.crafting.makeNeeds", language: language,
                        craftProductName(selected, language: language), quote.requiredInput, craftInputName(selected, language: language))).font(.caption)
                    if quote.requiredNails > 0 {
                        Text(AppLocalization.format("walk.crafting.alsoNeedNail", language: language, quote.requiredNails)).font(.caption)
                    }
                } else {
                    Text(AppLocalization.string("walk.crafting.cannotCraftNow", language: language)).font(.caption)
                }
                if visitorInventory != nil, let quote,
                   inputCount < quote.requiredInput || nailCount < quote.requiredNails {
                    Text(AppLocalization.string("Verzamel eerst voldoende materiaal.", language: language))
                        .font(.caption)
                }
                Button(AppLocalization.format(
                    "walk.crafting.start", language: language, inputCount)) {
                    switch startCrafting(buildingID, selected) {
                    case .success:
                        craftingMessage = nil
                    case .failure(let failure):
                        craftingMessage = craftFailureText(failure)
                    }
                }
                .disabled(!craftingAvailable || quote == nil ||
                          inputCount < (quote?.requiredInput ?? 0) || nailCount < (quote?.requiredNails ?? 0))
            }
            if let craftingMessage {
                Text(craftingMessage).font(.caption).foregroundStyle(.red)
            }
        }
        .padding(12)
        .frame(width: 230, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private func craftProductName(_ product: VisitorCraftingProduct, language: Preferences.Language) -> String {
        product.craftedSubtype.map { WalkCommerceText.crafted($0, language: language) }
            ?? WalkCommerceText.item(product.itemKind, language: language)
    }

    private func craftInputName(_ product: VisitorCraftingProduct, language: Preferences.Language) -> String {
        switch product.inputKind {
        case .wood: AppLocalization.string("hout", language: language)
        case .iron: AppLocalization.string("ijzer", language: language)
        case .stone: AppLocalization.string("steen", language: language)
        default: ""
        }
    }

    private func craftFailureText(_ failure: WalkCraftingFailure) -> String {
        switch failure {
        case .contextChanged:
            return AppLocalization.string("De situatie is veranderd; probeer opnieuw.", language: language)
        case .unavailable:
            return AppLocalization.string("Ambachtelijk werk is nu niet beschikbaar.", language: language)
        case .saveFailed:
            return AppLocalization.string("De actie is uitgevoerd, maar opslaan is mislukt.", language: language)
        case .engine(.gameOver):
            return AppLocalization.string("Het spel is afgelopen.", language: language)
        case .engine(.simulationFailed):
            return AppLocalization.string("De simulatie is vastgelopen.", language: language)
        case .engine(.inventoryUnavailable):
            return AppLocalization.string("De bezoekersrugzak is niet beschikbaar.", language: language)
        case .engine(.actionAlreadyActive):
            return AppLocalization.string("Er is al een bezoekersactie bezig.", language: language)
        case .engine(.workbenchUnavailable):
            return AppLocalization.string("Deze werkbank is niet beschikbaar.", language: language)
        case .engine(.insufficientInput):
            return AppLocalization.string("walk.crafting.notEnoughMaterial", language: language)
        case .engine(.invalidInventory):
            return AppLocalization.string("De inhoud van de rugzak is ongeldig.", language: language)
        case .engine(.invalidAction):
            return AppLocalization.string("De opgeslagen maakactie is ongeldig.", language: language)
        case .engine(.invalidProductionRate):
            return AppLocalization.string("De productie kan niet worden berekend.", language: language)
        case .engine(.arithmeticOverflow):
            return AppLocalization.string("De productie overschrijdt de toegestane hoeveelheid.", language: language)
        case .engine(.idExhausted):
            return AppLocalization.string("Er kunnen geen nieuwe voorwerpen meer worden geregistreerd.", language: language)
        case .engine(.invalidSkillProgress):
            return AppLocalization.string("De vaardigheidsvoortgang is ongeldig.", language: language)
        }
    }

    private func select(_ value: String) {
        if value.hasPrefix("scavengerSearchItem:"),
           let id = ID(value.dropFirst("scavengerSearchItem:".count)) {
            guard (isHouse || building != nil), floor >= 0, walk.isActive,
                  walk.buildingID == buildingID else {
                walk.showNotice(preferences.text("hunt.generationUnavailable"))
                return
            }
            completeSearchItem(id, buildingID, floor)
        } else if value == "houseStorage:fridge" || value == "houseStorage:chest" {
            guard isHouse, floor == 0, storage == nil,
                  let (_, release) = beginStorageInteraction() else { return }
            storage = WalkHouseStorageSession(isFood: value.hasSuffix("fridge"), release: release)
        } else if value == "coopStorage:chest" {
            guard building?.type == .chickenCoop, storage == nil,
                  let (_, release) = beginStorageInteraction() else { return }
            storage = WalkHouseStorageSession(isFood: true, isCoop: true, release: release)
        } else if value == "workbench" {
            walk.workbenchSelected = true
            craftingMessage = nil
        } else if value == "workbench:leave" {
            walk.workbenchSelected = false
            craftingMessage = nil
        } else if value == "exit" {
            leaveBuilding()
        } else if value.hasPrefix("meadowHorse:"),
                  let id = ID(value.dropFirst("meadowHorse:".count)),
                  let meadow, let index = meadow.horseIDs.firstIndex(of: id),
                  meadow.horseNames.indices.contains(index) {
            walk.meadowHorseMenu = MeadowHorseMenu(id: id, name: meadow.horseNames[index])
        } else if value == "barn:inside", building?.type == .farmAnimals || meadow != nil {
            barn = true
        } else if value == "barn:outside", building?.type == .farmAnimals || meadow != nil {
            barn = false
        } else if value.hasPrefix("floor:"), let target = Int(value.dropFirst("floor:".count)),
                  isHouse || isSchool || isRestaurant {
            let floorCount = isRestaurant
                ? WorkplaceInteriorBuilder(snapshot: snapshot, id: buildingID, barn: barn,
                                           style: style, floorIndex: floor).floorCount
                : BuildingInteriorBuilder(snapshot: snapshot, id: buildingID,
                                          isSchool: isSchool, floor: floor, style: style).floorCount
            if target >= (isHouse || isSchool ? -1 : 0),
               target < floorCount, abs(target - floor) == 1 {
                floor = target
            }
        } else if value.hasPrefix("occupant:") {
            let parts = value.split(separator: ":")
            guard parts.count >= 2, let id = ID(parts[1]),
                  WalkInteriorResident.isPresent(id, snapshot: snapshot, buildingID: buildingID,
                                                 isHouse: isHouse, isSchool: isSchool,
                                                 floor: floor, barn: barn) else { return }
            let context = WalkInteriorSceneContext(buildingID: buildingID, isHouse: isHouse,
                                                   isSchool: isSchool, floor: floor, barn: barn)
            let lifetime = sceneLifetime
            selectResident(id, context) {
                lifetime.isCurrent && walk.isActive && walk.buildingID == context.buildingID &&
                    floor == context.floor && barn == context.barn
            }
        }
    }
}

private struct WalkBuildingScene: NSViewRepresentable {
    let snapshot: WorldSnapshot
    let events: [GameEventView]
    let generation: Int
    let buildingID: ID
    let isHouse: Bool
    let isSchool: Bool
    let floor: Int
    let barn: Bool
    let style: VisualStyle
    let unavailableMeadowHorseIDs: Set<ID>
    let fieldOfView: Double
    let inputEnabled: Bool
    let language: Preferences.Language
    let audio: GameAudio
    let appearance: WalkInteractionAppearance
    let storageIsFood: Bool?
    let storageReactionMood: MoodView?
    let storageReactionCount: Int
    let craftingPresentationAvailable: Bool
    let classroomTitle: (String) -> String
    @ObservedObject var walk: WalkModeState
    let unavailable: () -> Void
    let select: (String) -> Void
    let beginInteraction: () -> (WorldSnapshot, () -> Void)?
    let beginSchoolBell: (ID, WalkSchoolBell.Context) -> WalkSchoolBell.Session?
    let onFarmAnimal: (ID, FarmType, Int) -> Void
    @Environment(\.lanInterior) private var lanInterior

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
        view.beginInteraction = beginInteraction
        view.beginSchoolBell = beginSchoolBell
        view.onFarmAnimal = onFarmAnimal
        view.audio = audio
        view.visitorAppearance = appearance
        view.walkPerspective = walk.effectivePerspective
        view.visitorLook = walk.avatarLook
        view.multiplayerSessionActive = walk.multiplayerSessionActive
        view.apply(snapshot: snapshot, events: events, generation: generation,
                   buildingID: buildingID, isHouse: isHouse,
                   isSchool: isSchool, floor: floor, barn: barn, style: style,
                   unavailableMeadowHorseIDs: unavailableMeadowHorseIDs,
                   fieldOfView: fieldOfView, inputEnabled: inputEnabled, language: language,
                   craftingPresentationAvailable: craftingPresentationAvailable,
                   classroomTitle: classroomTitle,
                   commandVersion: walk.commandVersion, command: walk.command,
                   jumpVersion: walk.jumpVersion, inputFocusVersion: walk.inputFocusVersion,
                   storageIsFood: storageIsFood)
        view.updateLANPresence(environment: lanInterior, buildingID: buildingID, floor: floor, barn: barn)
        if let mood = storageReactionMood {
            view.playHouseStorageReaction(mood: mood, residentCount: storageReactionCount, storageIsFood: storageIsFood ?? false)
        }
        if snapshot.meadows.contains(where: { $0.id == buildingID }),
           let action = walk.meadowHorseAction, action.action != .ride {
            walk.meadowHorseAction = nil
            view.performMeadowHorseAction(action)
        }
    }

    static func dismantleNSView(_ view: WalkBuildingSceneView, coordinator: ()) {
        view.cleanupTransientInput()
    }
}

enum WalkHouseStairs {
    static let upZ: CGFloat = 2.45
    static let downZ: CGFloat = 3.42
    static let thresholdX: CGFloat = 5.35
    static let clickReach: CGFloat = 4.0

    static func permits(visitor: SCNVector3, hit: SCNVector3) -> Bool {
        hypot(hit.x - visitor.x, hit.z - visitor.z) <= clickReach
    }
}

enum WalkWorkplaceExitThreshold {
    static func crossed(from: SCNVector3, to: SCNVector3) -> Bool {
        abs(to.x) < 0.42 && from.z < 3.5 && to.z >= 3.5
    }
}

final class WalkBuildingSceneView: SCNView {
    var select: ((String) -> Void)?
    var unavailable: (() -> Void)?
    var beginInteraction: (() -> (WorldSnapshot, () -> Void)?)?
    var beginSchoolBell: ((ID, WalkSchoolBell.Context) -> WalkSchoolBell.Session?)?
    var onFarmAnimal: ((ID, FarmType, Int) -> Void)?
    var audio: GameAudio?
    var visitorAppearance = WalkInteractionAppearance(skin: Palette.color("#c98e65"), clothes: Palette.color("#66819e"))
    var multiplayerSessionActive = false
    var walkPerspective: WalkPerspective = .firstPerson
    var visitorLook = WalkAvatar.Look(hair: Palette.color("#573b2c"), longHair: false)
    private let interiorCamera = WalkInteriorCamera()
    private let lanPresence = LANInteriorPresence()
    private let storageDoors = WalkHouseStorageDoors()
    private let windowVillage = WalkWindowVillage()
    private let gardenBackdrop = WalkGardenBackdrop()
    private var sceneFingerprint: WalkSceneFingerprint?
    private var sceneMeadow: MeadowView?
    private var sceneUnavailableMeadowHorseIDs: Set<ID> = []
    private var previousFloor: Int?
    private var previousBarn = false
    private var previousBuildingID: ID?
    private var position = SCNVector3(0, 1.58, 2)
    private var yaw: CGFloat = 0
    private var pitch: CGFloat = 0
    private var obstacles: [WalkInteriorBounds] = []
    private var lastCommandVersion = -1
    private var lastInputFocusVersion: Int?
    private let jumpAnimator = WalkJumpAnimator()
    private var currentJumpVersion = 0
    private var inputEnabled = true
    private let heldKeys = WalkHeldKeys()
    private var lookDrag = WalkInteriorLookDrag()
    private let interaction = WalkInteraction()
    private let livestockInteraction = WalkStablePetting()
    private let craftingPresentation = WalkCraftingPresentation()
    private let eggCollections = CoopCollectionPresentation()
    private var craftingPresentationAvailable = true
    private var interactionTimer: Timer?
    private var schoolBellRun: WalkSchoolBellRun?
    private var schoolBellTimer: Timer?
    private var schoolBellPlaybackID: UUID?
    private var releaseInteraction: (() -> Void)?
    private var interactionSnapshot: WorldSnapshot?
    private var residentContext: (buildingID: ID, isHouse: Bool, isSchool: Bool, floor: Int, barn: Bool)?
    private var yardBuildingID: ID?
    private var openRoomDoors: Set<Int> = []
    private var transitionPending = false
    private var seat: WalkSeat?
    private let roomDoorOpenAngle = CGFloat(145) * .pi / 180

    func updateLANPresence(environment: LANInteriorEnvironment?, buildingID: ID, floor: Int, barn: Bool) {
        lanPresence.update(root: scene?.rootNode, environment: environment,
                           place: .building(id: buildingID, floor: floor, barn: barn)) { [weak self] in
            guard let self, let root = self.scene?.rootNode else { return nil }
            let eye = self.seat?.eye(in: root) ??
                SCNVector3(self.position.x, self.position.y + self.stairHeight(at: self.position) +
                           self.jumpAnimator.offset, self.position.z)
            return (eye, self.yaw, self.seat == nil ? nil : .seated)
        }
    }

    private func currentInteriorType() -> BuildingType? {
        guard let id = residentContext?.buildingID, let snapshot = interactionSnapshot else { return nil }
        return snapshot.buildings.first(where: { $0.id == id })?.type ??
            (snapshot.meadows.contains(where: { $0.id == id }) ? .farmAnimals : nil)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        WalkInputFocus.afterAttachment(self) { $0.inputEnabled && $0.scene != nil }
    }

    func apply(snapshot: WorldSnapshot, events: [GameEventView] = [], generation: Int = 0,
               buildingID: ID, isHouse: Bool, isSchool: Bool,
               floor: Int, barn: Bool, style: VisualStyle, unavailableMeadowHorseIDs: Set<ID> = [],
               fieldOfView: Double,
               inputEnabled: Bool, language: Preferences.Language, craftingPresentationAvailable: Bool = true,
               classroomTitle: (String) -> String,
               commandVersion: Int, command: WalkModeState.Direction, jumpVersion: Int,
               inputFocusVersion: Int = 0, storageIsFood: Bool? = nil) {
        currentJumpVersion = jumpVersion
        let canWalk = inputEnabled && !snapshot.isGameOver
        let restoreFocus = canWalk && !self.inputEnabled
        let focusRequested = lastInputFocusVersion.map { $0 != inputFocusVersion } ?? false
        lastInputFocusVersion = inputFocusVersion
        self.inputEnabled = canWalk
        if !canWalk {
            heldKeys.stop(); lookDrag.cancel(); finishInteraction(); finishSchoolBell()
            livestockInteraction.stop()
        }
        if interaction.target != nil &&
            (floor != -1 || (!snapshot.isPaused && !multiplayerSessionActive) || snapshot.isGameOver) {
            finishInteraction()
        }
        interactionSnapshot = snapshot
        self.craftingPresentationAvailable = craftingPresentationAvailable
        residentContext = (buildingID, isHouse, isSchool, floor, barn)
        yardBuildingID = floor == -1 && (isHouse || isSchool) ? buildingID : nil
        let fingerprint = WalkSceneFingerprint.building(
            snapshot: snapshot, id: buildingID, isHouse: isHouse, isSchool: isSchool,
            floor: floor, barn: barn, style: style, language: language.rawValue)
        let meadow = snapshot.meadows.first { $0.id == buildingID }
        if fingerprint != sceneFingerprint || sceneMeadow != meadow ||
            (meadow != nil && sceneUnavailableMeadowHorseIDs != unavailableMeadowHorseIDs) {
            livestockInteraction.stop()
            let firstScene = sceneFingerprint == nil
            let enteredDifferentBuilding = previousBuildingID != nil && previousBuildingID != buildingID
            if previousFloor != floor || previousBarn != barn ||
                (previousBuildingID != nil && previousBuildingID != buildingID) {
                standUp()
            }
            let newScene: SCNScene
            if isHouse || isSchool {
                newScene = BuildingInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                  isSchool: isSchool, floor: floor, style: style)
                    .build(classroomTitle: classroomTitle, language: language)
                if previousFloor != floor || previousBuildingID != buildingID { openRoomDoors.removeAll() }
                if floor >= 0 {
                    prepareRooms(in: newScene.rootNode, isHouse: isHouse, floor: floor, style: style)
                    configureRoomDoors(in: newScene.rootNode)
                    orientStairsForWalking(in: newScene.rootNode)
                    if isHouse && floor == 0 {
                        addGardenView(to: newScene.rootNode, snapshot: snapshot, buildingID: buildingID,
                                      style: style, language: language)
                    }
                } else {
                    WalkInteriorShell.openYardFacade(in: newScene.rootNode)
                    if isSchool {
                        WalkSchoolPlayground.addSurroundings(to: newScene, snapshot: snapshot, style: style)
                    }
                }
            } else if let meadow {
                newScene = WorkplaceInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                    barn: barn, style: style)
                    .buildMeadow(meadow, unavailableHorseIDs: unavailableMeadowHorseIDs)
                if !barn {
                    WalkPastureExit.add(to: newScene, style: style, weather: snapshot.season.weather)
                    WalkFarmSurroundings.add(to: newScene, snapshot: snapshot, style: style, field: false)
                }
            } else if snapshot.buildings.contains(where: {
                $0.id == buildingID && $0.type == .restaurant
            }) {
                newScene = WorkplaceInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                    barn: barn, style: style, floorIndex: floor).build()
                orientStairsForWalking(in: newScene.rootNode)
            } else {
                newScene = WorkplaceInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                    barn: barn, style: style).build()
                if snapshot.buildings.contains(where: { $0.id == buildingID && $0.type == .farmAnimals }),
                   !barn {
                    WalkPastureExit.add(to: newScene, style: style, weather: snapshot.season.weather)
                }
                if let building = snapshot.buildings.first(where: { $0.id == buildingID }),
                   building.type == .farmPlants || (building.type == .farmAnimals && !barn) {
                    WalkFarmSurroundings.add(to: newScene, snapshot: snapshot, style: style,
                                             field: building.type == .farmPlants)
                }
            }
            let building = snapshot.buildings.first { $0.id == buildingID }
            let type = building?.type ?? (meadow == nil ? nil : .farmAnimals)
            let indoors = (isHouse || isSchool) ? floor >= 0 :
                (type != .farmPlants && (type != .farmAnimals || barn))
            if indoors {
                orientDoorSignsForWalking(in: newScene.rootNode)
                let doorwayCenters: [Float]
                if isHouse || isSchool {
                    doorwayCenters = floor == 0 ? [0, 2.5] : []
                } else if type == .farmAnimals {
                    doorwayCenters = [0, 3.5]
                } else {
                    doorwayCenters = [0]
                }
                let finish = type.flatMap { WorkplaceInteriorBuilder.wallFinish(for: $0) }
                WalkInteriorShell.add(to: newScene, style: style,
                                      wallColor: finish == nil ? (isSchool ? "#f4effb" : "#ecdcc4") :
                                        (building?.appearance.wallColorHex ?? "#ecdcc4"),
                                      dark: snapshot.dayProgress < 7.0 / 24 || snapshot.dayProgress >= 19.0 / 24,
                                      finish: finish, doorwayCenters: doorwayCenters)
            }
            addExteriorPortalTargets(to: newScene.rootNode, isHouse: isHouse, isSchool: isSchool,
                                     floor: floor, barn: barn, type: type)
            guard let newCamera = newScene.rootNode.childNode(withName: "mapCamera", recursively: false) else { return }
            let camera = pointOfView ?? newCamera
            obstacles = movementObstacles(in: newScene.rootNode)
            if let seat, (seat.node(in: newScene.rootNode) == nil || seat.occupied(in: newScene.rootNode)) {
                standUp()
            }
            camera.camera?.usesOrthographicProjection = false
            camera.camera?.zNear = 0.03
            camera.camera?.zFar = isHouse && floor == -1 ? 5000 : 100
            if firstScene, case .crafting(let action) = snapshot.visitorAction,
               action.buildingID == buildingID,
               let bench = newScene.rootNode.childNode(withName: "workbench", recursively: false),
               let bounds = bench.geometry?.boundingBox {
                let point = bench.convertPosition(
                    SCNVector3((bounds.min.x + bounds.max.x) / 2, 0, bounds.max.z + 0.4),
                    to: newScene.rootNode)
                position = SCNVector3(point.x, 1.58, point.z)
                yaw = 0
                pitch = 0
            } else if enteredDifferentBuilding {
                // A reused SceneKit view belongs to a different physical
                // entrance now; do not carry the previous building's room
                // coordinates into this one.
                position = SCNVector3(0, 1.58, 2)
            } else if let previousFloor, previousFloor != floor {
                if floor == -1 {
                    position = SCNVector3(0, 1.58, -2.5)
                } else if previousFloor == -1 {
                    position = SCNVector3(2.5, 1.58, 2)
                } else {
                    // The opposite flight starts in the hallway. Preserve the
                    // visitor's view direction across the landing.
                    position = SCNVector3(4.15, 1.58,
                                          previousFloor < floor ? WalkHouseStairs.downZ : WalkHouseStairs.upZ)
                }

            } else if !firstScene && previousBarn != barn {
                position = SCNVector3(3.5, 1.58, barn ? 2 : -1.8)
            }
            // A snapshot refresh can put a newly displayed occupant or object on
            // the visitor. Do not leave them trapped inside its collision bounds.
            if firstScene || previousFloor != floor || previousBarn != barn ||
                obstacles.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }) {
                guard let openPosition = nearestOpenPosition(to: position) else {
                    DispatchQueue.main.async { [weak self] in self?.unavailable?() }
                    return
                }
                position = openPosition
            }
            previousFloor = floor
            previousBarn = barn
            previousBuildingID = buildingID
            transitionPending = false
            if let seat, let eye = seat.eye(in: newScene.rootNode) {
                camera.position = eye
            } else {
                camera.position = position
            }
            camera.eulerAngles = SCNVector3(pitch, yaw, 0)
            camera.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
            if let schoolBellRun {
                let bell = newScene.rootNode.childNode(withName: "schoolBell", recursively: true)
                if let bell,
                   schoolBellRun.rebind(schoolID: buildingID,
                                        context: .interior(buildingID: buildingID, floor: floor),
                                        root: scene?.rootNode ?? newScene.rootNode, bell: bell) {
                } else {
                    finishSchoolBell()
                }
            }
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            windowVillage.invalidate()
            if let currentScene = scene, camera !== newCamera {
                for child in currentScene.rootNode.childNodes where child !== camera {
                    child.removeFromParentNode()
                }
                for child in newScene.rootNode.childNodes where child !== newCamera {
                    currentScene.rootNode.addChildNode(child)
                }
                currentScene.background.contents = newScene.background.contents
            } else {
                scene = newScene
                pointOfView = camera
            }
            SCNTransaction.commit()
            sceneFingerprint = fingerprint
            sceneMeadow = meadow
            sceneUnavailableMeadowHorseIDs = unavailableMeadowHorseIDs
            if firstScene {
                lastCommandVersion = commandVersion
                if inputEnabled { window?.makeFirstResponder(self) }
            }
        }
        SceneKitPresentationSupport.setPaused(snapshot.isPaused || (isSchool && snapshot.isGameOver), on: scene)
        let type = snapshot.buildings.first(where: { $0.id == buildingID })?.type ??
            (meadow == nil ? nil : .farmAnimals)
        if let root = scene?.rootNode {
            if isHouse {
                root.enumerateChildNodes { node, _ in
                    for key in ["homeActivityArm", "watchTelevision", "playHop"] {
                        node.action(forKey: key)?.speed = CGFloat(snapshot.speed)
                    }
                }
            }
            if type == .restaurant {
                root.enumerateChildNodes { node, _ in
                    guard node.name == "staff:\(StaffRole.chef.rawValue)" else { return }
                    node.childNode(withName: "arm:1", recursively: false)?
                        .action(forKey: "chefStir")?.speed = CGFloat(snapshot.speed)
                    node.childNode(withName: "arm:-1", recursively: false)?
                        .action(forKey: "chefWork")?.speed = CGFloat(snapshot.speed)
                }
            }
            let builder = WorkplaceInteriorBuilder(snapshot: snapshot, id: buildingID, barn: barn, style: style)
            eggCollections.update(root: root, snapshot: snapshot, events: events, generation: generation,
                                  buildingID: buildingID, builder: builder)
        }
        let indoors = (isHouse || isSchool) ? floor >= 0 :
            (type != .farmPlants && (type != .farmAnimals || barn))
        windowVillage.update(view: self, snapshot: snapshot, buildingID: buildingID,
                             isHouse: isHouse, floor: floor, style: style, language: language,
                             indoors: indoors && meadow == nil)
        gardenBackdrop.update(root: scene?.rootNode, snapshot: snapshot, buildingID: buildingID,
                              style: style, language: language, visible: isHouse && floor == -1)
        if let root = scene?.rootNode { storageDoors.update(root: root, isFood: storageIsFood) }
        jumpAnimator.update(
            version: jumpVersion,
            inputEnabled: inputEnabled,
            canJump: seat == nil && interaction.target == nil && schoolBellRun == nil && !livestockInteraction.isActive,
            onFrame: { [weak self] in self?.applyJumpFrame() }
        )
        applyCamera()
        if restoreFocus || (focusRequested && canWalk) { window?.makeFirstResponder(self) }
        pointOfView?.camera?.fieldOfView = CGFloat(min(85, max(35, fieldOfView)))
        guard commandVersion != lastCommandVersion else { return }
        lastCommandVersion = commandVersion
        if inputEnabled {
            step(command, elapsedSeconds: WalkMovement.commandDuration)
            window?.makeFirstResponder(self)
        }
    }

    private func step(_ direction: WalkModeState.Direction, elapsedSeconds: TimeInterval) {
        guard inputEnabled, !transitionPending, interaction.target == nil, schoolBellRun == nil,
              !livestockInteraction.isActive, seat == nil else { return }
        switch direction {
        case .left: yaw += .pi / 24
        case .right: yaw -= .pi / 24
        case .forward, .backward:
            var moved = false
            let type = currentInteriorType()
            let indoors = yardBuildingID == nil && type != .farmPlants &&
                (type != .farmAnimals || residentContext?.barn == true)
            for point in WalkMovement.positions(fromX: position.x, fromZ: position.z, yaw: yaw,
                                                direction: direction, elapsedSeconds: elapsedSeconds, indoors: indoors) {
                if let root = scene?.rootNode {
                    openExteriorDoorOnApproach(from: position, to: point, root: root)
                    openRoomDoorOnApproach(from: position, to: point, root: root)
                }
                guard point.x >= -5.7 && point.x <= 5.7 &&
                      point.z >= -3.7 && point.z <= 3.7 &&
                      !obstacles.contains(where: { $0.contains(x: point.x, z: point.z, radius: 0.14) }) else {
                    break
                }
                if let target = thresholdCrossed(from: position, to: point) {
                    heldKeys.stop()
                    transitionPending = true
                    select?(target)
                    break
                }
                position.x = point.x
                position.z = point.z
                moved = true
            }
            if moved { select?("workbench:leave") }
            if moved { interiorCamera.animateMovement(isPaused: scene?.isPaused == true) }
        }
        applyCamera()
    }

    private func applyCamera() {
        guard let camera = pointOfView, let root = scene?.rootNode else { return }
        if let seat, let eye = seat.eye(in: root) {
            interiorCamera.apply(camera: camera, root: root, eye: eye, yaw: yaw, pitch: pitch,
                                 perspective: walkPerspective, appearance: visitorAppearance,
                                 look: visitorLook, forceFirstPerson: true)
        } else {
            let eye = SCNVector3(position.x, position.y + stairHeight(at: position) + jumpAnimator.offset, position.z)
            let crafting: Bool
            if case .crafting(let action) = interactionSnapshot?.visitorAction {
                crafting = action.buildingID == residentContext?.buildingID
            } else {
                crafting = false
            }
            interiorCamera.apply(camera: camera, root: root, eye: eye, yaw: yaw, pitch: pitch,
                                 perspective: walkPerspective, appearance: visitorAppearance,
                                 look: visitorLook,
                                 forceFirstPerson: interaction.target != nil || schoolBellRun != nil || crafting)
        }
        updateCraftingPresentation()
    }

    private func applyJumpFrame() {
        guard seat == nil else { return }
        applyCamera()
    }

    /// Thresholds are crossed in the direction of travel, never selected at a distance.
    private func thresholdCrossed(from: SCNVector3, to: SCNVector3) -> String? {
        guard let context = residentContext else { return nil }
        if context.isHouse || context.isSchool {
            if context.floor == -1 {
                if abs(to.x) < 0.42, from.z > -3.5, to.z <= -3.5 { return "floor:0" }
                return nil
            }
            if context.floor == 0, from.z < 3.5, to.z >= 3.5 {
                if abs(to.x) < 0.42 { return "exit" }
                if abs(to.x - 2.5) < 0.42 { return "floor:-1" }
            }
            guard from.x < WalkHouseStairs.thresholdX, to.x >= WalkHouseStairs.thresholdX,
                  let snapshot = interactionSnapshot else { return nil }
            let floors = BuildingInteriorBuilder(snapshot: snapshot, id: context.buildingID,
                                                 isSchool: context.isSchool, floor: context.floor,
                                                 style: .lowPoly).floorCount
            if abs(to.z - WalkHouseStairs.upZ) < 0.23, context.floor + 1 < floors {
                return "floor:\(context.floor + 1)"
            }
            if abs(to.z - WalkHouseStairs.downZ) < 0.23, context.floor > 0 {
                return "floor:\(context.floor - 1)"
            }
        } else if let type = currentInteriorType() {
            switch type {
            case .restaurant where (interactionSnapshot?.buildings.first { $0.id == context.buildingID }?.level ?? 0) >= 20:
                if WalkWorkplaceExitThreshold.crossed(from: from, to: to) { return "exit" }
                guard from.x < WalkHouseStairs.thresholdX, to.x >= WalkHouseStairs.thresholdX,
                      let snapshot = interactionSnapshot else { return nil }
                let floors = WorkplaceInteriorBuilder(snapshot: snapshot, id: context.buildingID,
                                                      barn: context.barn, style: .lowPoly,
                                                      floorIndex: context.floor).floorCount
                if abs(to.z - WalkHouseStairs.upZ) < 0.23, context.floor + 1 < floors {
                    return "floor:\(context.floor + 1)"
                }
                if abs(to.z - WalkHouseStairs.downZ) < 0.23, context.floor > 0 {
                    return "floor:\(context.floor - 1)"
                }
            case .farmAnimals where context.barn:
                guard from.z < 3.5, to.z >= 3.5 else { return nil }
                if abs(to.x) < 0.42 { return "exit" }
                if abs(to.x - 3.5) < 0.5 { return "barn:outside" }
            case .farmAnimals:
                if abs(to.x - 3.5) < 0.5, from.z > -2.95, to.z <= -2.95 {
                    return "barn:inside"
                }
                if abs(to.x) < 0.42, from.z < 3.3, to.z >= 3.3 {
                    return "exit"
                }
            case .farmPlants:
                if abs(to.x + 5) < 0.16, from.z > -2.52, to.z <= -2.52 {
                    return "exit"
                }
                if abs(to.x) < 0.42, from.z < 3.3, to.z >= 3.3 {
                    return "exit"
                }
            default:
                if WalkWorkplaceExitThreshold.crossed(from: from, to: to) { return "exit" }
            }
        }
        return nil
    }

    /// Move the door before collision is evaluated, leaving its frame and the
    /// open leaf solid. Doors remain open until explicitly closed or floor change.
    private func openExteriorDoorOnApproach(from: SCNVector3, to: SCNVector3, root: SCNNode) {
        guard let context = residentContext else { return }
        let names: Set<String>
        if context.isHouse || context.isSchool {
            if context.floor == -1 {
                names = ["select:floor:0"]
            } else if context.floor == 0 {
                names = ["select:exit", "select:floor:-1"]
            } else {
                names = []
            }
        } else if let type = currentInteriorType() {
            switch type {
            case .farmAnimals:
                names = context.barn ? ["select:exit", "select:barn:outside"] :
                    ["select:exit", "select:barn:inside"]
            case .farmPlants:
                names = ["select:exit"]
            default:
                names = ["select:exit"]
            }
        } else {
            names = []
        }

        var changed = false
        for portal in root.childNodes where names.contains(portal.name ?? "") {
            if portal.geometry is SCNPlane { continue }
            let door = portal.convertPosition(SCNVector3Zero, to: root)
            let approaching = abs(to.z - door.z) < 0.8 &&
                abs(to.z - door.z) < abs(from.z - door.z) &&
                abs(to.x - door.x) < 0.6
            guard approaching else { continue }
            let portalName = portal.name ?? ""
            let isFarmGate = context.barn == false &&
                ((portalName == "select:exit" &&
                  (currentInteriorType() == .farmAnimals ||
                   (currentInteriorType() == .farmPlants &&
                    abs(door.z - 3.3) < 0.1))) ||
                 portalName == "select:barn:inside")
            let isBarnReturnDoor = context.barn && portalName == "select:barn:outside"
            let isFieldShedDoor = portalName == "select:exit" &&
                interactionSnapshot?.buildings.first(where: { $0.id == context.buildingID })?.type == .farmPlants
            if (isFarmGate || isBarnReturnDoor || isFieldShedDoor) && !portal.isHidden {
                if let sign = portal.childNode(withName: "doorSign", recursively: false) {
                    let transform = root.convertTransform(sign.transform, from: portal)
                    sign.removeFromParentNode()
                    root.addChildNode(sign)
                    sign.transform = transform
                }
                portal.isHidden = true
                changed = true
                continue
            }
            guard portal.childNode(withName: "walkExteriorDoorHinge", recursively: false) == nil,
                  let leaf = portal.childNodes.first(where: {
                      ["doorPane", "exteriorDoorPane", "doorPanel"].contains($0.name ?? "")
                  }),
                  let geometry = leaf.geometry as? SCNBox else { continue }
            let hinge = SCNNode()
            hinge.name = "walkExteriorDoorHinge"
            hinge.position.x = leaf.position.x - geometry.width / 2
            portal.addChildNode(hinge)
            for part in portal.childNodes where part === leaf ||
                part.name == "doorHandle" || part.name == "doorWindow" {
                let localPosition = part.position
                part.removeFromParentNode()
                part.position = SCNVector3(localPosition.x - hinge.position.x,
                                           localPosition.y, localPosition.z)
                hinge.addChildNode(part)
            }
            // Swing away from the visitor, preserving a visible, clickable leaf.
            hinge.eulerAngles.y = context.floor == -1 ? .pi * 0.8 : -.pi * 0.8
            changed = true
        }
        if changed {
            // Door geometry is also represented in the cached movement
            // bounds. Remove the newly opened leaf before checking this step.
            obstacles = movementObstacles(in: root)
        }
    }

    private func openRoomDoorOnApproach(from: SCNVector3, to: SCNVector3, root: SCNNode) {
        guard let context = residentContext, (context.isHouse || context.isSchool),
              context.floor >= 0, abs(to.z - 1.6) < abs(from.z - 1.6) else { return }
        for index in 0...2 where !openRoomDoors.contains(index) {
            let center = BuildingInteriorBuilder.roomDoorCenter(index)
            if abs(to.x - center) < 0.38, abs(to.z - 1.6) < 0.65 {
                openRoomDoors.insert(index)
                configureRoomDoors(in: root)
                let updated = movementObstacles(in: root)
                if updated.contains(where: { $0.contains(x: from.x, z: from.z, radius: 0.14) }) {
                    openRoomDoors.remove(index)
                    configureRoomDoors(in: root)
                } else {
                    obstacles = updated
                }
                return
            }
        }
    }

    private func stairHeight(at point: SCNVector3) -> CGFloat {
        guard let context = residentContext, context.floor >= 0,
              let snapshot = interactionSnapshot else { return 0 }
        let floors: Int
        if context.isHouse || context.isSchool {
            floors = BuildingInteriorBuilder(snapshot: snapshot, id: context.buildingID,
                                             isSchool: context.isSchool, floor: context.floor,
                                             style: .lowPoly).floorCount
        } else if snapshot.buildings.contains(where: {
            $0.id == context.buildingID && $0.type == .restaurant
        }) {
            floors = WorkplaceInteriorBuilder(snapshot: snapshot, id: context.buildingID,
                                              barn: context.barn, style: .lowPoly,
                                              floorIndex: context.floor).floorCount
        } else {
            return 0
        }
        let progress = min(1, max(0, (point.x - 4.45) / 0.9))
        if abs(point.z - WalkHouseStairs.upZ) < 0.32, context.floor + 1 < floors { return 0.6 * progress }
        if abs(point.z - WalkHouseStairs.downZ) < 0.32, context.floor > 0 { return -0.4 * progress }
        return 0
    }

    private func addExteriorPortalTargets(to root: SCNNode, isHouse: Bool, isSchool: Bool,
                                          floor: Int, barn: Bool, type: BuildingType?) {
        let targets: [(String, Float, Float, CGFloat, CGFloat)]
        if isHouse || isSchool {
            if floor == -1 {
                targets = [("floor:0", 0, -3.5, 1, 2)]
            } else if floor == 0 {
                targets = [("exit", 0, 3.5, 1, 2), ("floor:-1", 2.5, 3.5, 1, 2)]
            } else {
                targets = []
            }
        } else if type == .farmAnimals {
            targets = barn
                ? [("exit", 0, 3.5, 1, 2), ("barn:outside", 3.5, 3.5, 1, 2)]
                : [("exit", 0, 3.0, 1, 1.8), ("barn:inside", 3.5, -2.7, 0.8, 1.5)]
        } else if type == .farmPlants {
            targets = [("exit", -5, -2.3, 0.6, 1), ("exit", 0, 3.0, 1, 1.8)]
        } else if type == .restaurant && floor > 0 {
            targets = []
        } else {
            targets = [("exit", 0, 3.5, 1, 2)]
        }
        for (name, x, z, width, height) in targets {
            WalkInteriorPortalAccess.addClickTarget(to: root, name: "select:\(name)",
                position: SCNVector3(x, Float(height / 2), z), width: width, height: height)
        }
    }

    private func orientStairsForWalking(in root: SCNNode) {
        for group in root.childNodes where group.name?.hasPrefix("select:floor:") == true {
            guard group.childNodes.contains(where: { $0.name == "stairWell" }) else { continue }
            guard let target = Int((group.name ?? "").dropFirst("select:floor:".count)),
                  let floor = residentContext?.floor else { continue }
            let z = target > floor ? WalkHouseStairs.upZ : WalkHouseStairs.downZ
            InteriorStaircase.orientForWalk(group, in: root, z: z, descending: target < floor)
        }
    }

    private func orientDoorSignsForWalking(in root: SCNNode) {
        for portal in root.childNodes where portal.name?.hasPrefix("select:") == true && portal.position.z > 3 {
            guard let sign = portal.childNode(withName: "doorSign", recursively: false) else { continue }
            sign.position.z = -0.2
            sign.eulerAngles.y = .pi
        }
    }

    private func addGardenView(to root: SCNNode, snapshot: WorldSnapshot, buildingID: ID,
                               style: VisualStyle, language: Preferences.Language) {
        let garden = BuildingInteriorBuilder(snapshot: snapshot, id: buildingID, isSchool: false,
                                              floor: -1, style: style).build(language: language)
        let view = SCNNode()
        view.name = "gardenView"
        view.position = SCNVector3(2.5, 0, 8)
        for node in garden.rootNode.childNodes {
            let name = node.name ?? ""
            guard name != "exteriorFacade", name != "exteriorWindow",
                  name != "select:floor:0", name != "mapCamera",
                  node.geometry != nil || name.hasPrefix("walkYard:") || name.hasPrefix("occupant:") else { continue }
            node.removeFromParentNode()
            view.addChildNode(node)
        }
        root.addChildNode(view)
    }

    private func movementObstacles(in root: SCNNode) -> [WalkInteriorBounds] {
        var result: [WalkInteriorBounds] = []
        func visit(_ node: SCNNode) {
            if node.isHidden || node.name == "gardenView" || node.name == WalkGardenBackdrop.nodeName ||
                (node.name == "doorSign" && node.parent === root) ||
                node.name == WalkWindowVillage.nodeName ||
                node.name == WalkAvatar.nodeName ||
                node.name?.hasPrefix("scavengerSearchItem:") == true ||
                WalkFoliage.isPassThrough(node) { return }
            if node.name == "fieldPlant",
               let context = residentContext,
               interactionSnapshot?.buildings.first(where: { $0.id == context.buildingID })?.type == .farmPlants {
                return
            }
            if node.name == "barnDoorLintel",
               let context = residentContext, !context.barn,
               currentInteriorType() == .farmAnimals {
                return
            }
            // The treads are a walkable flight; its posts and rails stay solid.
            if WalkInteriorBounds.isWalkableStairNode(node) || node.renderingOrder == -1 { return }
            if let geometry = node.geometry, !(geometry is SCNText),
               node.name?.hasPrefix("select:") != true, node.name != "mapCamera" {
                let bounds = geometry.boundingBox
                let corners = [bounds.min.x, bounds.max.x].flatMap { x in
                    [bounds.min.y, bounds.max.y].flatMap { y in
                        [bounds.min.z, bounds.max.z].map { z in
                            node.convertPosition(SCNVector3(x, y, z), to: root)
                        }
                    }
                }
                if let minX = corners.map(\.x).min(), let maxX = corners.map(\.x).max(),
                   let minY = corners.map(\.y).min(), let maxY = corners.map(\.y).max(),
                   let minZ = corners.map(\.z).min(), let maxZ = corners.map(\.z).max(),
                   maxY > 0.4, minY < 1.75, !(maxX - minX > 8 && maxZ - minZ > 6) {
                    result.append(WalkInteriorBounds(minX: minX, maxX: maxX, minZ: minZ, maxZ: maxZ, node: node))
                }
            }
            for child in node.childNodes { visit(child) }
        }
        visit(root)
        return result
    }

    private func updateCraftingPresentation() {
        guard let snapshot = interactionSnapshot, let context = residentContext,
              let camera = pointOfView, let root = scene?.rootNode else {
            craftingPresentation.remove()
            return
        }
        craftingPresentation.update(snapshot: snapshot, buildingID: context.buildingID,
                                    available: craftingPresentationAvailable,
                                    camera: camera, root: root, appearance: visitorAppearance)
    }

    func finishCraftingPresentation() {
        craftingPresentation.remove()
    }

    private func look(_ rotation: (yaw: CGFloat, pitch: CGFloat)) {
        yaw -= rotation.yaw
        let limit = CGFloat.pi / 2 - 0.05
        pitch = min(limit, max(-limit, pitch + rotation.pitch))
        applyCamera()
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
        if inputEnabled, event.keyCode == 49, seat != nil {
            if !event.isARepeat {
                standUp()
                if obstacles.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }),
                   let open = nearestOpenPosition(to: position) { position = open }
                applyCamera()
            }
            return
        }
        guard inputEnabled, interaction.target == nil, schoolBellRun == nil, !livestockInteraction.isActive, seat == nil,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .isDisjoint(with: [.command, .control, .option]) else {
            super.keyDown(with: event)
            return
        }
        if WalkModeState.Direction.key(event.keyCode) != nil {
            heldKeys.down(event.keyCode) { [weak self] direction, elapsed in
                self?.step(direction, elapsedSeconds: elapsed)
            }
        }
        else { super.keyDown(with: event) }
    }

    override func keyUp(with event: NSEvent) {
        if WalkModeState.Direction.key(event.keyCode) != nil { heldKeys.up(event.keyCode) }
        else { super.keyUp(with: event) }
    }

    override func resignFirstResponder() -> Bool {
        heldKeys.stop()
        return super.resignFirstResponder()
    }

    override func mouseDown(with event: NSEvent) {
        guard inputEnabled, interaction.target == nil, schoolBellRun == nil, !livestockInteraction.isActive else { return }
        lookDrag.begin(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        guard inputEnabled, interaction.target == nil, schoolBellRun == nil, !livestockInteraction.isActive, seat == nil else { return }
        look(lookDrag.move(to: convert(event.locationInWindow, from: nil)))
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard inputEnabled, interaction.target == nil, schoolBellRun == nil, !livestockInteraction.isActive else { lookDrag.cancel(); return }
        let result = lookDrag.end(at: point)
        look(result.rotation)
        guard result.isClick, let root = scene?.rootNode else { return }
        if seat != nil {
            standUp()
            if obstacles.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }),
               let open = nearestOpenPosition(to: position) {
                position = open
            }
            applyCamera()
            return
        }
        craftingPresentation.setHidden(true)
        let garden = root.childNode(withName: "gardenView", recursively: false)
        let gardenWasHidden = garden?.isHidden
        let village = root.childNode(withName: WalkWindowVillage.nodeName, recursively: false)
        let villageWasHidden = village?.isHidden
        let backdrop = root.childNode(withName: WalkGardenBackdrop.nodeName, recursively: false)
        let backdropWasHidden = backdrop?.isHidden
        garden?.isHidden = true
        village?.isHidden = true
        backdrop?.isHidden = true
        let hit = interiorCamera.withoutAvatar {
            hitTest(point, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first
        }
        if let gardenWasHidden { garden?.isHidden = gardenWasHidden }
        if let villageWasHidden { village?.isHidden = villageWasHidden }
        if let backdropWasHidden { backdrop?.isHidden = backdropWasHidden }
        craftingPresentation.setHidden(false)
        guard let hit else { return }
        dispatchClick(hit, root: root)
    }

    func playHouseStorageReaction(mood: MoodView, residentCount: Int, storageIsFood: Bool) {
        guard let root = scene?.rootNode, residentCount > 0 else { return }
        let anchorName = storageIsFood ? "houseFridgeHinge" : "houseChestHinge"
        let anchor = root.childNode(withName: anchorName, recursively: true)
            ?? root.childNode(withName: "houseFridge", recursively: true)
            ?? root.childNode(withName: "houseChest", recursively: true)
            ?? root.childNode(withName: "houseFridgeHinge", recursively: true)
            ?? root.childNode(withName: "houseChestHinge", recursively: true)
        guard let anchor else { return }
        WalkHouseStorageReaction.play(root: root, anchor: anchor, residentCount: residentCount, mood: mood)
    }

    func performMeadowHorseAction(_ action: (id: ID, action: MeadowHorseAction)) {
        guard action.action == .pet || action.action == .brush,
              let root = scene?.rootNode, let camera = pointOfView,
              let horse = root.childNode(withName: "walkMeadowHorse:\(action.id)", recursively: true) else { return }
        livestockInteraction.begin(horse: horse, camera: camera,
                                   arm: interiorCamera.armForInteraction(), appearance: visitorAppearance,
                                   brushing: action.action == .brush) { [weak self] in
            self?.applyCamera()
        }
    }

    func dispatchClick(_ hit: SCNHitTestResult, root: SCNNode) {
        guard inputEnabled, interaction.target == nil, schoolBellRun == nil,
              !livestockInteraction.isActive, root === scene?.rootNode else { return }
        var storageNode: SCNNode? = hit.node
        while let node = storageNode, node !== root, node.name != "houseFridge" {
            storageNode = node.parent
        }
        if let context = residentContext, context.isHouse, context.floor == 0,
           storageNode?.name == "houseFridge" {
            heldKeys.stop()
            select?("houseStorage:fridge")
            return
        }
        if selectResident(for: hit, root: root) { return }
        if let context = residentContext,
           interactionSnapshot?.meadows.contains(where: { $0.id == context.buildingID }) == true {
            var candidate: SCNNode? = hit.node
            while let node = candidate, node !== root {
                if let name = node.name, name.hasPrefix("walkMeadowHorse:"),
                   let id = ID(name.dropFirst("walkMeadowHorse:".count)) {
                    let point = root.convertPosition(hit.worldCoordinates, from: nil)
                    guard hypot(point.x - position.x, point.z - position.z) <= 2.4 else { return }
                    heldKeys.stop()
                    select?("meadowHorse:\(id)")
                    return
                }
                candidate = node.parent
            }
        }
        if let snapshot = interactionSnapshot, let context = residentContext,
           let farm = snapshot.buildings.first(where: { $0.id == context.buildingID && $0.type == .farmAnimals }),
           let type = farm.farmType, let camera = pointOfView {
            var candidate: SCNNode? = hit.node
            let prefix = "farmAnimal:\(type.rawValue):"
            while let node = candidate, node !== root, node.name?.hasPrefix(prefix) != true {
                candidate = node.parent
            }

            if let animal = candidate, animal !== root,
               let name = animal.name, let index = Int(name.dropFirst(prefix.count)) {
                let point = root.convertPosition(hit.worldCoordinates, from: nil)
                guard hypot(point.x - position.x, point.z - position.z) <= 2.4 else { return }
                heldKeys.stop()
                livestockInteraction.begin(horse: animal, camera: camera,
                                           arm: interiorCamera.armForInteraction(),
                                           appearance: visitorAppearance, farmType: type) { [weak self] in
                    guard let self else { return }
                    self.applyCamera()
                    guard self.inputEnabled, self.scene?.rootNode === root, animal.parent != nil,
                          self.residentContext?.buildingID == context.buildingID,
                          self.interactionSnapshot?.buildings.contains(where: {
                              $0.id == context.buildingID && $0.type == .farmAnimals && $0.farmType == type
                          }) == true else { return }
                    self.onFarmAnimal?(context.buildingID, type, index)
                }
                switch type {
                case .pigs: audio?.play(.pig)
                case .sheep: audio?.play(.sheep)
                case .chickens: audio?.play(.chicken)
                case .cows, .goats, .grain, .potatoes, .corn: break
                }
                return
            }
        }
        if let snapshot = interactionSnapshot, let context = residentContext,
           WalkWorkbench.target(for: hit, root: root, visitorPosition: position,
                                snapshot: snapshot, buildingID: context.buildingID,
                                isHouse: context.isHouse, isSchool: context.isSchool) {
            heldKeys.stop()
            select?("workbench")
            return
        }
        if let snapshot = interactionSnapshot,
           let context = residentContext,
           let schoolID = WalkSchoolBell.target(for: hit, root: root,
                visitorPosition: position, snapshot: snapshot, walking: true,
                inputEnabled: inputEnabled,
                context: .interior(buildingID: context.buildingID, floor: context.floor)),
           let makeSession = beginSchoolBell,
           let session = makeSession(schoolID, .interior(buildingID: context.buildingID, floor: context.floor)) {
            guard let bell = root.childNode(withName: "schoolBell", recursively: true),
                  let run = WalkSchoolBellRun.start(schoolID: schoolID,
                        context: .interior(buildingID: context.buildingID, floor: context.floor),
                        root: root, bell: bell, session: session,
                        now: ProcessInfo.processInfo.systemUptime) else {
                session.release()
                return
            }
            startSchoolBell(run)
            return
        }
        if let yardBuildingID, let snapshot = interactionSnapshot,
           let target = Self.yardTarget(for: hit, snapshot: snapshot, root: root,
                                        visitorPosition: position, buildingID: yardBuildingID),
           let (pausedSnapshot, release) = beginInteraction?() {
            heldKeys.stop()
            if interaction.begin(target, snapshot: pausedSnapshot, root: root,
                                 now: ProcessInfo.processInfo.systemUptime,
                                 allowsRunningClock: multiplayerSessionActive,
                                 hitWorldPosition: hit.worldCoordinates) {
                if case .animal(_, let kind) = target { audio?.playAnimalClick(kind) }
                interactionSnapshot = pausedSnapshot
                releaseInteraction = release
                applyCamera()
                interactionTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                    Task { @MainActor in self?.updateInteraction() }
                }
            } else {
                release()
            }
            return
        }
        let hitPosition = root.convertPosition(hit.worldCoordinates, from: nil)
        let distance = hypot(hitPosition.x - position.x, hitPosition.z - position.z)
        if let (target, facing) = WalkSeating.select(hit: hit, root: root, visitor: position,
                                                      yaw: yaw, pitch: pitch, obstacles: obstacles) {
            heldKeys.stop()
            jumpAnimator.update(version: currentJumpVersion, inputEnabled: false, canJump: false) {}
            select?("workbench:leave")
            seat = target
            yaw = facing
            pitch = 0
            applyCamera()
            return
        }
        var node: SCNNode? = hit.node
        while let current = node, current !== root {
            if let name = current.name {
                if name.hasPrefix("scavengerSearchItem:") {
                    guard WalkGathering.inReach(hit, root: root, visitor: position) else { return }
                    heldKeys.stop()
                    select?(name)
                    return
                }
                if (name.hasPrefix("walkRoomDoor:") || name.hasPrefix("walkRoomHandle:")),
                   let index = Int(name.split(separator: ":").last ?? ""), distance <= 1.6 {
                    if openRoomDoors.contains(index) { openRoomDoors.remove(index) }
                    else { openRoomDoors.insert(index) }
                    configureRoomDoors(in: root)
                    let updated = movementObstacles(in: root)
                    // Never close a door through the visitor.
                    if updated.contains(where: { $0.contains(x: position.x, z: position.z, radius: 0.14) }) {
                        if openRoomDoors.contains(index) { openRoomDoors.remove(index) }
                        else { openRoomDoors.insert(index) }
                        configureRoomDoors(in: root)
                    }
                    obstacles = movementObstacles(in: root)
                    return
                }
                if name.hasPrefix("select:") {
                    let hitPosition = root.convertPosition(hit.worldCoordinates, from: nil)
                    let stair = current.childNodes.contains { $0.name == "stairWell" } ||
                        (current.parent?.childNodes.contains { $0.name == "stairWell" } == true)
                    let target = String(name.dropFirst("select:".count))
                    let isBarnEntry: Bool
                    if target == "barn:inside", let context = residentContext, !context.barn {
                        isBarnEntry = interactionSnapshot?.buildings.contains {
                            $0.id == context.buildingID && $0.type == .farmAnimals
                        } == true || interactionSnapshot?.meadows.contains {
                            $0.id == context.buildingID
                        } == true
                    } else {
                        isBarnEntry = false
                    }
                    guard isBarnEntry || (stair
                        ? WalkHouseStairs.permits(visitor: position, hit: hitPosition)
                        : WalkInteriorPortalAccess.permits(visitor: position, hit: hitPosition)) else { return }
                    heldKeys.stop()
                    select?(target)
                    return
                }
            }
            node = current.parent
        }
    }

    /// Called with the foremost surface only, so furniture and walls still occlude residents.
    @discardableResult
    func selectResident(for hit: SCNHitTestResult, root: SCNNode) -> Bool {
        guard root === scene?.rootNode, let snapshot = interactionSnapshot, let context = residentContext,
              let id = WalkInteriorResident.target(for: hit, snapshot: snapshot, root: root,
                  visitorPosition: position, buildingID: context.buildingID, isHouse: context.isHouse,
                  isSchool: context.isSchool, floor: context.floor, barn: context.barn) else { return false }
        heldKeys.stop()
        select?("occupant:\(id)")
        return true
    }

    static func yardTarget(for hit: SCNHitTestResult, snapshot: WorldSnapshot, root: SCNNode,
                           visitorPosition: SCNVector3, buildingID: ID) -> WalkInteraction.Target? {
        if let target = WalkInteraction.target(for: hit, snapshot: snapshot, root: root,
                                               visitorPosition: visitorPosition, yardBuildingID: buildingID) {
            return target
        }
        // The seesaw's support is a separate mesh, not a child of its animated
        // plank. Clicking that visible part should operate the same seesaw.
        guard !snapshot.isGameOver, snapshot.school?.buildingID == buildingID,
              snapshot.buildings.contains(where: { $0.id == buildingID && $0.type == .school }),
              root.childNode(withName: "walkYard:seesaw:\(buildingID)", recursively: false) != nil else { return nil }
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        guard hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= 1.6 else { return nil }
        var node: SCNNode? = hit.node
        var support: SCNNode?
        while let current = node, current !== root {
            if current.name == "seesawBase" { support = current }
            node = current.parent
        }
        return node === root && support?.parent === root ? .yardSeesaw(buildingID) : nil
    }

    private func standUp() {
        guard let seat else { return }
        yaw = seat.previousYaw
        pitch = seat.previousPitch
        self.seat = nil
    }

    /// Convert the shared cutaway into enclosed rooms only for first person.
    private func prepareRooms(in root: SCNNode, isHouse: Bool, floor: Int, style: VisualStyle) {
        let nodes = root.childNodes
        for node in nodes {
            let name = node.name ?? ""
            if name == "glassPartition" || name == "classroomDivider" || name == "glassFrontWall",
               let box = node.geometry as? SCNBox {
                let bottom = node.position.y - box.height / 2
                let height = 4 - bottom
                box.height = height
                node.position.y = bottom + height / 2
                box.firstMaterial?.transparency = 1
                for outline in node.childNodes where outline.renderingOrder == -1 {
                    if let outlineBox = outline.geometry as? SCNBox { outlineBox.height = height }
                }
            }
            if name.hasPrefix("classroomSign:"),
               let index = Int(name.split(separator: ":").last ?? ""), (0...2).contains(index),
               let door = nodes.first(where: {
                   $0.name == "glassRoomDoor" &&
                       abs($0.position.x - BuildingInteriorBuilder.roomDoorCenter(index)) < 0.1
               }) {
                // Reuse the already-localized room/occupant title. A plaque on
                // each side stays readable whether entering or leaving.
                for inside in [false, true] {
                    let plaque = node.clone()
                    plaque.name = "walkDoorLabel:\(index)"
                    plaque.position = SCNVector3(0, 0.6, inside ? -0.07 : 0.07)
                    plaque.scale = SCNVector3(0.21, 0.62, 1)
                    if inside { plaque.eulerAngles.y = .pi }
                    door.addChildNode(plaque)
                }
                node.removeFromParentNode()
            }
        }
        guard isHouse, floor == 0 || floor == 1 else { return }
        addRoomTiles(to: root, roomCenter: floor == 0 ? -4 : 4, style: style)
    }

    private func addRoomTiles(to root: SCNNode, roomCenter: CGFloat, style: VisualStyle) {
        let image = NSImage(size: NSSize(width: 64, height: 64))
        image.lockFocus()
        Palette.color(style == .realistic ? "#d5d9d4" : "#edf4ef").setFill()
        NSRect(x: 0, y: 0, width: 64, height: 64).fill()
        Palette.color("#aebfba").setStroke()
        let grid = NSBezierPath()
        grid.lineWidth = 2
        for coordinate: CGFloat in [0, 32, 64] {
            grid.move(to: NSPoint(x: coordinate, y: 0)); grid.line(to: NSPoint(x: coordinate, y: 64))
            grid.move(to: NSPoint(x: 0, y: coordinate)); grid.line(to: NSPoint(x: 64, y: coordinate))
        }
        grid.stroke()
        image.unlockFocus()

        func tile(_ width: CGFloat, _ height: CGFloat, position: SCNVector3, rotation: SCNVector3) {
            let plane = SCNPlane(width: width, height: height)
            let material = SCNMaterial()
            material.diffuse.contents = image
            material.diffuse.wrapS = .repeat
            material.diffuse.wrapT = .repeat
            material.diffuse.contentsTransform = SCNMatrix4MakeScale(width / 0.8, height / 0.8, 1)
            material.isDoubleSided = true
            plane.materials = [material]
            let node = SCNNode(geometry: plane)
            node.name = "walkRoomTiles"
            node.position = position
            node.eulerAngles = rotation
            root.addChildNode(node)
        }
        tile(3.88, 5.48, position: SCNVector3(roomCenter, 0.012, -1.2),
             rotation: SCNVector3(-CGFloat.pi / 2, 0, 0))
        for x in [roomCenter - 1.88, roomCenter + 1.88] {
            tile(5.48, 4, position: SCNVector3(x, 2, -1.2), rotation: SCNVector3(0, CGFloat.pi / 2, 0))
        }
        // Follow existing wall segments, preserving both the window and door openings.
        for wall in root.childNodes {
            guard let box = wall.geometry as? SCNBox else { continue }
            if wall.name == "backWall" {
                let left = max(roomCenter - 1.94, wall.position.x - box.width / 2)
                let right = min(roomCenter + 1.94, wall.position.x + box.width / 2)
                if right > left {
                    tile(right - left, box.height, position: SCNVector3((left + right) / 2, wall.position.y, -3.88),
                         rotation: SCNVector3Zero)
                }
            } else if wall.name == "glassFrontWall", abs(wall.position.x - roomCenter) < 2 {
                tile(box.width, box.height, position: SCNVector3(wall.position.x, wall.position.y, 1.54),
                     rotation: SCNVector3Zero)
            }
        }
    }

    private func configureRoomDoors(in root: SCNNode) {
        for node in root.childNodes {
            let name = node.name ?? ""
            if name == "glassRoomDoor" || name.hasPrefix("walkRoomDoor:") {
                let index = name.hasPrefix("walkRoomDoor:")
                    ? (Int(name.split(separator: ":").last ?? "") ?? -1)
                    : (0...2).min(by: { abs(node.position.x - BuildingInteriorBuilder.roomDoorCenter($0)) < abs(node.position.x - BuildingInteriorBuilder.roomDoorCenter($1)) }) ?? -1
                guard (0...2).contains(index) else { continue }
                node.name = "walkRoomDoor:\(index)"
                let hingeX = BuildingInteriorBuilder.roomDoorCenter(index) - 0.45
                let opened = openRoomDoors.contains(index)
                let angle = opened ? roomDoorOpenAngle : 0
                node.position.x = hingeX + 0.45 * cos(angle)
                node.position.z = 1.6 - 0.45 * sin(angle)
                node.eulerAngles.y = angle
                node.geometry?.firstMaterial?.transparency = 1
            } else if name == "glassRoomDoorHandle" || name.hasPrefix("walkRoomHandle:") {
                let index = name.hasPrefix("walkRoomHandle:")
                    ? (Int(name.split(separator: ":").last ?? "") ?? -1)
                    : (0...2).min(by: { abs(node.position.x - BuildingInteriorBuilder.roomDoorCenter($0) - 0.3) < abs(node.position.x - BuildingInteriorBuilder.roomDoorCenter($1) - 0.3) }) ?? -1
                guard (0...2).contains(index) else { continue }
                node.name = "walkRoomHandle:\(index)"
                let opened = openRoomDoors.contains(index)
                let hingeX = BuildingInteriorBuilder.roomDoorCenter(index) - 0.45
                let angle = opened ? roomDoorOpenAngle : 0
                node.position.x = hingeX + 0.75 * cos(angle)
                node.position.z = 1.6 - 0.75 * sin(angle) + 0.08
                node.eulerAngles.y = angle
            }
        }
    }

    private func updateInteraction() {
        guard let snapshot = interactionSnapshot, let root = scene?.rootNode, let camera = pointOfView else {
            finishInteraction()
            return
        }
        switch interaction.update(snapshot: snapshot, root: root, camera: camera,
                                  appearance: visitorAppearance, now: ProcessInfo.processInfo.systemUptime,
                                  allowsRunningClock: multiplayerSessionActive, visitorPosition: position) {
        case .running: break
        case .finished, .cancelled: finishInteraction()
        }
    }

    func finishInteraction() {
        guard interactionTimer != nil || interaction.target != nil else { return }
        interactionTimer?.invalidate()
        interactionTimer = nil
        interaction.cancel()
        let release = releaseInteraction
        releaseInteraction = nil
        release?()
        applyCamera()
    }

    private func startSchoolBell(_ run: WalkSchoolBellRun) {
        guard schoolBellRun == nil, schoolBellTimer == nil else {
            run.cancel()
            return
        }
        schoolBellRun = run
        schoolBellPlaybackID = audio?.play(.schoolBell)
        heldKeys.stop()
        lookDrag.cancel()
        applyCamera()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let run = self.schoolBellRun else { return }
                if run.update(now: ProcessInfo.processInfo.systemUptime) {
                    self.finishSchoolBell(cancel: false)
                }
            }
        }
        schoolBellTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    func finishSchoolBell(cancel: Bool = true) {
        schoolBellTimer?.invalidate()
        schoolBellTimer = nil
        // A finished update can also mean the session was invalidated.
        audio?.stop(schoolBellPlaybackID)
        schoolBellPlaybackID = nil
        let run = schoolBellRun
        schoolBellRun = nil
        if cancel { run?.cancel() }
        applyCamera()
    }

    func cleanupTransientInput() {
        lanPresence.stop()
        inputEnabled = false
        livestockInteraction.stop()
        heldKeys.stop()
        lookDrag.cancel()
        jumpAnimator.update(version: 0, inputEnabled: false, canJump: false) {}
        finishInteraction()
        finishSchoolBell()
        finishCraftingPresentation()
    }
}

enum WalkWorkbench {
    static func target(for hit: SCNHitTestResult, root: SCNNode, visitorPosition: SCNVector3,
                       snapshot: WorldSnapshot, buildingID: ID, isHouse: Bool, isSchool: Bool) -> Bool {
        target(node: hit.node, point: root.convertPosition(hit.worldCoordinates, from: nil),
               root: root, visitorPosition: visitorPosition, snapshot: snapshot,
               buildingID: buildingID, isHouse: isHouse, isSchool: isSchool)
    }

    static func target(node: SCNNode, point: SCNVector3, root: SCNNode,
                       visitorPosition: SCNVector3, snapshot: WorldSnapshot,
                       buildingID: ID, isHouse: Bool, isSchool: Bool) -> Bool {
        guard !isHouse, !isSchool, !snapshot.isGameOver,
              let building = snapshot.buildings.first(where: { $0.id == buildingID }),
              [.woodWorker, .forge, .stoneMasonry].contains(building.type),
              hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= 1.6 else { return false }
        var current: SCNNode? = node
        while let candidate = current, candidate !== root {
            if candidate.parent === root,
               let name = candidate.name,
               ["workbench", "benchLeg", "benchBrace"].contains(name) { return true }
            current = candidate.parent
        }
        return false
    }
}

private final class WalkInteriorSceneLifetime {
    var isCurrent = true
}

/// Scene coordinates describe the displayed illustration, not a simulated room.
struct WalkInteriorSceneContext {
    let buildingID: ID
    let isHouse: Bool
    let isSchool: Bool
    let floor: Int
    let barn: Bool

    func contains(_ id: ID, in snapshot: WorldSnapshot) -> Bool {
        WalkInteriorResident.isPresent(id, snapshot: snapshot, buildingID: buildingID,
                                       isHouse: isHouse, isSchool: isSchool, floor: floor, barn: barn)
    }
}

/// Resolves only an actual visible mesh, and checks its location against the latest snapshot.
enum WalkInteriorResident {
    static func isPresent(_ id: ID, snapshot: WorldSnapshot, buildingID: ID,
                          isHouse: Bool, isSchool: Bool, floor: Int, barn: Bool) -> Bool {
        guard !snapshot.isGameOver,
              let person = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else { return false }
        if isHouse || isSchool {
            guard isHouse ? snapshot.houses.contains(where: { $0.id == buildingID }) :
                snapshot.buildings.contains(where: { $0.id == buildingID && $0.type == .school }) else { return false }
            let builder = BuildingInteriorBuilder(snapshot: snapshot, id: buildingID,
                                                  isSchool: isSchool, floor: floor, style: .lowPoly)
            return builder.displayFloor(for: person) == floor
        }
        guard let building = snapshot.buildings.first(where: { $0.id == buildingID }) else { return false }
        let outside = building.type == .farmPlants || (building.type == .farmAnimals && !barn)
        if outside {
            return person.workplaceID == buildingID && person.activity == .farming &&
                person.position == building.position && person.route.isEmpty
        }
        return person.position == nil && person.insideBuildingID == buildingID
    }

    static func target(for hit: SCNHitTestResult, snapshot: WorldSnapshot, root: SCNNode,
                       visitorPosition: SCNVector3, buildingID: ID, isHouse: Bool,
                       isSchool: Bool, floor: Int, barn: Bool) -> ID? {
        let point = root.convertPosition(hit.worldCoordinates, from: nil)
        guard hypot(point.x - visitorPosition.x, point.z - visitorPosition.z) <= 1.6 else { return nil }
        var node: SCNNode? = hit.node
        var id: ID?
        while let current = node, current !== root {
            if let name = current.name {
                let parts = name.split(separator: ":")
                if parts.count >= 2, parts[0] == "occupant", let candidate = ID(parts[1]) {
                    id = candidate
                }
            }
            node = current.parent
        }
        guard node === root, let id,
              isPresent(id, snapshot: snapshot, buildingID: buildingID, isHouse: isHouse,
                        isSchool: isSchool, floor: floor, barn: barn) else { return nil }
        return id
    }
}

/// The pasture builder has a barn entrance but no exit back to the map.
/// Add a walk-only gate in its front fence without changing the popup scene.
enum WalkPastureExit {
    static func add(to scene: SCNScene, style: VisualStyle, weather: Weather) {
        let root = scene.rootNode
        for rail in root.childNodes where rail.name == "pastureFenceRail" &&
            abs(rail.position.z - 3.3) < 0.01 {
            guard let box = rail.geometry as? SCNBox, box.width > 10 else { continue }
            for x: CGFloat in [-3.1, 3.1] {
                let segment = rail.clone()
                segment.geometry = box.copy() as? SCNGeometry
                (segment.geometry as? SCNBox)?.width = 4.8
                segment.position.x = x
                // Cartoon outlines were created for the original full-width rail.
                for child in segment.childNodes where child.renderingOrder == -1 {
                    (child.geometry as? SCNBox)?.width = 4.8
                }
                root.addChildNode(segment)
            }
            rail.removeFromParentNode()
        }

        let gateScene = SCNScene()
        let gate = SCNNode()
        gate.name = "select:exit"
        gate.position = SCNVector3(0, 0, 3.3)
        gateScene.rootNode.addChildNode(gate)
        func box(_ width: CGFloat, _ height: CGFloat, _ length: CGFloat,
                 _ x: Float, _ y: Float, color: String) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: length, chamferRadius: 0.02))
            node.position = SCNVector3(x, y, 0)
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
            gate.addChildNode(node)
        }
        for x: Float in [-0.6, 0.6] { box(0.13, 1.5, 0.13, x, 0.75, color: "#80583d") }
        for y: Float in [0.42, 0.86] { box(1.2, 0.12, 0.12, 0, y, color: "#b38c5d") }
        for x: Float in [-0.4, -0.2, 0, 0.2, 0.4] { box(0.08, 0.8, 0.1, x, 0.64, color: "#c5a17a") }
        DoorSign.add(to: gate, destination: .exit, height: 1.65, z: -0.16)
        Palette.apply(style: style, weather: weather, to: gateScene)
        root.addChildNode(gate)
    }
}

/// Complete the cutaway only in the first-person scene; popup builders remain unchanged.
enum WalkInteriorShell {
    static func addCeiling(to root: SCNNode, width: CGFloat, depth: CGFloat,
                           height: CGFloat, color: String) {
        let node = SCNNode(geometry: SCNBox(width: width, height: 0.2, length: depth, chamferRadius: 0))
        node.name = "walkCeiling"
        node.position = SCNVector3(0, height + 0.1, 0)
        node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color)
        root.addChildNode(node)
    }

    static func openYardFacade(in root: SCNNode) {
        guard let facade = root.childNode(withName: "exteriorFacade", recursively: false),
              let geometry = facade.geometry as? SCNBox else { return }
        let halfWidth = geometry.width / 2
        var openings: [(left: CGFloat, right: CGFloat, bottom: CGFloat, top: CGFloat)] =
            [(-0.6, 0.6, 0, 2.05)]
        for window in root.childNodes where window.name == "exteriorWindow" {
            guard let box = window.geometry as? SCNBox else { continue }
            openings.append((window.position.x - box.width / 2, window.position.x + box.width / 2,
                             window.position.y - box.height / 2, window.position.y + box.height / 2))
        }
        openings.sort { $0.left < $1.left }
        var segments: [(CGFloat, CGFloat, CGFloat, CGFloat)] = []
        var left = -halfWidth
        for opening in openings {
            if opening.left > left {
                segments.append(((left + opening.left) / 2, 2, opening.left - left, 4))
            }
            let width = opening.right - opening.left
            if opening.bottom > 0 {
                segments.append(((opening.left + opening.right) / 2, opening.bottom / 2, width, opening.bottom))
            }
            if opening.top < 4 {
                segments.append(((opening.left + opening.right) / 2, (4 + opening.top) / 2, width, 4 - opening.top))
            }
            left = max(left, opening.right)
        }
        if left < halfWidth {
            segments.append(((left + halfWidth) / 2, 2, halfWidth - left, 4))
        }
        for (x, y, width, height) in segments {
            let segment = facade.clone()
            segment.geometry = geometry.copy() as? SCNGeometry
            (segment.geometry as? SCNBox)?.width = width
            (segment.geometry as? SCNBox)?.height = height
            segment.position.x = x
            segment.position.y = y
            for outline in segment.childNodes where outline.renderingOrder == -1 {
                outline.geometry = outline.geometry?.copy() as? SCNGeometry
                (outline.geometry as? SCNBox)?.width = width
                (outline.geometry as? SCNBox)?.height = height
            }
            root.addChildNode(segment)
        }
        facade.removeFromParentNode()
    }

    static func add(to scene: SCNScene, style: VisualStyle, wallColor: String, dark: Bool,
                    finish: WorkplaceInteriorBuilder.WallFinish? = nil,
                    doorwayCenters: [Float] = [0]) {
        let shell = SCNScene()
        func wallSpans(left: Float, right: Float, openings: [Float]) -> [(Float, CGFloat)] {
            var spans: [(Float, Float)] = [(left, right)]
            for center in openings {
                let openingLeft = center - 0.6
                let openingRight = center + 0.6
                spans = spans.flatMap { span -> [(Float, Float)] in
                    let (spanLeft, spanRight) = span
                    guard openingLeft < spanRight, openingRight > spanLeft else {
                        return [(spanLeft, spanRight)]
                    }
                    var remaining: [(Float, Float)] = []
                    if openingLeft > spanLeft { remaining.append((spanLeft, openingLeft)) }
                    if openingRight < spanRight { remaining.append((openingRight, spanRight)) }
                    return remaining
                }
            }
            return spans.compactMap { span in
                let (left, right) = span
                guard right - left > 0.05 else { return nil }
                return ((left + right) / 2, CGFloat(right - left))
            }
        }
        func box(_ name: String, _ width: CGFloat, _ height: CGFloat, _ length: CGFloat,
                 _ x: Float, _ y: Float, _ z: Float, color: String? = nil) {
            let node = SCNNode(geometry: SCNBox(width: width, height: height, length: length, chamferRadius: 0))
            node.name = name
            node.position = SCNVector3(x, y, z)
            node.geometry?.firstMaterial?.diffuse.contents = Palette.color(color ?? wallColor)
            if let finish, name == "walkRightWall" || name == "walkFrontWall" || name == "walkDoorHeader" {
                let side = name == "walkRightWall"
                WorkplaceInteriorBuilder.finishWall(node, width: side ? length : width, height: height,
                    along: side ? z : x, bottom: y - Float(height / 2), side: side,
                    finish: finish, color: wallColor, inward: -1)
            }
            shell.rootNode.addChildNode(node)
        }
        addCeiling(to: shell.rootNode, width: 12, depth: 8, height: 4, color: wallColor)
        let glass = dark ? "#273957" : "#b9e3f5"
        for z: Float in [-2, 2] {
            box("walkRightWall", 0.2, 1, 1.2, 6, 0.5, z)
            box("walkRightWall", 0.2, 2, 1.2, 6, 3, z)
            box("walkWindow", 0.08, 1, 1.2, 6, 1.5, z, color: glass)
        }
        for (z, length): (Float, CGFloat) in [(-3.3, 1.4), (0, 2.8), (3.3, 1.4)] {
            box("walkRightWall", 0.2, 4, length, 6, 2, z)
        }
        for (x, width) in wallSpans(left: -6, right: 6, openings: doorwayCenters) {
            box("walkFrontWall", width, 1, 0.2, x, 0.5, 4)
        }
        let windowCenters: [Float] = [-4, 0, 4].filter { window in
            !doorwayCenters.contains { abs($0 - window) < 1.2 }
        }
        for (x, width) in wallSpans(left: -6, right: 6, openings: doorwayCenters + windowCenters) {
            box("walkFrontWall", width, 1, 0.2, x, 1.5, 4)
        }
        for center in doorwayCenters {
            box("walkDoorHeader", 1.2, 0.25, 0.2, center, 2.175, 4)
        }
        for x in windowCenters {
            box("walkWindow", 1.2, 1, 0.08, x, 1.5, 4, color: glass)
        }
        box("walkFrontWall", 12, 2, 0.2, 0, 3, 4)
        Palette.apply(style: style, weather: .sunny, to: shell)
        for node in shell.rootNode.childNodes { scene.rootNode.addChildNode(node) }
    }
}
