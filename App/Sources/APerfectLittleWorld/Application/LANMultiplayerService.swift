import Combine
import Foundation
import GameCore
import Network

struct LANMapBounds: Codable, Equatable, Sendable {
    let minX: Int
    let maxX: Int
    let minY: Int
    let maxY: Int

    var isValid: Bool {
        minX <= maxX && minY <= maxY &&
            [minX, maxX, minY, maxY].allSatisfy { (-1_000_000...1_000_000).contains($0) } &&
            Double(maxX) - Double(minX) <= 100_000 &&
            Double(maxY) - Double(minY) <= 100_000
    }
}

struct LANClockReading: Codable, Equatable, Sendable {
    let day: Int
    let minuteOfDay: Double
    let minutesPerSecond: Double
    let isAligning: Bool

    var isValid: Bool {
        day > 0 && minuteOfDay.isFinite && (0..<Double(Balance.minutesPerDay)).contains(minuteOfDay) &&
            minutesPerSecond.isFinite && minutesPerSecond >= 0
    }
}

struct LANHostClockObservation: Equatable {
    let reading: LANClockReading
    let roundTripNanoseconds: UInt64
    let receivedAtNanoseconds: UInt64
}

enum LANClockAlignmentTarget {
    case timeOfDay(Int)
    case absolute(day: Int, minute: Int)
}

struct LANVillageLayout: Codable, Equatable, Sendable {
    let station: GridPoint
    let bounds: LANMapBounds

    init?(snapshot: WorldSnapshot) {
        guard let station = snapshot.trainStation else { return nil }
        let points = snapshot.roads + snapshot.squareCells + snapshot.squareFootpaths +
            snapshot.castleClearance + snapshot.houses.map(\.position) +
            snapshot.buildings.map(\.position) + snapshot.gatherables.map(\.position) +
            snapshot.meadows.map(\.position) + [snapshot.castle.position, station.position] +
            (snapshot.hotel.map { [$0.position] } ?? [])
        guard let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() else { return nil }
        self.station = station.position
        bounds = LANMapBounds(minX: minX, maxX: maxX, minY: minY, maxY: maxY)
        guard isValid else { return nil }
    }

    var isValid: Bool {
        bounds.isValid &&
            bounds.minX <= station.x && station.x <= bounds.maxX &&
            bounds.minY <= station.y && station.y <= bounds.maxY &&
            (-1_000_000...1_000_000).contains(station.x) &&
            (-1_000_000...1_000_000).contains(station.y)
    }
}

struct LANSessionVillage: Codable, Equatable, Sendable {
    let participantID: String
    let name: String
    let layout: LANVillageLayout?
    let isConnected: Bool
    let reservedStationX: Int?

    var isValid: Bool {
        !participantID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            participantID.count <= 128 &&
            !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            name.count <= 20 && layout?.isValid != false &&
            (reservedStationX.map { (-1_000_000...1_000_000).contains($0) } ?? true)
    }
}

struct LANRailConnection: Codable, Equatable, Sendable {
    let localParticipantID: String
    let villages: [LANSessionVillage]

    func placements() -> [LANRemoteVillagePlacement]? {
        guard villages.allSatisfy(\.isValid),
              Set(villages.map(\.participantID)).count == villages.count else { return nil }
        // A peer that disconnected before supplying any layout has no position to reserve.
        let placedVillages = villages.filter { $0.isConnected || $0.layout != nil }
        guard let localIndex = placedVillages.firstIndex(where: {
            $0.participantID == localParticipantID && $0.isConnected
        }), let local = placedVillages[localIndex].layout else { return nil }

        var minimums: [Int] = []
        for (index, village) in placedVillages.enumerated() {
            guard let layout = village.layout else { return nil }
            let minimum: Int
            if index == 0 {
                guard village.reservedStationX == nil else { return nil }
                minimum = layout.bounds.minX
            } else {
                let width = layout.bounds.maxX - layout.bounds.minX
                let (shift, shiftOverflow) = width.addingReportingOverflow(2)
                let (latestMinimum, minimumOverflow) = minimums[index - 1]
                    .subtractingReportingOverflow(shift)
                guard !shiftOverflow, !minimumOverflow else { return nil }
                if let stationX = village.reservedStationX {
                    let (anchoredMinimum, overflow) = stationX.subtractingReportingOverflow(
                        layout.station.x - layout.bounds.minX
                    )
                    guard !overflow, anchoredMinimum <= latestMinimum else { return nil }
                    minimum = anchoredMinimum
                } else {
                    minimum = latestMinimum
                }
            }
            minimums.append(minimum)
        }

        let localMinimum = minimums[localIndex]
        var result: [LANRemoteVillagePlacement] = []
        for (index, village) in placedVillages.enumerated() {
            guard let layout = village.layout else { return nil }
            let offsetX = Double(local.bounds.minX) + Double(minimums[index]) -
                Double(localMinimum) - Double(layout.bounds.minX)
            let offsetY = Double(local.station.y) - Double(layout.station.y)
            func shifted(_ value: Int, by offset: Double) -> Int? {
                guard let result = Int(exactly: Double(value) + offset),
                      (-1_000_000...1_000_000).contains(result) else { return nil }
                return result
            }
            guard let minX = shifted(layout.bounds.minX, by: offsetX),
                  let maxX = shifted(layout.bounds.maxX, by: offsetX),
                  let minY = shifted(layout.bounds.minY, by: offsetY),
                  let maxY = shifted(layout.bounds.maxY, by: offsetY),
                  let stationX = shifted(layout.station.x, by: offsetX) else { return nil }
            let bounds = LANMapBounds(minX: minX, maxX: maxX, minY: minY, maxY: maxY)
            guard bounds.isValid else { return nil }
            result.append(LANRemoteVillagePlacement(
                participantID: village.participantID,
                name: village.name,
                isConnected: village.isConnected,
                station: GridPoint(x: stationX, y: local.station.y),
                bounds: bounds
            ))
        }
        return result
    }
}

struct LANRemoteVillagePlacement: Equatable, Sendable {
    let participantID: String
    let name: String
    let isConnected: Bool
    let station: GridPoint
    let bounds: LANMapBounds
}

struct LANDiscoveredVillage: Identifiable {
    let id: UUID
    let name: String
    fileprivate let endpoint: NWEndpoint
}

struct LANConnectedVillage: Identifiable {
    let id: UUID
    let name: String
    let participantID: String
    let layout: LANVillageLayout?
    let sessionSize: Int
    let snapshot: WorldSnapshot?
    let traveller: LANTravellerPresentation?
}

struct LANReservedVillage: Identifiable, Equatable {
    let id: String
    var name: String
    var layout: LANVillageLayout?
    var reservedStationX: Int? = nil
}

enum LANHotelAction: Codable, Equatable, Sendable {
    case book
    case move(VisitorHotelLocation)
    case sleep
}

struct LANHotelActionRequest: Codable, Sendable {
    let requestID: UUID
    let action: LANHotelAction
    let playerName: String

    var hasValidPlayerName: Bool {
        !playerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && playerName.count <= 20
    }
}

struct LANHotelActionResponse: Codable, Sendable {
    enum Failure: String, Codable, Sendable {
        case rejected
        case destinationUnavailable
        case deliveryUnknown
        case saveFailed
    }

    let requestID: UUID
    let action: LANHotelAction
    let succeeded: Bool
    let booking: VisitorHotelBooking?
    var failure: Failure? = nil

    var isValid: Bool {
        guard succeeded else { return failure != nil && booking == nil }
        guard failure == nil else { return false }
        if case .book = action { return booking != nil }
        return booking == nil
    }
}

enum LANVisitorTransferMessage: Codable, Sendable {
    enum Failure: String, Codable, Error, Sendable {
        case unavailable
        case saveFailed
    }

    case request(RemoteVisitorAcquisitionRequest)
    case delivery(RemoteVisitorDelivery)
    case rejection(RemoteVisitorRejection)
    case acknowledgement(UUID)
    case failed(UUID, Failure)
    case routeFailed(UUID, String, Failure)
    case ready(UUID)

    var requestID: UUID {
        switch self {
        case .request(let request): request.requestID
        case .delivery(let delivery): delivery.requestID
        case .rejection(let rejection): rejection.requestID
        case .acknowledgement(let id), .failed(let id, _), .routeFailed(let id, _, _), .ready(let id): id
        }
    }

    func permits(source: String, destination: String) -> Bool {
        guard source != destination else { return false }
        switch self {
        case .request(let request):
            return request.visitorID == source && request.destinationID == destination
        case .delivery(let delivery):
            return delivery.visitorID == destination
        case .rejection(let rejection):
            return rejection.visitorID == destination
        case .routeFailed(_, let targetID, _):
            return !targetID.isEmpty && targetID != source && targetID != destination
        case .acknowledgement, .failed, .ready:
            return true
        }
    }
}

struct LANVisitorTransferFailure: Equatable {
    let requestID: UUID
    let sourceID: String
    let failure: LANVisitorTransferMessage.Failure
}

struct LANVisitorRejectionNotice: Equatable {
    let sourceID: String
    let rejection: RemoteVisitorRejection
}

struct LANTravellerPresentation: Codable, Equatable, Sendable {
    enum Phase: String, Codable, Sendable {
        case home
        case travellingToPeer
        case visitingPeer
        case returningHome
    }

    let visitorName: String
    let phase: Phase
    let progress: Double
    let villageID: String?
    let x: Double?
    let y: Double?
    let z: Double?
    let yaw: Double
    let skinHex: String
    let hairHex: String
    let clothesHex: String
    let longHair: Bool

    var isValid: Bool {
        !visitorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            visitorName.count <= 20 && progress.isFinite && (0...1).contains(progress) &&
            yaw.isFinite && abs(yaw) <= 1_000_000 &&
            (phase != .visitingPeer ||
                (villageID.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                    $0.count <= 128 } == true)) &&
            VisitorColorHex.normalized(skinHex) != nil &&
            VisitorColorHex.normalized(hairHex) != nil &&
            VisitorColorHex.normalized(clothesHex) != nil &&
            (x.map { $0.isFinite && abs($0) <= 3_000_000 } ?? (phase != .visitingPeer)) &&
            (y.map { $0.isFinite && abs($0) <= 1_000 } ?? (phase != .visitingPeer)) &&
            (z.map { $0.isFinite && abs($0) <= 3_000_000 } ?? (phase != .visitingPeer))
    }
}

enum LANMultiplayerIssue {
    case hosting
    case discovery
    case connection
    case incompatibleVersion
    case walkUnavailable
    case clockUnavailable

    var localizationKey: String {
        switch self {
        case .hosting: "settings.multi.hostError"
        case .discovery: "settings.multi.scanError"
        case .connection: "settings.multi.joinError"
        case .incompatibleVersion: "settings.multi.version"
        case .walkUnavailable: "settings.multi.walkError"
        case .clockUnavailable: "settings.multi.clockError"
        }
    }
}

@MainActor
final class LANMultiplayerService: ObservableObject {
    private enum Constants {
        static let protocolVersion = 15
        static let snapshotSchemaVersion = 79
        static let discoveryAddress = "239.255.81.42"
        static let discoveryPort: UInt16 = 45_444
        static let announcementInterval: UInt64 = 1_500_000_000
        static let staleAnnouncementAfter: TimeInterval = 5
        static let clockHeartbeatInterval: UInt64 = 5_000_000_000
        static let clockResponseTimeout: UInt64 = 30_000_000_000
        static let hotelActionTimeout: UInt64 = 30_000_000_000
        static let maximumAnnouncementSize = 1_024
        static let maximumFrameSize = 8 * 1_024 * 1_024
    }

    private struct Announcement: Codable {
        let sessionID: UUID
        let villageName: String
        let tcpPort: UInt16
    }

    private struct Handshake: Codable {
        let protocolVersion: Int
        let villageName: String
        let participantID: String
        let layout: LANVillageLayout?
        let sessionSize: Int
    }

    private struct PeerMessage: Codable {
        enum Kind: String, Codable {
            case layout
            case roster
            case snapshot
            case traveller
            case hotelAction
            case hotelActionResponse
            case visitorTransfer
            case hotelSleepReady
            case hotelSleepStart
            case hotelSleepAbort
            case clockRequest
            case clockPending
            case clockResponse
        }

        let kind: Kind
        var layout: LANVillageLayout? = nil
        var sessionSize: Int? = nil
        var villageName: String? = nil
        var villages: [LANSessionVillage]? = nil
        var sourceParticipantID: String? = nil
        var destinationParticipantID: String? = nil
        var snapshot: WorldSnapshot? = nil
        var traveller: LANTravellerPresentation? = nil
        var hotelAction: LANHotelActionRequest? = nil
        var hotelActionResponse: LANHotelActionResponse? = nil
        var visitorTransfer: LANVisitorTransferMessage? = nil
        var hotelSleepReady: Bool? = nil
        var hotelSleepRound: UUID? = nil
        var clockRequestID: UUID? = nil
        var clockReading: LANClockReading? = nil
        var clockInitial: Bool? = nil
    }

    private enum PeerRole: Equatable {
        case incomingClient
        case outgoingHost
    }

    private final class Peer {
        let id: UUID
        let connection: NWConnection
        let role: PeerRole
        var buffer = Data()
        var villageName: String?
        var participantID: String?
        var layout: LANVillageLayout?
        var snapshot: WorldSnapshot?
        var traveller: LANTravellerPresentation?
        var sessionSize = 0
        var requiresInitialClockAlignment = false
        var handshakeTimeout: Task<Void, Never>?

        init(id: UUID, connection: NWConnection, role: PeerRole) {
            self.id = id
            self.connection = connection
            self.role = role
        }
    }

    private enum RetryOperation {
        case hosting(String)
        case browsing
        case connecting(LANDiscoveredVillage, String, LANVillageLayout?)
    }

    @Published private(set) var isStartingHost = false
    @Published private(set) var isHosting = false
    @Published private(set) var isBrowsing = false
    @Published private(set) var isConnectingTo: String?
    @Published private(set) var connectedHost: String?
    @Published private(set) var connectedHostLayout: LANVillageLayout?
    @Published private(set) var connectedHostSessionSize = 0
    @Published private(set) var connectedHostSnapshot: WorldSnapshot?
    @Published private(set) var connectedHostTraveller: LANTravellerPresentation?
    @Published private(set) var latestHotelActionResponse: LANHotelActionResponse?
    @Published private(set) var latestVisitorTransferFailure: LANVisitorTransferFailure?
    @Published private(set) var latestVisitorRejection: LANVisitorRejectionNotice?
    @Published private(set) var isLocalHotelSleepReady = false
    @Published private(set) var isMultiplayerHotelSleepStarted = false
    @Published private(set) var hotelSleepFailure: UUID?
    @Published private(set) var discoveredVillages: [LANDiscoveredVillage] = []
    @Published private(set) var connectedClients: [LANConnectedVillage] = []
    @Published private(set) var reservedVillages: [LANReservedVillage] = []
    @Published private(set) var sessionVillages: [LANSessionVillage] = []
    @Published private(set) var participantSnapshots: [String: WorldSnapshot] = [:]
    @Published private(set) var participantTravellers: [String: LANTravellerPresentation] = [:]
    @Published private(set) var hostClockObservation: LANHostClockObservation?
    @Published private(set) var isClockSynchronizing = false
    @Published private(set) var issue: LANMultiplayerIssue?

    var onHotelActionRequest: ((String, String, LANHotelActionRequest) -> LANHotelActionResponse)?
    var onHotelActionResponse: ((LANHotelActionResponse) -> Bool)?
    var onParticipantsDisconnected: ((String, Int, [String]) -> Void)?
    var onVisitorTransfer: ((String, LANVisitorTransferMessage) -> Result<LANVisitorTransferMessage?, LANVisitorTransferMessage.Failure>)?
    var onPendingVisitorRequests: (() -> [RemoteVisitorAcquisitionRequest]?)?
    var onPendingVisitorDeliveries: ((String) -> [RemoteVisitorDelivery]?)?
    var onMultiplayerHotelSleepStart: (() -> Bool)?
    var onMultiplayerHotelSleepStop: (() -> Void)?
    var onHotelSleepAfterLastPlayerDisconnect: (() -> Void)?
    var onHostClockReading: (() -> LANClockReading?)?
    var onClockAlignment: ((LANClockAlignmentTarget) async -> Result<Void, MultiplayerClockAlignmentFailure>)?

    var openToLAN: Bool { isStartingHost || isHosting }
    var hasConnectedPeers: Bool { connectedHost != nil || !connectedClients.isEmpty }
    var connectedPlayerCount: Int {
        if isHosting { return 1 + connectedClients.count }
        if connectedHost != nil { return max(2, connectedHostSessionSize) }
        return 1
    }
    var railConnection: LANRailConnection? {
        guard let localParticipantID,
              hasConnectedPeers || (isHosting && !reservedVillages.isEmpty) else { return nil }
        let villages = isHosting ? hostSessionVillages() : sessionVillages
        guard villages.count > 1 else { return nil }
        return LANRailConnection(localParticipantID: localParticipantID, villages: villages)
    }
    var railLayoutUnavailable: Bool {
        guard let connection = railConnection else { return false }
        return connection.placements() == nil
    }
    var remoteSnapshot: WorldSnapshot? {
        if isHosting, connectedClients.count == 1, connectedClients[0].sessionSize == 2 {
            return connectedClients[0].snapshot
        }
        if connectedHost != nil, connectedHostSessionSize == 2 {
            return connectedHostSnapshot
        }
        return nil
    }
    var remoteTraveller: LANTravellerPresentation? {
        if isHosting, connectedClients.count == 1, connectedClients[0].sessionSize == 2 {
            return connectedClients[0].traveller
        }
        if connectedHost != nil, connectedHostSessionSize == 2 {
            return connectedHostTraveller
        }
        return nil
    }

    private let networkQueue = DispatchQueue(label: "local.aperfectlittleworld.multiplayer")
    private var listener: NWListener?
    private var group: NWConnectionGroup?
    private var groupIsReady = false
    private var hostVillageName: String?
    private(set) var localParticipantID: String?
    private var localGameGeneration: Int?
    private var localLayout: LANVillageLayout?
    private var localSnapshot: WorldSnapshot?
    private var localSnapshotData: Data?
    private var participantSnapshotData: [String: Data] = [:]
    private var localTraveller: LANTravellerPresentation?
    private var localSessionID = UUID()
    private(set) var sessionParticipantID: String?
    private(set) var sessionGameGeneration: Int?
    private var lastPlacedVillages: [String: (layout: LANVillageLayout, stationX: Int)] = [:]
    private var clientPeerID: UUID?
    private var peers: [UUID: Peer] = [:]
    private var announcements: [UUID: (village: LANDiscoveredVillage, lastSeen: Date)] = [:]
    private var advertisementTask: Task<Void, Never>?
    private var expiryTask: Task<Void, Never>?
    private var retryOperation: RetryOperation?

    func setBrowsing(_ value: Bool) {
        guard isBrowsing != value else { return }
        isBrowsing = value
        issue = nil
        if value {
            retryOperation = .browsing
            startNetworkGroupIfNeeded()
            startExpiryTask()
        } else {
            announcements.removeAll()
            discoveredVillages = []
            expiryTask?.cancel()
            expiryTask = nil
            stopNetworkGroupIfUnused()
        }
    }

    func startHosting(villageName: String, layout: LANVillageLayout?) {
        guard !openToLAN, connectedHost == nil, isConnectingTo == nil else { return }
        let name = villageName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let localParticipantID, !localParticipantID.isEmpty,
              let localGameGeneration else {
            issue = .hosting
            return
        }

        issue = nil
        latestHotelActionResponse = nil
        retryOperation = .hosting(name)
        hostVillageName = name
        sessionParticipantID = localParticipantID
        sessionGameGeneration = localGameGeneration
        localLayout = layout
        localSessionID = UUID()
        reservedVillages = []
        lastPlacedVillages = [:]
        isStartingHost = true

        do {
            let listener = try NWListener(using: .tcp, on: .any)
            self.listener = listener
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.handleListenerState(state)
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor [weak self] in
                    self?.accept(connection)
                }
            }
            listener.start(queue: networkQueue)
        } catch {
            isStartingHost = false
            hostVillageName = nil
            issue = .hosting
        }
    }

    func stopHosting(preservingRetry: Bool = false) {
        for pending in Array(pendingHotelActions.values) {
            finishHotelAction(hotelActionFailure(pending.request, .deliveryUnknown), pending: pending)
        }
        if !preservingRetry {
            if case .hosting = retryOperation { retryOperation = nil }
            issue = nil
        }
        isStartingHost = false
        isHosting = false
        hostClockStartup?.cancel()
        hostClockStartup = nil
        hostClockStartupID = nil
        hostClockStarted = false
        isClockSynchronizing = false
        hostVillageName = nil
        resetHotelSleepState()
        advertisementTask?.cancel()
        advertisementTask = nil
        listener?.stateUpdateHandler = nil
        listener?.newConnectionHandler = nil
        listener?.cancel()
        listener = nil

        let incomingIDs = peers.values
            .filter { $0.role == .incomingClient }
            .map(\.id)
        incomingIDs.forEach { removePeer($0) }
        connectedClients = []
        reservedVillages = []
        lastPlacedVillages = [:]
        sessionVillages = []
        participantSnapshots = [:]
        participantSnapshotData = [:]
        participantTravellers = [:]
        stopNetworkGroupIfUnused()
    }

    func connect(to village: LANDiscoveredVillage, localVillageName: String, layout: LANVillageLayout?) {
        guard !openToLAN, connectedHost == nil, isConnectingTo == nil else { return }
        let name = localVillageName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let localParticipantID, !localParticipantID.isEmpty,
              let localGameGeneration else {
            issue = .connection
            return
        }

        issue = nil
        latestHotelActionResponse = nil
        isConnectingTo = village.name
        currentClientVillageName = name
        localLayout = layout
        retryOperation = .connecting(village, name, layout)
        sessionParticipantID = localParticipantID
        sessionGameGeneration = localGameGeneration
        let connection = NWConnection(to: village.endpoint, using: .tcp)
        let peer = Peer(id: UUID(), connection: connection, role: .outgoingHost)
        clientPeerID = peer.id
        peers[peer.id] = peer
        configure(peer)
        startHandshakeTimeout(for: peer.id)
        connection.start(queue: networkQueue)
    }

    func disconnectFromHost() {
        guard let clientPeerID else { return }
        removePeer(clientPeerID)
        self.clientPeerID = nil
        connectedHost = nil
        connectedHostLayout = nil
        connectedHostSessionSize = 0
        connectedHostSnapshot = nil
        connectedHostTraveller = nil
        resetHotelSleepState()
        isConnectingTo = nil
        issue = nil
    }

    func updateLocalLayout(_ layout: LANVillageLayout?) {
        guard localLayout != layout else { return }
        localLayout = layout
        if isHosting {
            broadcastHostLayout()
        } else if connectedHost != nil, let clientPeerID {
            sendLocalState(to: clientPeerID)
        }
    }

    func updateLocalParticipantID(_ id: String?, generation: Int) {
        let trimmedID = id?.trimmingCharacters(in: .whitespacesAndNewlines)
        localParticipantID = trimmedID?.isEmpty == false ? trimmedID : nil
        localGameGeneration = generation
    }

    func updateLocalSnapshot(_ snapshot: WorldSnapshot) {
        guard snapshot.schemaVersion == Constants.snapshotSchemaVersion else {
            issue = .connection
            return
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(PeerMessage(kind: .snapshot,
                                                          sourceParticipantID: localParticipantID,
                                                          snapshot: snapshot)),
              data.count <= Constants.maximumFrameSize else {
            issue = .connection
            return
        }
        guard data != localSnapshotData else { return }
        localSnapshot = snapshot
        localSnapshotData = data
        if isHosting {
            broadcastHostSnapshot()
        } else if connectedHost != nil, let clientPeerID, let localParticipantID {
            sendSnapshot(snapshot, sourceParticipantID: localParticipantID, to: clientPeerID)
        }
    }

    func updateLocalTraveller(_ traveller: LANTravellerPresentation?) {
        guard traveller?.isValid != false else {
            issue = .connection
            return
        }
        guard traveller != localTraveller else { return }
        localTraveller = traveller
        if isHosting {
            broadcastHostTraveller()
        } else if let clientPeerID, let localParticipantID {
            sendTraveller(traveller, sourceParticipantID: localParticipantID, to: clientPeerID)
        }
    }

    @discardableResult
    func requestRemoteHotelAction(_ action: LANHotelAction, destinationParticipantID: String,
                                  playerName: String) -> UUID? {
        guard hasConnectedPeers, let localParticipantID,
              destinationParticipantID != localParticipantID,
              sessionVillages.contains(where: {
                  $0.participantID == destinationParticipantID && $0.isConnected
              }),
              let targetID = hotelMessagePeer(for: destinationParticipantID) else { return nil }
        let requestID = UUID()
        let request = LANHotelActionRequest(requestID: requestID, action: action, playerName: playerName)
        guard request.hasValidPlayerName else { return nil }
        pendingHotelActions[requestID] = PendingHotelAction(
            request: request, sourceID: localParticipantID, destinationID: destinationParticipantID)
        armHotelActionTimeout(requestID)
        send(PeerMessage(kind: .hotelAction,
                         sourceParticipantID: localParticipantID,
                         destinationParticipantID: destinationParticipantID, hotelAction: request),
             to: targetID)
        return requestID
    }

    @discardableResult
    func sendVisitorTransfer(_ payload: LANVisitorTransferMessage, destinationID: String) -> Bool {
        guard hasConnectedPeers, let localParticipantID,
              payload.permits(source: localParticipantID, destination: destinationID),
              sessionVillages.contains(where: { $0.participantID == destinationID && $0.isConnected }),
              let peerID = hotelMessagePeer(for: destinationID) else { return false }
        send(PeerMessage(kind: .visitorTransfer, sourceParticipantID: localParticipantID,
                         destinationParticipantID: destinationID, visitorTransfer: payload), to: peerID)
        return true
    }

    func resumeVisitorTransfers() {
        guard hasConnectedPeers, !isClockSynchronizing, !isHosting || hostClockStarted else { return }
        for village in sessionVillages where village.isConnected && village.participantID != localParticipantID {
            _ = sendVisitorTransfer(.ready(UUID()), destinationID: village.participantID)
            replayVisitorTransfers(to: village.participantID)
        }
    }

    private func replayVisitorTransfers(to participantID: String) {
        guard hasConnectedPeers, !isClockSynchronizing, !isHosting || hostClockStarted,
              let requests = onPendingVisitorRequests?(),
              let deliveries = onPendingVisitorDeliveries?(participantID) else { return }
        for request in requests where request.destinationID == participantID {
            _ = sendVisitorTransfer(.request(request), destinationID: participantID)
        }
        for delivery in deliveries {
            _ = sendVisitorTransfer(.delivery(delivery), destinationID: participantID)
        }
    }

    func reportLocalHotelSleepReady(_ ready: Bool) {
        guard hasConnectedPeers, !isMultiplayerHotelSleepStarted,
              let localParticipantID else { return }
        isLocalHotelSleepReady = ready
        if isHosting {
            if ready {
                readyHotelSleepParticipants.insert(localParticipantID)
            } else {
                readyHotelSleepParticipants.remove(localParticipantID)
            }
            startMultiplayerHotelSleepIfReady()
        } else if let clientPeerID {
            send(PeerMessage(kind: .hotelSleepReady, hotelSleepReady: ready), to: clientPeerID)
        }
    }

    func reportLocalHotelSleepFinished() {
        guard isMultiplayerHotelSleepStarted else { return }
        isMultiplayerHotelSleepStarted = false
        isLocalHotelSleepReady = false
    }

    func reportLocalHotelSleepFailure() {
        guard isMultiplayerHotelSleepStarted || isLocalHotelSleepReady else { return }
        let cancelledWhileWaiting = !isHosting && isLocalHotelSleepReady && !isMultiplayerHotelSleepStarted
        let round = isMultiplayerHotelSleepStarted ? (hotelSleepRound ?? UUID()) : UUID()
        abortHotelSleep(round: round, notifyPeers: true)
        hotelSleepCancelledWhileWaiting = cancelledWhileWaiting
    }

    func retry() {
        guard let retryOperation else { return }
        issue = nil
        switch retryOperation {
        case .hosting(let name):
            if isHosting {
                resetNetworkGroup()
                startNetworkGroupIfNeeded()
            } else {
                startHosting(villageName: name, layout: localLayout)
            }
        case .browsing:
            resetNetworkGroup()
            if !isBrowsing { setBrowsing(true) } else { startNetworkGroupIfNeeded() }
        case .connecting(let village, let localName, let layout):
            connect(to: village, localVillageName: localName, layout: layout)
        }
    }

    func dismissIssue() {
        issue = nil
    }

    func closeForGameChange() {
        stopHosting()
        disconnectFromHost()
        issue = nil
        stopNetworkGroupIfUnused()
    }

    func closeForWalkFailure() {
        closeForGameChange()
        issue = .walkUnavailable
    }

    private func startNetworkGroupIfNeeded() {
        guard group == nil else { return }
        guard let port = NWEndpoint.Port(rawValue: Constants.discoveryPort) else {
            issue = .discovery
            return
        }
        guard let address = IPv4Address(Constants.discoveryAddress) else {
            issue = .discovery
            return
        }
        let endpoint = NWEndpoint.hostPort(host: .ipv4(address), port: port)
        do {
            let multicast = try NWMulticastGroup(
                for: [endpoint],
                from: nil,
                disableUnicast: true
            )
            let group = NWConnectionGroup(with: multicast, using: .udp)
            self.group = group
            group.stateUpdateHandler = { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.handleGroupState(state)
                }
            }
            group.setReceiveHandler(
                maximumMessageSize: Constants.maximumAnnouncementSize,
                rejectOversizedMessages: true
            ) { [weak self] (message: NWConnectionGroup.Message, data: Data?, isComplete: Bool) in
                guard isComplete, let data, let endpoint = message.remoteEndpoint else { return }
                Task { @MainActor [weak self] in
                    self?.receiveAnnouncement(data, from: endpoint)
                }
            }
            group.start(queue: networkQueue)
        } catch {
            issue = .discovery
        }
    }

    private func handleGroupState(_ state: NWConnectionGroup.State) {
        switch state {
        case .ready:
            groupIsReady = true
            if isBrowsing { startExpiryTask() }
            if isHosting { startAdvertisementTask() }
        case .failed:
            resetNetworkGroup()
            issue = .discovery
            if openToLAN { stopHosting(preservingRetry: true) }
        case .cancelled:
            groupIsReady = false
        default:
            break
        }
    }

    private func handleListenerState(_ state: NWListener.State) {
        switch state {
        case .ready:
            isStartingHost = false
            isHosting = true
            startNetworkGroupIfNeeded()
            if groupIsReady { startAdvertisementTask() }
        case .failed:
            issue = .hosting
            stopHosting(preservingRetry: true)
        default:
            break
        }
    }

    private func startAdvertisementTask() {
        guard advertisementTask == nil, groupIsReady else { return }
        advertisementTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.isHosting else { return }
                self.sendAnnouncement()
                do {
                    try await Task.sleep(nanoseconds: Constants.announcementInterval)
                } catch {
                    return
                }
            }
        }
    }

    private func sendAnnouncement() {
        guard isHosting, groupIsReady, let group, let hostVillageName,
              let port = listener?.port?.rawValue else { return }
        let announcement = Announcement(
            sessionID: localSessionID,
            villageName: hostVillageName,
            tcpPort: port
        )
        guard let data = try? JSONEncoder().encode(announcement) else {
            issue = .discovery
            return
        }
        group.send(content: data, to: nil, message: .default) { [weak self] error in
            guard error != nil else { return }
            Task { @MainActor [weak self] in
                guard let self, self.isHosting else { return }
                self.issue = .discovery
            }
        }
    }

    private func receiveAnnouncement(_ data: Data, from endpoint: NWEndpoint) {
        guard isBrowsing,
              let announcement = try? JSONDecoder().decode(Announcement.self, from: data),
              announcement.sessionID != localSessionID,
              !announcement.villageName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              announcement.villageName.count <= 20,
              case .hostPort(let host, _) = endpoint,
              let port = NWEndpoint.Port(rawValue: announcement.tcpPort) else { return }

        let village = LANDiscoveredVillage(
            id: announcement.sessionID,
            name: announcement.villageName,
            endpoint: .hostPort(host: host, port: port)
        )
        announcements[announcement.sessionID] = (village, Date())
        publishDiscoveredVillages()
    }

    private func startExpiryTask() {
        guard expiryTask == nil, isBrowsing else { return }
        expiryTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000)
                } catch {
                    return
                }
                guard let self else { return }
                self.expireAnnouncements()
            }
        }
    }

    private func expireAnnouncements() {
        let now = Date()
        announcements = announcements.filter {
            now.timeIntervalSince($0.value.lastSeen) <= Constants.staleAnnouncementAfter
        }
        publishDiscoveredVillages()
    }

    private func publishDiscoveredVillages() {
        discoveredVillages = announcements.values.map(\.village).sorted {
            let comparison = $0.name.localizedStandardCompare($1.name)
            return comparison == .orderedSame ? $0.id.uuidString < $1.id.uuidString :
                comparison == .orderedAscending
        }
    }

    private func accept(_ connection: NWConnection) {
        guard isHosting else {
            connection.cancel()
            return
        }
        let peer = Peer(id: UUID(), connection: connection, role: .incomingClient)
        peers[peer.id] = peer
        configure(peer)
        startHandshakeTimeout(for: peer.id)
        connection.start(queue: networkQueue)
    }

    private func configure(_ peer: Peer) {
        let id = peer.id
        peer.connection.stateUpdateHandler = { [weak self] state in
            Task { @MainActor [weak self] in
                self?.handlePeerState(state, id: id)
            }
        }
    }

    private func handlePeerState(_ state: NWConnection.State, id: UUID) {
        switch state {
        case .ready:
            sendHandshake(for: id)
            receiveNext(for: id)
        case .failed:
            let role = peers[id]?.role
            removePeer(id, issue: role == .outgoingHost ? .connection : nil)
        case .cancelled:
            removePeer(id)
        default:
            break
        }
    }

    private func sendHandshake(for id: UUID) {
        guard let peer = peers[id] else { return }
        let localName = isHosting ? hostVillageName : currentClientVillageName
        guard let localName, let localParticipantID else {
            removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
            return
        }
        let sessionSize = isHosting
            ? 1 + peers.values.filter { $0.role == .incomingClient }.count
            : 2
        let handshake = Handshake(protocolVersion: Constants.protocolVersion, villageName: localName,
                                  participantID: localParticipantID,
                                  layout: localLayout, sessionSize: sessionSize)
        guard var data = try? JSONEncoder().encode(handshake) else {
            removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
            return
        }
        data.append(0x0A)
        peer.connection.send(content: data, completion: .contentProcessed { [weak self] error in
            guard error != nil else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                let role = self.peers[id]?.role
                self.removePeer(id, issue: role == .outgoingHost ? .connection : nil)
            }
        })
    }

    private var currentClientVillageName: String?
    private var pendingClockRequest: (id: UUID, sentAt: UInt64)?
    private var clockRequestTimeout: Task<Void, Never>?
    private var hostClockStarted = false
    private var hostClockStartup: Task<Bool, Never>?
    private var hostClockStartupID: UUID?
    private var clientClockTask: Task<Void, Never>?
    private struct ClockAnchor {
        let hostDay: Int
        let hostMinute: Double
        let localDay: Int
        let localMinute: Double
        let initialDistance: Int
    }
    private var clientClockAnchor: ClockAnchor?
    private var clientClockComplete = false
    private var readyHotelSleepParticipants = Set<String>()
    private var hotelSleepRound: UUID?
    private var hotelSleepParticipants = Set<String>()
    private var hotelSleepCancelledWhileWaiting = false
    private struct PendingHotelAction {
        let request: LANHotelActionRequest
        let sourceID: String
        let destinationID: String
    }
    private var pendingHotelActions: [UUID: PendingHotelAction] = [:]
    private var hotelActionTimeouts: [UUID: Task<Void, Never>] = [:]

    @discardableResult
    func requestHostClockReading() -> Bool {
        guard connectedHost != nil, let clientPeerID, pendingClockRequest == nil else { return false }
        let id = UUID()
        pendingClockRequest = (id, DispatchTime.now().uptimeNanoseconds)
        armClockRequestTimeout(id, peerID: clientPeerID)
        send(PeerMessage(kind: .clockRequest, clockRequestID: id), to: clientPeerID)
        return true
    }

    private func armClockRequestTimeout(_ requestID: UUID, peerID: UUID) {
        clockRequestTimeout?.cancel()
        clockRequestTimeout = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: Constants.clockResponseTimeout)
            } catch {
                return
            }
            guard let self, self.clientPeerID == peerID,
                  self.pendingClockRequest?.id == requestID else { return }
            self.removePeer(peerID, issue: .clockUnavailable)
        }
    }

    private func respondToClockRequest(_ requestID: UUID, peerID: UUID) {
        let sessionID = localSessionID
        guard let peer = peers[peerID] else { return }
        let initial = peer.requiresInitialClockAlignment
        let needsHostStartup = !hostClockStarted
        if needsHostStartup, hostClockStartup == nil {
            guard let align = onClockAlignment else {
                removePeer(peerID, issue: .clockUnavailable)
                return
            }
            let startupID = UUID()
            hostClockStartupID = startupID
            isClockSynchronizing = true
            hostClockStartup = Task {
                if case .success = await align(.timeOfDay(Balance.hotelWakeMinute)) { return true }
                return false
            }
        }
        let startup = hostClockStartup
        let startupID = hostClockStartupID
        Task { [weak self] in
            let heartbeat: Task<Void, Never>? = needsHostStartup ? Task { [weak self] in
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(nanoseconds: Constants.clockHeartbeatInterval)
                    } catch {
                        return
                    }
                    guard let self, self.isHosting, self.localSessionID == sessionID,
                          self.peers[peerID] != nil else { return }
                    self.send(PeerMessage(kind: .clockPending, clockRequestID: requestID), to: peerID)
                }
            } : nil
            defer { heartbeat?.cancel() }
            let ready = await startup?.value ?? true
            guard let self, self.isHosting, self.localSessionID == sessionID else { return }
            if needsHostStartup {
                guard ready, self.hostClockStarted || self.hostClockStartupID == startupID else {
                    if self.hostClockStartupID == startupID {
                        self.hostClockStartup = nil
                        self.hostClockStartupID = nil
                        self.isClockSynchronizing = false
                    }
                    if self.peers[peerID] != nil {
                        self.removePeer(peerID, issue: .clockUnavailable)
                    }
                    return
                }
                self.hostClockStarted = true
                if self.hostClockStartupID == startupID {
                    self.hostClockStartup = nil
                    self.hostClockStartupID = nil
                    self.isClockSynchronizing = false
                }
            }
            guard self.peers[peerID] != nil else { return }
            guard let reading = self.onHostClockReading?(), reading.isValid else {
                self.removePeer(peerID, issue: .clockUnavailable)
                return
            }
            self.peers[peerID]?.requiresInitialClockAlignment = false
            self.send(PeerMessage(kind: .clockResponse, clockRequestID: requestID,
                                  clockReading: reading, clockInitial: initial), to: peerID)
        }
    }

    private func synchronizeClientClock(_ observation: LANHostClockObservation,
                                        initial: Bool, peerID: UUID) {
        guard !clientClockComplete, clientClockTask == nil, clientPeerID == peerID else {
            removePeer(peerID, issue: .clockUnavailable)
            return
        }
        if initial {
            guard clientClockAnchor == nil else {
                removePeer(peerID, issue: .clockUnavailable)
                return
            }
            startClientClockAlignment(to: .timeOfDay(Balance.hotelWakeMinute), peerID: peerID)
            return
        }
        if observation.reading.isAligning {
            retryClientClockReading(peerID: peerID)
            return
        }
        guard observation.reading.minutesPerSecond > 0,
              let local = onHostClockReading?(), local.isValid,
              let target = projectedClockMinute(observation) else {
            removePeer(peerID, issue: .clockUnavailable)
            return
        }
        if local.isAligning {
            retryClientClockReading(peerID: peerID)
            return
        }
        let localMinute = Int(local.minuteOfDay)
        if clientClockAnchor == nil {
            let distance = (target - localMinute + Balance.minutesPerDay) % Balance.minutesPerDay
            clientClockAnchor = ClockAnchor(hostDay: observation.reading.day,
                                            hostMinute: observation.reading.minuteOfDay,
                                            localDay: local.day, localMinute: local.minuteOfDay,
                                            initialDistance: distance)
        }
        guard let anchor = clientClockAnchor,
              let hostElapsed = clockMinutes(fromDay: anchor.hostDay, minute: anchor.hostMinute,
                                            toDay: observation.reading.day,
                                            minute: observation.reading.minuteOfDay),
              let localElapsed = clockMinutes(fromDay: anchor.localDay, minute: anchor.localMinute,
                                             toDay: local.day, minute: local.minuteOfDay) else {
            removePeer(peerID, issue: .clockUnavailable)
            return
        }
        let remaining = Double(anchor.initialDistance) + hostElapsed - localElapsed
        guard remaining.isFinite else {
            removePeer(peerID, issue: .clockUnavailable)
            return
        }
        if remaining < 1 {
            clientClockComplete = true
            isClockSynchronizing = false
            return
        }
        let step = Int(min(remaining, Double(Balance.minutesPerDay - 1)))
        let nextMinute = localMinute + step
        let (targetDay, dayOverflow) = local.day.addingReportingOverflow(nextMinute / Balance.minutesPerDay)
        guard !dayOverflow else {
            removePeer(peerID, issue: .clockUnavailable)
            return
        }
        startClientClockAlignment(to: .absolute(day: targetDay,
                                               minute: nextMinute % Balance.minutesPerDay), peerID: peerID)
    }

    private func retryClientClockReading(peerID: UUID) {
        clientClockTask = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 100_000_000)
            } catch {
                return
            }
            guard let self, self.clientPeerID == peerID else { return }
            self.clientClockTask = nil
            if !self.requestHostClockReading() {
                self.removePeer(peerID, issue: .clockUnavailable)
            }
        }
    }

    private func startClientClockAlignment(to target: LANClockAlignmentTarget, peerID: UUID) {
        guard clientClockTask == nil, let align = onClockAlignment else {
            removePeer(peerID, issue: .clockUnavailable)
            return
        }
        clientClockTask = Task { [weak self] in
            let result = await align(target)
            guard let self, self.clientPeerID == peerID else { return }
            self.clientClockTask = nil
            guard !Task.isCancelled, case .success = result,
                  self.requestHostClockReading() else {
                self.removePeer(peerID, issue: .clockUnavailable)
                return
            }
        }
    }

    private func projectedClockMinute(_ observation: LANHostClockObservation) -> Int? {
        let now = DispatchTime.now().uptimeNanoseconds
        guard now >= observation.receivedAtNanoseconds else { return nil }
        let elapsed = (Double(observation.roundTripNanoseconds) / 2 +
                       Double(now - observation.receivedAtNanoseconds)) / 1_000_000_000
        let minute = observation.reading.minuteOfDay + elapsed * observation.reading.minutesPerSecond
        guard minute.isFinite, minute >= 0, minute < Double(Int.max / 2) else { return nil }
        return Int(minute) % Balance.minutesPerDay
    }

    private func clockMinutes(fromDay: Int, minute: Double, toDay: Int, minute endMinute: Double) -> Double? {
        let (days, dayOverflow) = toDay.subtractingReportingOverflow(fromDay)
        guard !dayOverflow, days >= 0 else { return nil }
        let result = Double(days) * Double(Balance.minutesPerDay) + endMinute - minute
        guard result.isFinite, result >= 0 else { return nil }
        return result
    }

    func updateLocalVillageName(_ name: String?) {
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        currentClientVillageName = trimmedName
        if openToLAN, let trimmedName, !trimmedName.isEmpty {
            hostVillageName = trimmedName
        }
        if isHosting {
            broadcastHostLayout()
        } else if connectedHost != nil, let clientPeerID {
            sendLayoutUpdate(to: clientPeerID, sessionSize: connectedHostSessionSize)
        }
    }

    private func startHandshakeTimeout(for id: UUID) {
        peers[id]?.handshakeTimeout = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 10_000_000_000)
            } catch {
                return
            }
            guard let self, self.peers[id]?.villageName == nil else { return }
            let role = self.peers[id]?.role
            self.removePeer(id, issue: role == .outgoingHost ? .connection : nil)
        }
    }

    private func receiveNext(for id: UUID) {
        guard let peer = peers[id] else { return }
        peer.connection.receive(
            minimumIncompleteLength: 1,
            maximumLength: Constants.maximumFrameSize
        ) { [weak self] data, _, isComplete, error in
            let failed = error != nil
            Task { @MainActor [weak self] in
                guard let self, let peer = self.peers[id] else { return }
                if failed {
                    self.removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                    return
                }
                if let data {
                    peer.buffer.append(data)
                    self.processMessages(for: id)
                    guard self.peers[id] != nil else { return }
                    guard peer.buffer.count <= Constants.maximumFrameSize else {
                        self.removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                }
                guard self.peers[id] != nil else { return }
                if isComplete {
                    self.removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                } else {
                    self.receiveNext(for: id)
                }
            }
        }
    }

    private func processMessages(for id: UUID) {
        while let peer = peers[id], let newline = peer.buffer.firstIndex(of: 0x0A) {
            let frame = Data(peer.buffer[..<newline])
            peer.buffer.removeSubrange(...newline)
            guard !frame.isEmpty, frame.count <= Constants.maximumFrameSize else {
                removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                return
            }
            if peer.villageName == nil {
                guard let handshake = try? JSONDecoder().decode(Handshake.self, from: frame),
                      handshake.protocolVersion == Constants.protocolVersion,
                      !handshake.villageName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      handshake.villageName.count <= 20,
                      !handshake.participantID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                      handshake.participantID.count <= 128,
                      handshake.participantID != localParticipantID,
                      !peers.values.contains(where: {
                          $0.id != id && $0.role == .incomingClient &&
                              $0.participantID == handshake.participantID
                      }),
                      handshake.layout?.isValid != false,
                      handshake.sessionSize >= 1 else {
                    let issue: LANMultiplayerIssue? = peer.role == .outgoingHost ? .incompatibleVersion : nil
                    removePeer(id, issue: issue)
                    return
                }

                peer.villageName = handshake.villageName
                peer.participantID = handshake.participantID
                peer.layout = handshake.layout
                peer.handshakeTimeout?.cancel()
                peer.handshakeTimeout = nil
                if peer.role == .outgoingHost {
                    connectedHost = handshake.villageName
                    connectedHostLayout = handshake.layout
                    connectedHostSessionSize = handshake.sessionSize
                    isConnectingTo = nil
                    isClockSynchronizing = true
                    clientClockAnchor = nil
                    clientClockComplete = false
                    sendLocalState(to: id)
                    guard requestHostClockReading() else {
                        removePeer(id, issue: .clockUnavailable)
                        return
                    }
                } else {
                    peer.requiresInitialClockAlignment = !hostClockStarted
                    if let index = reservedVillages.firstIndex(where: { $0.id == handshake.participantID }) {
                        reservedVillages[index].name = handshake.villageName
                        if let layout = handshake.layout {
                            reservedVillages[index].layout = layout
                        }
                    } else {
                        reservedVillages.append(LANReservedVillage(id: handshake.participantID,
                                                                   name: handshake.villageName,
                                                                   layout: handshake.layout))
                    }
                    peer.sessionSize = 1 + peers.values.filter {
                        $0.role == .incomingClient && $0.villageName != nil
                    }.count
                    updateConnectedClients()
                    broadcastHostLayout()
                    sendPeerSnapshots(to: id)
                }
                issue = nil
            } else {
                guard let message = try? JSONDecoder().decode(PeerMessage.self, from: frame) else {
                    removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                    return
                }
                switch message.kind {
                case .layout:
                    guard message.layout?.isValid != false,
                          message.villageName.map({
                              !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                                  $0.count <= 20
                          }) ?? true,
                          message.sessionSize.map({ $0 >= 1 }) ?? true else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    peer.layout = message.layout
                    if let name = message.villageName, name != peer.villageName {
                        if let participantID = peer.participantID {
                            participantSnapshots.removeValue(forKey: participantID)
                            participantSnapshotData.removeValue(forKey: participantID)
                        }
                        peer.snapshot = nil
                        if peer.role == .outgoingHost { connectedHostSnapshot = nil }
                        peer.villageName = name
                    }
                    if peer.role == .outgoingHost {
                        connectedHostLayout = message.layout
                        connectedHost = peer.villageName
                        if let sessionSize = message.sessionSize {
                            connectedHostSessionSize = sessionSize
                        }
                    } else {
                        if let participantID = peer.participantID,
                           let index = reservedVillages.firstIndex(where: { $0.id == participantID }) {
                            if let layout = message.layout { reservedVillages[index].layout = layout }
                            if let name = message.villageName { reservedVillages[index].name = name }
                        }
                        if let sessionSize = message.sessionSize {
                            peer.sessionSize = sessionSize
                        }
                        updateConnectedClients()
                        broadcastHostLayout()
                    }
                case .roster:
                    guard peer.role == .outgoingHost,
                          let villages = message.villages,
                          let hostID = peer.participantID,
                          let localParticipantID,
                          villages.first?.participantID == hostID,
                          villages.first?.isConnected == true,
                          villages.allSatisfy(\.isValid),
                          Set(villages.map(\.participantID)).count == villages.count,
                          villages.contains(where: {
                              $0.participantID == localParticipantID && $0.isConnected
                          }) else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    let connected = Set(villages.filter(\.isConnected).map(\.participantID))
                    let departed = sessionVillages.filter {
                        $0.isConnected && $0.participantID != sessionParticipantID &&
                            !connected.contains($0.participantID)
                    }.map(\.participantID).sorted()
                    if let sessionParticipantID, let sessionGameGeneration, !departed.isEmpty {
                        onParticipantsDisconnected?(sessionParticipantID, sessionGameGeneration, departed)
                    }
                    sessionVillages = villages
                    connectedHostSessionSize = villages.filter(\.isConnected).count
                    let connectedNames = Dictionary(uniqueKeysWithValues: villages.filter(\.isConnected)
                        .map { ($0.participantID, $0.name) })
                    participantSnapshots = participantSnapshots.filter {
                        connectedNames[$0.key] == $0.value.villageName
                    }
                    participantSnapshotData = participantSnapshotData.filter {
                        participantSnapshots[$0.key] != nil
                    }
                    participantTravellers = participantTravellers.filter {
                        connectedNames[$0.key] != nil
                    }
                case .snapshot:
                    guard let sourceID = message.sourceParticipantID,
                          sourceID != localParticipantID,
                          let snapshot = message.snapshot,
                          snapshot.schemaVersion == Constants.snapshotSchemaVersion,
                          let sourceVillage = (isHosting ? hostSessionVillages() : sessionVillages)
                            .first(where: { $0.participantID == sourceID && $0.isConnected }),
                          peer.role != .incomingClient || sourceID == peer.participantID else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    guard snapshot.villageName == sourceVillage.name else { continue }
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = [.sortedKeys]
                    guard let encoded = try? encoder.encode(snapshot),
                          encoded.count <= Constants.maximumFrameSize else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    guard encoded != participantSnapshotData[sourceID] else { continue }
                    participantSnapshots[sourceID] = snapshot
                    participantSnapshotData[sourceID] = encoded
                    if peer.role == .outgoingHost, sourceID == peer.participantID {
                        peer.snapshot = snapshot
                        connectedHostSnapshot = snapshot
                    } else if peer.role == .incomingClient {
                        peer.snapshot = snapshot
                        updateConnectedClients()
                        for recipient in peers.values where recipient.role == .incomingClient &&
                            recipient.villageName != nil && recipient.id != id {
                            sendSnapshot(snapshot, sourceParticipantID: sourceID, to: recipient.id)
                        }
                    }
                case .traveller:
                    guard let sourceID = message.sourceParticipantID,
                          sourceID != localParticipantID,
                          (isHosting ? hostSessionVillages() : sessionVillages).contains(where: {
                              $0.participantID == sourceID && $0.isConnected
                          }),
                          peer.role != .incomingClient || sourceID == peer.participantID,
                          message.traveller?.isValid != false else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    participantTravellers[sourceID] = message.traveller
                    if peer.role == .outgoingHost, sourceID == peer.participantID {
                        peer.traveller = message.traveller
                        connectedHostTraveller = message.traveller
                    } else if peer.role == .incomingClient {
                        peer.traveller = message.traveller
                        updateConnectedClients()
                        for recipient in peers.values where recipient.role == .incomingClient &&
                            recipient.villageName != nil && recipient.id != id {
                            sendTraveller(message.traveller, sourceParticipantID: sourceID, to: recipient.id)
                        }
                    }
                case .hotelAction:
                    guard let request = message.hotelAction, request.hasValidPlayerName,
                          let sourceID = message.sourceParticipantID,
                          let destinationID = message.destinationParticipantID,
                          let localParticipantID, sourceID != destinationID,
                          sourceID != localParticipantID,
                          peer.role != .incomingClient || sourceID == peer.participantID,
                          sessionVillages.contains(where: {
                              $0.participantID == sourceID && $0.isConnected
                          }),
                          pendingHotelActions[request.requestID] == nil else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    if destinationID == localParticipantID {
                        guard let onHotelActionRequest else {
                            removePeer(id, issue: .connection)
                            return
                        }
                        let response = onHotelActionRequest(sourceID, request.playerName, request)
                        sendHotelActionResponse(response, sourceID: localParticipantID,
                                                destinationID: sourceID, to: id)
                    } else {
                        guard isHosting, peer.role == .incomingClient else {
                            removePeer(id, issue: .connection)
                            return
                        }
                        guard sessionVillages.contains(where: {
                            $0.participantID == destinationID && $0.isConnected
                        }), let destinationPeerID = hotelMessagePeer(for: destinationID) else {
                            let response = hotelActionFailure(request, .destinationUnavailable)
                            sendHotelActionResponse(response, sourceID: destinationID,
                                                    destinationID: sourceID, to: id)
                            continue
                        }
                        pendingHotelActions[request.requestID] = PendingHotelAction(
                            request: request, sourceID: sourceID, destinationID: destinationID)
                        armHotelActionTimeout(request.requestID)
                        send(message, to: destinationPeerID)
                    }
                case .hotelActionResponse:
                    guard let response = message.hotelActionResponse,
                          let sourceID = message.sourceParticipantID,
                          let destinationID = message.destinationParticipantID,
                          peer.role != .incomingClient || sourceID == peer.participantID,
                          response.isValid else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    guard let pending = pendingHotelActions[response.requestID] else { continue }
                    guard pending.sourceID == destinationID, pending.destinationID == sourceID,
                          pending.request.action == response.action else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    finishHotelAction(response, pending: pending)
                case .visitorTransfer:
                    guard let payload = message.visitorTransfer,
                          let sourceID = message.sourceParticipantID,
                          let destinationID = message.destinationParticipantID,
                          let localParticipantID, sourceID != localParticipantID,
                          peer.role != .incomingClient || sourceID == peer.participantID,
                          payload.permits(source: sourceID, destination: destinationID),
                          sessionVillages.contains(where: {
                              $0.participantID == sourceID && $0.isConnected
                          }) else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    if case .routeFailed = payload, peer.role != .outgoingHost {
                        removePeer(id, issue: .connection)
                        return
                    }
                    if destinationID == localParticipantID {
                        if case .ready = payload {
                            replayVisitorTransfers(to: sourceID)
                        } else if case let .routeFailed(requestID, targetID, failure) = payload {
                            guard sourceID == peer.participantID,
                                  onPendingVisitorRequests?()?.contains(where: {
                                      $0.requestID == requestID && $0.destinationID == targetID
                                  }) == true else { continue }
                            latestVisitorTransferFailure = LANVisitorTransferFailure(
                                requestID: requestID, sourceID: targetID, failure: failure)
                        } else if case let .failed(requestID, failure) = payload {
                            let pendingRequest = onPendingVisitorRequests?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            let pendingDelivery = onPendingVisitorDeliveries?(sourceID)?.contains {
                                $0.requestID == requestID
                            } ?? false
                            guard pendingRequest || pendingDelivery else { continue }
                            latestVisitorTransferFailure = LANVisitorTransferFailure(
                                requestID: requestID, sourceID: sourceID, failure: failure)
                        } else if isClockSynchronizing || (isHosting && !hostClockStarted) {
                            _ = sendVisitorTransfer(.failed(payload.requestID, .unavailable), destinationID: sourceID)
                        } else if let handler = onVisitorTransfer {
                            switch handler(sourceID, payload) {
                            case .success(let reply):
                                if case .rejection(let rejection) = payload {
                                    latestVisitorRejection = LANVisitorRejectionNotice(
                                        sourceID: sourceID, rejection: rejection)
                                }
                                if let reply { _ = sendVisitorTransfer(reply, destinationID: sourceID) }
                            case .failure(let failure):
                                latestVisitorTransferFailure = LANVisitorTransferFailure(
                                    requestID: payload.requestID, sourceID: sourceID, failure: failure)
                                _ = sendVisitorTransfer(.failed(payload.requestID, failure), destinationID: sourceID)
                            }
                        } else {
                            _ = sendVisitorTransfer(.failed(payload.requestID, .unavailable), destinationID: sourceID)
                            issue = .connection
                        }
                    } else {
                        guard isHosting, peer.role == .incomingClient else {
                            removePeer(id, issue: .connection)
                            return
                        }
                        guard sessionVillages.contains(where: {
                            $0.participantID == destinationID && $0.isConnected
                        }), let destinationPeerID = hotelMessagePeer(for: destinationID) else {
                            if case .request = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            }
                            continue
                        }
                        send(message, to: destinationPeerID)
                    }
                case .hotelSleepReady:
                    guard peer.role == .incomingClient,
                          let ready = message.hotelSleepReady,
                          let participantID = peer.participantID else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    if ready {
                        readyHotelSleepParticipants.insert(participantID)
                    } else {
                        readyHotelSleepParticipants.remove(participantID)
                    }
                    startMultiplayerHotelSleepIfReady()
                case .hotelSleepStart:
                    guard peer.role == .outgoingHost, let round = message.hotelSleepRound else {
                        removePeer(id)
                        return
                    }
                    if hotelSleepCancelledWhileWaiting {
                        hotelSleepRound = round
                        send(PeerMessage(kind: .hotelSleepAbort, hotelSleepRound: round), to: id)
                        continue
                    }
                    guard isLocalHotelSleepReady, !isMultiplayerHotelSleepStarted else {
                        removePeer(id)
                        return
                    }
                    beginMultiplayerHotelSleep(round: round)
                case .hotelSleepAbort:
                    guard let round = message.hotelSleepRound else {
                        removePeer(id)
                        return
                    }
                    if peer.role == .incomingClient {
                        guard let participantID = peer.participantID,
                              round == hotelSleepRound ||
                                (isMultiplayerHotelSleepStarted &&
                                 hotelSleepParticipants.contains(participantID)) ||
                                (!isMultiplayerHotelSleepStarted &&
                                 readyHotelSleepParticipants.contains(participantID)) else { continue }
                        abortHotelSleep(round: hotelSleepRound ?? round, notifyPeers: true)
                    } else {
                        guard round == hotelSleepRound ||
                                (!isMultiplayerHotelSleepStarted &&
                                 (isLocalHotelSleepReady || hotelSleepCancelledWhileWaiting)) else { continue }
                        abortHotelSleep(round: round, notifyPeers: false)
                    }
                case .clockRequest:
                    guard peer.role == .incomingClient, let requestID = message.clockRequestID else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    respondToClockRequest(requestID, peerID: id)
                case .clockPending:
                    guard peer.role == .outgoingHost, let requestID = message.clockRequestID,
                          pendingClockRequest?.id == requestID else {
                        removePeer(id, issue: .clockUnavailable)
                        return
                    }
                    armClockRequestTimeout(requestID, peerID: id)
                case .clockResponse:
                    guard peer.role == .outgoingHost, let requestID = message.clockRequestID,
                          let pending = pendingClockRequest, pending.id == requestID,
                          let reading = message.clockReading, reading.isValid,
                          let initial = message.clockInitial else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    let now = DispatchTime.now().uptimeNanoseconds
                    guard now >= pending.sentAt else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    clockRequestTimeout?.cancel()
                    clockRequestTimeout = nil
                    pendingClockRequest = nil
                    let observation = LANHostClockObservation(
                        reading: reading, roundTripNanoseconds: now - pending.sentAt,
                        receivedAtNanoseconds: now)
                    hostClockObservation = observation
                    synchronizeClientClock(observation, initial: initial, peerID: id)
                }
            }
        }
    }

    private func sendLayoutUpdate(to id: UUID, sessionSize: Int?) {
        guard let peer = peers[id], peer.villageName != nil else { return }
        let name = isHosting ? hostVillageName : currentClientVillageName
        let message = PeerMessage(kind: .layout, layout: localLayout, sessionSize: sessionSize,
                                  villageName: name)
        send(message, to: id)
    }

    private func sendLocalState(to id: UUID) {
        guard let peer = peers[id], peer.villageName != nil else { return }
        let sessionSize = isHosting ? peer.sessionSize : connectedHostSessionSize
        sendLayoutUpdate(to: id, sessionSize: sessionSize == 0 ? nil : sessionSize)
        if let snapshot = localSnapshot, let localParticipantID {
            sendSnapshot(snapshot, sourceParticipantID: localParticipantID, to: id)
        }
        if let localParticipantID {
            sendTraveller(localTraveller, sourceParticipantID: localParticipantID, to: id)
        }
    }

    private func sendSnapshot(_ snapshot: WorldSnapshot, sourceParticipantID: String, to id: UUID) {
        send(PeerMessage(kind: .snapshot, sourceParticipantID: sourceParticipantID,
                         snapshot: snapshot), to: id)
    }

    private func sendPeerSnapshots(to id: UUID) {
        guard isHosting, let recipient = peers[id], recipient.villageName != nil else { return }
        for village in reservedVillages where village.id != recipient.participantID {
            guard let snapshot = participantSnapshots[village.id],
                  peers.values.contains(where: {
                      $0.role == .incomingClient && $0.participantID == village.id && $0.villageName != nil
                  }) else { continue }
            sendSnapshot(snapshot, sourceParticipantID: village.id, to: id)
        }
    }

    private func sendTraveller(_ traveller: LANTravellerPresentation?, sourceParticipantID: String, to id: UUID) {
        let message = PeerMessage(kind: .traveller, sourceParticipantID: sourceParticipantID, traveller: traveller)
        send(message, to: id)
    }

    private func hotelMessagePeer(for participantID: String) -> UUID? {
        if isHosting {
            return peers.values.first(where: {
                $0.role == .incomingClient && $0.villageName != nil && $0.participantID == participantID
            })?.id
        }
        return connectedHost == nil ? nil : clientPeerID
    }

    private func sendHotelActionResponse(_ response: LANHotelActionResponse, sourceID: String,
                                         destinationID: String, to peerID: UUID) {
        send(PeerMessage(kind: .hotelActionResponse, sourceParticipantID: sourceID,
                         destinationParticipantID: destinationID, hotelActionResponse: response), to: peerID)
    }

    private func hotelActionFailure(_ request: LANHotelActionRequest,
                                    _ failure: LANHotelActionResponse.Failure) -> LANHotelActionResponse {
        LANHotelActionResponse(requestID: request.requestID, action: request.action,
                               succeeded: false, booking: nil, failure: failure)
    }

    private func armHotelActionTimeout(_ requestID: UUID) {
        hotelActionTimeouts[requestID] = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: Constants.hotelActionTimeout)
            } catch {
                return
            }
            guard let self, let pending = self.pendingHotelActions[requestID] else { return }
            self.finishHotelAction(self.hotelActionFailure(pending.request, .deliveryUnknown), pending: pending)
        }
    }

    private func finishHotelAction(_ response: LANHotelActionResponse, pending: PendingHotelAction) {
        pendingHotelActions.removeValue(forKey: response.requestID)
        hotelActionTimeouts.removeValue(forKey: response.requestID)?.cancel()
        if pending.sourceID == localParticipantID {
            latestHotelActionResponse = response
            let accepted = onHotelActionResponse?(response) ?? false
            if response.succeeded, accepted, case .sleep = response.action {
                reportLocalHotelSleepReady(true)
            }
        } else if isHosting, let peerID = hotelMessagePeer(for: pending.sourceID) {
            sendHotelActionResponse(response, sourceID: pending.destinationID,
                                    destinationID: pending.sourceID, to: peerID)
        }
    }

    private func send(_ message: PeerMessage, to id: UUID) {
        guard let peer = peers[id], peer.villageName != nil else { return }
        guard var data = try? JSONEncoder().encode(message),
              data.count <= Constants.maximumFrameSize else {
            removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
            return
        }
        data.append(0x0A)
        peer.connection.send(content: data, completion: .contentProcessed { [weak self] error in
            guard error != nil else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                let role = self.peers[id]?.role
                self.removePeer(id, issue: role == .outgoingHost ? .connection : nil)
            }
        })
    }

    private func broadcastHostLayout() {
        guard isHosting else { return }
        let sessionSize = 1 + peers.values.filter {
            $0.role == .incomingClient && $0.villageName != nil
        }.count
        let villages = hostSessionVillages()
        sessionVillages = villages
        if let localParticipantID,
           let placements = LANRailConnection(localParticipantID: localParticipantID, villages: villages).placements() {
            let layouts = Dictionary(uniqueKeysWithValues: villages.compactMap { village in
                village.layout.map { (village.participantID, $0) }
            })
            for placement in placements where placement.isConnected {
                if let layout = layouts[placement.participantID] {
                    lastPlacedVillages[placement.participantID] = (layout, placement.station.x)
                }
            }
        }
        for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil {
            peer.sessionSize = sessionSize
            send(PeerMessage(kind: .roster, villages: villages), to: peer.id)
            sendLocalState(to: peer.id)
            for (sourceID, traveller) in participantTravellers where sourceID != peer.participantID {
                sendTraveller(traveller, sourceParticipantID: sourceID, to: peer.id)
            }
        }
        updateConnectedClients()
    }

    private func hostSessionVillages() -> [LANSessionVillage] {
        guard let localParticipantID, let hostVillageName else { return [] }
        let connectedPeers: [String: Peer] = Dictionary(uniqueKeysWithValues: peers.values.compactMap { peer in
            guard peer.role == .incomingClient, peer.villageName != nil,
                  let participantID = peer.participantID else { return nil }
            return (participantID, peer)
        })
        return [LANSessionVillage(participantID: localParticipantID, name: hostVillageName,
                                  layout: localLayout, isConnected: true, reservedStationX: nil)] +
            reservedVillages.map {
                let peer = connectedPeers[$0.id]
                return LANSessionVillage(participantID: $0.id, name: $0.name,
                                         layout: peer == nil ? $0.layout : peer?.layout,
                                         isConnected: peer != nil, reservedStationX: $0.reservedStationX)
            }
    }

    private func broadcastHostSnapshot() {
        guard isHosting, let localSnapshot, let localParticipantID else { return }
        for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil {
            sendSnapshot(localSnapshot, sourceParticipantID: localParticipantID, to: peer.id)
        }
    }

    private func broadcastHostTraveller() {
        guard isHosting, let localParticipantID else { return }
        for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil {
            sendTraveller(localTraveller, sourceParticipantID: localParticipantID, to: peer.id)
        }
    }

    private func startMultiplayerHotelSleepIfReady() {
        guard isHosting, !isMultiplayerHotelSleepStarted, let localParticipantID else { return }
        let clients = peers.values.filter {
            $0.role == .incomingClient && $0.villageName != nil && $0.participantID != nil
        }
        let clientParticipantIDs = clients.compactMap(\.participantID)
        guard !clients.isEmpty,
              clientParticipantIDs.count == clients.count,
              readyHotelSleepParticipants.contains(localParticipantID),
              clientParticipantIDs.allSatisfy(readyHotelSleepParticipants.contains) else { return }
        let round = UUID()
        hotelSleepRound = round
        hotelSleepParticipants = Set(clientParticipantIDs + [localParticipantID])
        guard onMultiplayerHotelSleepStart?() == true else {
            abortHotelSleep(round: round, notifyPeers: true)
            return
        }
        readyHotelSleepParticipants.removeAll()
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = true
        for peer in clients {
            send(PeerMessage(kind: .hotelSleepStart, hotelSleepRound: round), to: peer.id)
        }
    }

    private func beginMultiplayerHotelSleep(round: UUID) {
        hotelSleepRound = round
        guard onMultiplayerHotelSleepStart?() == true else {
            abortHotelSleep(round: round, notifyPeers: true)
            return
        }
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = true
    }

    private func abortHotelSleep(round: UUID, notifyPeers: Bool) {
        if notifyPeers {
            if isHosting {
                for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil {
                    send(PeerMessage(kind: .hotelSleepAbort, hotelSleepRound: round), to: peer.id)
                }
            } else if let clientPeerID {
                send(PeerMessage(kind: .hotelSleepAbort, hotelSleepRound: round), to: clientPeerID)
            }
        }
        readyHotelSleepParticipants.removeAll()
        hotelSleepRound = nil
        hotelSleepParticipants.removeAll()
        hotelSleepCancelledWhileWaiting = false
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = false
        onMultiplayerHotelSleepStop?()
        hotelSleepFailure = UUID()
    }

    private func resetHotelSleepState() {
        readyHotelSleepParticipants.removeAll()
        pendingHotelActions.removeAll()
        hotelActionTimeouts.values.forEach { $0.cancel() }
        hotelActionTimeouts.removeAll()
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = false
        hotelSleepRound = nil
        hotelSleepParticipants.removeAll()
        hotelSleepCancelledWhileWaiting = false
    }

    private func updateConnectedClients() {
        let order = Dictionary(uniqueKeysWithValues: reservedVillages.enumerated().map { ($0.element.id, $0.offset) })
        connectedClients = peers.values
            .filter { $0.role == .incomingClient }
            .compactMap { peer in
                peer.villageName.map {
                    LANConnectedVillage(id: peer.id, name: $0,
                                        participantID: peer.participantID ?? "", layout: peer.layout,
                                        sessionSize: peer.sessionSize,
                                        snapshot: peer.snapshot, traveller: peer.traveller)
                }
            }
            .sorted {
                (order[$0.participantID] ?? Int.max) < (order[$1.participantID] ?? Int.max)
            }
        if isHosting, connectedClients.isEmpty {
            resetHotelSleepState()
        }
    }

    private func removePeer(_ id: UUID, issue: LANMultiplayerIssue? = nil) {
        guard let peer = peers.removeValue(forKey: id) else { return }
        if let sessionParticipantID, let sessionGameGeneration {
            let departed: [String]
            if peer.role == .outgoingHost {
                departed = sessionVillages.filter {
                    $0.isConnected && $0.participantID != sessionParticipantID
                }.map(\.participantID).sorted()
            } else if let participantID = peer.participantID {
                departed = [participantID]
            } else {
                departed = []
            }
            if !departed.isEmpty {
                onParticipantsDisconnected?(sessionParticipantID, sessionGameGeneration, departed)
            }
        }
        if isHosting, peer.role == .incomingClient, let participantID = peer.participantID,
           let index = reservedVillages.firstIndex(where: { $0.id == participantID }),
           let lastPlaced = lastPlacedVillages[participantID] {
            reservedVillages[index].layout = lastPlaced.layout
            reservedVillages[index].reservedStationX = lastPlaced.stationX
        }
        for pending in Array(pendingHotelActions.values) {
            if peer.role == .outgoingHost || pending.destinationID == peer.participantID {
                finishHotelAction(hotelActionFailure(pending.request, .deliveryUnknown), pending: pending)
            } else if pending.sourceID == peer.participantID {
                pendingHotelActions.removeValue(forKey: pending.request.requestID)
                hotelActionTimeouts.removeValue(forKey: pending.request.requestID)?.cancel()
            }
        }
        if let participantID = peer.participantID {
            readyHotelSleepParticipants.remove(participantID)
            participantSnapshots.removeValue(forKey: participantID)
            participantSnapshotData.removeValue(forKey: participantID)
            participantTravellers.removeValue(forKey: participantID)
            if isHosting, peer.role == .incomingClient {
                for recipient in peers.values where recipient.role == .incomingClient && recipient.villageName != nil {
                    sendTraveller(nil, sourceParticipantID: participantID, to: recipient.id)
                }
            }
        }
        peer.handshakeTimeout?.cancel()
        peer.connection.stateUpdateHandler = nil
        peer.connection.cancel()
        if clientPeerID == id {
            clientClockTask?.cancel()
            clientClockTask = nil
            clockRequestTimeout?.cancel()
            clockRequestTimeout = nil
            clientClockAnchor = nil
            clientClockComplete = false
            isClockSynchronizing = false
            clientPeerID = nil
            connectedHost = nil
            connectedHostLayout = nil
            connectedHostSessionSize = 0
            connectedHostSnapshot = nil
            connectedHostTraveller = nil
            sessionVillages = []
            participantSnapshots = [:]
            participantSnapshotData = [:]
            participantTravellers = [:]
            pendingClockRequest = nil
            hostClockObservation = nil
            isConnectingTo = nil
        }
        if peer.role == .incomingClient, !hostClockStarted,
           !peers.values.contains(where: { $0.role == .incomingClient && $0.villageName != nil }) {
            hostClockStartup?.cancel()
            hostClockStartup = nil
            hostClockStartupID = nil
            isClockSynchronizing = false
        }
        if isHosting, peer.role == .incomingClient, peer.villageName != nil,
           peer.participantID != nil, !isMultiplayerHotelSleepStarted,
           let localParticipantID, readyHotelSleepParticipants.contains(localParticipantID),
           !peers.values.contains(where: {
               $0.role == .incomingClient && $0.villageName != nil && $0.participantID != nil
           }) {
            onHotelSleepAfterLastPlayerDisconnect?()
        }
        updateConnectedClients()
        if peer.role == .incomingClient { broadcastHostLayout() }
        if isHosting { startMultiplayerHotelSleepIfReady() }
        if let issue { self.issue = issue }
    }

    private func stopNetworkGroupIfUnused() {
        guard !isBrowsing, !openToLAN else { return }
        resetNetworkGroup()
        announcements.removeAll()
    }

    private func resetNetworkGroup() {
        group?.stateUpdateHandler = nil
        group?.setReceiveHandler(handler: nil)
        group?.cancel()
        group = nil
        groupIsReady = false
    }
}
