import SwiftUI
import Combine
import AppKit
import SceneKit
import GameCore
import Persistence

struct OutsideClickMonitor: NSViewRepresentable {
    var onOutsideClick: () -> Void

    final class Coordinator {
        var monitor: Any?
        var onOutsideClick: () -> Void
        init(onOutsideClick: @escaping () -> Void) { self.onOutsideClick = onOutsideClick }
        deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onOutsideClick: onOutsideClick) }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak view, weak coordinator = context.coordinator] event in
            guard let view, let coordinator, let window = view.window else { return event }
            if event.window !== window || !view.bounds.contains(view.convert(event.locationInWindow, from: nil)) {
                DispatchQueue.main.async { coordinator.onOutsideClick() }
            }
            return event
        }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        context.coordinator.onOutsideClick = onOutsideClick
    }
}

private struct PopupDismissKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    var popupDismiss: (() -> Void)? {
        get { self[PopupDismissKey.self] }
        set { self[PopupDismissKey.self] = newValue }
    }
}

struct PopupCloseButton: View {
    @EnvironmentObject private var preferences: Preferences
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Color.red, in: Circle())
        }
        .buttonStyle(.plain)
        .help(preferences.text("action.close"))
        .accessibilityLabel(preferences.text("action.close"))
        .keyboardShortcut(.cancelAction)
    }
}

struct InWindowConfirmation {
    let title: String
    let message: String
    let actionTitle: String
    var destructive = false
    var cancel: () -> Void = {}
    let action: () -> Void
}

private struct ConfirmationPresenterKey: EnvironmentKey {
    static let defaultValue: ((InWindowConfirmation) -> Void)? = nil
}

extension EnvironmentValues {
    var confirmationPresenter: ((InWindowConfirmation) -> Void)? {
        get { self[ConfirmationPresenterKey.self] }
        set { self[ConfirmationPresenterKey.self] = newValue }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: EngineController?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let controller else { return .terminateNow }
        return controller.saveForQuit() ? .terminateNow : .terminateCancel
    }
}

@main
struct APerfectLittleWorldApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var controller: EngineController
    @StateObject private var preferences: Preferences
    init() {
        let prefs = Preferences()
        _preferences = StateObject(wrappedValue: prefs)
        _controller = StateObject(wrappedValue: EngineController(saveRoot: GameStoreRoot.url, preferences: prefs))
    }
    @State private var pendingNewGame = false

    var body: some Scene {
        WindowGroup("A Perfect Little World") {
            Group {
                if controller.configurationFailed, let failure = controller.localizedFailure {
                    Text(AppLocalization.format("simulation.stopped", language: preferences.language, failure))
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                        .padding()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentView(controller: controller, pendingNewGame: $pendingNewGame)
                }
            }
                .environmentObject(preferences)
                .onAppear { appDelegate.controller = controller }
                .onChange(of: pendingNewGame) { _, shown in
                    if !shown { controller.endGameConfirmation() }
                }
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(preferences.text("games.new.menu")) {
                    controller.beginGameConfirmation()
                    pendingNewGame = true
                }
                .disabled(controller.configurationFailed)
            }
        }
    }
}

private enum GameStoreRoot {
    static var url: URL {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--save-root"), arguments.indices.contains(index + 1) {
            return URL(fileURLWithPath: arguments[index + 1], isDirectory: true)
        }
        return GameStore.defaultRoot()
    }
}

@MainActor private final class WalkGatheringState: ObservableObject {
    @Published var id: UUID?
}

private struct HuntRewardPresentation {
    let questID: ID
    let kind: VisitorItemKind
    let quantity: Int
    let craftedSubtype: CraftedProductSubtype?
}

private struct WalkBusSelection {
    let stopID: ID
    let position: SCNVector3
    let generation: Int
    let remoteParticipantID: String?
}

private struct MultiplayerJoinNotice: Identifiable {
    let id = UUID()
    let villageName: String
}

private struct MultiplayerSessionLifecycle: ViewModifier {
    let controller: EngineController
    let multiplayer: LANMultiplayerService
    let remoteHotelBridge: RemoteHotelActionBridge
    let remoteMarketBridge: RemoteMarketPreviewBridge
    let remoteResidentInstructionBridge: RemoteResidentInstructionBridge
    let remoteBusBridge: RemoteVisitorBusBridge
    let remoteFairBridge: RemoteFairActionBridge
    let walk: WalkModeState
    let onVisitorActionChange: () -> Void
    @Binding var trainTravel: WalkTrainTravel?
    @Binding var visitedVillageID: String?
    @Binding var notice: String?
    @Binding var joinNotices: [MultiplayerJoinNotice]

    func body(content: Content) -> some View {
        content
            .onAppear(perform: configure)
            .onChange(of: controller.snapshot.visitorAction, initial: true) { _, _ in
                onVisitorActionChange()
            }
            .onChange(of: controller.activeGameID, initial: true) { _, gameID in
                remoteHotelBridge.clear()
                remoteMarketBridge.clear()
                remoteResidentInstructionBridge.clear()
                remoteBusBridge.clear()
                remoteFairBridge.clear()
                multiplayer.updateLocalParticipantID(gameID, generation: controller.gameGeneration)
                if gameID != nil { multiplayer.updateLocalSnapshot(controller.snapshot) }
                joinNotices.removeAll()
            }
            .onChange(of: multiplayer.sessionVillages) { previous, current in
                let connected = Set(previous.filter(\.isConnected).map(\.participantID))
                for village in current where village.isConnected &&
                    village.participantID != controller.activeGameID &&
                    !connected.contains(village.participantID) {
                    joinNotices.append(MultiplayerJoinNotice(villageName: village.name))
                }
                multiplayer.resumeVisitorTransfers()
                onVisitorActionChange()
            }
            .onChange(of: multiplayer.isClockSynchronizing) { _, synchronizing in
                if !synchronizing {
                    multiplayer.resumeVisitorTransfers()
                    onVisitorActionChange()
                }
            }
            .onChange(of: controller.persistenceError) { _, current in
                if current != nil { multiplayer.reportLocalHotelSleepFailure() }
            }
            .onChange(of: controller.hasSaveFailure) { previous, current in
                if previous && !current {
                    multiplayer.resumeVisitorTransfers()
                    onVisitorActionChange()
                }
            }
            .onChange(of: controller.visitorTransferRecoveryAvailable) { wasAvailable, available in
                if !wasAvailable && available {
                    multiplayer.resumeVisitorTransfers()
                    onVisitorActionChange()
                }
            }
            .onChange(of: controller.multiplayerTransferRevision) { _, _ in
                multiplayer.resumeVisitorTransfers()
            }
            .onChange(of: controller.isWaitingForMultiplayerHotelSleep) { wasWaiting, waiting in
                if wasWaiting && !waiting && !controller.isHotelSleeping && multiplayer.isLocalHotelSleepReady {
                    if controller.persistenceError != nil {
                        multiplayer.reportLocalHotelSleepFailure()
                    } else {
                        multiplayer.reportLocalHotelSleepReady(false)
                        notice = controller.preferences.text("hotel.action.unavailable")
                    }
                }
            }
            .onChange(of: multiplayer.hotelSleepFailure) { _, failure in
                if let failure {
                    let key = failure.reason == .saveFailed ? "hotel.sleep.saveError" : "hotel.action.unavailable"
                    notice = controller.preferences.text(key)
                }
            }
            .onChange(of: multiplayer.latestVisitorRejection) { _, rejection in
                guard let rejection else { return }
                notice = WalkCommerceText.message(.engine(rejection.rejection.error),
                                                  language: controller.preferences.language)
                if case .crafting = rejection.rejection.acquisition {
                    notice = AppLocalization.string(
                        "Ambachtelijk werk is nu niet beschikbaar.",
                        language: controller.preferences.language
                    )
                }
            }
            .onChange(of: multiplayer.latestVisitorTransferFailure) { _, failure in
                guard let failure else { return }
                let key = failure.failure == .saveFailed ? "walk.transfer.saveError" : "walk.transfer.unknown"
                notice = controller.preferences.text(key)
            }
    }

    private func configure() {
        multiplayer.updateLocalParticipantID(controller.activeGameID, generation: controller.gameGeneration)
        controller.fairResidentRidesAvailable = { [weak walk] in
            guard let walk else { return false }
            return !walk.hasActiveFairRide
        }
        multiplayer.onHostClockReading = { [weak multiplayer] in
            guard let multiplayer, multiplayer.hasPlayablePeers,
                  let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            controller.setMultiplayerSessionActive(true)
            return controller.multiplayerClockReading()
        }
        multiplayer.onClockAlignment = { [weak multiplayer] target in
            guard let multiplayer, multiplayer.hasPlayablePeers,
                  let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return .failure(.interrupted) }
            controller.setMultiplayerSessionActive(true)
            return await controller.alignMultiplayerClock(
                to: target, expectedGeneration: controller.gameGeneration)
        }
        multiplayer.onHotelActionRequest = { participantID, playerName, request in
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else {
                return LANHotelActionResponse(requestID: request.requestID, action: request.action,
                                              succeeded: false, booking: nil,
                                              failure: .destinationUnavailable)
            }
            return controller.handleRemoteHotelAction(
                request, playerID: participantID, playerName: playerName,
                connectedPlayerCount: multiplayer.connectedPlayerCount)
        }
        multiplayer.onParticipantsDisconnected = { [weak multiplayer] sessionGameID, generation, participantIDs in
            controller.returnDisconnectedVisitors(participantIDs, sessionGameID: sessionGameID,
                                                  generation: generation)
            if controller.hasSaveFailure { multiplayer?.reportLocalHotelSleepFailure() }
        }
        multiplayer.onPendingHotelBookingClaim = {
            guard multiplayer.sessionParticipantID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration,
                  controller.persistenceError == nil else { return nil }
            return controller.remoteVisitorHotelClaim
        }
        multiplayer.onHotelActionResponse = { response, destinationID in
            if multiplayer.sessionParticipantID == controller.activeGameID,
               multiplayer.sessionGameGeneration == controller.gameGeneration,
               let claim = controller.remoteVisitorHotelClaim, claim.destinationID == destinationID {
                let claimRequestID: UUID?
                switch response.action {
                case .book where response.requestID == claim.requestID:
                    claimRequestID = response.requestID
                case .bookingStatus(let requestID) where requestID == claim.requestID:
                    claimRequestID = requestID
                default:
                    claimRequestID = nil
                }
                if let claimRequestID, response.succeeded {
                    if case .failure(let failure) = controller.settleRemoteVisitorHotelClaim(
                        requestID: claimRequestID, destinationID: destinationID,
                        booking: response.booking, expectedGeneration: controller.gameGeneration
                    ) {
                        let saveFailed: Bool
                        if case .saveFailed = failure { saveFailed = true } else { saveFailed = false }
                        notice = controller.preferences.text(
                            saveFailed ? "action.error.changeSave" : "hotel.action.unavailable")
                        if let pending = remoteHotelBridge.pending,
                           pending.requestID == response.requestID,
                           pending.participantID == destinationID,
                           pending.generation == controller.gameGeneration {
                            remoteHotelBridge.fail(saveFailed ? "saveFailed" : "rejected")
                        }
                        return false
                    }
                } else if claimRequestID != nil, response.failure == .saveFailed {
                    notice = controller.preferences.text("action.error.changeSave")
                } else if claimRequestID != nil, case .bookingStatus = response.action {
                    let key = response.failure == .saveFailed ? "action.error.changeSave" : "hotel.action.unavailable"
                    notice = controller.preferences.text(key)
                }
                if claimRequestID != nil, !response.succeeded, case .book = response.action {
                    multiplayer.refreshRemoteHotelBookingClaim()
                }
            }
            guard let pending = remoteHotelBridge.pending,
                  pending.requestID == response.requestID, pending.action == response.action,
                  pending.generation == controller.gameGeneration else { return false }
            remoteHotelBridge.apply(response)
            guard response.succeeded else {
                let key: String
                switch response.failure {
                case .saveFailed: key = "action.error.changeSave"
                case .deliveryUnknown: key = "walk.transfer.unknown"
                case .rejected, .destinationUnavailable, nil: key = "hotel.action.unavailable"
                }
                notice = controller.preferences.text(key)
                return false
            }
            guard case .sleep = response.action, walk.isActive,
                  visitedVillageID == pending.participantID,
                  !multiplayer.isMultiplayerHotelSleepStarted else { return false }
            return controller.prepareRemoteVisitorHotelSleep(
                expectedGeneration: controller.gameGeneration)
        }
        multiplayer.onPendingVisitorRequests = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteVisitorAcquisitions()
        }
        multiplayer.onPendingVisitorDeliveries = { participantID in
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteVisitorDeliveries(visitorID: participantID)
        }
        multiplayer.onPendingRemoteResidentInstructions = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteResidentInstructions()
        }
        multiplayer.onPendingDeferredResidentRewards = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingDeferredResidentRewards()
        }
        multiplayer.onPendingRemoteVillageActions = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteVillageActions()
        }
        multiplayer.onPrepareRemoteFairRecovery = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return false }
            return walk.hasActiveFairRide || controller.prepareRemoteFairRideRecovery()
        }
        multiplayer.onPendingRemoteFairActions = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteFairActions()
        }
        multiplayer.onPendingRemoteScavengerHuntSearches = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteScavengerHuntSearches()
        }
        multiplayer.onPendingRemoteScavengerHuntSearchSettlements = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return nil }
            return controller.pendingRemoteScavengerHuntSearchSettlements()
        }
        multiplayer.onResidentInstructionPreviewFailure = { requestID, sourceID in
            guard multiplayer.sessionParticipantID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return false }
            return remoteResidentInstructionBridge.failPreview(requestID: requestID, sourceID: sourceID)
        }
        multiplayer.onMarketPreviewFailure = { requestID, sourceID in
            guard multiplayer.sessionParticipantID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return false }
            return remoteMarketBridge.fail(requestID, from: sourceID, generation: controller.gameGeneration)
        }
        multiplayer.onPendingRemoteBusCommand = {
            guard multiplayer.sessionParticipantID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration,
                  remoteBusBridge.pending?.generation == controller.gameGeneration else { return nil }
            return remoteBusBridge.pending?.request
        }
        multiplayer.onRemoteBusFailure = { requestID, sourceID, failure in
            guard multiplayer.sessionParticipantID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return false }
            let handled = remoteBusBridge.fail(requestID, from: sourceID)
            if handled {
                notice = controller.preferences.text(failure == .saveFailed
                    ? "action.error.changeSave" : "walk.bus.unavailable")
            }
            return handled
        }
        multiplayer.onVisitorTransfer = { sourceID, message in
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return .failure(.unavailable) }
            guard !controller.hasSaveFailure else { return .failure(.saveFailed) }
            let generation = controller.gameGeneration
            func failure(_ error: RemoteVisitorTransferFailure) -> LANVisitorTransferMessage.Failure {
                if case .saveFailed = error { return .saveFailed }
                return .unavailable
            }
            @MainActor func applyTransfer() -> Result<LANVisitorTransferMessage?, LANVisitorTransferMessage.Failure> {
                switch message {
                case .request(let request):
                    switch request.acquisition {
                    case .houseDeposit, .coopDeposit:
                        switch controller.receiveRemoteVisitorHouseDeposit(
                            request, sourceID: sourceID, expectedGeneration: generation
                        ) {
                        case .success(let reaction):
                            return .success(.acknowledgement(request.requestID, reaction))
                        case .failure(.engine(.commerce(let error))):
                            return .success(.rejection(RemoteVisitorRejection(
                                requestID: request.requestID, visitorID: request.visitorID,
                                acquisition: request.acquisition, error: error)))
                        case .failure(let error):
                            return .failure(failure(error))
                        }
                    default:
                        break
                    }
                    switch controller.prepareRemoteVisitorDelivery(request, sourceID: sourceID,
                                                                   expectedGeneration: generation) {
                    case .success(let delivery): return .success(.delivery(delivery))
                    case .failure(.engine(.commerce(let error))):
                        return .success(.rejection(RemoteVisitorRejection(
                            requestID: request.requestID, visitorID: request.visitorID,
                            acquisition: request.acquisition, error: error)))
                    case .failure(let error): return .failure(failure(error))
                    }
                case .delivery(let delivery):
                    let pending = controller.pendingRemoteVisitorAcquisitions()?.contains {
                        $0.requestID == delivery.requestID && $0.destinationID == sourceID &&
                            $0.acquisition == delivery.acquisition
                    } == true
                    switch controller.receiveRemoteVisitorDelivery(delivery, sourceID: sourceID,
                                                                   expectedGeneration: generation) {
                    case .success:
                        if pending, let reaction = delivery.storageReaction,
                           case .houseStock(_, let kind, _, _, _) = delivery.acquisition {
                            controller.showRemoteHouseStorageReaction(reaction, sourceID: sourceID, isFood: kind == .food)
                        }
                        return .success(.acknowledgement(delivery.requestID, nil))
                    case .failure(let error): return .failure(failure(error))
                    }
                case .rejection(let rejection):
                    switch controller.receiveRemoteVisitorRejection(rejection, sourceID: sourceID,
                                                                    expectedGeneration: generation) {
                    case .success:
                        if case .gathering = rejection.acquisition {
                            notice = controller.preferences.text("map.gather.unavailable")
                        }
                        return .success(nil)
                    case .failure(let error): return .failure(failure(error))
                    }
                case .acknowledgement(let requestID, let reaction):
                    let pending = controller.pendingRemoteVisitorAcquisitions()?.first {
                        $0.requestID == requestID && $0.destinationID == sourceID
                    }
                    if let reaction, let pending {
                        guard case .houseDeposit(let houseID, let items) = pending.acquisition,
                              reaction.isValid, reaction.houseID == houseID, reaction.mood == .happy,
                              let first = items.first else { return .failure(.unavailable) }
                        switch controller.acknowledgeRemoteVisitorDelivery(
                            requestID: requestID, sourceID: sourceID, expectedGeneration: generation
                        ) {
                        case .success:
                            controller.showRemoteHouseStorageReaction(reaction, sourceID: sourceID,
                                                                      isFood: first.kind == .food)
                            return .success(nil)
                        case .failure(let error): return .failure(failure(error))
                        }
                    }
                    switch controller.acknowledgeRemoteVisitorDelivery(requestID: requestID, sourceID: sourceID,
                                                                       expectedGeneration: generation) {
                    case .success: return .success(nil)
                    case .failure(let error): return .failure(failure(error))
                    }
                case .marketPreviewRequest(let requestID, let marketID):
                    controller.tick()
                    let result = controller.visitorMarketOffers(
                        marketID: marketID, expectedGeneration: generation, currentMarketID: { marketID })
                    let offers: [VisitorMarketOffer]?
                    let error: LANMarketPreview.Failure?
                    switch result {
                    case .success(let value):
                        offers = value
                        error = nil
                    case .failure(.engine(let value)):
                        offers = nil
                        error = .engine(value)
                    case .failure:
                        offers = nil
                        error = .unavailable
                    }
                    return .success(.marketPreview(LANMarketPreview(
                        requestID: requestID, marketID: marketID, day: controller.snapshot.day,
                        offers: offers, failure: error)))
                case .marketPreview(let preview):
                    guard visitedVillageID == sourceID, walk.isActive, walk.marketID == preview.marketID else {
                        return .success(nil)
                    }
                    remoteMarketBridge.apply(preview, from: sourceID, generation: generation)
                    return .success(nil)
                case .busCommand(let request):
                    switch controller.applyRemoteVisitorBusCommand(request, sourceID: sourceID,
                                                                   expectedGeneration: generation) {
                    case .success(let reply): return .success(.busCommandReply(reply))
                    case .failure(.saveFailed): return .failure(.saveFailed)
                    case .failure: return .failure(.unavailable)
                    }
                case .busCommandReply(let reply):
                    guard visitedVillageID == sourceID,
                          reply.request.sourceID == controller.activeGameID else { return .success(nil) }
                    let requestedStopID = remoteBusBridge.rideDestinationStopID
                    if remoteBusBridge.receive(reply, from: sourceID, generation: generation) {
                        switch reply.outcome {
                        case .rejected:
                            notice = controller.preferences.text("walk.bus.unavailable")
                        case .finished(let action):
                            let key: String
                            if action.phase == .originRemoved || action.phase == .destinationRemoved {
                                key = "walk.bus.removed"
                            } else {
                                key = action.arrivalStopID.map { $0 != (requestedStopID ?? action.destinationStopID) } == true
                                    ? "walk.bus.arrivedElsewhere" : "walk.bus.arrived"
                            }
                            notice = controller.preferences.text(key)
                        case .started, .cancelled:
                            break
                        }
                    }
                    return .success(nil)
                case .busPreviewRequest(let requestID, let origin):
                    controller.tick()
                    let preview = try? controller.visitorBusPreview(originStopID: origin).get()
                    return .success(.busPreviewReply(requestID, origin, preview))
                case .busPreviewReply(let requestID, let origin, let preview):
                    guard visitedVillageID == sourceID, walk.isActive else { return .success(nil) }
                    if remoteBusBridge.receivePreview(requestID: requestID, origin: origin, value: preview,
                                                      from: sourceID, generation: generation), preview == nil {
                        notice = controller.preferences.text("walk.bus.unavailable")
                    }
                    return .success(nil)
                case .busStatusRequest(let requestID, let rideID):
                    switch controller.remoteVisitorBusAction(playerID: sourceID, requestID: rideID,
                                                              expectedGeneration: generation) {
                    case .success(let action): return .success(.busStatusReply(requestID, rideID, action))
                    case .failure(.saveFailed): return .failure(.saveFailed)
                    case .failure: return .failure(.unavailable)
                    }
                case .busStatusReply(let requestID, let rideID, let action):
                    guard visitedVillageID == sourceID else { return .success(nil) }
                    if remoteBusBridge.receiveStatus(requestID: requestID, rideID: rideID,
                                                     action: action, from: sourceID), action == nil {
                        notice = controller.preferences.text("walk.bus.unavailable")
                    }
                    return .success(nil)
                case .residentInstructionPreviewRequest(let requestID, let residentID, let carrying):
                    controller.tick()
                    let preview = controller.remoteResidentInstructionPreview(
                        residentID: residentID, expectedGeneration: generation
                    ) ?? RemoteResidentInstructionPreview(isAvailable: false)
                    let giftRequests: [VisitorGiftRequest]?
                    let giftError: VisitorCommerceError?
                    switch controller.remoteVisitorGiftRequests(
                        residentID: residentID, carrying: carrying, expectedGeneration: generation
                    ) {
                    case .success(let requests):
                        giftRequests = requests
                        giftError = nil
                    case .failure(.engine(let error)):
                        giftRequests = nil
                        giftError = error
                    case .failure:
                        return .failure(.unavailable)
                    }
                    return .success(.residentInstructionPreview(LANRemoteResidentInstructionPreview(
                        requestID: requestID, sourceID: sessionGameID,
                        destinationID: sourceID, residentID: residentID,
                        preview: preview, giftRequests: giftRequests, giftError: giftError
                    )))
                case .residentInstructionPreview(let response):
                    guard visitedVillageID == sourceID,
                          response.destinationID == controller.activeGameID else { return .success(nil) }
                    _ = remoteResidentInstructionBridge.receivePreview(
                        requestID: response.requestID, residentID: response.residentID,
                        sourceID: sourceID, value: response.preview,
                        giftRequests: response.giftRequests, giftError: response.giftError
                    )
                    return .success(nil)
                case .residentInstruction(let request):
                    switch controller.applyRemoteResidentInstruction(
                        request, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success(let reply):
                        return .success(.residentInstructionReply(reply))
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .residentInstructionReply(let reply):
                    switch controller.receiveRemoteResidentInstructionReply(
                        reply, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        if remoteResidentInstructionBridge.receiveReply(reply, generation: generation) {
                            let language = controller.preferences.language
                            switch reply.outcome {
                            case .home(let plan):
                                notice = controller.preferences.text(
                                    plan.queuedUntilBusStop ? "walk.order.busQueued" : "walk.order.applied"
                                )
                            case .homeRejected(let error):
                                notice = WalkResidentInstructionText.homeFailure(error, language: language)
                            case .work(let result):
                                switch result.outcome {
                                case .ordered:
                                    notice = controller.preferences.text("walk.work.issued")
                                case .queuedUntilBusStop:
                                    notice = controller.preferences.text("walk.order.busQueued")
                                case .residentDied:
                                    notice = controller.preferences.text("walk.work.residentDied")
                                case .sentHomeForMaterialShortage:
                                    let homeStateKey: String
                                    switch result.homeState {
                                    case .notReturning: homeStateKey = "walk.work.homeState.unknown"
                                    case .travellingHome: homeStateKey = "walk.work.homeState.travelling"
                                    case .sleepingAtHome: homeStateKey = "walk.work.homeState.sleeping"
                                    }
                                    notice = AppLocalization.format(
                                        "walk.work.materialShortage", language: language,
                                        AppLocalization.string(homeStateKey, language: language)
                                    )
                                }
                            case .workRejected:
                                notice = AppLocalization.string(
                                    "walk.work.optionsUnavailable", language: language
                                )
                            }
                        }
                        return .success(nil)
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .deferredResidentReward(let delivery):
                    switch controller.receiveDeferredResidentReward(
                        delivery, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        if remoteResidentInstructionBridge.receiveReply(delivery.reply, generation: generation) {
                            notice = controller.preferences.text("walk.order.applied")
                        }
                        return .success(nil)
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .villageAction(let request):
                    switch controller.applyRemoteVillageAction(
                        request, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success(let reply):
                        return .success(.villageActionReply(reply))
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .villageActionReply(let reply):
                    switch controller.receiveRemoteVillageActionReply(
                        reply, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        switch reply.request.action {
                        case .openCastleBridge:
                            if !reply.succeeded {
                                walk.showNotice(controller.preferences.text("map.bridge.cannotOpen"))
                            }
                        case .renameMeadowHorse(let id, let name):
                            if reply.succeeded, visitedVillageID == sourceID,
                               walk.meadowHorseMenu?.id == id {
                                walk.meadowHorseMenu = MeadowHorseMenu(
                                    id: id, name: name, canSendHome: walk.meadowHorseMenu?.canSendHome ?? false)
                            } else if !reply.succeeded {
                                walk.showNotice(controller.preferences.text("De wijziging is niet geaccepteerd."))
                            }
                        case .greetResident:
                            if !reply.succeeded {
                                walk.showNotice(controller.preferences.text("map.phone.orResidentUnavailable"))
                            }
                        }
                        return .success(nil)
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .fairAction(let request):
                    switch controller.replayRemoteFairAction(
                        request, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success(let reply): return .success(.fairActionReply(reply))
                    case .failure(.unavailable):
                        switch controller.applyRemoteFairAction(
                            request, sourceID: sourceID, expectedGeneration: generation,
                            contextIsValid: {
                                guard multiplayer.remoteFairCrossingAccessAvailable,
                                      let position = multiplayer.remoteFairVisitorPosition(sourceID) else {
                                    return false
                                }
                                if case .ride = request.action, walk.hasActiveFairRide { return false }
                                return FairSiteScenery.permitsRemoteAction(
                                    request.action, snapshot: controller.snapshot,
                                    x: position.x, z: position.z
                                )
                            }
                        ) {
                        case .success(let reply): return .success(.fairActionReply(reply))
                        case .failure(let error):
                            if case .saveFailed = error { return .failure(.saveFailed) }
                            return .failure(.unavailable)
                        }
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .fairActionReply(let reply):
                    switch controller.receiveRemoteFairActionReply(
                        reply, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        remoteFairBridge.receive(reply)
                        if case .rideStarted = reply.outcome, !walk.hasActiveFairRide {
                            guard controller.prepareRemoteFairRideRecovery() else {
                                return .failure(controller.persistenceError == nil ? .unavailable : .saveFailed)
                            }
                            multiplayer.resumeVisitorTransfers()
                        }
                        if visitedVillageID == sourceID && walk.isActive {
                            let key: String
                            switch reply.outcome {
                            case .admitted: key = "fair.entry.received"
                            case .foodServed: key = "fair.food.served"
                            case .rideStarted: return .success(nil)
                            case .rideFinished: return .success(nil)
                            case .rejected:
                                switch reply.request.action {
                                case .admission: key = "fair.entry.unavailable"
                                case .food: key = "fair.food.unavailable"
                                case .ride: key = "fair.ride.unavailable"
                                case .rideFinish: key = "fair.ride.finishError"
                                }
                            }
                            walk.showNotice(controller.preferences.text(key))
                        }
                        return .success(nil)
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .scavengerSearchRequest(let request):
                    switch controller.applyRemoteScavengerHuntSearch(
                        request, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success(let reply):
                        return .success(.scavengerSearchReply(reply))
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .scavengerSearchReply(let reply):
                    switch controller.receiveRemoteScavengerHuntSearchReply(
                        reply, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        if case .unavailable = reply.outcome {
                            walk.showNotice(controller.preferences.text("hunt.itemUnavailable"))
                        }
                        return .success(nil)
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .scavengerSearchSettlement(let settlement):
                    switch controller.settleRemoteScavengerHuntSearch(
                        settlement, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        return .success(.scavengerSearchSettlementAcknowledgement(settlement.requestID, settlement.questID))
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .scavengerSearchSettlementAcknowledgement(let requestID, let questID):
                    switch controller.acknowledgeRemoteScavengerHuntSearchSettlement(
                        requestID: requestID, questID: questID, sourceID: sourceID, expectedGeneration: generation
                    ) {
                    case .success:
                        return .success(nil)
                    case .failure(let error):
                        if case .saveFailed = error { return .failure(.saveFailed) }
                        return .failure(.unavailable)
                    }
                case .failed, .routeFailed, .ready:
                    return .failure(.unavailable)
                }
            }
            let result = applyTransfer()
            return controller.hasSaveFailure ? .failure(.saveFailed) : result
        }
        multiplayer.onMultiplayerHotelSleepPrepare = { remoteGuestIDs in
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return .failure(.unavailable) }
            return controller.validateMultiplayerHotelSleep(
                expectedGeneration: controller.gameGeneration, remoteGuestIDs: remoteGuestIDs)
        }
        multiplayer.onMultiplayerHotelSleepStart = { remoteGuestIDs in
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return .failure(.unavailable) }
            return controller.beginMultiplayerHotelSleep(
                expectedGeneration: controller.gameGeneration, remoteGuestIDs: remoteGuestIDs)
        }
        multiplayer.onMultiplayerHotelSleepStop = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else {
                return .failure(.unavailable)
            }
            return controller.stopMultiplayerHotelSleep(expectedGeneration: controller.gameGeneration)
        }
        controller.onHotelSleepCompleted = { [weak multiplayer] result in
            switch result {
            case .success:
                multiplayer?.reportLocalHotelSleepFinished()
            case .failure(let reason):
                multiplayer?.reportLocalHotelSleepFailure(reason)
            }
        }
        multiplayer.onMultiplayerHotelSleepComplete = { [weak multiplayer] in
            guard let multiplayer,
                  multiplayer.sessionParticipantID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return }
            controller.completeMultiplayerHotelSleep(expectedGeneration: controller.gameGeneration)
        }
        multiplayer.onHotelSleepAfterLastPlayerDisconnect = {
            guard let sessionGameID = multiplayer.sessionParticipantID,
                  sessionGameID == controller.activeGameID,
                  multiplayer.sessionGameGeneration == controller.gameGeneration else { return .failure(.unavailable) }
            return controller.beginHotelSleepAfterLastPlayerDisconnect(
                expectedGeneration: controller.gameGeneration)
        }
        multiplayer.resumeVisitorTransfers()
        onVisitorActionChange()
    }
}

struct ContentView: View {
    @ObservedObject var controller: EngineController
    @Binding var pendingNewGame: Bool
    @EnvironmentObject private var preferences: Preferences
    @State private var multiplayerJoinNotices: [MultiplayerJoinNotice] = []
    @State private var visualStyle: VisualStyle = .lowPoly
    @State private var selection: String?
    @State private var selectedMeadowID: ID?
    @State private var unavailableMeadowHorseIDs: Set<ID> = []
    @State private var visitedVillageID: String? = nil
    @StateObject private var remoteHotelBridge = RemoteHotelActionBridge()
    @StateObject private var remoteMarketBridge = RemoteMarketPreviewBridge()
    @StateObject private var remoteResidentInstructionBridge = RemoteResidentInstructionBridge()
    @StateObject private var remoteBusBridge = RemoteVisitorBusBridge()
    @StateObject private var remoteFairBridge = RemoteFairActionBridge()
    @State private var showCastle = false
    @State private var showQueen = false
    @State private var pendingQueenNavigation = false
    @State private var queenDestination: QueenNavigationDestination?
    @State private var showQueenDestination = false
    @State private var showDetails = false
    @State private var pendingWorkerID: ID?
    @State private var workerDestination: String?
    @State private var destinationWorkerID: ID?
    @State private var showWorkerDestination = false
    @State private var section: VillageTables.Section = .map
    @State private var followWorkerID: ID?
    @State private var followQueen = false
    @State private var mapZoom = MapSceneView.initialZoom
    @State private var mapRotation = 0.0
    @State private var mapLowAngle = false
    @State private var mapResetVersion = 0
    @State private var mapSceneRevision = 0
    @State private var nextWalkStart: GridPoint?
    @State private var mapPan = MapPanCommand()
    @StateObject private var walk = WalkModeState()
    @StateObject private var multiplayer = LANMultiplayerService()
    @StateObject private var lanInteriorBridge = LANInteriorBridge()
    @State private var walkGeneration: Int?
    @State private var walkFieldOfView = 65.0
    @State private var walkResidentID: ID?
    @State private var walkResidentSource: WalkConversationSource?
    @State private var walkResidentSceneIsCurrent: (() -> Bool)?
    @State private var walkConversationResidentID: ID?
    @State private var walkConversationUsesLiveClock = false
    @State private var telephoneCall: TelephoneCallContext?
    @State private var choosingTelephoneResident = false
    @State private var walkBusSelection: WalkBusSelection?
    @State private var showTrainBoard = false
    @State private var trainBoardOriginID: String?
    @State private var trainTravel: WalkTrainTravel?
    @State private var lastTrainPresentationTime: TimeInterval = 0
    @State private var trainPositionX: Double = 0
    @State private var trainStationHistory: [String] = []
    @State private var telephoneBoothLayout = TelephoneBoothLayout.Cache()
    @State private var walkInteractionID: UUID?
    @StateObject private var walkGathering = WalkGatheringState()
    @State private var walkSchoolBellID: UUID?
    @State private var showSettings = false
    @State private var showGames = false
    @State private var showScavengerHunt = false
    @State private var showNewspaper = false
    @State private var searchReward: HuntRewardPresentation?
    @State private var searchRewardToken = UUID()
    @State private var confirmation: InWindowConfirmation?
    @State private var bridgeNotice: String?

    private var snapshot: WorldSnapshot { controller.snapshot }
    private var localRailLayout: LANVillageLayout? { LANVillageLayout(snapshot: snapshot) }
    private func presentNextHuntReward() {
        guard searchReward == nil, controller.persistenceError == nil,
              let pending = snapshot.scavengerHuntPendingRewards.first else { return }
        let subtype = pending.items.first?.craftedSubtype
        let reward = HuntRewardPresentation(
            questID: pending.questID, kind: pending.kind, quantity: pending.quantity,
            craftedSubtype: pending.items.allSatisfy { $0.craftedSubtype == subtype } ? subtype : nil
        )
        let generation = controller.gameGeneration
        searchReward = reward
        let token = UUID()
        searchRewardToken = token
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            guard searchRewardToken == token, generation == controller.gameGeneration else { return }
            searchReward = nil
            if controller.settleHuntReward(questID: reward.questID, expectedGeneration: generation) {
                for settlement in controller.pendingRemoteScavengerHuntSearchSettlements() ?? [] {
                    _ = multiplayer.sendVisitorTransfer(
                        .scavengerSearchSettlement(settlement), destinationID: settlement.destinationID
                    )
                }
                presentNextHuntReward()
            }
        }
    }

    private var telephoneBoothPositions: [TelephoneBoothPosition] {
        telephoneBoothLayout.positions(in: activeSnapshot, generation: controller.gameGeneration,
                                       scope: activeVillageContext.remoteParticipantID)
    }
    private var selectedMeadow: MeadowView? {
        guard let selectedMeadowID else { return nil }
        return snapshot.meadows.first { $0.id == selectedMeadowID }
    }
    private var unavailableActiveMeadowHorseIDs: Set<ID> {
        guard let villageID = visitedVillageID ?? multiplayer.localParticipantID else {
            return unavailableMeadowHorseIDs
        }
        var unavailable = unavailableMeadowHorseIDs
        for (participantID, traveller) in multiplayer.participantTravellers {
            let travellerVillage: String?
            switch traveller.phase {
            case .home: travellerVillage = participantID
            case .visitingPeer: travellerVillage = traveller.villageID
            case .travellingToPeer, .returningHome: travellerVillage = nil
            }
            if travellerVillage == villageID, case .mounted(let horseID) = traveller.posture {
                unavailable.insert(horseID)
            }
        }
        return unavailable
    }
    private var walkInteractionActive: Bool { walkInteractionID != nil }
    private var visitedVillageSnapshot: WorldSnapshot? {
        guard let visitedVillageID else { return nil }
        return multiplayer.participantSnapshots[visitedVillageID]
    }
    private var activeVillageContext: VisitedVillageContext {
        VisitedVillageContext(scope: visitedVillageID.map { .remote(participantID: $0) } ?? .local)
    }
    private var activeSnapshot: WorldSnapshot {
        guard var remote = visitedVillageSnapshot else { return snapshot }
        if remoteBusBridge.destinationID == visitedVillageID, let action = remoteBusBridge.action {
            remote.visitorAction = .bus(action)
        } else if controller.remoteVisitorGatheringDestinationID == visitedVillageID,
                  case .gathering = snapshot.visitorAction {
            remote.visitorAction = snapshot.visitorAction
        } else {
            remote.visitorAction = nil
        }
        return remote
    }
    private var walkBuildingSnapshot: WorldSnapshot {
        var current = activeSnapshot
        guard let destinationID = activeVillageContext.remoteParticipantID else {
            if controller.remoteVisitorCraftingDestinationID != nil,
               case .crafting = current.visitorAction {
                current.visitorAction = nil
            }
            return current
        }
        guard let buildingID = walk.buildingID,
              controller.remoteVisitorCraftingDestinationID == destinationID,
              case .crafting(let action) = snapshot.visitorAction,
              action.buildingID == buildingID else { return current }
        current.visitorAction = .crafting(action)
        return current
    }
    private var walkCraftingAvailable: Bool {
        guard controller.visitorCraftingAvailable else { return false }
        guard let participantID = activeVillageContext.remoteParticipantID else { return true }
        return visitedVillageSnapshot != nil && multiplayer.hasPlayablePeers &&
            multiplayer.sessionVillages.contains {
                $0.participantID == participantID && $0.isConnected
            }
    }

    private func startWalkCrafting(buildingID: ID, product: VisitorCraftingProduct,
                                   generation: Int) -> Result<Void, WalkCraftingFailure> {
        if activeVillageContext.isLocal {
            clearStaleVisitorAction(beforeCraftingIn: buildingID, expectedGeneration: generation)
            return controller.startVisitorCrafting(
                buildingID: buildingID, product: product, expectedGeneration: generation,
                currentBuildingID: {
                    controller.gameGeneration == generation && walk.isActive &&
                        walk.buildingID == buildingID ? buildingID : nil
                })
        }
        guard let participantID = activeVillageContext.remoteParticipantID,
              let remote = visitedVillageSnapshot,
              let remoteBuilding = remote.buildings.first(where: { $0.id == buildingID }),
              remoteBuilding.type == product.buildingType else {
            return .failure(.contextChanged)
        }
        let buildingLevel = remoteBuilding.level
        let castleLevel = remote.castle.level
        return controller.startRemoteVisitorCrafting(
            destinationID: participantID, buildingID: buildingID, product: product,
            buildingLevel: buildingLevel, castleLevel: castleLevel,
            expectedGeneration: generation,
            contextIsValid: {
                self.remoteCraftingContextIsCurrent(
                    participantID: participantID, buildingID: buildingID, product: product,
                    buildingLevel: buildingLevel, castleLevel: castleLevel, generation: generation
                )
            })
    }

    private func remoteCraftingContextIsCurrent(participantID: String, buildingID: ID,
                                               product: VisitorCraftingProduct,
                                               buildingLevel: Int, castleLevel: Int,
                                               generation: Int) -> Bool {
        guard controller.gameGeneration == generation, walk.isActive,
              walk.buildingID == buildingID, visitedVillageID == participantID,
              multiplayer.hasPlayablePeers,
              multiplayer.sessionParticipantID == controller.activeGameID,
              multiplayer.sessionGameGeneration == generation,
              multiplayer.sessionVillages.contains(where: {
                  $0.participantID == participantID && $0.isConnected
              }),
              let remote = visitedVillageSnapshot,
              let building = remote.buildings.first(where: { $0.id == buildingID }) else { return false }
        return building.type == product.buildingType && building.level == buildingLevel &&
            remote.castle.level == castleLevel
    }

    private func stopWalkCrafting(generation: Int) -> Result<[VisitorItem], WalkCraftingFailure> {
        if activeVillageContext.remoteParticipantID != nil,
           case .crafting(let action) = controller.snapshot.visitorAction,
           let duration = action.durationMinutes, action.elapsedWorkMinutes == duration {
            queueReadyRemoteCraft()
            return controller.snapshot.visitorAction == nil ? .success([]) : .failure(.unavailable)
        }
        return controller.stopVisitorCrafting(expectedGeneration: generation)
    }

    private func resumeWalkCrafting(buildingID: ID, generation: Int) {
        controller.resumeVisitorAction(
            expectedGeneration: generation,
            currentBuildingID: {
                guard controller.gameGeneration == generation, walk.isActive,
                      walk.buildingID == buildingID else { return nil }
                if let participantID = activeVillageContext.remoteParticipantID {
                    guard let action = controller.snapshot.visitorAction,
                          case .crafting(let craft) = action, craft.buildingID == buildingID,
                          controller.remoteVisitorCraftingDestinationID == participantID,
                          let remote = visitedVillageSnapshot,
                          remote.buildings.contains(where: {
                              $0.id == buildingID && $0.type == craft.product.buildingType
                          }),
                          multiplayer.hasPlayablePeers,
                          multiplayer.sessionVillages.contains(where: {
                              $0.participantID == participantID && $0.isConnected
                          }) else { return nil }
                } else if controller.remoteVisitorCraftingDestinationID != nil {
                    return nil
                }
                return buildingID
            })
    }
    private var lanInteriorEnvironment: LANInteriorEnvironment? {
        guard multiplayer.hasPlayablePeers, let localID = multiplayer.sessionParticipantID else { return nil }
        let villageID = visitedVillageID ?? localID
        let generation = controller.gameGeneration
        return LANInteriorEnvironment(
            villageID: villageID, travellers: multiplayer.participantTravellers,
            publish: { id, place, position, yaw, posture in
                guard multiplayer.hasPlayablePeers, controller.gameGeneration == generation,
                      (visitedVillageID ?? localID) == villageID, trainTravel == nil,
                      walk.isActive else { return }
                lanInteriorBridge.publish(id) {
                    multiplayer.updateLocalTraveller(LANTravellerPresentation(
                        visitorName: preferences.visitorName,
                        phase: villageID == localID ? .home : .visitingPeer, progress: 0,
                        villageID: villageID == localID ? nil : villageID,
                        x: Double(position.x), y: Double(position.y), z: Double(position.z),
                        yaw: Double(yaw.truncatingRemainder(dividingBy: 2 * .pi)),
                        skinHex: preferences.visitorSkin.hex, hairHex: preferences.visitorHair.hex,
                        clothesHex: preferences.visitorClothes.hex,
                        longHair: preferences.visitorSex.portraitHasLongHair,
                        posture: posture, interior: place))
                }
            },
            finish: { id in
                lanInteriorBridge.finish(id) {
                    if trainTravel == nil { multiplayer.updateLocalTraveller(nil) }
                }
            })
    }
    private var displayRailConnection: LANRailConnection? {
        guard let connection = multiplayer.railConnection else { return nil }
        guard let visitedVillageID else { return connection }
        return LANRailConnection(localParticipantID: visitedVillageID, villages: connection.villages)
    }
    private var fairLocalAllowed: Bool {
        activeVillageContext.isLocal && trainTravel == nil
    }
    private var fairVisitAllowed: Bool {
        guard trainTravel == nil else { return false }
        if activeVillageContext.isLocal { return true }
        return multiplayer.remoteFairCrossingAccessAvailable &&
            visitedVillageAvailable && visitedVillageSnapshot != nil &&
            multiplayer.hasPlayablePeers && !multiplayer.isClockSynchronizing &&
            multiplayer.sessionParticipantID == controller.activeGameID &&
            multiplayer.sessionGameGeneration == controller.gameGeneration
    }

    private func queueRemoteFairAction(
        _ action: RemoteFairAction, destinationID: String, destinationDay: Int,
        generation: Int, sceneRevision: Int
    ) -> Result<(id: UUID, sent: Bool), RemoteFairActionFailure> {
        func isCurrent() -> Bool {
            generation == controller.gameGeneration && sceneRevision == mapSceneRevision &&
                walk.isActive && visitedVillageID == destinationID && fairVisitAllowed &&
                visitedVillageSnapshot?.day == destinationDay &&
                visitedVillageSnapshot?.fair?.isOpen == true
        }
        guard isCurrent(), multiplayer.sendFairTravellerPosition(destinationID: destinationID) else {
            return .failure(.unavailable)
        }
        switch controller.queueRemoteFairAction(destinationID: destinationID, destinationDay: destinationDay, action: action,
                                                 expectedGeneration: generation, contextIsValid: isCurrent) {
        case .failure(let error): return .failure(error)
        case .success(let request):
            remoteFairBridge.track(request)
            let sent = multiplayer.sendVisitorTransfer(.fairAction(request), destinationID: destinationID)
            return .success((request.requestID, sent))
        }
    }

    private func showFairAdmissionResult(_ result: EngineController.FairAdmissionOutcome) {
        let key: String
        switch result {
        case .charged: key = "fair.entry.paid"
        case .alreadyPaid: key = "fair.entry.again"
        case .closed: key = "fair.entry.closed"
        case .unavailable: key = "fair.ride.unavailable"
        case .saveFailed: key = "fair.entry.saveFailed"
        case .pending(_, let sent): key = sent ? "walk.stock.pending" : "walk.transfer.unknown"
        }
        walk.showNotice(preferences.text(key))
    }

    private var displayRemoteSnapshots: [String: WorldSnapshot] {
        var snapshots = multiplayer.participantSnapshots
        if let visitedVillageID, let localID = multiplayer.localParticipantID {
            snapshots[localID] = snapshot
            snapshots.removeValue(forKey: visitedVillageID)
        }
        return snapshots
    }
    private var visitedVillageAvailable: Bool {
        guard let visitedVillageID else { return true }
        guard let connection = multiplayer.railConnection else { return false }
        return trainStationSnapshot(for: visitedVillageID, connection: connection) != nil
    }
    private var walkHotelSnapshot: WorldSnapshot? {
        guard visitedVillageID != nil else { return snapshot }
        guard var remote = visitedVillageSnapshot, let visitorID = multiplayer.localParticipantID,
              var hotel = remote.hotel else { return nil }
        let guest = hotel.remoteGuests.first { $0.playerID == visitorID }
        hotel.booking = guest?.booking
        hotel.location = guest?.location ?? .outside
        hotel.forcedCheckout = guest?.forcedCheckout ?? false
        remote.hotel = hotel
        return remote
    }
    private var walkHotelInteriorPresented: Bool {
        guard walk.isActive, let hotel = walkHotelSnapshot?.hotel else { return false }
        return hotel.location != .outside
    }
    private var shouldPreserveWalkForCrafting: Bool {
        guard walk.isActive, let buildingID = walk.buildingID, !walkInteractionActive,
              case .crafting(let action) = controller.snapshot.visitorAction else { return false }
        return action.buildingID == buildingID &&
            controller.remoteVisitorCraftingDestinationID == activeVillageContext.remoteParticipantID
    }
    private var walkSchoolBellActive: Bool { walkSchoolBellID != nil }
    private var hasBasePopup: Bool {
        showDetails || showWorkerDestination || showCastle || showQueen ||
            showQueenDestination || showGames || showSettings || walkResidentID != nil || choosingTelephoneResident ||
            walkBusSelection != nil || showTrainBoard || selectedMeadow != nil || showNewspaper
    }
    private var hasPopup: Bool { hasBasePopup || confirmation != nil || walk.meadowHorseMenu != nil }
    private var busRideLocked: Bool {
        if visitedVillageID != nil, remoteBusBridge.pending != nil { return true }
        guard case .bus(let action) = activeSnapshot.visitorAction else { return false }
        return action.phase != .waiting
    }
    private var canTakeTrainWithVisitorAction: Bool {
        guard let action = snapshot.visitorAction else { return true }
        switch action {
        case .crafting:
            return controller.remoteVisitorCraftingDestinationID != nil && walk.buildingID == nil
        case .gathering:
            return controller.remoteVisitorGatheringDestinationID != nil && walkGathering.id == nil
        case .bus:
            return false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 20) {
                    headerTitle
                    multiplayerIndicator
                    Spacer()
                    headerControls
                }
                VStack(alignment: .leading, spacing: 8) {
                    headerTitle
                    HStack(alignment: .top, spacing: 20) {
                        multiplayerIndicator
                        headerControls
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            GeometryReader { tabGeometry in
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(VillageTables.Section.allCases, id: \.self) { item in
                        Button { section = item } label: {
                            Text(preferences.text(item.navigationKey))
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .frame(maxWidth: .infinity)
                                .background(section == item ? Color.accentColor.opacity(0.18) : Color.clear)
                        }
                        .buttonStyle(.plain)
                        .disabled(walkResidentID != nil || choosingTelephoneResident || busRideLocked)
                        .accessibilityAddTraits(section == item ? .isSelected : [])
                    }
                }
                .frame(width: max(850, tabGeometry.size.width))
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            }
            .frame(height: 32)
            VStack(alignment: .leading, spacing: 12) {
            GeometryReader { geometry in
            ZStack {
            if section == .map || ((multiplayer.hasPlayablePeers || trainTravel != nil) && walk.isActive) {
                mapContent
                    .opacity(section == .map ? 1 : 0)
                    .allowsHitTesting(section == .map)
                    .accessibilityHidden(section != .map)
            }
            if section != .map {
                VillageTables(section: section, snapshot: snapshot, controller: controller, events: controller.events,
                              hasMoreEvents: controller.hasMoreEvents, loadMoreEvents: controller.loadMoreEvents,
                              followWorker: { id in pendingWorkerID = id; finishWorkerNavigation() },
                              callWorker: { id in
                                  guard activeVillageContext.isLocal, !hasPopup else { return }
                                  let call = TelephoneCallContext(booth: nil, gameGeneration: controller.gameGeneration)
                                  guard call.canCall(id, in: snapshot, generation: controller.gameGeneration) else { return }
                                  telephoneCall = call
                                  walkResidentSource = .telephone(call)
                                  walkResidentSceneIsCurrent = nil
                                  walkResidentID = id
                              },
                              localVisitorAvailable: activeVillageContext.isLocal,
                              goToQueen: { pendingQueenNavigation = true; finishQueenNavigation() },
                              goToJester: {
                                  guard let room = snapshot.castle.jester?.room else { return }
                                  followQueen = false
                                  followWorkerID = nil
                                  queenDestination = .castle(room)
                                  showQueenDestination = true
                              }) { selection = $0 }
                    .id(controller.gameGeneration)
            }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .clipped()
            .overlay(alignment: .topTrailing) {
                notificationColumn
                    .frame(width: min(240, max(0, geometry.size.width - 16)))
                    .frame(maxHeight: max(0, geometry.size.height - 16), alignment: .top)
                    .padding(8)
            }
            }
            if let error = controller.persistenceError {
                HStack {
                    Text(error).foregroundStyle(.red).textSelection(.enabled)
                    if controller.canRetrySave {
                        Button(preferences.text("storage.retrySave")) { _ = controller.saveGame() }
                    }
                }
            } else if let failure = controller.localizedFailure {
                Text(AppLocalization.format(
                    "simulation.stopped", language: preferences.language, failure))
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            } else if snapshot.isGameOver {
                Text(preferences.text("games.status.finished")).foregroundStyle(.red)
            }
            if multiplayer.railLayoutUnavailable {
                Text(preferences.text("settings.multi.railError"))
                    .foregroundStyle(.red)
            }
            if multiplayer.isClockSynchronizing {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(preferences.text("settings.multi.clockSync"))
                }
            }
            if case .walkUnavailable? = multiplayer.issue {
                HStack {
                    Text(preferences.text("settings.multi.walkError"))
                        .foregroundStyle(.red)
                    Button(preferences.text("action.close")) { multiplayer.dismissIssue() }
                }
            }
            if case .clockUnavailable? = multiplayer.issue {
                HStack {
                    Text(preferences.text("settings.multi.clockError"))
                        .foregroundStyle(.red)
                    Button(preferences.text("action.close")) { multiplayer.dismissIssue() }
                }
            }
            if let bridgeNotice {
                HStack {
                    Text(bridgeNotice).foregroundStyle(.red)
                    Button(preferences.text("action.dismissNotice")) { self.bridgeNotice = nil }
                }
            }
            }
            .overlay {
            if hasPopup {
                GeometryReader { geometry in
                    let availableWidth = max(0, geometry.size.width - 32)
                    let availableHeight = max(0, geometry.size.height - 32)
                    let popupWidth: CGFloat = showSettings ? 880 : (showQueen ? 400 : (showGames ? 720 : 800))
                    let minimumHeight: CGFloat = showSettings ? 600 : (showQueen ? 130 : (showGames ? 450 : 550))
                    let popupHeight = showQueen || showSettings || showGames
                        ? minimumHeight : min(750, max(minimumHeight, availableHeight))
                    ZStack {
                        Color.black.opacity(0.25)
                            .contentShape(Rectangle())
                            .onTapGesture { dismissPopup() }
                        if hasBasePopup {
                            ScrollView([.horizontal, .vertical]) {
                                popupContent
                                    .frame(width: popupWidth, height: popupHeight)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
                                    .environment(\.colorScheme, .light)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                                    .shadow(radius: 18)
                            }
                            .frame(width: min(popupWidth, availableWidth),
                                   height: min(popupHeight, availableHeight))
                        }
                        if let menu = walk.meadowHorseMenu {
                            MeadowHorseMenuCard(menu: menu, preferences: preferences, walk: walk,
                                                snapshot: activeSnapshot, rename: renameWalkMeadowHorse)
                                .frame(width: min(420, availableWidth))
                        }
                        if let confirmation {
                            if hasBasePopup {
                                Color.black.opacity(0.18)
                                    .contentShape(Rectangle())
                                    .onTapGesture { cancelConfirmation() }
                            }
                            confirmationContent(confirmation)
                                .frame(width: min(420, availableWidth))
                        }
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                }
            }
            }
        }
        .padding(20)
        .frame(minWidth: 700, minHeight: 480)
        .overlay {
            if let reward = searchReward {
                VStack(spacing: 8) {
                    Text(preferences.text("hunt.reward.message")).font(.headline)
                    HStack {
                        Image(systemName: WalkScavengerItemIcon.symbol(reward.kind))
                        Text(AppLocalization.format("hunt.reward.amount", language: preferences.language,
                            reward.quantity, reward.craftedSubtype.map {
                                WalkCommerceText.crafted($0, language: preferences.language)
                            } ?? WalkCommerceText.item(reward.kind, language: preferences.language)))
                    }
                }
                .padding(18)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .allowsHitTesting(false)
            }
        }
        .environment(\.confirmationPresenter, { confirmation = $0 })
        .task {
            controller.startClock()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard !Task.isCancelled else { break }
                controller.tick()
                advanceTrainTravel()
            }
        }
        .onAppear {
            if controller.activeGameID == nil {
                controller.beginGameSelection(); showGames = true; controller.refreshGames()
            }
            presentNextHuntReward()
            resumeSavedBusWalk()
        }
        .onChange(of: localRailLayout, initial: true) { _, layout in
            multiplayer.updateLocalLayout(layout)
        }
        .modifier(MultiplayerSessionLifecycle(controller: controller, multiplayer: multiplayer,
                                              remoteHotelBridge: remoteHotelBridge,
                                              remoteMarketBridge: remoteMarketBridge,
                                              remoteResidentInstructionBridge: remoteResidentInstructionBridge,
                                              remoteBusBridge: remoteBusBridge,
                                              remoteFairBridge: remoteFairBridge,
                                              walk: walk,
                                              onVisitorActionChange: queueReadyRemoteCraft,
                                              trainTravel: $trainTravel,
                                              visitedVillageID: $visitedVillageID,
                                              notice: $bridgeNotice, joinNotices: $multiplayerJoinNotices))
        .onChange(of: multiplayer.hasPlayablePeers, initial: true) { wasConnected, connected in
            controller.setMultiplayerSessionActive(connected)
            walk.multiplayerSessionActive = connected
            if trainTravel != nil {
                advanceTrainTravel()
                return
            }
            if wasConnected, !connected, let visitedVillageID {
                let wasWalking = walk.isActive
                let canResumeWalking = snapshot.visitorAction == nil ||
                    controller.remoteVisitorCraftingDestinationID == visitedVillageID ||
                    controller.remoteVisitorGatheringDestinationID == visitedVillageID
                resetDisconnectedVillageWalk(visitedVillageID)
                self.visitedVillageID = nil
                unavailableMeadowHorseIDs = []
                if wasWalking { forceExitWalk(preserveVisitorAction: true) }
                nextWalkStart = snapshot.trainStation?.position
                mapSceneRevision += 1
                if nextWalkStart == nil {
                    bridgeNotice = preferences.text("walk.train.unavailable")
                } else if wasWalking, section == .map, snapshot.speed == 1,
                          canResumeWalking {
                    beginWalkMode()
                }
                return
            }
            if connected, !walk.isActive {
                if snapshot.isGameOver {
                    multiplayer.closeForWalkFailure()
                } else {
                    beginWalkMode()
                }
            } else if wasConnected, !connected, walk.isActive,
                      controller.snapshot.speed != 1 ||
                        (section != .map && !shouldPreserveWalkForCrafting) {
                forceExitWalk()
            }
        }
        .onReceive(controller.$snapshot.throttle(for: .milliseconds(500), scheduler: RunLoop.main, latest: true)) { _ in
            if controller.activeGameID != nil { multiplayer.updateLocalSnapshot(controller.snapshot) }
            updateRemoteBus()
            if !visitedVillageAvailable && showNewspaper { closeNewspaper() }
        }
        .onChange(of: snapshot.scavengerHuntPendingRewards) { _, _ in
            presentNextHuntReward()
        }
        .onChange(of: controller.persistenceError) { _, error in
            if error == nil { presentNextHuntReward() }
        }
        .onChange(of: selection) { _, value in
            if value == "__castle__" { showCastle = true; selection = nil }
            else if value == "__queen__" { showQueen = true; selection = nil }
            else if let value, value.hasPrefix("meadow:"),
                    let id = ID(value.dropFirst("meadow:".count)) {
                selectedMeadowID = id
                selection = nil
            }
            else if value != nil { showDetails = true }
        }
        .onChange(of: showDetails) { _, shown in
            if !shown { selection = nil; finishWorkerNavigation() }
        }
        .onChange(of: showWorkerDestination) { _, shown in
            if !shown {
                workerDestination = nil
                destinationWorkerID = nil
                finishWorkerNavigation()
            }
        }
        .onChange(of: showCastle) { _, shown in if !shown { finishQueenNavigation() } }
        .onChange(of: showQueen) { _, shown in if !shown { finishQueenNavigation() } }
        .onChange(of: showQueenDestination) { _, shown in
            if !shown {
                queenDestination = nil
                finishQueenNavigation()
                finishWorkerNavigation()
            }
        }
        .onChange(of: showGames) { _, shown in
            if !shown {
                controller.endGameSelection()
                pendingNewGame = false
            }
        }
        .onChange(of: pendingNewGame) { _, shown in
            if shown {
                showSettings = false
                controller.beginGameSelection()
                showGames = true
                controller.refreshGames()
            }
        }
        .onChange(of: controller.gameGeneration) { _, _ in
            trainTravel = nil
            remoteMarketBridge.clear()
            multiplayer.closeForGameChange()
            multiplayer.updateLocalParticipantID(controller.activeGameID, generation: controller.gameGeneration)
            if controller.activeGameID != nil { multiplayer.updateLocalSnapshot(controller.snapshot) }
            forceExitWalk()
            visitedVillageID = nil
            nextWalkStart = nil
            selectedMeadowID = nil
            unavailableMeadowHorseIDs = []
            walkGeneration = nil
            walkConversationResidentID = nil
            walkConversationUsesLiveClock = false
            walkInteractionID = nil
            walkGathering.id = nil
            walkSchoolBellID = nil
            walkBusSelection = nil
            showTrainBoard = false
            trainBoardOriginID = nil
            trainStationHistory = []
            showScavengerHunt = false
            showNewspaper = false
            searchReward = nil
            searchRewardToken = UUID()
            presentNextHuntReward()
            stopFollowing()
            mapZoom = MapSceneView.initialZoom
            mapRotation = 0
            mapLowAngle = false
            mapResetVersion += 1
            selection = nil
            showDetails = false
            showWorkerDestination = false
            showCastle = false
            showQueen = false
            showQueenDestination = false
            pendingWorkerID = nil
            pendingQueenNavigation = false
            showGames = false
            resumeSavedBusWalk()
        }
        .onChange(of: section) { _, value in
            if value != .map && !multiplayer.hasPlayablePeers && !shouldPreserveWalkForCrafting {
                exitWalk()
            }
        }
        .onChange(of: walk.isActive) { _, active in
            if !active {
                showScavengerHunt = false
                showNewspaper = false
                finishWalkMode(preserveVisitorAction: !activeVillageContext.isLocal)
                if multiplayer.hasPlayablePeers {
                    multiplayer.closeForWalkFailure()
                }
            }
        }
        .onChange(of: activeSnapshot.scavengerHuntEnabled) { _, enabled in
            if !enabled { showScavengerHunt = false }
        }
        .onChange(of: snapshot.isGameOver) { _, isGameOver in
            if isGameOver {
                multiplayer.updateLocalSnapshot(snapshot)
                if trainTravel != nil { multiplayer.updateLocalTraveller(nil) }
                trainTravel = nil
                forceExitWalk()
            }
        }
        .onChange(of: snapshot.speed) { _, speed in
            if walk.isActive && walkGeneration == controller.gameGeneration &&
                !snapshot.isGameOver && speed != 1 &&
                (trainTravel == nil || multiplayer.hasPlayablePeers) { controller.setSpeed(1) }
        }
    }

    private func confirmationContent(_ request: InWindowConfirmation) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(request.title).font(.headline)
            if !request.message.isEmpty {
                Text(request.message).fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button(preferences.text("action.cancel"), action: cancelConfirmation)
                Button(request.actionTitle, role: request.destructive ? .destructive : nil) {
                    confirmation = nil
                    request.action()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
        .environment(\.colorScheme, .light)
        .shadow(radius: 18)
        .onExitCommand(perform: cancelConfirmation)
    }

    private var mapContent: some View {
        let mapGeneration = controller.gameGeneration
        let sceneRevision = mapSceneRevision
        let walkViewAllowed = section == .map && walk.isActive && walk.castleRoom == nil &&
            walk.marketID == nil && walk.buildingID == nil && !walkHotelInteriorPresented &&
            !hasPopup && trainTravel == nil && visitedVillageAvailable &&
            (activeVillageContext.isLocal || visitedVillageSnapshot != nil)
        return VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                MapScene(snapshot: activeSnapshot, style: visualStyle, preferences: preferences,
                         selection: Binding(get: { selection }, set: {
                             if activeVillageContext.isLocal { selection = $0 }
                         }),
                         zoom: $mapZoom, rotation: $mapRotation, lowAngle: mapLowAngle,
                         resetVersion: mapResetVersion, panCommand: mapPan,
                         onManualPan: stopFollowing,
                         onMeadowHorseAvailability: { unavailable in
                             guard sceneRevision == mapSceneRevision else { return }
                             guard unavailableMeadowHorseIDs != unavailable else { return }
                             unavailableMeadowHorseIDs = unavailable
                         },
                         canWhistleFavoriteHorse: activeVillageContext.isLocal,
                         initialWalkPosition: nextWalkStart,
                         railConnection: displayRailConnection,
                         remoteSnapshots: displayRemoteSnapshots,
                         remoteTravellers: multiplayer.participantTravellers,
                         onWalkPose: { pose in
                             guard sceneRevision == mapSceneRevision, trainTravel == nil else { return }
                             if pose == nil && (walk.castleRoom != nil || walk.marketID != nil ||
                                                walk.buildingID != nil || walkHotelInteriorPresented) { return }
                             guard multiplayer.hasPlayablePeers, let pose else {
                                 multiplayer.updateLocalTraveller(nil)
                                 return
                             }
                             multiplayer.updateLocalTraveller(LANTravellerPresentation(
                                visitorName: preferences.visitorName,
                                phase: activeVillageContext.isLocal ? .home : .visitingPeer, progress: 0,
                                villageID: visitedVillageID, x: Double(pose.position.x),
                                y: Double(pose.position.y), z: Double(pose.position.z),
                                yaw: Double(pose.yaw.truncatingRemainder(dividingBy: 2 * .pi)),
                                skinHex: preferences.visitorSkin.hex, hairHex: preferences.visitorHair.hex,
                                clothesHex: preferences.visitorClothes.hex,
                                longHair: preferences.visitorSex.portraitHasLongHair, posture: pose.posture))
                         },
                         followWorkerID: followWorkerID, followQueen: followQueen,
                         walk: walk, walkFieldOfView: walkFieldOfView,
                         walkAppearance: preferences.walkInteractionAppearance,
                         onWalkResident: { id in
                             guard trainTravel == nil,
                                   let source = WalkConversationSource.outdoorSelection(
                                       id: id, snapshot: activeSnapshot
                                   ) else { return }
                             walkResidentSource = source
                             walkResidentSceneIsCurrent = nil
                             walkResidentID = id
                             if let participantID = activeVillageContext.remoteParticipantID {
                                 requestRemoteResidentInstructionPreview(
                                     residentID: id, participantID: participantID,
                                     generation: controller.gameGeneration
                                 )
                             }
                         },
                         onWalkResidentTooFar: {
                             walk.showNotice(preferences.text("map.walk.nearResident"))
                         },
                         onWalkTelephone: { booth in
                             guard visitedVillageAvailable,
                                   activeVillageContext.isLocal || visitedVillageSnapshot != nil,
                                   walk.isActive, !hasPopup else { return }
                             telephoneCall = TelephoneCallContext(
                                booth: booth, gameGeneration: controller.gameGeneration,
                                layoutCache: telephoneBoothLayout,
                                participantID: activeVillageContext.remoteParticipantID)
                             choosingTelephoneResident = true
                         },
                         onWalkBusStop: { id, position in
                             guard walk.isActive, !hasPopup, !walkInteractionActive,
                                   !walkSchoolBellActive, walkGathering.id == nil,
                                   walk.mountedHorse == nil, snapshot.visitorAction == nil,
                                   remoteBusBridge.pending == nil, remoteBusBridge.action == nil else { return }
                             let remoteID = activeVillageContext.remoteParticipantID
                             if let remoteID {
                                 guard visitedVillageAvailable,
                                       let requestID = remoteBusBridge.beginPreview(
                                        destinationID: remoteID, origin: id, generation: mapGeneration),
                                       multiplayer.sendVisitorTransfer(.busPreviewRequest(requestID, id),
                                                                       destinationID: remoteID) else {
                                     remoteBusBridge.clearPreview()
                                     walk.showNotice(preferences.text("walk.bus.unavailable"))
                                     return
                                 }
                             }
                             walkBusSelection = WalkBusSelection(stopID: id, position: position,
                                                                 generation: controller.gameGeneration,
                                                                 remoteParticipantID: remoteID)
                         },
                         onWalkTrainBoard: { villageID in
                             guard mapGeneration == controller.gameGeneration, sceneRevision == mapSceneRevision,
                                   trainTravel == nil, walk.isActive, !hasPopup,
                                   !walkInteractionActive, !walkSchoolBellActive, walkGathering.id == nil,
                                   walk.mountedHorse == nil, canTakeTrainWithVisitorAction,
                                   remoteBusBridge.pending == nil, remoteBusBridge.action == nil else { return }
                             if let villageID {
                                 guard multiplayer.railConnection?.villages.contains(where: {
                                     $0.participantID == villageID && $0.isConnected
                                 }) == true else { return }
                             }
                             trainBoardOriginID = villageID ?? visitedVillageID
                             showTrainBoard = true
                         },
                         fairLocalAllowed: fairLocalAllowed,
                         fairVisitAllowed: fairVisitAllowed,
                         remoteFairReplies: remoteFairBridge.pendingReplies,
                         onFairAdmission: { site, day in
                             guard fairVisitAllowed, mapGeneration == controller.gameGeneration,
                                   sceneRevision == mapSceneRevision, walk.isActive,
                                   trainTravel == nil, !hasPopup else { return .unavailable }
                             if let destination = activeVillageContext.remoteParticipantID {
                                 switch queueRemoteFairAction(.admission, destinationID: destination, destinationDay: day,
                                                              generation: mapGeneration, sceneRevision: sceneRevision) {
                                 case .success(let pending): return .pending(pending.id, sent: pending.sent)
                                 case .failure(.saveFailed): return .saveFailed
                                 case .failure: return .unavailable
                                 }
                             }
                             return controller.admitLocalFairVisitor(site: site, day: day,
                                                                     expectedGeneration: mapGeneration)
                         },
                         confirmFairAdmission: { attempt in
                             guard fairVisitAllowed, walk.isActive, !hasPopup,
                                   let price = activeSnapshot.fair?.admissionPrice else {
                                 walk.showNotice(preferences.text("fair.entry.unavailable"))
                                 return
                             }
                             guard activeSnapshot.fair?.isOpen == true else {
                                 walk.showNotice(preferences.text("fair.entry.closed"))
                                 return
                             }
                             confirmation = InWindowConfirmation(
                                 title: preferences.text("fair.entry.title"),
                                 message: activeVillageContext.isLocal
                                    ? AppLocalization.format("fair.entry.prompt", language: preferences.language,
                                                             String(price))
                                    : preferences.text("fair.entry.remote"),
                                 actionTitle: preferences.text("fair.entry.action"),
                                 action: {
                                     showFairAdmissionResult(attempt())
                                 })
                         },
                         onFairAdmissionResult: { result in
                             showFairAdmissionResult(result)
                         },
                         onFairEviction: { safe in
                             DispatchQueue.main.async {
                                 walk.showNotice(preferences.text(safe ? "fair.entry.exit" : "fair.entry.exitFailed"))
                             }
                         },
                         onFairRideStart: { attraction, site, day in
                             guard fairVisitAllowed, mapGeneration == controller.gameGeneration,
                                   sceneRevision == mapSceneRevision, walk.isActive,
                                   trainTravel == nil, !hasPopup, !walkInteractionActive,
                                   !walkSchoolBellActive, walkGathering.id == nil,
                                   walk.mountedHorse == nil else { return .unavailable }
                             if let destination = activeVillageContext.remoteParticipantID {
                                 switch queueRemoteFairAction(.ride(attraction), destinationID: destination, destinationDay: day,
                                                              generation: mapGeneration, sceneRevision: sceneRevision) {
                                 case .success(let pending): return .pending(pending.id, sent: pending.sent)
                                 case .failure(.saveFailed): return .saveFailed
                                 case .failure: return .unavailable
                                 }
                             }
                             return controller.startLocalFairRide(attraction, site: site, day: day,
                                                                  expectedGeneration: mapGeneration)
                         },
                         onFairRideResult: { result in
                             let key: String
                             switch result {
                             case .started: key = "fair.ride.started"
                             case .closed: key = "fair.entry.closed"
                             case .unavailable: key = "fair.entry.unavailable"
                             case .saveFailed: key = "fair.ride.saveFailed"
                             case .pending(_, let sent): key = sent ? "walk.stock.pending" : "walk.transfer.unknown"
                             }
                             walk.showNotice(preferences.text(key))
                         },
                         onFairRideEnded: {
                             if controller.prepareRemoteFairRideRecovery() {
                                 multiplayer.resumeVisitorTransfers()
                             }
                         },
                         onFairFood: { side, site, day in
                             guard fairVisitAllowed, mapGeneration == controller.gameGeneration,
                                   sceneRevision == mapSceneRevision, walk.isActive,
                                   trainTravel == nil, !hasPopup, !walkInteractionActive,
                                   !walkSchoolBellActive, walkGathering.id == nil,
                                   walk.mountedHorse == nil else { return .unavailable }
                             if let destination = activeVillageContext.remoteParticipantID {
                                 switch queueRemoteFairAction(.food(side), destinationID: destination, destinationDay: day,
                                                              generation: mapGeneration, sceneRevision: sceneRevision) {
                                 case .success(let pending): return .pending(pending.id, sent: pending.sent)
                                 case .failure(.saveFailed): return .saveFailed
                                 case .failure: return .unavailable
                                 }
                             }
                             return controller.serveLocalFairFood(side, site: site, day: day,
                                                                  expectedGeneration: mapGeneration)
                         },
                         onFairFoodResult: { result in
                             let key: String
                             switch result {
                             case .served: key = "fair.food.served"
                             case .closed: key = "fair.entry.closed"
                             case .unavailable: key = "fair.food.unavailable"
                             case .saveFailed: key = "fair.food.saveFailed"
                             case .pending(_, let sent): key = sent ? "walk.stock.pending" : "walk.transfer.unknown"
                             }
                             walk.showNotice(preferences.text(key))
                         },
                         onWalkBusStep: {
                             if let remoteID = activeVillageContext.remoteParticipantID {
                                 guard remoteBusBridge.destinationID == remoteID,
                                       remoteBusBridge.action?.phase == .waiting,
                                       let rideID = remoteBusBridge.rideID else { return !busRideLocked }
                                 guard remoteBusBridge.pending == nil else { return false }
                                 if !sendRemoteBusCommand(.cancel(rideID: rideID), destinationID: remoteID) {
                                     let message = preferences.text("walk.bus.unavailable")
                                     if walk.notice != message { walk.showNotice(message) }
                                 }
                                 return false
                             }
                             guard case .bus(let action) = controller.snapshot.visitorAction,
                                   action.phase == .waiting else { return !busRideLocked }
                             return controller.cancelVisitorBusWait(expectedGeneration: mapGeneration)
                         },
                         onWalkBusEnd: { phase in
                             guard mapGeneration == controller.gameGeneration else { return false }
                             if let remoteID = activeVillageContext.remoteParticipantID {
                                 guard remoteBusBridge.destinationID == remoteID,
                                       let rideID = remoteBusBridge.rideID else { return false }
                                 guard remoteBusBridge.pending == nil else { return false }
                                 if !sendRemoteBusCommand(.finish(rideID: rideID), destinationID: remoteID) {
                                     let message = preferences.text("walk.bus.unavailable")
                                     if walk.notice != message { walk.showNotice(message) }
                                 }
                                 return false
                             }
                             guard let completed = controller.acknowledgeVisitorBusEnd(expectedGeneration: mapGeneration) else {
                                 walk.showNotice(preferences.text("walk.bus.unavailable"))
                                 return false
                             }
                             if phase == .originRemoved || phase == .destinationRemoved {
                                 walk.showNotice(preferences.text("walk.bus.removed"))
                             } else if phase == .arrived {
                                 let elsewhere = completed.arrivalStopID.map { $0 != completed.destinationStopID } ?? false
                                 walk.showNotice(preferences.text(elsewhere ? "walk.bus.arrivedElsewhere" : "walk.bus.arrived"))
                             }
                             return true
                         },
                         onWalkBusExitFailure: {
                             walk.showNotice(preferences.text("walk.bus.exitUnavailable"))
                         },
                         onWalkHotel: {
                             guard mapGeneration == controller.gameGeneration, sceneRevision == mapSceneRevision,
                                   trainTravel == nil, visitedVillageAvailable, walk.isActive,
                                   !hasPopup, !walkInteractionActive else {
                                 walk.showNotice(preferences.text("hotel_unavailable"))
                                 return
                             }
                             if let remoteID = activeVillageContext.remoteParticipantID {
                                 guard snapshot.visitorAction == nil,
                                       requestRemoteHotelAction(.move(.lounge), participantID: remoteID,
                                                                generation: mapGeneration) else {
                                     walk.showNotice(preferences.text("hotel_unavailable"))
                                     return
                                 }
                             } else if case .failure = controller.moveVisitorInHotel(
                                to: .lounge, expectedGeneration: mapGeneration) {
                                 walk.showNotice(preferences.text("hotel_unavailable"))
                             }
                         },
                         onWalkBuilding: openWalkBuilding,
                         onWalkCastleEntryFailure: { failure in
                             switch failure {
                             case .bridgeNotOpen:
                                 walk.showNotice(preferences.text("map.bridge.notFullyOpen"))
                             case .notAtApproach:
                                 walk.showNotice(preferences.text("map.bridge.goToNearEnd"))
                             }
                         },
                         onWalkEntranceFailure: {
                             walk.showNotice(preferences.text("map.walk.clickEntrance"))
                         },
                         onOpenBridge: {
                             openBridgeFromLever()
                         },
                         onWalkModeChange: { active in
                             if active {
                                 DispatchQueue.main.async {
                                     if mapGeneration == controller.gameGeneration && sceneRevision == mapSceneRevision {
                                         nextWalkStart = nil
                                     }
                                 }
                             } else if sceneRevision == mapSceneRevision {
                                 finishWalkMode(expectedGeneration: mapGeneration,
                                                preserveVisitorAction: !activeVillageContext.isLocal)
                             }
                         },
                         walkInteractionAllowed: walkViewAllowed && !busRideLocked,
                         busLookAllowed: walkViewAllowed,
                         beginWalkInteraction: {
                             guard activeVillageContext.isLocal || visitedVillageSnapshot != nil else { return nil }
                             return beginWalkInteraction(buildingID: nil, allowsLiveClock: true)
                         },
                         beginWalkSchoolBell: beginWalkSchoolBell,
                         beginWalkGathering: beginWalkGathering,
                         onGatheringTooFar: {
                             walk.showNotice(preferences.text("map.walk.nearResource"))
                         },
                         onGatheringUnavailable: {
                             let generation = controller.gameGeneration
                             DispatchQueue.main.async {
                                 guard generation == controller.gameGeneration, walk.isActive,
                                       walk.castleRoom == nil, walk.marketID == nil,
                                       walk.buildingID == nil, !hasPopup else { return }
                                 walk.showNotice(preferences.text("map.resource.unavailable"))
                             }
                         },
                         onGatheringWalkedAway: {
                             walk.showNotice(AppLocalization.string(
                                 "Verzamelen is onderbroken; er is niets verzameld.",
                                 language: preferences.language))
                         },
                         cancelStaleGathering: {
                             guard controller.remoteVisitorGatheringDestinationID ==
                                    activeVillageContext.remoteParticipantID,
                                   sceneRevision == mapSceneRevision,
                                   mapGeneration == controller.gameGeneration else { return }
                             if !controller.cancelVisitorGathering(expectedGeneration: mapGeneration) {
                                 walk.showNotice(preferences.text("map.gather.staleNotSaved"))
                             }
                         },
                         reportOutdoorPlacement: { projection in
                             guard activeVillageContext.isLocal, sceneRevision == mapSceneRevision else { return }
                             controller.reportOutdoorPlacement(projection, expectedGeneration: mapGeneration)
                         },
                         onWalkSearchItem: { id in
                             completeWalkSearchItem(id: id, buildingID: nil, floor: nil,
                                                    generation: mapGeneration)
                         },
                         onWalkAnimalInteraction: { id, position in
                             guard mapGeneration == controller.gameGeneration, walk.isActive,
                                   walk.castleRoom == nil, walk.marketID == nil, walk.buildingID == nil else { return }
                             if let destinationID = activeVillageContext.remoteParticipantID {
                                 queueRemoteScavengerAction(
                                     .animal, targetID: id, destinationID: destinationID, generation: mapGeneration,
                                     contextIsValid: {
                                         visitedVillageSnapshot?.animals.contains {
                                             $0.id == id && $0.position == position
                                         } == true && walk.isActive && walk.buildingID == nil
                                     })
                                 return
                             }
                             switch controller.completeWalkAnimal(animalID: id, expectedGeneration: mapGeneration,
                                                                  expectedPosition: position) {
                             case .success(nil): break
                             case .success(let result?):
                                 let (_, saved) = result
                                 if !saved {
                                     walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
                                 }
                             case .failure:
                                 walk.showNotice(preferences.text("hunt.generationUnavailable"))
                             }
                         },
                         interiorVisible: section != .map || walk.castleRoom != nil || walk.marketID != nil ||
                             walk.buildingID != nil || walkHotelInteriorPresented || trainTravel != nil ||
                             !visitedVillageAvailable,
                         telephoneBoothPositions: telephoneBoothPositions,
                         telephoneResidentID: telephoneCall?.participantID == activeVillageContext.remoteParticipantID
                            ? telephoneCall?.activeResidentID(
                             selectedID: walkResidentID, begunID: walkConversationResidentID,
                             in: activeSnapshot, generation: controller.gameGeneration, walking: walk.isActive) : nil)
                    .id("\(mapGeneration):\(sceneRevision)")
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(alignment: .bottomLeading) {
                        Group {
                            if walk.isActive && !busRideLocked && !walkHotelInteriorPresented {
                                WalkControls(walk: walk, language: preferences.language,
                                             zoom: $walkFieldOfView, exit: exitWalk,
                                             leaveBuilding: leaveWalkCastle)
                            } else if !walk.isActive {
                                mapControls
                            }
                        }.padding(10)
                    }
                    .overlay(alignment: .center) {
                        if walkHotelInteriorPresented, let hotelSnapshot = walkHotelSnapshot,
                           let hotel = activeSnapshot.hotel {
                            WalkHotelInterior(
                                snapshot: hotelSnapshot, generation: mapGeneration, style: visualStyle,
                                isSleeping: controller.isHotelSleeping ||
                                    controller.isWaitingForMultiplayerHotelSleep,
                                floorCount: hotel.floorCount(connectedPlayerCount: multiplayer.connectedPlayerCount),
                                isRemote: activeVillageContext.remoteParticipantID != nil,
                                requestPending: !activeVillageContext.isLocal && remoteHotelBridge.pending != nil,
                                requestFailure: activeVillageContext.isLocal ? nil : remoteHotelBridge.lastError,
                                language: preferences.language, fieldOfView: $walkFieldOfView, walk: walk,
                                inputEnabled: section == .map && !hasPopup && !walkInteractionActive &&
                                    (activeVillageContext.isLocal || remoteHotelBridge.pending == nil),
                                book: { generation in
                                    guard generation == controller.gameGeneration else { return false }
                                    if let remoteID = activeVillageContext.remoteParticipantID {
                                        return requestRemoteHotelAction(.book, participantID: remoteID,
                                                                        generation: generation)
                                    }
                                    if controller.remoteVisitorHotelClaim != nil {
                                        multiplayer.refreshRemoteHotelBookingClaim()
                                    }
                                    switch controller.bookVisitorHotel(
                                        expectedGeneration: generation,
                                        connectedPlayerCount: multiplayer.connectedPlayerCount
                                    ) {
                                    case .success:
                                        return true
                                    case .failure(.saveFailed):
                                        walk.showNotice(WalkCommerceText.message(
                                            .saveFailed, language: preferences.language))
                                        return false
                                    case .failure:
                                        return false
                                    }
                                },
                                move: { location, generation in
                                    guard generation == controller.gameGeneration else { return false }
                                    if let remoteID = activeVillageContext.remoteParticipantID {
                                        return requestRemoteHotelAction(.move(location), participantID: remoteID,
                                                                        generation: generation)
                                    }
                                    switch controller.moveVisitorInHotel(
                                        to: location, expectedGeneration: generation) {
                                    case .success:
                                        return true
                                    case .failure(.saveFailed):
                                        walk.showNotice(WalkCommerceText.message(
                                            .saveFailed, language: preferences.language))
                                        return false
                                    case .failure:
                                        return false
                                    }
                                },
                                sleep: { generation in
                                    guard generation == controller.gameGeneration else { return false }
                                    if let remoteID = activeVillageContext.remoteParticipantID {
                                        return requestRemoteHotelAction(.sleep, participantID: remoteID,
                                                                        generation: generation)
                                    }
                                    if multiplayer.hasPlayablePeers {
                                        guard !multiplayer.isMultiplayerHotelSleepStarted else { return false }
                                        guard controller.prepareVisitorHotelSleep(
                                            expectedGeneration: generation) else { return false }
                                        guard multiplayer.reportLocalHotelSleepReady(true) else {
                                            controller.stopMultiplayerHotelSleep(expectedGeneration: generation)
                                            return false
                                        }
                                        return true
                                    }
                                    switch controller.sleepVisitorHotel(expectedGeneration: generation) {
                                    case .success:
                                        return true
                                    case .failure(.saveFailed):
                                        walk.showNotice(WalkCommerceText.message(
                                            .saveFailed, language: preferences.language))
                                        return false
                                    case .failure:
                                        return false
                                    }
                                },
                                leave: {}
                            )
                            .environmentObject(preferences)
                        }
                    }
                    .overlay(alignment: .center) {
                        if walk.isActive, case .bus(let action) = activeSnapshot.visitorAction,
                           action.phase == .waiting {
                            let preview = activeVillageContext.isLocal
                                ? try? controller.visitorBusPreview(originStopID: action.originStopID).get()
                                : remoteBusBridge.preview
                            if let preview {
                                Text(AppLocalization.format("walk.bus.wait", language: preferences.language,
                                    Int64(ceil(preview.arrivalMinutes))))
                                    .padding(12)
                                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                                    .allowsHitTesting(false)
                            } else if activeVillageContext.isLocal {
                                Text(preferences.text("walk.bus.unavailable"))
                                    .padding(12)
                                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                                    .allowsHitTesting(false)
                            }
                        } else if walk.isActive, case .bus(let action) = activeSnapshot.visitorAction,
                                  action.phase == .riding {
                            Text(preferences.text("walk.bus.riding"))
                                .padding(12)
                                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                                .allowsHitTesting(false)
                        } else if walk.isActive, walkGathering.id != nil,
                           case .gathering(let action) = snapshot.visitorAction {
                            let titleKey: String = {
                                switch action.kind {
                                case .tree: "gatheringWood"
                                case .iron: "gatheringIron"
                                case .stone: "gatheringStone"
                                case .plant: "plant"
                                case .wildAnimal: "gatheringWood"
                                }
                            }()
                            WalkGatheringProgressView(
                                title: AppLocalization.string(titleKey, language: preferences.language),
                                remainingMilliseconds: action.remainingMilliseconds,
                                durationMilliseconds: Balance.visitorGatheringDurationMilliseconds
                            )
                            .id(action.objectID)
                        } else if walk.isActive, let mounted = walk.mountedHorse {
                            VStack(spacing: 12) {
                                Text(mounted.name).font(.headline)
                                Button(preferences.text("walk.meadow.dismount")) {
                                    walk.meadowHorseAction = (id: mounted.horseID, action: .dismount)
                                }
                            }
                            .padding(20)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                            .shadow(radius: 10)
                        }
                    }
                if let id = followWorkerID {
                    HStack {
                        Text(AppLocalization.format("follow.worker.message", language: preferences.language, snapshot.workers.first(where: { $0.id == id })?.name ?? "—"))
                        Button(preferences.text("action.stop")) { followWorkerID = nil }
                    }.padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8)).padding(10)
                } else if followQueen {
                    HStack {
                        Text(AppLocalization.format("follow.queen.message", language: preferences.language, snapshot.queen.name))
                        Button(preferences.text("action.stop")) { followQueen = false }
                    }.padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8)).padding(10)
                }
                if let room = walk.castleRoom, visitedVillageAvailable,
                   activeVillageContext.isLocal || visitedVillageSnapshot != nil {
                    WalkCastleInteriorLayer(snapshot: activeSnapshot, style: visualStyle, room: room,
                                            fieldOfView: walkFieldOfView, walk: walk,
                                            language: preferences.language,
                                            selectResident: { id in
                                                walkResidentSource = .castle(id: activeSnapshot.castle.id, visitorRoom: room)
                                                walkResidentSceneIsCurrent = nil
                                                walkResidentID = id
                                                if let participantID = activeVillageContext.remoteParticipantID {
                                                    requestRemoteResidentInstructionPreview(
                                                        residentID: id, participantID: participantID,
                                                        generation: controller.gameGeneration)
                                                }
                                            },
                                            inputEnabled: section == .map && !hasPopup && !walkInteractionActive,
                                            openBridge: openBridgeFromLever)
                        .overlay(alignment: .bottomLeading) {
                            WalkControls(walk: walk, language: preferences.language,
                                         zoom: $walkFieldOfView, exit: exitWalk,
                                         leaveBuilding: leaveWalkCastle)
                                .padding(10)
                        }
                }
                if let marketID = walk.marketID, visitedVillageAvailable,
                   activeVillageContext.isLocal || visitedVillageSnapshot != nil {
                    WalkMarketInterior(controller: controller, walk: walk, snapshot: activeSnapshot,
                                       remoteParticipantID: activeVillageContext.remoteParticipantID,
                                       remotePreview: remoteMarketBridge.preview,
                                       refreshRemotePreview: {
                                           guard let participantID = activeVillageContext.remoteParticipantID else { return }
                                           refreshRemoteMarketPreview(participantID: participantID, marketID: marketID,
                                                                      generation: mapGeneration)
                                       },
                                       clearRemotePreview: { remoteMarketBridge.clear() },
                                       remoteBuy: { offer, quantity, day, foodKind, craftedSubtype, isCurrent in
                                           guard let participantID = activeVillageContext.remoteParticipantID else {
                                               return .failure(.contextChanged)
                                           }
                                           return requestRemoteMarketPurchase(
                                            offer, quantity: quantity, day: day, foodKind: foodKind,
                                            craftedSubtype: craftedSubtype, participantID: participantID,
                                            generation: mapGeneration, contextIsValid: isCurrent)
                                       },
                                       marketID: marketID,
                                       style: visualStyle, fieldOfView: $walkFieldOfView,
                                       generation: controller.gameGeneration,
                                       exitWalk: exitWalk,
                                       inputEnabled: section == .map && !hasPopup && !walkInteractionActive)
                        .id("\(controller.gameGeneration)-\(visitedVillageID ?? "local")-\(marketID)")
                }
                if let buildingID = walk.buildingID, visitedVillageAvailable,
                   activeVillageContext.isLocal || visitedVillageSnapshot != nil {
                    let walkGeneration = controller.gameGeneration
                    WalkBuildingInterior(controller: controller, generation: walkGeneration,
                                         snapshot: walkBuildingSnapshot, buildingID: buildingID,
                                         style: visualStyle,
                                         unavailableMeadowHorseIDs: unavailableActiveMeadowHorseIDs,
                                         fieldOfView: $walkFieldOfView,
                                         inputEnabled: section == .map && !hasPopup && walk.meadowHorseMenu == nil,
                                         interactionActive: walkInteractionActive,
                                         language: preferences.language, walk: walk,
                                         remoteParticipantID: activeVillageContext.remoteParticipantID,
                                         remoteTake: { acquisition, isCurrent in
                                             requestRemoteHouseStock(acquisition, generation: walkGeneration,
                                                                     contextIsValid: isCurrent)
                                         },
                                         completeSearchItem: { id, searchedBuildingID, floor in
                                             completeWalkSearchItem(
                                                 id: id, buildingID: searchedBuildingID, floor: floor,
                                                 generation: walkGeneration
                                             )
                                         },
                                         selectResident: { id, context, sceneIsCurrent in
                                             guard trainTravel == nil else { return }
                                             walkResidentSource = .building(context)
                                             walkResidentSceneIsCurrent = sceneIsCurrent
                                             walkResidentID = id
                                             if let participantID = activeVillageContext.remoteParticipantID {
                                                 requestRemoteResidentInstructionPreview(
                                                     residentID: id, participantID: participantID,
                                                     generation: controller.gameGeneration
                                                 )
                                             }
                                         },
                                         beginInteraction: {
                                             beginWalkInteraction(buildingID: buildingID, allowsLiveClock: true)
                                         },
                                         beginStorageInteraction: {
                                             beginWalkInteraction(buildingID: buildingID, allowsLiveClock: true)
                                         },
                                         multiplayerConnected: multiplayer.hasPlayablePeers,
                                         beginSchoolBell: beginWalkSchoolBell,
                                         onFarmAnimal: { id, type, index in
                                             guard walkGeneration == controller.gameGeneration, walk.isActive,
                                                   walk.buildingID == id else { return }
                                             if let destinationID = activeVillageContext.remoteParticipantID {
                                                 queueRemoteScavengerAction(
                                                     .farmAnimal(type, index), targetID: id,
                                                     destinationID: destinationID, generation: walkGeneration,
                                                     contextIsValid: {
                                                         walk.isActive && walk.buildingID == id
                                                     })
                                                 return
                                             }
                                             switch controller.completeWalkFarmAnimal(buildingID: id, farmType: type,
                                                                                      index: index, expectedGeneration: walkGeneration) {
                                             case .success(nil): break
                                             case .success(let result?):
                                                 let (_, saved) = result
                                                 if !saved {
                                                     walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
                                                 }
                                             case .failure:
                                                 walk.showNotice(preferences.text("hunt.generationUnavailable"))
                                             }
                                         },
                                         visitorInventory: controller.visitorInventory,
                                         craftingAvailable: walkCraftingAvailable,
                                         startCrafting: { id, product in
                                             startWalkCrafting(buildingID: id, product: product,
                                                               generation: walkGeneration)
                                         },
                                         stopCrafting: { stopWalkCrafting(generation: walkGeneration) },
                                         resumeCrafting: { resumeWalkCrafting(buildingID: buildingID,
                                                                             generation: walkGeneration) },
                                         exitWalk: exitWalk,
                                         leaveBuilding: { leaveWalkBuilding(expectedGeneration: walkGeneration) })
                        .id("\(controller.gameGeneration)-\(visitedVillageID ?? "local")-\(buildingID)")
                }
                if trainTravel == nil {
                    GeometryReader { geometry in
                        VStack(alignment: .trailing, spacing: 8) {
                            if visitedVillageAvailable &&
                                (activeVillageContext.isLocal || visitedVillageSnapshot != nil) &&
                                activeSnapshot.scavengerHuntEnabled {
                                if showScavengerHunt {
                                    WalkScavengerHuntPanel(
                                        hunt: activeSnapshot.scavengerHunt,
                                        isDaylight: !WorldCalendar.isNight(minute: min(
                                            Balance.minutesPerDay - 1,
                                            max(0, Int((activeSnapshot.dayProgress * Double(Balance.minutesPerDay)).rounded())))),
                                        workers: activeSnapshot.workers,
                                        animals: activeSnapshot.animals,
                                        coops: activeSnapshot.coops,
                                        buildings: activeSnapshot.buildings,
                                        onClose: {
                                            showScavengerHunt = false
                                            walk.requestInputFocus()
                                        })
                                }
                                WalkScavengerHuntButton(
                                    openQuestCount: activeSnapshot.scavengerHunt?.quests.filter { !$0.isCompleted }.count ?? 0,
                                    action: {
                                        showScavengerHunt.toggle()
                                        if !showScavengerHunt { walk.requestInputFocus() }
                                    })
                            }
                            if visitedVillageAvailable, let newspaper = activeSnapshot.newspaper {
                                WalkNewspaperButton {
                                    showNewspaper = true
                                }
                                .id("\(controller.gameGeneration)-\(visitedVillageID ?? "local")-\(newspaper.publicationDay)")
                            }
                            WalkBackpackButton(controller: controller, restoreInputFocus: {
                                walk.requestInputFocus()
                            })
                        }
                        .padding(8)
                        .frame(width: walk.isRidingCarriage
                               ? min(220, max(0, (geometry.size.width - WalkCastleInteriorLayer.carriagePopupWidth) / 2 - 32))
                               : 220, alignment: .trailing)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(.black.opacity(0.08), lineWidth: 1)
                        }
                        .disabled(walkInteractionActive || walkSchoolBellActive)
                        .padding(10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                }
                if let travel = trainTravel {
                    WalkTrainRideScene(localSnapshot: snapshot,
                                       remoteSnapshots: multiplayer.participantSnapshots,
                                       remoteTravellers: multiplayer.participantTravellers,
                                       travellerConnection: multiplayer.railConnection,
                                       connection: travel.connection, plan: travel.plan,
                                       positionX: trainPositionX, style: visualStyle,
                                       language: preferences.language, fieldOfView: walkFieldOfView,
                                       appearance: preferences.walkInteractionAppearance, walk: walk)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else if !visitedVillageAvailable {
                    Text(preferences.text("walk.train.unavailable"))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.regularMaterial)
                }
            }
            .environment(\.lanInterior, lanInteriorEnvironment)
        }
    }

    private func completeWalkSearchItem(id: ID, buildingID: ID?, floor: Int?, generation: Int) {
        guard generation == controller.gameGeneration, trainTravel == nil, walk.isActive,
              walk.castleRoom == nil, walk.marketID == nil, walk.buildingID == buildingID,
              !hasPopup, !pendingNewGame, !walkInteractionActive,
              !walkSchoolBellActive, walkGathering.id == nil else { return }
        if activeVillageContext.isLocal {
            guard let (_, saved) = controller.completeWalkSearchItem(
                id: id, expectedGeneration: generation, buildingID: buildingID, floor: floor
            ) else {
                walk.showNotice(preferences.text("hunt.generationUnavailable"))
                return
            }
            if !saved {
                walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
            }
            return
        }

        guard let destinationID = activeVillageContext.remoteParticipantID,
              remoteSearchContextIsCurrent(
                  id: id, buildingID: buildingID, floor: floor, destinationID: destinationID,
                  generation: generation
              ) else {
            walk.showNotice(preferences.text("hunt.itemUnavailable"))
            return
        }
        guard let pending = controller.pendingRemoteScavengerHuntSearches() else {
            walk.showNotice(preferences.text("hunt.generationUnavailable"))
            return
        }
        if pending.contains(where: {
            $0.destinationID == destinationID && $0.searchItemID == id
        }) {
            walk.showNotice(preferences.text("hunt.remotePending"))
            return
        }
        switch controller.queueRemoteScavengerHuntSearch(
            searchItemID: id, destinationID: destinationID, expectedGeneration: generation,
            contextIsValid: {
                remoteSearchContextIsCurrent(
                    id: id, buildingID: buildingID, floor: floor, destinationID: destinationID,
                    generation: generation
                )
            }
        ) {
        case .success(let request):
            if multiplayer.sendVisitorTransfer(.scavengerSearchRequest(request), destinationID: destinationID) {
                walk.showNotice(preferences.text("hunt.remotePending"))
            } else {
                walk.showNotice(preferences.text("walk.transfer.unknown"))
            }
        case .failure(.saveFailed):
            walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
        case .failure:
            walk.showNotice(preferences.text("hunt.itemUnavailable"))
        }
    }

    private func queueRemoteScavengerAction(
        _ action: RemoteScavengerHuntAction, targetID: ID, destinationID: String, generation: Int,
        contextIsValid: @escaping () -> Bool
    ) {
        if visitedVillageSnapshot?.scavengerHuntEnabled == false { return }
        func isCurrent() -> Bool {
            generation == controller.gameGeneration && contextIsValid() &&
                visitedVillageID == destinationID && visitedVillageAvailable &&
                visitedVillageSnapshot != nil && multiplayer.hasPlayablePeers &&
                !multiplayer.isClockSynchronizing &&
                multiplayer.sessionParticipantID == controller.activeGameID &&
                multiplayer.sessionGameGeneration == generation &&
                multiplayer.sessionVillages.contains {
                    $0.participantID == destinationID && $0.isConnected
                }
        }
        guard isCurrent(), let pending = controller.pendingRemoteScavengerHuntSearches() else {
            walk.showNotice(preferences.text("hunt.generationUnavailable"))
            return
        }
        guard !pending.contains(where: {
            $0.destinationID == destinationID && $0.searchItemID == targetID && $0.action == action
        }) else {
            walk.showNotice(preferences.text("hunt.remotePending"))
            return
        }
        switch controller.queueRemoteScavengerHuntSearch(
            searchItemID: targetID, destinationID: destinationID, action: action,
            expectedGeneration: generation, contextIsValid: isCurrent
        ) {
        case .success(let request):
            if !multiplayer.sendVisitorTransfer(.scavengerSearchRequest(request), destinationID: destinationID) {
                walk.showNotice(preferences.text("walk.transfer.unknown"))
            }
        case .failure(.saveFailed):
            walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
        case .failure:
            walk.showNotice(preferences.text("hunt.generationUnavailable"))
        }
    }

    private func remoteSearchContextIsCurrent(
        id: ID, buildingID: ID?, floor: Int?, destinationID: String, generation: Int
    ) -> Bool {
        guard generation == controller.gameGeneration, walk.isActive,
              trainTravel == nil,
              walk.buildingID == buildingID, walk.marketID == nil, walk.castleRoom == nil,
              visitedVillageID == destinationID, visitedVillageAvailable,
              multiplayer.hasPlayablePeers, !multiplayer.isClockSynchronizing,
              multiplayer.sessionParticipantID == controller.activeGameID,
              multiplayer.sessionGameGeneration == generation,
              multiplayer.sessionVillages.contains(where: {
                  $0.participantID == destinationID && $0.isConnected
              }),
              let item = visitedVillageSnapshot?.scavengerHunt?.searchItems.first(where: {
                  $0.id == id
              }) else { return false }
        return !item.isCollected && item.buildingID == buildingID && item.floor == floor &&
            item.position != nil
    }

    private func beginWalkGathering(_ object: GatherableView) -> WalkGatheringSession? {
        guard trainTravel == nil else { return nil }
        let destinationID = activeVillageContext.remoteParticipantID
        guard walk.isActive, walk.castleRoom == nil, walk.marketID == nil,
              walk.buildingID == nil, !hasPopup, !pendingNewGame,
              !walkInteractionActive, !walkSchoolBellActive, walkGathering.id == nil,
              !activeSnapshot.isGameOver, controller.failure == nil, controller.persistenceError == nil else { return nil }
        guard controller.visitorCommerceAvailable else {
            walk.showNotice(preferences.text("map.gather.unavailable"))
            return nil
        }
        let generation = controller.gameGeneration
        let interactionID = UUID()
        let gathering = walkGathering
        walkGathering.id = interactionID
        func remoteContextIsCurrent() -> Bool {
            guard let destinationID else { return activeVillageContext.isLocal }
            return visitedVillageID == destinationID &&
                visitedVillageSnapshot?.isGameOver == false &&
                multiplayer.localParticipantID == controller.activeGameID &&
                multiplayer.sessionParticipantID == controller.activeGameID &&
                multiplayer.sessionGameGeneration == generation &&
                !multiplayer.isClockSynchronizing &&
                multiplayer.sessionVillages.contains {
                    $0.participantID == destinationID && $0.isConnected
                }
        }
        let canStart: () -> Bool = {
            walk.isActive && walk.castleRoom == nil && walk.marketID == nil &&
                walk.buildingID == nil && section == .map && !hasPopup && !pendingNewGame &&
                !walkInteractionActive && remoteContextIsCurrent() &&
                activeSnapshot.gatherables.contains(object)
        }
        let currentSnapshot: () -> WorldSnapshot? = {
            guard gathering.id == interactionID, controller.gameGeneration == generation,
                  remoteContextIsCurrent(),
                  controller.failure == nil, controller.persistenceError == nil,
                  !controller.snapshot.isGameOver else { return nil }
            var current = controller.snapshot
            if destinationID != nil {
                guard let remote = visitedVillageSnapshot else { return nil }
                current.gatherables = remote.gatherables
            }
            return current
        }
        let remainingMilliseconds: Int
        // A saved action for another object or a leftover crafting action is
        // stale here; settle it automatically instead of blocking the visitor.
        if case .gathering(let action) = controller.snapshot.visitorAction,
           action.objectID != object.id || action.kind != object.kind ||
            controller.remoteVisitorGatheringDestinationID != destinationID {
            guard controller.cancelVisitorGathering(expectedGeneration: generation) else {
                walkGathering.id = nil
                walk.showNotice(preferences.text("map.gather.cancelNotSaved"))
                return nil
            }
        }
        if case .crafting = controller.snapshot.visitorAction {
            guard controller.remoteVisitorCraftingDestinationID == destinationID else {
                walkGathering.id = nil
                walk.showNotice(preferences.text("map.gather.unavailable"))
                return nil
            }
            stopVisitorCraftingIfNeeded(expectedGeneration: generation)
            if case .crafting = controller.snapshot.visitorAction {
                walkGathering.id = nil
                return nil
            }
        }
        guard walkGathering.id == interactionID, controller.gameGeneration == generation else { return nil }
        switch controller.snapshot.visitorAction {
        case .gathering(let action):
            remainingMilliseconds = action.remainingMilliseconds
        case .crafting, .bus:
            walkGathering.id = nil
            return nil
        case nil:
            guard controller.visitorInventory != nil else {
                walkGathering.id = nil
                walk.showNotice(preferences.text("map.gather.noBackpack"))
                return nil
            }
            let result: Result<Void, WalkGatheringFailure>
            if let destinationID {
                result = controller.beginRemoteVisitorGathering(
                    objectID: object.id, kind: object.kind, destinationID: destinationID,
                    expectedGeneration: generation, contextIsValid: canStart)
            } else {
                result = controller.beginVisitorGathering(
                    objectID: object.id, kind: object.kind, expectedGeneration: generation,
                    contextIsValid: canStart)
            }
            switch result {
            case .success:
                remainingMilliseconds = Balance.visitorGatheringDurationMilliseconds
            case .failure(let failure):
                walkGathering.id = nil
                walk.showNotice(AppLocalization.format("map.gather.startFailed", language: preferences.language, String(describing: failure)))
                return nil
            }
        }
        return WalkGatheringSession(
            snapshot: currentSnapshot,
            initialRemainingMilliseconds: remainingMilliseconds,
            registerClock: { remaining in
                let registered = controller.registerGatheringClock(
                    token: interactionID, generation: generation, object: object, remaining: remaining)
                if !registered {
                    walk.showNotice(preferences.text("map.gather.timerNotTracked"))
                }
                return registered
            },
            unregisterClock: { controller.unregisterGatheringClock(token: interactionID) },
            updateRemaining: { remaining in
                let saved = controller.updateVisitorGathering(
                    remainingMilliseconds: remaining, expectedGeneration: generation,
                    contextIsValid: { currentSnapshot() != nil })
                if !saved, gathering.id == interactionID, controller.gameGeneration == generation {
                    walk.showNotice(preferences.text("map.gather.progressNotSaved"))
                }
                return saved
            },
            complete: { selected in
                guard let current = currentSnapshot() else { return .cancelled }
                guard selected == object, current.gatherables.contains(object) else { return .unavailable }
                if let destinationID {
                    switch queueRemoteAcquisition(
                        .gathering(objectID: object.id, kind: object.kind),
                        participantID: destinationID, generation: generation,
                        contextIsValid: remoteContextIsCurrent
                    ) {
                    case .success:
                        return .success
                    case .failure(.contextChanged):
                        walk.showNotice(preferences.text("map.gather.situationChanged"))
                        return .cancelled
                    case .failure(.unavailable):
                        return .unavailable
                    case .failure(.saveFailed):
                        walk.showNotice(preferences.text("walk.transfer.saveError"))
                        return .cancelled
                    case .failure:
                        walk.showNotice(preferences.text("map.gather.unavailable"))
                        return .cancelled
                    }
                }
                switch controller.visitorGather(objectID: object.id, kind: object.kind,
                                                expectedGeneration: generation,
                                                contextIsValid: { currentSnapshot() != nil }) {
                case .success(let items):
                    let output = VisitorItemKind.allCases.compactMap { kind -> String? in
                        let count = items.filter { $0.kind == kind }.count
                        guard count > 0 else { return nil }
                        return "\(count) \(WalkCommerceText.item(kind, language: preferences.language))"
                    }.joined(separator: ", ")
                    if !output.isEmpty {
                        walk.showNotice(AppLocalization.format("gather.notice.result", language: preferences.language, output))
                    }
                    return .success
                case .failure(.engine(.objectUnavailable)):
                    return .unavailable
                case .failure(let failure):
                    let message: String
                    switch failure {
                    case .saveFailed:
                        message = preferences.text("map.gather.savedFailed")
                    case .engine(.inventoryUnavailable):
                        message = preferences.text("map.gather.backpackUnavailable")
                    case .contextChanged:
                        message = preferences.text("map.gather.situationChanged")
                    case .unavailable:
                        message = preferences.text("map.gather.unavailable")
                    case .engine(let error):
                        message = AppLocalization.format("map.gather.failed", language: preferences.language, String(describing: error))
                    }
                    walk.showNotice(message)
                    return .cancelled
                }
            },
            cancel: {
                if gathering.id == interactionID {
                    if !controller.cancelVisitorGathering(expectedGeneration: generation) {
                        walk.showNotice(preferences.text("map.gather.cancelNotSaved"))
                    }
                    gathering.id = nil
                }
            },
            release: {
                DispatchQueue.main.async {
                    guard gathering.id == interactionID,
                          controller.gameGeneration == generation else { return }
                    controller.suspendVisitorAction()
                    gathering.id = nil
                }
            })
    }

    /// Inside a workshop no gathering can be running and crafting elsewhere has
    /// been left; settle such saved actions so the visitor is never blocked.
    private func clearStaleVisitorAction(beforeCraftingIn buildingID: ID, expectedGeneration: Int) {
        guard expectedGeneration == controller.gameGeneration else { return }
        switch controller.snapshot.visitorAction {
        case .gathering:
            if controller.cancelVisitorGathering(expectedGeneration: expectedGeneration) {
                walkGathering.id = nil
            }
        case .crafting(let action) where controller.remoteVisitorCraftingDestinationID == nil &&
            action.buildingID != buildingID:
            stopVisitorCraftingIfNeeded(expectedGeneration: expectedGeneration)
        default:
            break
        }
    }

    private func beginWalkSchoolBell(schoolID: ID,
                                     context: WalkSchoolBell.Context) -> WalkSchoolBell.Session? {
        let destinationID = activeVillageContext.remoteParticipantID
        guard (destinationID == nil || visitedVillageSnapshot != nil),
              walk.isActive, !hasPopup, !pendingNewGame,
              !walkInteractionActive, walkGathering.id == nil, !walkSchoolBellActive,
              !activeSnapshot.isPaused, !activeSnapshot.isGameOver,
              controller.failure == nil, controller.persistenceError == nil,
              activeSnapshot.buildings.contains(where: { $0.id == schoolID && $0.type == .school }) else {
            return nil
        }
        switch context {
        case .exterior:
            guard section == .map, walk.castleRoom == nil, walk.marketID == nil,
                  walk.buildingID == nil else { return nil }
        case let .interior(buildingID, floor):
            guard (floor == 0 || floor == -1), buildingID == schoolID, walk.buildingID == buildingID,
                  walk.castleRoom == nil, walk.marketID == nil else { return nil }
        }

        let generation = controller.gameGeneration
        let sessionID = UUID()
        walkSchoolBellID = sessionID
        let isCurrent: () -> Bool = {
            guard walkSchoolBellID == sessionID, generation == controller.gameGeneration,
                  walk.isActive, !hasPopup, !pendingNewGame, !walkInteractionActive,
                  walkGathering.id == nil, !activeSnapshot.isPaused, !activeSnapshot.isGameOver,
                  activeVillageContext.remoteParticipantID == destinationID,
                  destinationID == nil || (visitedVillageID == destinationID && visitedVillageSnapshot != nil &&
                                           visitedVillageAvailable),
                  controller.failure == nil, controller.persistenceError == nil else { return false }
            switch context {
            case .exterior:
                return section == .map && walk.castleRoom == nil && walk.marketID == nil &&
                    walk.buildingID == nil
            case let .interior(buildingID, floor):
                return (floor == 0 || floor == -1) && buildingID == schoolID && walk.buildingID == buildingID &&
                    walk.castleRoom == nil && walk.marketID == nil
            }
        }
        let freshSnapshot: () -> WorldSnapshot? = {
            guard isCurrent() else { return nil }
            controller.tick()
            guard isCurrent() else { return nil }
            return activeSnapshot
        }
        return WalkSchoolBell.Session(generation: generation, snapshot: freshSnapshot,
                                      isCurrent: isCurrent, release: {
            DispatchQueue.main.async {
                if walkSchoolBellID == sessionID { walkSchoolBellID = nil }
            }
        }, onRung: {
            if let destinationID {
                queueRemoteScavengerAction(
                    .schoolBell, targetID: schoolID, destinationID: destinationID,
                    generation: generation, contextIsValid: isCurrent)
                return
            }
            switch controller.completeWalkSchoolBell(schoolID: schoolID, expectedGeneration: generation) {
            case .success(nil): break
            case .success(let result?):
                let (_, saved) = result
                if !saved {
                    walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
                }
            case .failure:
                walk.showNotice(preferences.text("hunt.generationUnavailable"))
            }
        })
    }

    private func beginWalkInteraction(buildingID: ID?, allowsLiveClock: Bool = false) -> (WorldSnapshot, () -> Void)? {
        guard trainTravel == nil, visitedVillageAvailable, walk.isActive, walk.castleRoom == nil, walk.marketID == nil,
              walk.buildingID == buildingID, !hasPopup, !walkInteractionActive, walkGathering.id == nil,
              !walkSchoolBellActive,
              !controller.snapshot.isGameOver, controller.failure == nil,
              controller.persistenceError == nil else { return nil }
        let generation = controller.gameGeneration
        let wasPaused = controller.snapshot.isPaused
        let liveClock = allowsLiveClock && multiplayer.hasPlayablePeers
        if !wasPaused && !liveClock { controller.togglePause() }
        guard controller.gameGeneration == generation,
              liveClock ? !controller.snapshot.isPaused : controller.snapshot.isPaused,
              !controller.snapshot.isGameOver else { return nil }
        let interactionID = UUID()
        walkInteractionID = interactionID
        return (activeSnapshot, {
            DispatchQueue.main.async {
                guard walkInteractionID == interactionID else { return }
                walkInteractionID = nil
                if !liveClock {
                    // A connection may have captured the interaction's temporary pause.
                    controller.restoreMultiplayerPauseBeforeWalkInteraction(
                        wasPaused, expectedGeneration: generation)
                }
                guard generation == controller.gameGeneration, !wasPaused, !liveClock,
                      controller.snapshot.isPaused, !controller.snapshot.isGameOver,
                      controller.failure == nil, controller.persistenceError == nil else { return }
                controller.togglePause()
            }
        })
    }

    private func renameWalkMeadowHorse(id: ID, name: String) {
        guard !name.isEmpty else {
            walk.showNotice(preferences.text("De naam mag niet leeg zijn."))
            return
        }
        guard name.count <= 20 else {
            walk.showNotice(preferences.text("De naam mag maximaal 20 tekens bevatten."))
            return
        }
        guard let destinationID = activeVillageContext.remoteParticipantID else {
            let result = controller.renameMeadowHorse(id: id, name: name)
            if case .success = result {
                walk.meadowHorseMenu = MeadowHorseMenu(
                    id: id, name: name, canSendHome: walk.meadowHorseMenu?.canSendHome ?? false)
            } else if let message = result.message {
                walk.showNotice(preferences.text(message))
            }
            return
        }
        let generation = controller.gameGeneration
        func isCurrent() -> Bool {
            generation == controller.gameGeneration && walk.isActive &&
                walk.meadowHorseMenu?.id == id && visitedVillageID == destinationID &&
                visitedVillageAvailable && visitedVillageSnapshot?.meadows.contains {
                    $0.horseIDs.contains(id)
                } == true && multiplayer.hasPlayablePeers && !multiplayer.isClockSynchronizing &&
                multiplayer.sessionParticipantID == controller.activeGameID &&
                multiplayer.sessionGameGeneration == generation
        }
        guard isCurrent(), let pending = controller.pendingRemoteVillageActions() else {
            walk.showNotice(preferences.text("walk.transfer.unknown"))
            return
        }
        guard !pending.contains(where: {
            guard $0.destinationID == destinationID,
                  case .renameMeadowHorse(let pendingID, _) = $0.action else { return false }
            return pendingID == id
        }) else {
            walk.showNotice(preferences.text("walk.stock.pending"))
            return
        }
        switch controller.queueRemoteVillageAction(
            destinationID: destinationID, action: .renameMeadowHorse(id: id, name: name),
            expectedGeneration: generation, contextIsValid: isCurrent
        ) {
        case .success(let request):
            if multiplayer.sendVisitorTransfer(.villageAction(request), destinationID: destinationID) {
                walk.showNotice(preferences.text("walk.stock.pending"))
            } else {
                walk.showNotice(preferences.text("walk.transfer.unknown"))
            }
        case .failure(.saveFailed):
            walk.showNotice(preferences.text("walk.transfer.saveError"))
        case .failure:
            walk.showNotice(preferences.text("walk.transfer.unknown"))
        }
    }

    private func openBridgeFromLever() {
        guard !hasPopup, !walkInteractionActive else { return }
        bridgeNotice = nil
        if activeSnapshot.castle.bridge == .open {
            let message = preferences.text("map.bridge.manualCloseUnavailable")
            if walk.isActive { walk.showNotice(message) } else { bridgeNotice = message }
            return
        }
        if let participantID = activeVillageContext.remoteParticipantID {
            let generation = controller.gameGeneration
            func contextIsCurrent() -> Bool {
                generation == controller.gameGeneration && walk.isActive &&
                    visitedVillageID == participantID && visitedVillageAvailable &&
                    visitedVillageSnapshot != nil && multiplayer.hasPlayablePeers &&
                    !multiplayer.isClockSynchronizing &&
                    multiplayer.sessionParticipantID == controller.activeGameID &&
                    multiplayer.sessionGameGeneration == generation
            }
            guard contextIsCurrent() else {
                walk.showNotice(preferences.text("map.bridge.cannotOpen"))
                return
            }
            switch controller.queueRemoteVillageAction(
                destinationID: participantID, action: .openCastleBridge,
                expectedGeneration: generation, contextIsValid: contextIsCurrent
            ) {
            case .success(let request):
                if !multiplayer.sendVisitorTransfer(.villageAction(request), destinationID: participantID) {
                    walk.showNotice(preferences.text("walk.transfer.unknown"))
                }
            case .failure(.saveFailed):
                walk.showNotice(preferences.text("walk.transfer.saveError"))
            case .failure:
                walk.showNotice(preferences.text("map.bridge.cannotOpen"))
            }
            return
        }
        switch controller.openCastleBridge(expectedGeneration: controller.gameGeneration) {
        case .success:
            break
        case .unavailable:
            if walk.isActive {
                walk.showNotice(preferences.text("map.bridge.cannotOpen"))
            } else {
                bridgeNotice = preferences.text("map.bridge.cannotOpen")
            }
        case .saveFailed:
            if walk.isActive {
                walk.showNotice(preferences.text("map.bridge.openSaveFailed"))
            } else {
                bridgeNotice = preferences.text("map.bridge.openSaveFailed")
            }
        }
    }

    private func requestRemoteHotelAction(_ action: LANHotelAction, participantID: String,
                                          generation: Int) -> Bool {
        guard generation == controller.gameGeneration, walk.isActive,
              visitedVillageID == participantID, visitedVillageSnapshot?.hotel != nil,
              multiplayer.localParticipantID == controller.activeGameID,
              multiplayer.sessionParticipantID == controller.activeGameID,
              multiplayer.sessionGameGeneration == controller.gameGeneration,
              controller.visitorCommerceAvailable,
              snapshot.visitorAction == nil, remoteHotelBridge.pending == nil else {
            return false
        }
        let requestID: UUID
        if case .book = action {
            switch controller.reserveRemoteVisitorHotelBooking(destinationID: participantID,
                                                               expectedGeneration: generation) {
            case .success(let claim):
                requestID = claim.requestID
            case .failure(.saveFailed):
                walk.showNotice(preferences.text("action.error.changeSave"))
                return false
            case .failure:
                multiplayer.refreshRemoteHotelBookingClaim()
                return false
            }
        } else {
            requestID = UUID()
        }
        guard multiplayer.requestRemoteHotelAction(
            action, destinationParticipantID: participantID, playerName: preferences.visitorName,
            requestID: requestID
        ) != nil else {
            if case .book = action { multiplayer.refreshRemoteHotelBookingClaim() }
            return false
        }
        remoteHotelBridge.start(action: action, participantID: participantID,
                                requestID: requestID, generation: generation)
        return true
    }

    private func sendRemoteBusCommand(_ command: RemoteVisitorBusCommand, destinationID: String) -> Bool {
        guard let sourceID = controller.activeGameID, sourceID == multiplayer.localParticipantID,
              multiplayer.sessionParticipantID == sourceID,
              multiplayer.sessionGameGeneration == controller.gameGeneration,
              visitedVillageID == destinationID, visitedVillageAvailable, walk.isActive else { return false }
        let request = RemoteVisitorBusRequest(requestID: UUID(), sourceID: sourceID,
                                              destinationID: destinationID, command: command)
        guard remoteBusBridge.begin(request, generation: controller.gameGeneration) else { return false }
        guard multiplayer.sendVisitorTransfer(.busCommand(request), destinationID: destinationID) else {
            remoteBusBridge.discardUnsent(request.requestID)
            return false
        }
        return true
    }

    private func updateRemoteBus() {
        if remoteBusBridge.expirePreviewIfNeeded() {
            walk.showNotice(preferences.text("walk.bus.unavailable"))
        }
        if let request = remoteBusBridge.retryPendingIfNeeded(),
           request.sourceID == controller.activeGameID, request.destinationID == visitedVillageID {
            if !multiplayer.sendVisitorTransfer(.busCommand(request), destinationID: request.destinationID) {
                walk.showNotice(preferences.text("walk.bus.unavailable"))
            }
        }
        if let destinationID = remoteBusBridge.destinationID,
           destinationID == visitedVillageID, visitedVillageAvailable,
           let action = remoteBusBridge.action, action.phase == .waiting,
           let requestID = remoteBusBridge.beginWaitPreview(generation: controller.gameGeneration),
           !multiplayer.sendVisitorTransfer(.busPreviewRequest(requestID, action.originStopID),
                                            destinationID: destinationID) {
            _ = remoteBusBridge.fail(requestID, from: destinationID)
            let message = preferences.text("walk.bus.unavailable")
            if walk.notice != message { walk.showNotice(message) }
        }
        guard let destinationID = remoteBusBridge.destinationID,
              destinationID == visitedVillageID, visitedVillageAvailable,
              let rideID = remoteBusBridge.rideID,
              let requestID = remoteBusBridge.beginStatus() else { return }
        if !multiplayer.sendVisitorTransfer(.busStatusRequest(requestID, rideID),
                                            destinationID: destinationID) {
            _ = remoteBusBridge.fail(requestID, from: destinationID)
        }
    }

    private func requestRemoteResidentGift(
        residentID: ID, itemIDs: [ID], participantID: String, generation: Int,
        contextIsValid: @escaping () -> Bool
    ) async -> Result<WalkAroundConversationBackend.GiftResult, WalkCommerceFailure> {
        guard residentID > 0, !itemIDs.isEmpty, Set(itemIDs).count == itemIDs.count else {
            return .failure(.engine(.invalidQuantity))
        }
        guard contextIsValid() else { return .failure(.contextChanged) }
        guard let inventory = controller.visitorInventory else {
            return .failure(.engine(.inventoryUnavailable))
        }
        let requestedIDs = Set(itemIDs)
        let items = inventory.filter { requestedIDs.contains($0.id) }
        guard items.count == itemIDs.count else { return .failure(.engine(.itemNotFound)) }
        let requestID = UUID()
        let queued = queueRemoteAcquisition(
            .residentGift(residentID: residentID, items: items),
            participantID: participantID, generation: generation, requestID: requestID,
            contextIsValid: contextIsValid)
        if case .failure(let failure) = queued { return .failure(failure) }
        while !Task.isCancelled {
            guard generation == controller.gameGeneration,
                  let status = controller.remoteVisitorGiftStatus(
                    requestID: requestID, destinationID: participantID, expectedGeneration: generation
                  ) else { return .success(.pending) }
            switch status {
            case .delivered: return .success(.delivered)
            case .rejected(let error): return .failure(.engine(error))
            case .unknown: return .failure(.unavailable)
            case .pending: break
            }
            guard contextIsValid() else {
                return .success(.pending)
            }
            do {
                try await Task.sleep(nanoseconds: 50_000_000)
            } catch {
                return .success(.pending)
            }
        }
        return .success(.pending)
    }

    private func requestRemoteHouseStock(
        _ acquisition: RemoteVisitorAcquisition, generation: Int, contextIsValid: @escaping () -> Bool
    ) -> Result<Void, WalkCommerceFailure> {
        guard let participantID = activeVillageContext.remoteParticipantID else {
            return .failure(.contextChanged)
        }
        let storageID: ID
        let isCoop: Bool
        switch acquisition {
        case .houseStock(let id, _, _, _, _), .houseDeposit(let id, _):
            storageID = id
            isCoop = false
        case .coopStock(let id, _), .coopDeposit(let id, _):
            storageID = id
            isCoop = true
        default:
            return .failure(.contextChanged)
        }
        func isCurrent() -> Bool {
            generation == controller.gameGeneration && contextIsValid() &&
                visitedVillageID == participantID && visitedVillageAvailable && multiplayer.hasPlayablePeers &&
                (isCoop
                    ? visitedVillageSnapshot?.coops.contains(where: { $0.buildingID == storageID }) == true
                    : visitedVillageSnapshot?.houses.contains(where: { $0.id == storageID }) == true) &&
                multiplayer.localParticipantID == controller.activeGameID &&
                multiplayer.sessionParticipantID == controller.activeGameID &&
                multiplayer.sessionGameGeneration == generation &&
                !multiplayer.isClockSynchronizing &&
                multiplayer.sessionVillages.contains {
                    $0.participantID == participantID && $0.isConnected
                }
        }
        guard isCurrent(), let requests = controller.pendingRemoteVisitorAcquisitions() else {
            return .failure(.unavailable)
        }
        guard !requests.contains(where: {
            guard $0.destinationID == participantID else { return false }
            switch $0.acquisition {
            case .houseStock(let id, _, _, _, _), .houseDeposit(let id, _):
                return !isCoop && id == storageID
            case .coopStock(let id, _), .coopDeposit(let id, _):
                return isCoop && id == storageID
            case .purchase, .residentGift, .gathering, .crafting:
                return false
            }
        }) else { return .failure(.unavailable) }
        return queueRemoteAcquisition(acquisition, participantID: participantID,
                                      generation: generation, contextIsValid: isCurrent)
    }

    private func queueReadyRemoteCraft() {
        guard controller.visitorCraftingAvailable,
              let visitorID = controller.activeGameID,
              let destinationID = controller.remoteVisitorCraftingDestinationID,
              case .crafting(let action) = controller.snapshot.visitorAction,
              let skillLevel = action.skillLevel,
              let duration = action.durationMinutes,
              action.elapsedWorkMinutes == duration else { return }
        let generation = controller.gameGeneration
        let acquisition = RemoteVisitorAcquisition.crafting(
            buildingID: action.buildingID, product: action.product,
            skillLevel: skillLevel, buildingLevel: action.buildingLevel,
            castleLevel: action.castleLevel, inputs: action.reservedInputs
        )
        switch queueRemoteAcquisition(
            acquisition, participantID: destinationID, generation: generation,
            contextIsValid: {
                controller.gameGeneration == generation &&
                    controller.activeGameID == visitorID &&
                    controller.remoteVisitorCraftingDestinationID == destinationID &&
                    controller.snapshot.visitorAction == .crafting(action)
            }
        ) {
        case .success:
            break
        case .failure(.saveFailed):
            bridgeNotice = preferences.text("walk.transfer.saveError")
        case .failure(.contextChanged):
            break
        case .failure:
            bridgeNotice = preferences.text("walk.transfer.unknown")
        }
    }

    private func queueRemoteAcquisition(
        _ acquisition: RemoteVisitorAcquisition, participantID: String, generation: Int,
        requestID: UUID = UUID(),
        contextIsValid: @escaping () -> Bool
    ) -> Result<Void, WalkCommerceFailure> {
        switch controller.queueRemoteVisitorAcquisition(
            requestID: requestID, destinationID: participantID, acquisition: acquisition,
            expectedGeneration: generation, contextIsValid: contextIsValid
        ) {
        case .success(let request):
            if !multiplayer.sendVisitorTransfer(.request(request), destinationID: participantID) {
                bridgeNotice = preferences.text("walk.transfer.unknown")
            }
            return .success(())
        case .failure(.contextChanged): return .failure(.contextChanged)
        case .failure(.unavailable): return .failure(.unavailable)
        case .failure(.saveFailed): return .failure(.saveFailed)
        case .failure(.engine(let error)):
            switch error {
            case .commerce(let commerce): return .failure(.engine(commerce))
            case .inventoryUnavailable: return .failure(.engine(.inventoryUnavailable))
            case .gameOver: return .failure(.engine(.gameOver))
            case .simulationFailed: return .failure(.engine(.simulationFailed))
            case .arithmeticOverflow: return .failure(.engine(.arithmeticOverflow))
            case .invalidRequest, .requestConflict, .deliveryNotFound: return .failure(.unavailable)
            }
        }
    }

    private func refreshRemoteMarketPreview(participantID: String, marketID: ID, generation: Int) {
        guard generation == controller.gameGeneration, walk.isActive, walk.marketID == marketID,
              visitedVillageID == participantID, visitedVillageAvailable,
              multiplayer.sessionParticipantID == controller.activeGameID,
              multiplayer.sessionGameGeneration == generation, !multiplayer.isClockSynchronizing,
              let requestID = remoteMarketBridge.begin(
                participantID: participantID, marketID: marketID, generation: generation) else { return }
        if !multiplayer.sendVisitorTransfer(.marketPreviewRequest(requestID, marketID),
                                            destinationID: participantID) {
            remoteMarketBridge.fail(requestID)
        }
    }

    private func requestRemoteMarketPurchase(
        _ offer: VisitorMarketOffer, quantity: Int, day: Int, foodKind: FoodKind?,
        craftedSubtype: CraftedProductSubtype?, participantID: String,
        generation: Int, contextIsValid: @escaping () -> Bool
    ) -> Result<Void, WalkCommerceFailure> {
        func isCurrent() -> Bool {
            generation == controller.gameGeneration && contextIsValid() && walk.isActive &&
                walk.marketID == offer.marketID && visitedVillageID == participantID &&
                visitedVillageAvailable && visitedVillageSnapshot?.day == day &&
                remoteMarketBridge.preview?.day == day &&
                remoteMarketBridge.preview?.offers?.contains(offer) == true &&
                multiplayer.localParticipantID == controller.activeGameID &&
                multiplayer.sessionParticipantID == controller.activeGameID &&
                multiplayer.sessionGameGeneration == generation && !multiplayer.isClockSynchronizing &&
                multiplayer.sessionVillages.contains {
                    $0.participantID == participantID && $0.isConnected
                }
        }
        guard isCurrent(), let requests = controller.pendingRemoteVisitorAcquisitions() else {
            return .failure(.unavailable)
        }
        guard !requests.contains(where: {
            guard $0.destinationID == participantID,
                  case .purchase(let marketID, _, _, _, _, _, _, _, _) = $0.acquisition else { return false }
            return marketID == offer.marketID
        }) else { return .failure(.unavailable) }
        let acquisition = RemoteVisitorAcquisition.purchase(
            marketID: offer.marketID, stall: offer.stall, sellerID: offer.sellerID,
            item: offer.item, price: offer.price, quantity: quantity,
            subtype: craftedSubtype, foodKind: foodKind, expectedDay: day)
        return queueRemoteAcquisition(acquisition, participantID: participantID,
                                      generation: generation, contextIsValid: isCurrent)
    }

    private func openWalkBuilding(_ id: ID) {
        guard trainTravel == nil, visitedVillageAvailable, walk.isActive else { return }
        if !activeVillageContext.isLocal {
            guard let remote = visitedVillageSnapshot else {
                walk.showNotice(preferences.text("walk.remote.unavailable"))
                return
            }
            if id == remote.castle.id {
                guard remote.castle.bridge == .open else {
                    walk.showNotice(preferences.text("map.bridge.notFullyOpen"))
                    return
                }
                walk.enterCastle()
            } else if remote.houses.contains(where: { $0.id == id }) {
                walk.enterBuilding(id)
            } else if remote.buildings.contains(where: { $0.id == id && $0.type == .market }) {
                walk.enterMarket(id)
            } else if remote.buildings.contains(where: { $0.id == id }) ||
                        remote.meadows.contains(where: { $0.id == id }) {
                walk.enterBuilding(id)
            } else {
                walk.showNotice(preferences.text("walk.remote.unavailable"))
            }
            return
        }
        if id == snapshot.castle.id {
            guard snapshot.castle.bridge == .open else {
                walk.showNotice(preferences.text("map.bridge.notFullyOpen"))
                return
            }
            walk.enterCastle()
        } else if snapshot.buildings.contains(where: { $0.id == id && $0.type == .market }) {
            walk.enterMarket(id)
        } else if snapshot.meadows.contains(where: { $0.id == id }) ||
                    snapshot.houses.contains(where: { $0.id == id }) ||
                    snapshot.buildings.contains(where: { $0.id == id }) {
            walk.enterBuilding(id)
        } else {
            walk.showNotice(AppLocalization.string("Voor dit gebouw ontbreken nog echte kamerlocaties voor navigatie.", language: preferences.language))
        }
    }

    private func cancelConfirmation() {
        guard let request = confirmation else { return }
        confirmation = nil
        request.cancel()
    }

    private var headerTitle: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(snapshot.villageName ?? "—")
                .font(.title.bold())
                .fixedSize(horizontal: true, vertical: false)
                .hidden()
                .accessibilityHidden(true)
                .frame(minWidth: 260, minHeight: 32, alignment: .leading)
                .overlay(alignment: .leading) {
                    EditableTableName(name: snapshot.villageName ?? "—",
                                      enabled: controller.canRenameVillage && snapshot.villageName != nil,
                                      singleLine: true, saveOnOutsideClick: true) { draft in
                        let result = controller.renameVillage(draft)
                        multiplayer.updateLocalVillageName(controller.snapshot.villageName)
                        switch result {
                        case .emptyName, .nameTooLong:
                            return "Voer een naam met niet-lege tekst in (maximaal 20 tekens)."
                        default:
                            return result.message
                        }
                    }
                    .id(controller.gameGeneration)
                    .font(.title.bold())
                    .foregroundStyle(.indigo)
                }
            Text("\(preferences.text("clock.day.label")) \(snapshot.day) · \(preferences.text("simulatie"))").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var multiplayerIndicator: some View {
        if multiplayer.hasPlayablePeers {
            Label(preferences.text("settings.multi.indicator"), systemImage: "network")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var headerControls: some View {
        Group {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: seasonSymbol).foregroundStyle(seasonColor)
                    Text("\(preferences.text(snapshot.season.season.rawValue)) · \(preferences.text("season.day.label")) \(snapshot.season.dayInSeason)")
                }
                HStack(spacing: 5) {
                    Image(systemName: weatherSymbol).foregroundStyle(weatherColor)
                    Text(preferences.text(snapshot.season.weather.rawValue))
                    Image(systemName: "thermometer.medium").foregroundStyle(temperatureColor)
                    Text("\(snapshot.season.temperatureCelsius) °C").monospacedDigit()
                }
            }
            .font(.system(size: 16))
            .frame(height: 46, alignment: .topLeading)
            HStack(spacing: 5) {
                Image(systemName: "clock")
                VillageClock(snapshot: snapshot)
            }
            .font(.system(size: 32, weight: .semibold))
            .frame(height: 46, alignment: .topLeading)
            VStack(alignment: .leading, spacing: 3) {
                Spacer(minLength: 0)
                HStack(spacing: 3) {
                    ForEach([1.0, 2.0, 5.0, 20.0, 60.0], id: \.self) { speed in
                        Button("\(Int(speed))×") { controller.setSpeed(speed) }
                            .disabled(multiplayer.hasPlayablePeers || (walk.isActive && speed != 1))
                            .controlSize(.small)
                            .tint(snapshot.speed == speed ? .accentColor : .secondary)
                            .background(snapshot.speed == speed ? Color.accentColor.opacity(0.18) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 4))
                            .accessibilityLabel("\(preferences.text("Snelheid")) \(Int(speed))×")
                            .accessibilityAddTraits(snapshot.speed == speed ? .isSelected : [])
                    }
                    .disabled(multiplayer.hasPlayablePeers || walkResidentID != nil || choosingTelephoneResident ||
                              walkInteractionActive || walkSchoolBellActive)
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            .frame(height: 46, alignment: .topLeading)
            .overlay(alignment: .top) {
                HStack(spacing: 5) {
                    Button {
                        controller.togglePause()
                    } label: {
                        Image(systemName: snapshot.isPaused ? "play.fill" : "pause.fill")
                    }
                    .disabled(multiplayer.hasPlayablePeers || walkResidentID != nil || choosingTelephoneResident ||
                              walkInteractionActive || walkSchoolBellActive)
                    .accessibilityLabel(preferences.text(snapshot.isPaused ? "Verder" : "Pauze"))
                    .help(preferences.text(snapshot.isPaused ? "Verder" : "Pauze"))
                    Slider(value: Binding(
                        get: { snapshot.speed },
                        set: { controller.setSpeed($0) }
                    ), in: 1...60, step: 1)
                    .disabled(multiplayer.hasPlayablePeers || walk.isActive)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(preferences.text("Snelheid"))
                    Text("\(Int(snapshot.speed))×").monospacedDigit().frame(minWidth: 32, alignment: .trailing)
                }
            }
            Button {
                if showSettings {
                    if showGames || controller.activeGameID != nil { showSettings = false }
                } else {
                    showSettings = true
                }
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 46, height: 46)
                    .contentShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.secondary.opacity(0.5)))
            }
            .buttonStyle(.plain)
            .disabled(walkResidentID != nil || choosingTelephoneResident ||
                      walkInteractionActive || walkSchoolBellActive)
            .accessibilityLabel(preferences.text("settings.toolbar.label"))
            .help(preferences.text("settings.toolbar.label"))
            .frame(height: 46, alignment: .top)
        }
    }

    private var seasonSymbol: String {
        switch snapshot.season.season {
        case .spring: "leaf"
        case .summer: "sun.max.fill"
        case .autumn: "leaf.fill"
        case .winter: "snowflake"
        }
    }

    private var seasonColor: Color {
        switch snapshot.season.season {
        case .spring: .green
        case .summer: .yellow
        case .autumn: .orange
        case .winter: .blue
        }
    }

    private var weatherSymbol: String {
        switch snapshot.season.weather {
        case .sunny, .heatwave: "sun.max.fill"
        case .rain: "cloud.rain.fill"
        case .storm: "cloud.bolt.rain.fill"
        case .snow: "cloud.snow.fill"
        }
    }

    private var weatherColor: Color {
        switch snapshot.season.weather {
        case .sunny: .yellow
        case .heatwave: .red
        case .rain, .snow: .blue
        case .storm: .purple
        }
    }

    private var temperatureColor: Color {
        let temperature = snapshot.season.temperatureCelsius
        return temperature <= 0 ? .blue : (temperature < 15 ? .cyan : (temperature < 25 ? .orange : .red))
    }

    @ViewBuilder private var popupContent: some View {
        Group {
        if showNewspaper, visitedVillageAvailable, let newspaper = activeSnapshot.newspaper {
            WalkNewspaperView(issue: newspaper, snapshot: activeSnapshot, onClose: closeNewspaper)
        } else if let meadow = selectedMeadow {
            VStack(spacing: 12) {
                HStack {
                    Text(meadow.name).font(.title2)
                    Spacer()
                    PopupCloseButton { selectedMeadowID = nil }
                }
                MeadowInteriorScene(snapshot: snapshot, meadow: meadow, style: visualStyle,
                                    unavailableHorseIDs: unavailableActiveMeadowHorseIDs)
                    .frame(maxWidth: .infinity, minHeight: 360, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .padding(20)
        } else if showSettings {
            SettingsSheet(controller: controller, multiplayer: multiplayer, style: $visualStyle,
                          gameSelectionAlreadyPresented: showGames)
        } else if showTrainBoard {
            WalkTrainRoute(connection: multiplayer.railConnection,
                           originParticipantID: trainBoardOriginID ?? multiplayer.railConnection?.localParticipantID,
                           preferences: preferences,
                           depart: beginTrainTravel,
                           close: { showTrainBoard = false })
        } else if let selection = walkBusSelection {
            let preview = selection.remoteParticipantID == nil
                ? try? controller.visitorBusPreview(originStopID: selection.stopID).get()
                : remoteBusBridge.preview
            if let preview {
                WalkBusRoute(preview: preview, snapshot: activeSnapshot, originID: selection.stopID,
                             preferences: preferences, choose: { destination in
                    guard selection.generation == controller.gameGeneration, walk.isActive else {
                        walkBusSelection = nil
                        return
                    }
                    if let remoteID = selection.remoteParticipantID {
                        guard visitedVillageID == remoteID else {
                            walkBusSelection = nil
                            remoteBusBridge.clearPreview()
                            return
                        }
                        let sent = sendRemoteBusCommand(.begin(origin: selection.stopID, destination: destination,
                                                               x: Double(selection.position.x),
                                                               z: Double(selection.position.z)),
                                                        destinationID: remoteID)
                        walkBusSelection = nil
                        remoteBusBridge.clearPreview()
                        if !sent { walk.showNotice(preferences.text("walk.bus.unavailable")) }
                        return
                    }
                    let result = controller.beginVisitorBusWait(originStopID: selection.stopID,
                        destinationStopID: destination, x: Double(selection.position.x),
                        z: Double(selection.position.z), expectedGeneration: selection.generation)
                    walkBusSelection = nil
                    if case .failure = result { walk.showNotice(preferences.text("walk.bus.unavailable")) }
                }, close: { walkBusSelection = nil; remoteBusBridge.clearPreview() }, walk: walk)
            } else {
                VStack {
                    if remoteBusBridge.previewRequest != nil {
                        ProgressView()
                    } else {
                        Text(preferences.text("walk.bus.unavailable"))
                    }
                    Button(preferences.text("map.close")) {
                        walkBusSelection = nil
                        remoteBusBridge.clearPreview()
                    }
                }
            }
        } else if choosingTelephoneResident {
            telephoneResidentPicker
        } else if let id = walkResidentID {
            WalkAroundConversationView(snapshot: activeSnapshot, residentID: id,
                                       visitorName: preferences.visitorName,
                                       language: preferences.language,
                                       isTelephone: telephoneCall != nil,
                                       backend: conversationBackend(generation: controller.gameGeneration,
                                                                    telephone: telephoneCall),
                                       dialogueProvider: preferences.localDialogueProvider(),
                                       onFinished: { result in
                                           if let message = result.feedback(language: preferences.language) {
                                               walk.showNotice(message)
                                           }
                                       },
                                       onSessionAppear: { controller.walkConversation = $0 },
                                       onSessionDisappear: { session in
                                           if controller.walkConversation === session {
                                               controller.walkConversation = nil
                                           }
                                       },
                                       dismiss: { clearWalkResidentSelection() })
                .id(id)
        } else if showDetails {
            if let selection {
                EntityDetails(selection: selection, controller: controller, style: visualStyle, close: { showDetails = false }) { id in
                    pendingWorkerID = id; showDetails = false
                }
            }
        } else if showWorkerDestination {
            if let workerDestination {
                EntityDetails(selection: workerDestination, controller: controller, style: visualStyle,
                              close: { showWorkerDestination = false }, initialWorkerID: destinationWorkerID) { id in
                    pendingWorkerID = id; showWorkerDestination = false
                }
            }
        } else if showCastle {
            CastlePopup(controller: controller, style: visualStyle) { _ in
                pendingQueenNavigation = true
                showCastle = false
            }
        } else if showQueen {
            QueenPopup(controller: controller) {
                pendingQueenNavigation = true
                showQueen = false
            }
        } else if showQueenDestination {
            Group {
            switch queenDestination {
            case .house(let id):
                EntityDetails(selection: "house:\(id)", controller: controller, style: visualStyle,
                              close: { showQueenDestination = false }) { workerID in
                    pendingWorkerID = workerID; showQueenDestination = false
                }
            case .school(let id), .market(let id), .workplace(let id):
                EntityDetails(selection: "building:\(id)", controller: controller, style: visualStyle,
                              close: { showQueenDestination = false },
                              initialBarn: snapshot.buildings.first(where: { $0.id == id })?.type == .farmAnimals) { workerID in
                    pendingWorkerID = workerID; showQueenDestination = false
                }
            case .castle(let room):
                CastlePopup(controller: controller, style: visualStyle, initialRoom: room) { _ in
                    pendingQueenNavigation = true
                    showQueenDestination = false
                }
            case .outdoors, nil:
                EmptyView()
            }
            }
        } else if showGames {
            GameSelection(controller: controller, startsNewGame: pendingNewGame,
                          onFinished: { showGames = false })
        }
        }
        .environment(\.popupDismiss, dismissPopup)
        .onExitCommand(perform: dismissPopup)
        .onChange(of: activeSnapshot.newspaper?.publicationDay) { _, _ in
            if showNewspaper { closeNewspaper() }
        }
    }

    private func dismissPopup() {
        if confirmation != nil { cancelConfirmation() }
        else if showNewspaper { closeNewspaper() }
        else if walkBusSelection != nil { walkBusSelection = nil }
        else if showTrainBoard { showTrainBoard = false }
        else if walkResidentID != nil { clearWalkResidentSelection() }
        else if choosingTelephoneResident { choosingTelephoneResident = false; telephoneCall = nil }
        else if showSettings, showGames || controller.activeGameID != nil { showSettings = false }
        else if showSettings { return }
        else if walk.meadowHorseMenu != nil {
            walk.meadowHorseMenu = nil
            walk.requestInputFocus()
        }
        else if selectedMeadowID != nil { selectedMeadowID = nil }
        else if showDetails { showDetails = false }
        else if showWorkerDestination { showWorkerDestination = false }
        else if showCastle { showCastle = false }
        else if showQueen { showQueen = false }
        else if showQueenDestination { showQueenDestination = false }
        else if showGames, controller.activeGameID != nil { showGames = false }
    }

    private func closeNewspaper() {
        showNewspaper = false
        if walk.isActive { walk.requestInputFocus() }
    }

    private var notificationColumn: some View {
        let kinds = controller.notifications.reduce(into: [EventKind]()) { result, event in
            if !result.contains(event.kind) { result.append(event.kind) }
        }
        return ScrollView {
            VStack(alignment: .trailing, spacing: 6) {
                if let notice = multiplayerJoinNotices.first {
                    MultiplayerJoinNotification(villageName: notice.villageName, preferences: preferences) {
                        if multiplayerJoinNotices.first?.id == notice.id {
                            multiplayerJoinNotices.removeFirst()
                        }
                    }
                    .id(notice.id)
                }
                ForEach(kinds, id: \.self) { kind in
                    NotificationStack(
                        events: controller.notifications.filter { $0.kind == kind },
                        preferences: preferences,
                        dismissEvent: { controller.dismissNotification(id: $0) },
                        dismissStack: { controller.dismissNotificationStack(kind: kind) }
                    )
                    .id("\(controller.gameGeneration)-\(kind.rawValue)")
                }
            }
            .allowsHitTesting(!kinds.isEmpty || !multiplayerJoinNotices.isEmpty)
        }
    }


    private func stopFollowing() {
        followWorkerID = nil
        followQueen = false
    }

    private func finishWorkerNavigation() {
        guard let id = pendingWorkerID else { return }
        pendingWorkerID = nil
        guard let worker = snapshot.workers.first(where: { $0.id == id && !$0.isDead }) else { return }
        followQueen = false
        followWorkerID = id
        section = .map
        guard worker.position == nil, let buildingID = worker.insideBuildingID else { return }
        if snapshot.houses.contains(where: { $0.id == buildingID }) {
            workerDestination = "house:\(buildingID)"
        } else if snapshot.buildings.contains(where: { $0.id == buildingID }) {
            workerDestination = "building:\(buildingID)"
        } else if buildingID == snapshot.castle.id {
            showCastle = true
            return
        } else {
            return
        }
        destinationWorkerID = id
        showWorkerDestination = true
    }

    private var mapControls: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(preferences.text("map.zoom")).font(.caption)
                Slider(value: Binding(
                    get: { MapSceneView.sliderValue(for: mapZoom) },
                    set: { mapZoom = MapSceneView.zoomScale(for: $0) }
                ), in: 0...1)
                .frame(width: 120)
                .accessibilityLabel(preferences.text("map.mapZoom"))
                .accessibilityValue(String(format: "%.1f×", MapSceneView.initialZoom / mapZoom))
                Toggle(preferences.text("map.control.streetView"), isOn: $mapLowAngle)
                    .toggleStyle(.button)
                    .help(preferences.text("map.control.lowAngleHint"))
                Button(preferences.text("map.walkAround")) {
                    beginWalkMode()
                }
                .disabled(activeSnapshot.isGameOver)
                mapButton("rotate.left", preferences.text("map.rotate.left")) {
                    mapRotation = (mapRotation - 2 * .pi / 10).truncatingRemainder(dividingBy: 2 * .pi)
                }

                mapButton("rotate.right", preferences.text("map.rotate.right")) {
                    mapRotation = (mapRotation + 2 * .pi / 10).truncatingRemainder(dividingBy: 2 * .pi)
                }

                mapButton("arrow.counterclockwise", preferences.text("map.reset")) {
                    stopFollowing()
                    mapZoom = MapSceneView.initialZoom
                    mapRotation = 0
                    mapLowAngle = false
                    mapResetVersion += 1
                }
            }
            Text(mapLowAngle
                 ? preferences.text("map.hint.rotatePan")
                 : preferences.text("map.hint.panZoom"))
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private func beginWalkMode() {
        guard !snapshot.isGameOver else { return }
        guard activeVillageContext.isLocal || visitedVillageSnapshot != nil else {
            bridgeNotice = preferences.text("walk.train.unavailable")
            return
        }
        stopFollowing()
        if !multiplayer.hasPlayablePeers { controller.setSpeed(1) }
        walkGeneration = controller.gameGeneration
        walk.isActive = true
        if activeVillageContext.isLocal, controller.remoteVisitorCraftingDestinationID == nil,
           case .crafting(let action) = controller.snapshot.visitorAction {
            if controller.snapshot.buildings.contains(where: {
                $0.id == action.buildingID && $0.type == action.product.buildingType
            }) {
                walk.enterBuilding(action.buildingID)
            } else {
                stopVisitorCraftingIfNeeded()
            }
        }
    }

    private func trainStationSnapshot(for participantID: String,
                                      connection: LANRailConnection) -> WorldSnapshot? {
        guard let village = connection.villages.first(where: {
            $0.participantID == participantID && $0.isConnected
        }) else { return nil }
        let villageSnapshot = participantID == connection.localParticipantID
            ? snapshot : multiplayer.participantSnapshots[participantID]
        guard let villageSnapshot, let station = villageSnapshot.trainStation,
              village.layout?.station == station.position,
              villageSnapshot.villageName == village.name else { return nil }
        return villageSnapshot
    }

    private func beginTrainTravel(_ plan: TrainRoutePlan, _ connection: LANRailConnection) -> Bool {
        guard trainTravel == nil, walk.isActive, walkGeneration == controller.gameGeneration,
              !multiplayer.railTrainMovementHeld,
              multiplayer.hasPlayablePeers, !multiplayer.isClockSynchronizing,
              multiplayer.sessionParticipantID == controller.activeGameID,
              multiplayer.sessionGameGeneration == controller.gameGeneration,
              connection == multiplayer.railConnection,
              let origin = plan.stations.first, let destination = plan.stations.last,
              origin.participantID == (trainBoardOriginID ?? connection.localParticipantID),
              canTakeTrainWithVisitorAction, !walkHotelInteriorPresented,
              remoteHotelBridge.pending == nil,
              trainStationSnapshot(for: origin.participantID, connection: connection) != nil,
              trainStationSnapshot(for: destination.participantID, connection: connection) != nil,
              let placements = connection.placements() else { return false }
        let stations = placements.map {
            TrainRouteStation(participantID: $0.participantID, position: $0.station,
                              isConnected: $0.isConnected)
        }
        guard case .success(let currentPlan) = TrainRoute.plan(
            stations: stations, from: origin.participantID, to: destination.participantID),
              currentPlan == plan else { return false }
        do {
            let travel = try WalkTrainTravel(plan: plan, connection: connection,
                                             generation: controller.gameGeneration, snapshot: snapshot)
            // A newly created train occupies the railway even before its first
            // advance. Fence any registration before publishing that position.
            return multiplayer.performRailTrainMovementIfUnheld {
                guard connection == multiplayer.railConnection,
                      multiplayer.hasPlayablePeers,
                      multiplayer.sessionParticipantID == controller.activeGameID,
                      multiplayer.sessionGameGeneration == controller.gameGeneration,
                      trainTravel == nil, walk.isActive else { return false }
                if let destinationID = controller.remoteVisitorCraftingDestinationID {
                    suspendRemoteCrafting(in: destinationID)
                }
                multiplayer.updateLocalTraveller(nil)
                guard !multiplayer.railTrainMovementHeld,
                      connection == multiplayer.railConnection,
                      multiplayer.hasPlayablePeers,
                      multiplayer.sessionParticipantID == controller.activeGameID,
                      multiplayer.sessionGameGeneration == controller.gameGeneration else { return false }
                trainPositionX = Double(origin.position.x)
                trainTravel = travel
                lastTrainPresentationTime = 0
                publishTrainPresentation(travel, x: trainPositionX, force: true)
                showScavengerHunt = false
                showNewspaper = false
                return true
            } ?? false
        } catch {
            NSLog("Cannot start train journey: %@", String(describing: error))
            return false
        }
    }

    private func advanceTrainTravel() {
        guard var travel = trainTravel else {
            if multiplayer.railTrainMovementHeld {
                if !snapshot.isGameOver, multiplayer.hasPlayablePeers,
                   multiplayer.sessionParticipantID == controller.activeGameID,
                   multiplayer.sessionGameGeneration == controller.gameGeneration {
                    // This is the only local train source; both its creation
                    // and movement are fenced by the active hold.
                    multiplayer.confirmLocalRailTrainStopped(.noTrain)
                }
                return
            }
            recoverDisconnectedVisitedVillage()
            return
        }
        guard travel.generation == controller.gameGeneration else { return }
        if multiplayer.railTrainMovementHeld {
            do {
                try travel.observeHold(snapshot: snapshot)
                trainTravel = travel
                if walk.isActive, !snapshot.isGameOver, multiplayer.hasPlayablePeers,
                   multiplayer.sessionParticipantID == controller.activeGameID,
                   multiplayer.sessionGameGeneration == controller.gameGeneration,
                   let origin = travel.plan.stations.first, let destination = travel.plan.stations.last {
                    multiplayer.confirmLocalRailTrainStopped(RailTrainStoppedReport(
                        kind: .held, route: travel.plan.stations.map(\.participantID),
                        x: trainPositionX,
                        z: Double(origin.position.y) + WalkTrainTravel.laneOffset(from: origin, to: destination),
                        recoveryStationID: travel.recovery?.station.participantID
                    ))
                }
            } catch {
                trainTravel = travel
                reportTrainClockFailure(error)
            }
            return
        }
        let sessionConnected = multiplayer.hasPlayablePeers &&
            multiplayer.sessionParticipantID == controller.activeGameID &&
            multiplayer.sessionGameGeneration == controller.gameGeneration
        if travel.hasActiveHold && !sessionConnected {
            do { try travel.observeHold(snapshot: snapshot) }
            catch { reportTrainClockFailure(error) }
            trainTravel = travel
            return
        }
        if sessionConnected && multiplayer.hasPlayablePeers && multiplayer.railConnection == nil {
            if travel.hasActiveHold {
                do { try travel.observeHold(snapshot: snapshot) }
                catch { reportTrainClockFailure(error) }
                trainTravel = travel
                return
            }
            multiplayer.updateLocalTraveller(nil)
            lastTrainPresentationTime = 0
            bridgeNotice = preferences.text("settings.multi.railError")
            return
        }
        let connectedIDs = Set((multiplayer.railConnection?.villages ?? [])
            .filter(\.isConnected).map(\.participantID))
        let wasHeld = travel.hasActiveHold
        do {
            if wasHeld { try travel.resumeAfterHold(snapshot: snapshot) }
            guard let result = try multiplayer.performRailTrainMovementIfUnheld({
                try travel.advance(snapshot: snapshot, connectedIDs: connectedIDs,
                                   sessionConnected: sessionConnected)
            }) else { return }
            trainTravel = travel
            trainPositionX = result.x
            if sessionConnected && multiplayer.hasPlayablePeers {
                publishTrainPresentation(travel, x: result.x)
            } else {
                multiplayer.updateLocalTraveller(nil)
            }
            guard let arrivalID = result.arrived else { return }
            let arrivalSnapshot: WorldSnapshot?
            if arrivalID == travel.connection.localParticipantID {
                arrivalSnapshot = snapshot.trainStation == nil ? nil : snapshot
            } else if let connection = multiplayer.railConnection {
                arrivalSnapshot = trainStationSnapshot(for: arrivalID, connection: connection)
            } else {
                arrivalSnapshot = nil
            }
            guard let station = arrivalSnapshot?.trainStation else {
                bridgeNotice = preferences.text("walk.train.unavailable")
                return
            }
            if let index = travel.plan.stations.firstIndex(where: { $0.participantID == arrivalID }) {
                for passed in travel.plan.stations[...index] {
                    trainStationHistory.removeAll { $0 == passed.participantID }
                    trainStationHistory.append(passed.participantID)
                }
            } else {
                trainStationHistory.removeAll { $0 == arrivalID }
                trainStationHistory.append(arrivalID)
            }
            visitedVillageID = arrivalID == travel.connection.localParticipantID ? nil : arrivalID
            remoteHotelBridge.clear()
            remoteBusBridge.clear()
            unavailableMeadowHorseIDs = []
            nextWalkStart = station.position
            mapSceneRevision += 1
            multiplayer.updateLocalTraveller(nil)
            trainTravel = nil
            if bridgeNotice == preferences.text("walk.train.unavailable") {
                bridgeNotice = nil
            }
            if !multiplayer.hasPlayablePeers && (snapshot.speed != 1 || section != .map) {
                forceExitWalk(preserveVisitorAction: true)
            }
        } catch {
            if wasHeld {
                trainTravel = travel
                reportTrainClockFailure(error)
                return
            }
            multiplayer.updateLocalTraveller(nil)
            lastTrainPresentationTime = 0
            reportTrainClockFailure(error)
        }
    }

    private func reportTrainClockFailure(_ error: Error) {
        let message = preferences.text("settings.multi.clockError")
        if bridgeNotice != message {
            NSLog("Cannot advance or resume train journey: %@", String(describing: error))
            bridgeNotice = message
        }
    }

    private func publishTrainPresentation(_ travel: WalkTrainTravel, x: Double, force: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime
        guard force || now - lastTrainPresentationTime >= 0.25,
              let origin = travel.plan.stations.first, let destination = travel.plan.stations.last else { return }
        let direction: Double
        if let recovery = travel.recovery {
            direction = Double(recovery.station.position.x) >= recovery.fromX ? 1 : -1
        } else {
            direction = destination.position.x > origin.position.x ? 1 : -1
        }
        let progress = min(1, max(0, abs(x - Double(origin.position.x)) / travel.plan.distance))
        multiplayer.updateLocalTraveller(LANTravellerPresentation(
            visitorName: preferences.visitorName,
            phase: destination.participantID == travel.connection.localParticipantID ? .returningHome : .travellingToPeer,
            progress: progress, villageID: nil, x: x, y: 0,
            z: Double(origin.position.y) + WalkTrainTravel.laneOffset(from: origin, to: destination),
            yaw: direction > 0 ? 0 : .pi,
            skinHex: preferences.visitorSkin.hex, hairHex: preferences.visitorHair.hex,
            clothesHex: preferences.visitorClothes.hex,
            longHair: preferences.visitorSex.portraitHasLongHair))
        lastTrainPresentationTime = now
    }

    private func recoverDisconnectedVisitedVillage() {
        guard let visitedVillageID, multiplayer.hasPlayablePeers,
              let connection = multiplayer.railConnection,
              connection.villages.contains(where: {
                  $0.participantID == visitedVillageID && !$0.isConnected
              }) else { return }
        let connected = Set(connection.villages.filter(\.isConnected).map(\.participantID))
        let destinationID = trainStationHistory.reversed().first {
            $0 != visitedVillageID && connected.contains($0)
        } ?? connection.localParticipantID
        guard let station = trainStationSnapshot(for: destinationID, connection: connection)?.trainStation else {
            bridgeNotice = preferences.text("walk.train.unavailable")
            return
        }
        resetDisconnectedVillageWalk(visitedVillageID)
        self.visitedVillageID = destinationID == connection.localParticipantID ? nil : destinationID
        unavailableMeadowHorseIDs = []
        nextWalkStart = station.position
        mapSceneRevision += 1
        bridgeNotice = preferences.text("walk.train.unavailable")
    }

    private func resetDisconnectedVillageWalk(_ villageID: String) {
        if controller.remoteVisitorCraftingDestinationID == villageID ||
            controller.remoteVisitorGatheringDestinationID == villageID {
            controller.suspendVisitorAction()
        }
        clearWalkResidentSelection()
        showNewspaper = false
        choosingTelephoneResident = false
        showTrainBoard = false
        trainBoardOriginID = nil
        walkBusSelection = nil
        walkSchoolBellID = nil
        walk.leaveBuilding()
        walk.leaveMarket()
        walk.leaveCastle()
        walk.clearVillageTransport()
        walkInteractionID = nil
        remoteMarketBridge.clear()
        remoteHotelBridge.clear()
        remoteBusBridge.clear()
    }

    private func suspendRemoteCrafting(in villageID: String) {
        guard controller.remoteVisitorCraftingDestinationID == villageID,
              case .crafting = controller.snapshot.visitorAction else { return }
        controller.suspendVisitorAction()
    }

    private func exitWalk() {
        guard !multiplayer.hasPlayablePeers, trainTravel == nil else { return }
        forceExitWalk()
    }

    private func forceExitWalk(preserveVisitorAction: Bool = false) {
        finishWalkMode(preserveVisitorAction: preserveVisitorAction)
        walk.isActive = false
    }

    private func resumeSavedBusWalk() {
        guard case .bus = controller.snapshot.visitorAction, !controller.snapshot.isGameOver else { return }
        section = .map
        walkGeneration = controller.gameGeneration
        walk.isActive = true
    }

    private func finishWalkMode(expectedGeneration: Int? = nil, preserveVisitorAction: Bool = false) {
        guard let generation = walkGeneration,
              expectedGeneration == nil || expectedGeneration == generation else { return }
        walkGeneration = nil
        clearWalkResidentSelection()
        choosingTelephoneResident = false
        walkBusSelection = nil
        showTrainBoard = false
        guard generation == controller.gameGeneration, !preserveVisitorAction else { return }
        if case .crafting = controller.snapshot.visitorAction {
            return
        }
        controller.suspendVisitorAction()
    }

    private func leaveWalkCastle() {
        guard activeSnapshot.castle.bridge == .open else {
            walk.showNotice(preferences.text("map.bridge.notFullyOpen"))
            return
        }
        walk.leaveCastle()
    }

    private func leaveWalkBuilding(expectedGeneration: Int? = nil) {
        guard expectedGeneration == nil || expectedGeneration == controller.gameGeneration else { return }
        if activeVillageContext.isLocal, controller.remoteVisitorCraftingDestinationID == nil {
            stopVisitorCraftingIfNeeded(expectedGeneration: expectedGeneration, buildingID: walk.buildingID)
        } else if controller.remoteVisitorCraftingDestinationID == activeVillageContext.remoteParticipantID,
                  case .crafting(let action) = controller.snapshot.visitorAction,
                  action.buildingID == walk.buildingID {
            switch stopWalkCrafting(generation: controller.gameGeneration) {
            case .success:
                break
            case .failure(let failure):
                walk.showNotice(AppLocalization.format(
                    "map.craft.stopFailed", language: preferences.language, String(describing: failure)))
                return
            }
        }
        walk.leaveBuilding()
    }

    private func stopVisitorCraftingIfNeeded(expectedGeneration: Int? = nil, buildingID: ID? = nil) {
        let expectedGeneration = expectedGeneration ?? controller.gameGeneration
        guard expectedGeneration == controller.gameGeneration else { return }
        guard case .crafting(let action) = controller.snapshot.visitorAction,
              buildingID == nil || buildingID == action.buildingID else { return }
        switch controller.stopVisitorCrafting(expectedGeneration: expectedGeneration) {
        case .success:
            break
        case .failure(let failure):
            walk.showNotice(AppLocalization.format("map.craft.stopFailed", language: preferences.language, String(describing: failure)))
        }
    }

    private var telephoneResidentPicker: some View {
        let available = telephoneCall?.participantID == activeVillageContext.remoteParticipantID &&
            (activeVillageContext.isLocal || visitedVillageSnapshot != nil) &&
            telephoneCall?.isAvailable(in: activeSnapshot, generation: controller.gameGeneration) == true
        let adults = available ? TelephoneBoothLayout.callableAdults(in: activeSnapshot) : []
        return VStack(alignment: .leading, spacing: 12) {
            Text(preferences.text("map.phone.booth")).font(.title2.bold())
            Text(preferences.text("map.phone.chooseAdult"))
            if !available {
                Text(preferences.text("map.phone.unavailable"))
            } else if adults.isEmpty {
                Text(preferences.text("map.phone.noAdults"))
            } else {
                List(adults) { worker in
                    Button {
                        if let participantID = activeVillageContext.remoteParticipantID {
                            guard queueRemoteResidentGreeting(
                                id: worker.id, participantID: participantID,
                                generation: controller.gameGeneration,
                                contextIsValid: { choosingTelephoneResident && telephoneCall?.participantID == participantID }
                            ) else { return }
                        } else {
                            controller.registerMoodBoost(personID: worker.id)
                        }
                        guard telephoneCall?.canCall(worker.id, in: activeSnapshot,
                                                     generation: controller.gameGeneration) == true else {
                            choosingTelephoneResident = false
                            telephoneCall = nil
                            walk.showNotice(preferences.text("map.phone.orResidentUnavailable"))
                            return
                        }
                        guard let call = telephoneCall else { return }
                        choosingTelephoneResident = false
                        walkResidentSource = .telephone(call)
                        walkResidentSceneIsCurrent = nil
                        walkResidentID = worker.id
                        if let participantID = activeVillageContext.remoteParticipantID {
                            requestRemoteResidentInstructionPreview(
                                residentID: worker.id, participantID: participantID,
                                generation: controller.gameGeneration)
                        }
                    } label: {
                        Label(worker.name,
                              systemImage: worker.sex == .male ? "person.fill" : "person.crop.circle.fill")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(preferences.text("map.close")) {
                choosingTelephoneResident = false
                telephoneCall = nil
            }
        }
        .padding(20)
    }

    private func clearWalkResidentSelection() {
        walkResidentID = nil
        walkResidentSource = nil
        walkResidentSceneIsCurrent = nil
        telephoneCall = nil
        remoteResidentInstructionBridge.clearPreview()
    }

    private func queueRemoteResidentGreeting(
        id: ID, participantID: String, generation: Int, contextIsValid: @escaping () -> Bool
    ) -> Bool {
        switch controller.queueRemoteVillageAction(
            destinationID: participantID, action: .greetResident(id: id),
            expectedGeneration: generation,
            contextIsValid: {
                contextIsValid() && visitedVillageID == participantID && visitedVillageAvailable &&
                    multiplayer.sessionParticipantID == controller.activeGameID &&
                    multiplayer.sessionGameGeneration == generation && !multiplayer.isClockSynchronizing
            }
        ) {
        case .success(let request):
            if !multiplayer.sendVisitorTransfer(.villageAction(request), destinationID: participantID) {
                walk.showNotice(preferences.text("walk.transfer.unknown"))
            }
            return true
        case .failure(.saveFailed):
            walk.showNotice(preferences.text("walk.transfer.saveError"))
            return false
        case .failure:
            walk.showNotice(preferences.text("walk.transfer.unknown"))
            return false
        }
    }

    private func conversationBackend(generation: Int, telephone: TelephoneCallContext? = nil) -> WalkAroundConversationBackend {
        let source = telephone.map { WalkConversationSource.telephone($0) } ?? walkResidentSource
        let sceneIsCurrent = walkResidentSceneIsCurrent
        return WalkAroundConversationBackend(
            capabilities: .init(
                homeAvailability: { id in
                    guard generation == controller.gameGeneration, walkResidentID == id else {
                        return .failure(.contextChanged)
                    }
                    if let participantID = activeVillageContext.remoteParticipantID {
                        let context = RemoteResidentInstructionBridge.Context(
                            residentID: id, participantID: participantID, generation: generation
                        )
                        guard remoteResidentInstructionBridge.previewContext == context,
                              let preview = remoteResidentInstructionBridge.preview,
                              preview.isAvailable else { return .failure(.unavailable) }
                        if preview.homePlan != nil { return .success(()) }
                        if let error = preview.homeError { return .failure(.home(error)) }
                        return .failure(.unavailable)
                    }
                    return controller.visitorSendResidentHomeAvailability(residentID: id, expectedGeneration: generation)
                },
                availableWorkOptions: { id in
                    guard generation == controller.gameGeneration, walkResidentID == id else {
                        return .failure(.contextChanged)
                    }
                    if let participantID = activeVillageContext.remoteParticipantID {
                        let context = RemoteResidentInstructionBridge.Context(
                            residentID: id, participantID: participantID, generation: generation
                        )
                        guard remoteResidentInstructionBridge.previewContext == context,
                              let preview = remoteResidentInstructionBridge.preview,
                              preview.isAvailable else { return .failure(.unavailable) }
                        if let options = preview.workOptions { return .success(options) }
                        if let error = preview.workError { return .failure(.workInstruction(error)) }
                        return .failure(.unavailable)
                    }
                    return controller.residentWorkInstructionOptions(
                        residentID: id,
                        expectedGeneration: generation
                    )
                }),
            giftItems: {
                guard generation == controller.gameGeneration, (walk.isActive || telephone?.booth == nil && telephone != nil),
                      controller.visitorCommerceAvailable else { return [] }
                return controller.visitorInventory ?? []
            },
            giftRequests: { id in
                guard generation == controller.gameGeneration, walkConversationResidentID == id else {
                    return .failure(.contextChanged)
                }
                if let participantID = activeVillageContext.remoteParticipantID {
                    guard let inventory = controller.visitorInventory else {
                        return .failure(.engine(.inventoryUnavailable))
                    }
                    let carrying = Set(VisitorGiftRequest.carried(in: inventory))
                    let context = RemoteResidentInstructionBridge.Context(
                        residentID: id, participantID: participantID, generation: generation
                    )
                    remoteResidentInstructionBridge.clearPreview()
                    requestRemoteResidentInstructionPreview(
                        residentID: id, participantID: participantID, generation: generation
                    )
                    for _ in 0..<200 {
                        guard generation == controller.gameGeneration, walkConversationResidentID == id,
                              visitedVillageID == participantID, visitedVillageAvailable,
                              controller.visitorInventory.map({ Set(VisitorGiftRequest.carried(in: $0)) }) == carrying
                        else { return .failure(.contextChanged) }
                        if remoteResidentInstructionBridge.previewContext == context,
                           remoteResidentInstructionBridge.previewCarrying == carrying {
                            if let requests = remoteResidentInstructionBridge.giftRequests {
                                return .success(requests)
                            }
                            if let error = remoteResidentInstructionBridge.giftError {
                                return .failure(.engine(error))
                            }
                        }
                        guard remoteResidentInstructionBridge.isLoadingPreview else {
                            return .failure(.unavailable)
                        }
                        do {
                            try await Task.sleep(nanoseconds: 50_000_000)
                        } catch {
                            return .failure(.contextChanged)
                        }
                    }
                    return .failure(.unavailable)
                }
                return controller.visitorGiftRequests(residentID: id, expectedGeneration: generation)
            },
            give: { id, itemIDs in
                if let participantID = activeVillageContext.remoteParticipantID {
                    let isCurrent = {
                        generation == controller.gameGeneration &&
                            walk.isActive && walkResidentID == id && walkConversationResidentID == id &&
                            !activeSnapshot.isGameOver && !controller.snapshot.isPaused &&
                            controller.failure == nil &&
                            controller.persistenceError == nil && (sceneIsCurrent?() ?? true) &&
                            (source?.permits(id, snapshot: activeSnapshot, generation: generation,
                                             walking: walk.isActive, buildingID: walk.buildingID,
                                             marketID: walk.marketID, castleRoom: walk.castleRoom) ?? false) &&
                            visitedVillageID == participantID && visitedVillageAvailable &&
                            visitedVillageSnapshot?.workers.contains {
                                $0.id == id && !$0.isDead
                            } == true && multiplayer.localParticipantID == controller.activeGameID &&
                            multiplayer.sessionParticipantID == controller.activeGameID &&
                            multiplayer.sessionGameGeneration == generation &&
                            !multiplayer.isClockSynchronizing &&
                            multiplayer.sessionVillages.contains {
                                $0.participantID == participantID && $0.isConnected
                            }
                    }
                    guard isCurrent() else { return .failure(.contextChanged) }
                    return await requestRemoteResidentGift(
                        residentID: id, itemIDs: itemIDs, participantID: participantID,
                        generation: generation, contextIsValid: isCurrent)
                }
                let activeResident: () -> ID? = {
                    guard generation == controller.gameGeneration, walkResidentID == id,
                          walkConversationResidentID == id,
                          (multiplayer.hasPlayablePeers
                           ? !controller.snapshot.isPaused
                           : (!walkConversationUsesLiveClock && controller.snapshot.isPaused)),
                          (sceneIsCurrent?() ?? true),
                          (source?.permits(id, snapshot: controller.snapshot, generation: controller.gameGeneration,
                                           walking: walk.isActive, buildingID: walk.buildingID,
                                           marketID: walk.marketID, castleRoom: walk.castleRoom) ?? false)
                    else { return nil }
                    return id
                }
                let result = controller.visitorGive(itemIDs: itemIDs, residentID: id,
                                                    expectedGeneration: generation, currentResidentID: activeResident)
                return result.map { .delivered }
            },
            begin: { id in
                let valid = {
                    generation == controller.gameGeneration && walkResidentID == id &&
                        !activeSnapshot.isGameOver && controller.failure == nil &&
                        controller.persistenceError == nil &&
                        (telephone == nil || telephone?.participantID == activeVillageContext.remoteParticipantID) &&
                        (activeVillageContext.isLocal || visitedVillageSnapshot != nil) &&
                        (sceneIsCurrent?() ?? true) &&
                        (source?.permits(id, snapshot: activeSnapshot, generation: controller.gameGeneration,
                                         walking: walk.isActive, buildingID: walk.buildingID,
                                         marketID: walk.marketID, castleRoom: walk.castleRoom) ?? false)
                }
                let liveClock = multiplayer.hasPlayablePeers
                if liveClock {
                    guard !controller.snapshot.isPaused, valid() else { return false }
                } else {
                    guard WalkConversationStart.begin(valid: valid, isPaused: { controller.snapshot.isPaused },
                        pause: { controller.togglePause() }, canRestore: {
                            generation == controller.gameGeneration && controller.snapshot.isPaused &&
                                !controller.snapshot.isGameOver && controller.failure == nil &&
                                controller.persistenceError == nil
                        }) else { return false }
                }
                if activeVillageContext.isLocal {
                    controller.registerMoodBoost(personID: id) // D-824: spoken to / phone attempt
                } else if telephone == nil, let participantID = activeVillageContext.remoteParticipantID {
                    guard queueRemoteResidentGreeting(
                        id: id, participantID: participantID,
                        generation: generation, contextIsValid: valid
                    ) else { return false }
                }
                walkConversationResidentID = id
                walkConversationUsesLiveClock = liveClock
                return true
            },
            finish: { id, order in
                guard generation == controller.gameGeneration, walkConversationResidentID == id else {
                    return .init(clockResumed: false, order: .unavailable)
                }
                let startedWithLiveClock = walkConversationUsesLiveClock
                defer {
                    walkConversationResidentID = nil
                    walkConversationUsesLiveClock = false
                }
                guard !activeSnapshot.isGameOver, controller.failure == nil,
                      controller.persistenceError == nil else {
                    return .init(clockResumed: false, order: .unavailable,
                                 clockWasPaused: !startedWithLiveClock)
                }
                if !startedWithLiveClock {
                    controller.restoreMultiplayerPauseBeforeWalkInteraction(false, expectedGeneration: generation)
                }
                if let telephone,
                   (telephone.booth == nil || (walk.isActive && walk.buildingID == nil && walk.marketID == nil && walk.castleRoom == nil)),
                   telephone.participantID == activeVillageContext.remoteParticipantID,
                   telephone.canCall(id, in: activeSnapshot, generation: generation) {
                    if let participantID = telephone.participantID {
                        queueRemoteScavengerAction(
                            .call, targetID: id, destinationID: participantID, generation: generation,
                            contextIsValid: {
                                walk.isActive && walk.buildingID == nil && walk.marketID == nil &&
                                    walk.castleRoom == nil &&
                                    telephone.canCall(id, in: activeSnapshot, generation: generation)
                            })
                    } else {
                        switch controller.completeWalkCall(residentID: id, expectedGeneration: generation) {
                        case .success(nil): break
                        case .success(let result?):
                            let (_, saved) = result
                            if !saved {
                                walk.showNotice(WalkCommerceText.message(.saveFailed, language: preferences.language))
                            }
                        case .failure:
                            walk.showNotice(preferences.text("hunt.generationUnavailable"))
                        }
                    }
                }
                if controller.snapshot.isPaused && !startedWithLiveClock { controller.togglePause() }
                let resumed = !controller.snapshot.isPaused
                guard resumed else {
                    return .init(clockResumed: false, order: .unavailable,
                                 clockWasPaused: !startedWithLiveClock)
                }
                if order != nil && (!(sceneIsCurrent?() ?? true) ||
                    !(source?.permits(id, snapshot: activeSnapshot, generation: controller.gameGeneration,
                                      walking: walk.isActive, buildingID: walk.buildingID,
                                      marketID: walk.marketID, castleRoom: walk.castleRoom) ?? false)) {
                    return .init(clockResumed: true, order: .unavailable,
                                 clockWasPaused: !startedWithLiveClock)
                }
                if let participantID = activeVillageContext.remoteParticipantID, let order {
                    let instruction: RemoteResidentInstruction
                    switch order {
                    case .goHome:
                        instruction = .goHome
                    case .work(let option):
                        instruction = .work(option)
                    }
                    return .init(
                        clockResumed: true,
                        order: queueRemoteResidentInstruction(
                            residentID: id, participantID: participantID,
                            generation: generation, source: source,
                            sceneIsCurrent: sceneIsCurrent, instruction: instruction
                        ),
                        clockWasPaused: !startedWithLiveClock
                    )
                }
                switch order {
                case .none:
                    return .init(clockResumed: true, order: .notRequested,
                                 clockWasPaused: !startedWithLiveClock)
                case .some(.goHome):
                    let result = controller.visitorSendResidentHome(residentID: id,
                                                                    expectedGeneration: generation)
                    return .init(clockResumed: true,
                                 order: residentInstructionResult(result, residentID: id, language: preferences.language),
                                 clockWasPaused: !startedWithLiveClock)
                case .some(.work(let option)):
                    let result = controller.issueResidentWorkInstruction(
                        residentID: id,
                        option: option,
                        expectedGeneration: generation,
                        currentResidentID: { walkConversationResidentID }
                    )
                    return .init(clockResumed: true,
                                 order: residentWorkInstructionResult(result, language: preferences.language),
                                 clockWasPaused: !startedWithLiveClock)
                }
            })
    }

    private func requestRemoteResidentInstructionPreview(
        residentID: ID, participantID: String, generation: Int
    ) {
        guard generation == controller.gameGeneration, walk.isActive,
              visitedVillageID == participantID,
              visitedVillageSnapshot?.workers.contains(where: {
                  $0.id == residentID && !$0.isDead
              }) == true,
              multiplayer.sessionParticipantID == controller.activeGameID,
              multiplayer.sessionGameGeneration == generation else { return }
        let context = RemoteResidentInstructionBridge.Context(
            residentID: residentID, participantID: participantID, generation: generation
        )
        let carrying = VisitorGiftRequest.carried(in: controller.visitorInventory ?? [])
        _ = remoteResidentInstructionBridge.requestPreview(context: context, carrying: carrying) {
            requestID, id, destinationID, carrying in
            multiplayer.sendVisitorTransfer(
                .residentInstructionPreviewRequest(requestID, id, carrying),
                destinationID: destinationID
            )
        }
    }

    private func queueRemoteResidentInstruction(
        residentID: ID, participantID: String, generation: Int,
        source: WalkConversationSource?, sceneIsCurrent: (() -> Bool)?,
        instruction: RemoteResidentInstruction
    ) -> WalkAroundConversationBackend.OrderResult {
        let context = RemoteResidentInstructionBridge.Context(
            residentID: residentID, participantID: participantID, generation: generation
        )
        guard remoteResidentInstructionBridge.previewContext == context,
              let preview = remoteResidentInstructionBridge.preview,
              preview.isAvailable else { return .unavailable }
        switch instruction {
        case .goHome:
            guard preview.homePlan?.residentID == residentID else { return .unavailable }
        case .work(let option):
            guard preview.workOptions?.contains(option) == true else { return .unavailable }
        }
        let isCurrent = {
            generation == controller.gameGeneration && walk.isActive &&
                walkResidentID == residentID &&
                visitedVillageID == participantID && visitedVillageAvailable && multiplayer.hasPlayablePeers &&
                visitedVillageSnapshot?.workers.contains(where: {
                    $0.id == residentID && !$0.isDead
                }) == true &&
                !controller.snapshot.isPaused && !controller.snapshot.isGameOver &&
                controller.failure == nil && controller.persistenceError == nil &&
                (sceneIsCurrent?() ?? true) &&
                (source?.permits(residentID, snapshot: activeSnapshot,
                                 generation: controller.gameGeneration, walking: walk.isActive,
                                 buildingID: walk.buildingID, marketID: walk.marketID,
                                 castleRoom: walk.castleRoom) ?? false) &&
                multiplayer.sessionParticipantID == controller.activeGameID &&
                multiplayer.sessionGameGeneration == generation &&
                !multiplayer.isClockSynchronizing &&
                multiplayer.sessionVillages.contains {
                    $0.participantID == participantID && $0.isConnected && !$0.isRecoveryOnly
                }
        }
        guard isCurrent() else { return .unavailable }
        guard let pending = controller.pendingRemoteResidentInstructions() else { return .unavailable }
        if let existing = pending.first(where: {
            $0.destinationID == participantID && $0.residentID == residentID
        }) {
            guard existing.instruction == instruction else { return .unavailable }
            remoteResidentInstructionBridge.expectAction(existing, generation: generation)
            multiplayer.resumeVisitorTransfers()
            return .awaitingRemoteResult
        }
        guard let sourceID = controller.activeGameID else { return .unavailable }
        let request = RemoteResidentInstructionRequest(
            requestID: UUID(), sourceID: sourceID,
            destinationID: participantID, residentID: residentID,
            instruction: instruction
        )
        switch controller.queueRemoteResidentInstruction(
            request, expectedGeneration: generation, contextIsValid: isCurrent
        ) {
        case .failure(.saveFailed):
            remoteResidentInstructionBridge.expectAction(request, generation: generation)
            return .notSaved(reason: preferences.text("walk.transfer.saveError"))
        case .failure:
            return .unavailable
        case .success(let queued):
            remoteResidentInstructionBridge.expectAction(queued, generation: generation)
            if !multiplayer.sendVisitorTransfer(
                .residentInstruction(queued), destinationID: participantID
            ) {
                walk.showNotice(preferences.text("walk.transfer.unknown"))
            }
            return .awaitingRemoteResult
        }
    }

    private func residentWorkInstructionResult(
        _ result: Result<ResidentWorkInstructionResult, WalkResidentInstructionFailure>,
        language: Preferences.Language
    ) -> WalkAroundConversationBackend.OrderResult {
        switch result {
        case .success(let outcome):
            switch outcome.outcome {
            case .ordered: return .workOrdered
            case .queuedUntilBusStop: return .queuedUntilBusStop
            case .sentHomeForMaterialShortage: return .materialShortage(outcome.homeState)
            case .residentDied: return .residentDied
            }
        case .failure(let failure):
            return residentInstructionFailureResult(failure, language: language)
        }
    }

    private func residentInstructionResult(
        _ result: Result<VisitorOrderPlan, WalkResidentInstructionFailure>,
        residentID: ID,
        language: Preferences.Language
    ) -> WalkAroundConversationBackend.OrderResult {
        switch result {
        case .success(let plan):
            if plan.queuedUntilBusStop { return .queuedUntilBusStop }
            if controller.snapshot.workers.first(where: { $0.id == residentID })?.isDead == true {
                return .residentDied
            }
            return .applied
        case .failure(let failure):
            return residentInstructionFailureResult(failure, language: language)
        }
    }

    private func residentGatheringInstructionResult(
        _ result: Result<ResidentGatheringInstructionPlan, WalkResidentInstructionFailure>,
        language: Preferences.Language
    ) -> WalkAroundConversationBackend.OrderResult {
        switch result {
        case .success(let plan):
            return plan.deferredUntilTomorrow ? .deferredUntilTomorrow : .applied
        case .failure(let failure):
            return residentInstructionFailureResult(failure, language: language)
        }
    }

    private func residentCraftingInstructionResult(
        _ result: Result<ResidentCraftInstructionPlan, WalkResidentInstructionFailure>,
        language: Preferences.Language
    ) -> WalkAroundConversationBackend.OrderResult {
        switch result {
        case .success(let plan):
            return plan.deferredUntilTomorrow ? .deferredUntilTomorrow : .applied
        case .failure(let failure):
            return residentInstructionFailureResult(failure, language: language)
        }
    }

    private func residentInstructionFailureResult(
        _ failure: WalkResidentInstructionFailure,
        language: Preferences.Language
    ) -> WalkAroundConversationBackend.OrderResult {
        func text(_ key: String) -> String { AppLocalization.string(key, language: language) }
        switch failure {
        case .contextChanged:
            return .rejected(reason: text("Het gesprek of spel is veranderd."))
        case .unavailable:
            return .rejected(reason: text("De opdracht kan nu niet worden opgeslagen."))
        case .unsupportedSkill:
            return .rejected(reason: text("Dit type werk is nog niet aangesloten."))
        case .saveFailed:
            return .notSaved(reason: text("De opdracht is uitgevoerd, maar opslaan is mislukt. Probeer deze niet opnieuw."))
        case .home(let error):
            return .rejected(reason: WalkResidentInstructionText.homeFailure(error, language: language))
        case .gathering(let error):
            return .rejected(reason: residentGatheringFailureText(error, language: language))
        case .crafting(let error):
            return .rejected(reason: residentCraftingFailureText(error, language: language))
        case .workInstruction(let error):
            return .rejected(reason: residentWorkInstructionFailureText(error, language: language))
        }
    }

    private func residentWorkInstructionFailureText(
        _ error: ResidentWorkInstructionError,
        language: Preferences.Language
    ) -> String {
        func text(_ key: String) -> String { AppLocalization.string(key, language: language) }
        return switch error {
        case .gameOver: text("Het spel is afgelopen.")
        case .simulationFailed: text("De simulatie is gestopt door een fout.")
        case .residentNotFound, .residentDead: text("De inwoner is niet beschikbaar.")
        case .householdNotFound: text("Het huishouden ontbreekt.")
        case .noWorkplace: text("walk.work.noMatchingWorkplace")
        case .workplaceFull: text("walk.work.workplaceFull")
        case .routeUnavailable: text("walk.work.routeUnavailable")
        case .unsupportedTask: text("walk.work.instructionUnavailable")
        case .unsupportedInterruption: text("De huidige activiteit kan niet worden onderbroken.")
        case .invalidReservation: text("De gereserveerde grondstoffen voor het ambacht kloppen niet.")
        case .staleOption: text("walk.work.staleOption")
        case .invalidOption: text("walk.work.instructionUnavailable")
        case .scavengerRewardUnavailable: text("visitorOrder.scavengerRewardUnavailable")
        }
    }

    private func residentGatheringFailureText(_ error: ResidentGatheringInstructionError,
                                               language: Preferences.Language) -> String {
        func text(_ key: String) -> String { AppLocalization.string(key, language: language) }
        return switch error {
        case .gameOver: text("Het spel is afgelopen.")
        case .simulationFailed: text("De simulatie is gestopt door een fout.")
        case .residentNotFound, .residentDead: text("De inwoner is niet beschikbaar.")
        case .notAdult: text("Alleen volwassenen kunnen werken.")
        case .householdNotFound: text("Het huishouden ontbreekt.")
        case .outsideSupportedTime: text("Deze werkopdracht is op dit tijdstip niet beschikbaar.")
        case .insufficientSkill: text("De inwoner heeft niet genoeg vaardigheid voor dit werk.")
        case .ineligible: text("De inwoner komt niet in aanmerking voor deze opdracht.")
        case .noWorkplace: text("Er is geen passende werkplek.")
        case .workplaceFull: text("Alle passende werkplekken zijn vol.")
        case .insufficientObjects: text("Er zijn niet genoeg bekende hulpbronnen.")
        case .routeUnavailable: text("De hulpbron is niet op tijd bereikbaar.")
        case .unsupportedInterruption: text("De huidige activiteit kan nog niet worden onderbroken.")
        case .invalidReservation: text("De gereserveerde materialen zijn ongeldig.")
        case .alternativeNotImplemented: text("Dit werktype is nog niet aangesloten.")
        }
    }

    private func residentCraftingFailureText(_ error: ResidentGatheringInstructionError,
                                              language: Preferences.Language) -> String {
        func text(_ key: String) -> String { AppLocalization.string(key, language: language) }
        return switch error {
        case .gameOver: text("Het spel is afgelopen.")
        case .simulationFailed: text("De simulatie is gestopt door een fout.")
        case .residentNotFound, .residentDead: text("De inwoner is niet beschikbaar.")
        case .notAdult: text("Alleen volwassenen kunnen werken.")
        case .householdNotFound: text("Het huishouden ontbreekt.")
        case .outsideSupportedTime: text("Deze werkopdracht is op dit tijdstip niet beschikbaar.")
        case .insufficientSkill: text("De inwoner heeft niet genoeg vaardigheid voor dit ambacht.")
        case .ineligible: text("Er zijn niet genoeg materialen voor dit ambacht.")
        case .noWorkplace: text("Er is geen passende werkplek.")
        case .workplaceFull: text("Alle passende werkplekken zijn vol.")
        case .insufficientObjects: text("Er zijn niet genoeg hulpbronnen.")
        case .routeUnavailable: text("De werkplek of woning is niet bereikbaar.")
        case .unsupportedInterruption: text("De huidige activiteit kan nog niet worden onderbroken.")
        case .invalidReservation: text("work.craft.reservation")
        case .alternativeNotImplemented: text("De werkopdracht kan vandaag niet worden afgerond.")
        }
    }

    private func mapButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon) }
            .accessibilityLabel(label)
            .help(label)
    }

    private func finishQueenNavigation() {
        guard pendingQueenNavigation else { return }
        pendingQueenNavigation = false
        guard let destination = QueenNavigationDestination.resolve(in: snapshot) else { return }
        followWorkerID = nil
        if destination == .outdoors {
            followQueen = true
            section = .map
        } else {
            followQueen = false
            queenDestination = destination
            showQueenDestination = true
        }
    }
}

private struct VillageClock: View {
    let snapshot: WorldSnapshot

    var body: some View {
        let minute = min(1439, max(0, Int(snapshot.dayProgress * 1440)))
        Text(String(format: "%02d:%02d", minute / 60, minute % 60))
            .monospacedDigit().bold()
    }
}

struct QueenStrictnessSlider: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    /// One row: label, small slider, level with its own explanation.
    var compact = false

    var body: some View {
        let level = controller.snapshot.queen.strictness
        if compact {
            HStack(spacing: 10) {
                Text(preferences.text("settings.strictness.label")).font(.subheadline)
                slider(level).controlSize(.small).frame(width: 130)
                Text("\(preferences.text(level.rawValue)): \(preferences.text(Self.infoKey(level)))")
                    .font(.caption).foregroundStyle(.secondary)
                    .lineLimit(2)
                    .help(explanation(level))
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(preferences.text("settings.strictness.label")): \(preferences.text(level.rawValue))")
                slider(level)
                Text(explanation(level))
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func slider(_ level: QueenStrictness) -> some View {
        let levels = QueenStrictness.allCases
        return Slider(value: Binding(
            get: { Double(levels.firstIndex(of: level) ?? 0) },
            set: { controller.setQueenStrictness(levels[min(levels.count - 1, max(0, Int($0.rounded())))]) }
        ), in: 0...Double(levels.count - 1), step: 1)
        .disabled(!controller.canEditRisk)
        .accessibilityLabel(preferences.text("settings.strictness.label"))
        .accessibilityValue(preferences.text(level.rawValue))
    }

    static func infoKey(_ level: QueenStrictness) -> String {
        switch level {
        case .friendly: return "strictness.info.friendly"
        case .lessEasy: return "strictness.info.lessEasy"
        case .medium: return "strictness.info.medium"
        case .moreStrict: return "strictness.info.more"
        case .strict: return "strictness.info.strict"
        case .veryStrict: return "strictness.info.very"
        case .extremelyStrict: return "strictness.info.extreme"
        }
    }

    private func explanation(_ level: QueenStrictness) -> String {
        let explanation = preferences.text(Self.infoKey(level))
        guard level != .friendly else { return explanation }
        let cumulative = AppLocalization.string("strictness.info.inherits", language: preferences.language)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return explanation + (preferences.language.rawValue == "ja" ? "" : " ") + cumulative
    }
}

struct SettingsSheet: View {
    private enum Section: CaseIterable {
        case savedGames, general, game, player, notifications, multiplayer

        var title: String {
            switch self {
            case .general: return "Algemene instellingen"
            case .game: return "Spelinstellingen"
            case .player: return "Speler"
            case .savedGames: return "games.list.title"
            case .notifications: return "Meldingsinstellingen"
            case .multiplayer: return "settings.tab.multi"
            }
        }
    }

    @ObservedObject var controller: EngineController
    @ObservedObject var multiplayer: LANMultiplayerService
    @EnvironmentObject private var preferences: Preferences
    @Binding var style: VisualStyle
    var gameSelectionAlreadyPresented = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.popupDismiss) private var popupDismiss
    @State private var section: Section = .savedGames

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(preferences.text("settings.sheet.title")).font(.title2.bold())
                Spacer()
                PopupCloseButton(action: close)
                    .disabled(!gameSelectionAlreadyPresented && controller.activeGameID == nil)
            }
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Section.allCases, id: \.self) { item in
                        Button {
                            section = item
                        } label: {
                            Text(preferences.text(item.title))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8)
                                .background(section == item ? Color.accentColor.opacity(0.15) : Color.clear,
                                            in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(item != .multiplayer && controller.activeGameID == nil && item != .savedGames)
                    }
                    Spacer()
                }
                .frame(width: 170)
                Divider()
                Group {
                    switch section {
                    case .general: generalSettings
                    case .game: gameSettings
                    case .player: playerSettings
                    case .savedGames:
                        GameSelection(controller: controller, embedded: true, onFinished: close)
                    case .notifications: notificationSettings
                    case .multiplayer: multiplayerSettings
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .padding(24).frame(width: 880, height: 600)
        .interactiveDismissDisabled(!gameSelectionAlreadyPresented && controller.activeGameID == nil)
        .onAppear {
            if !gameSelectionAlreadyPresented {
                controller.beginGameSelection()
            }
        }
        .onChange(of: section) { oldValue, newValue in
            if newValue != .multiplayer { multiplayer.setBrowsing(false) }
            if !gameSelectionAlreadyPresented {
                if oldValue == .savedGames { controller.endGameSelection() }
                if newValue == .savedGames { controller.beginGameSelection() }
            }
        }
        .onDisappear {
            multiplayer.setBrowsing(false)
            if section == .savedGames && !gameSelectionAlreadyPresented { controller.endGameSelection() }
        }
    }

    private func close() {
        if let popupDismiss { popupDismiss() } else { dismiss() }
    }

    private var generalSettings: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(preferences.text(Section.general.title)).font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 12) {
                GridRow {
                    Text(preferences.text("Beeldstijl"))
                    Picker(preferences.text("Beeldstijl"), selection: $style) {
                        ForEach(VisualStyle.allCases, id: \.self) { Text(preferences.text($0.label)).tag($0) }
                    }.labelsHidden().frame(width: 200, alignment: .leading)
                }
                GridRow {
                    Text(preferences.text("Taal"))
                    Picker(preferences.text("Taal"), selection: $preferences.language) {
                        ForEach(Preferences.Language.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }.labelsHidden().frame(width: 200, alignment: .leading)
                }
                GridRow {
                    Text(preferences.text("Geluidseffecten"))
                    Toggle(preferences.text("Geluidseffecten"), isOn: $preferences.soundsEnabled)
                        .labelsHidden()
                        .help(preferences.text("Speel korte geluidseffecten af bij de schoolbel en dierinteracties."))
                }
                GridRow {
                    Text(preferences.text("hunt.setting.title"))
                    Toggle(preferences.text("hunt.setting.title"), isOn: Binding(
                        get: { controller.snapshot.scavengerHuntEnabled },
                        set: { _ = controller.setScavengerHuntEnabled($0) }
                    ))
                    .labelsHidden()
                    .disabled(!controller.canEditScavengerHunt)
                }
                GridRow {
                    Text(preferences.text(
                        controller.canEditScavengerHunt ? "hunt.setting.description" : "hunt.setting.blocked"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .gridCellColumns(2)
                }
            }
        }
    }

    private var gameSettings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
            Text(preferences.text(Section.game.title)).font(.headline)
            Toggle(preferences.text("Immigration"), isOn: Binding(
                get: { controller.snapshot.immigrationEnabled },
                set: { _ = controller.setImmigrationEnabled($0) }
            ))
            .disabled(!controller.canEditImmigration)
            Text(preferences.text("Immigration brings a family every 30–45 in-game days."))
                .font(.caption).foregroundStyle(.secondary)
            if controller.snapshot.immigrationEnabled,
               let nextDay = controller.snapshot.immigrationNextArrivalDay,
               nextDay >= controller.snapshot.day, controller.snapshot.day > 0 {
                let difference = nextDay - controller.snapshot.day
                let remainingHours = Int(ceil((1 - min(1, max(0, controller.snapshot.dayProgress))) * 24))
                let days = difference == 0 ? 0 : difference - (remainingHours == 24 ? 0 : 1)
                let hours = difference == 0 || remainingHours == 24 ? 0 : remainingHours
                Text(AppLocalization.format("immigration.nextArrival", language: preferences.language, days, hours))
                    .font(.caption).foregroundStyle(.secondary)
            }
            QueenStrictnessSlider(controller: controller)
            Text(preferences.text("settings.risk.general"))
            RiskSlider(value: controller.snapshot.generalRiskLevel, label: preferences.text("settings.risk.general"), enabled: controller.canEditRisk) {
                _ = controller.setGeneralRisk($0)
            }
            riskExplanation(value: controller.snapshot.generalRiskLevel, household: false)
            ForEach(controller.snapshot.houses) { house in
                Text("\(preferences.text("settings.risk.household")): \(house.name)")
                RiskSlider(value: house.riskLevel, label: "\(preferences.text("settings.risk.household")): \(house.name)", enabled: controller.canEditRisk) {
                    _ = controller.setHouseholdRisk(houseID: house.id, $0)
                }
                riskExplanation(value: house.riskLevel, household: true)
            }
            }
        }
    }

    private var playerSettings: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(preferences.text(Section.player.title)).font(.headline)
                WalkVisitorSettings(visitorSkills: controller.snapshot.visitorSkills)
                LocalDialogueSettingsView()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var multiplayerSettings: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(preferences.text(Section.multiplayer.title)).font(.headline)

            Toggle(preferences.text("settings.multi.open"), isOn: Binding(
                get: { multiplayer.openToLAN },
                set: { enabled in
                    if enabled {
                        multiplayer.setBrowsing(false)
                        multiplayer.startHosting(villageName: controller.snapshot.villageName ?? "",
                                                 layout: LANVillageLayout(snapshot: controller.snapshot))
                    } else {
                        multiplayer.stopHosting()
                    }
                }
            ))
            .disabled(multiplayer.isStartingHost || multiplayer.connectedHost != nil ||
                      multiplayer.isConnectingTo != nil || controller.snapshot.villageName == nil)
            Text(preferences.text("settings.multi.permission"))
                .font(.caption)
                .foregroundStyle(.secondary)

            if let host = multiplayer.connectedHost {
                Label(AppLocalization.format(
                    "settings.multi.connected", language: preferences.language, host
                ), systemImage: "network")
                Button(preferences.text("settings.multi.disconnect")) {
                    multiplayer.disconnectFromHost()
                }
            } else if multiplayer.isStartingHost {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(preferences.text("settings.multi.hosting"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } else if multiplayer.isHosting {
                Label(preferences.text("settings.multi.hosting"), systemImage: "network")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(preferences.text("settings.multi.clients"))
                    .font(.subheadline.weight(.semibold))
                if multiplayer.connectedClients.isEmpty {
                    Text(preferences.text("settings.multi.noClients"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(multiplayer.connectedClients) { client in
                        Label(client.name, systemImage: "person.crop.circle")
                    }
                }
            } else {
                if multiplayer.isBrowsing {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(preferences.text("settings.multi.searching"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button(preferences.text("action.stop")) {
                            multiplayer.setBrowsing(false)
                        }
                    }
                } else {
                    Button {
                        multiplayer.setBrowsing(true)
                    } label: {
                        Label(preferences.text("settings.multi.searching"), systemImage: "magnifyingglass")
                    }
                    .disabled(controller.snapshot.villageName == nil)
                }
                Text(preferences.text("settings.multi.villages"))
                    .font(.subheadline.weight(.semibold))
                if multiplayer.isBrowsing && multiplayer.discoveredVillages.isEmpty {
                    Text(preferences.text("settings.multi.empty"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(multiplayer.discoveredVillages) { village in
                        Button {
                            multiplayer.setBrowsing(false)
                            multiplayer.connect(
                                to: village,
                                localVillageName: controller.snapshot.villageName ?? "",
                                layout: LANVillageLayout(snapshot: controller.snapshot)
                            )
                        } label: {
                            HStack {
                                Text(village.name)
                                Spacer()
                                if multiplayer.isConnectingTo == village.name {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Image(systemName: "arrow.right")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(multiplayer.isConnectingTo != nil ||
                                  controller.snapshot.villageName == nil)
                    }
                }
                if let connectingTo = multiplayer.isConnectingTo {
                    HStack {
                        Text(AppLocalization.format(
                            "settings.multi.connecting", language: preferences.language, connectingTo
                        ))
                        Spacer()
                        Button(preferences.text("action.cancel")) {
                            multiplayer.disconnectFromHost()
                        }
                    }
                    .font(.caption)
                }
            }

            if let issue = multiplayer.issue {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(preferences.text(issue.localizationKey))
                        .font(.caption)
                        .foregroundStyle(.red)
                    Spacer()
                    switch issue {
                    case .walkUnavailable, .clockUnavailable, .fairIncomingResidents, .fairIncomingWalk:
                        EmptyView()
                    default:
                        Button(preferences.text("settings.multi.retry")) {
                            multiplayer.retry()
                        }
                    }
                    Button(preferences.text("action.close")) {
                        multiplayer.dismissIssue()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func riskExplanation(value: Int, household: Bool) -> some View {
        let percent = Int((Double(value) / 6 * 100).rounded())
        let key = household ? "risk.house.explanation" : "risk.village.explanation"
        return Text(AppLocalization.format(key, language: preferences.language, percent))
            .font(.caption).foregroundStyle(.secondary)
    }

    private var notificationSettings: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preferences.text(Section.notifications.title)).font(.headline)
            ScrollView {
                VStack(alignment: .leading) {
                    ForEach(EventKind.allCases, id: \.self) { kind in
                        HStack {
                            Toggle(preferences.text(EventPresentation.key(kind)), isOn: Binding(get: { preferences.subscribed(kind) }, set: { controller.setSubscribed($0, for: kind) }))
                            Spacer()
                            Picker(preferences.text("settings.event.severity"), selection: Binding(get: { preferences.overrides[kind.rawValue] ?? "" }, set: { preferences.setSeverity(EventSeverity(rawValue: $0), for: kind) })) {
                                Text(preferences.text("Default")).tag("")
                                ForEach(EventSeverity.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0.rawValue) }
                            }.labelsHidden().frame(width: 125)
                        }
                    }
                }
            }
        }
    }
}

private struct MeadowHorseMenuCard: View {
    let menu: MeadowHorseMenu
    @ObservedObject var preferences: Preferences
    @ObservedObject var walk: WalkModeState
    let snapshot: WorldSnapshot
    let rename: (ID, String) -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                EditableTableName(name: menu.name, enabled: true, singleLine: true) { draft in
                    let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return "De naam mag niet leeg zijn." }
                    guard name.count <= 20 else { return "De naam mag maximaal 20 tekens bevatten." }
                    rename(menu.id, name)
                    return nil
                }
                .font(.title2.bold())
                .environmentObject(preferences)
                Spacer()
                PopupCloseButton {
                    walk.meadowHorseMenu = nil
                    walk.requestInputFocus()
                }
                .environmentObject(preferences)
            }
            HStack(spacing: 12) {
                Button(preferences.text("walk.meadow.pet")) {
                    walk.notice = String(format: preferences.text("walk.meadow.petted"), menu.name)
                    walk.meadowHorseAction = (id: menu.id, action: .pet)
                    walk.meadowHorseMenu = nil
                }
                Button(preferences.text("walk.meadow.brush")) {
                    walk.notice = String(format: preferences.text("walk.meadow.brushed"), menu.name)
                    walk.meadowHorseAction = (id: menu.id, action: .brush)
                    walk.meadowHorseMenu = nil
                }
                Button(preferences.text("horse.sendHome")) {
                    walk.meadowHorseAction = (id: menu.id, action: .sendHome)
                    walk.meadowHorseMenu = nil
                }
                .disabled(!menu.canSendHome)
                if walk.mountedHorse == nil {
                    Button(preferences.text("walk.meadow.ride")) {
                        walk.notice = String(format: preferences.text("walk.meadow.mounted"), menu.name)
                        if let id = walk.buildingID,
                           snapshot.meadows.contains(where: { $0.id == id }) {
                            walk.meadowRideFromInterior = true
                            walk.leaveBuilding()
                        }
                        walk.meadowHorseAction = (id: menu.id, action: .ride)
                        walk.meadowHorseMenu = nil
                    }
                }
            }
        }
        .padding(20)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .shadow(radius: 10)
    }
}
