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
    let isRecoveryOnly: Bool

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

/// Registration evidence only; it is not permission to enter the tracks.
struct LANRailCrossingRegistration: Equatable {
    let epoch: UUID
    let crossings: Set<String>
}

/// Queue status only. None of these states permits a train to move.
struct LANRailTrainReservation: Equatable {
    enum State: Equatable {
        case requested
        case waiting
        case cancelling
        case rejected
    }

    let id: UUID
    let epoch: UUID
    var state: State
}

/// A recent presentation report, not a reservation or proof of clearance.
struct LANRailHostObservation: Equatable {
    enum Position: Equatable {
        case unknown
        case train(x: Double, z: Double)
        case outdoorVisitor(x: Double, z: Double)
    }

    let participantID: String
    let position: Position
    let receivedAt: TimeInterval?

    static func resolve(village: LANSessionVillage, sample: RailHostSample?, sessionID: UUID,
                        topology: LANRailConnection, placements: [LANRemoteVillagePlacement],
                        isCurrentConnection: Bool, now: TimeInterval,
                        maximumAge: TimeInterval) -> LANRailHostObservation {
        let unknown = LANRailHostObservation(participantID: village.participantID,
                                             position: .unknown, receivedAt: nil)
        guard village.isConnected, !village.isRecoveryOnly, isCurrentConnection,
              maximumAge.isFinite, maximumAge > 0, now.isFinite,
              let sample, sample.sessionID == sessionID, sample.topology == topology,
              sample.receivedAt.isFinite, now >= sample.receivedAt,
              now - sample.receivedAt <= maximumAge,
              let presentation = sample.presentation, presentation.isValid,
              presentation.interior == nil,
              let x = presentation.x, let z = presentation.z else { return unknown }
        let frameID: String
        let isTrain: Bool
        switch presentation.phase {
        case .home:
            frameID = village.participantID
            isTrain = false
        case .visitingPeer:
            guard let destination = presentation.villageID else { return unknown }
            frameID = destination
            isTrain = false
        case .travellingToPeer, .returningHome:
            frameID = village.participantID
            isTrain = true
        }
        guard let frameVillage = topology.villages.first(where: {
            $0.participantID == frameID && $0.isConnected
        }), let layout = frameVillage.layout,
              let placement = placements.first(where: { $0.participantID == frameID }) else {
            return unknown
        }
        let hostX = x + Double(placement.station.x) - Double(layout.station.x)
        let hostZ = z + Double(placement.station.y) - Double(layout.station.y)
        guard hostX.isFinite, hostZ.isFinite else { return unknown }
        return LANRailHostObservation(
            participantID: village.participantID,
            position: isTrain ? .train(x: hostX, z: hostZ) : .outdoorVisitor(x: hostX, z: hostZ),
            receivedAt: sample.receivedAt
        )
    }
}

struct RailHostSample {
    let sessionID: UUID
    let connectionID: UUID?
    let topology: LANRailConnection
    let receivedAt: TimeInterval
    let presentation: LANTravellerPresentation?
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
    case bookingStatus(UUID)
    case move(VisitorHotelLocation)
    case sleep

    var permitsRecovery: Bool {
        if case .bookingStatus = self { return true }
        return false
    }
}

enum LANHotelSleepFailureReason: String, Codable, Error, Sendable {
    case unavailable
    case saveFailed
}

struct LANHotelSleepFailure: Equatable {
    let id: UUID
    let reason: LANHotelSleepFailureReason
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
        if case .bookingStatus = action { return true }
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
    case acknowledgement(UUID, RemoteHouseStorageReaction?)
    case failed(UUID, Failure)
    case routeFailed(UUID, String, Failure)
    case ready(UUID)
    case marketPreviewRequest(UUID, ID)
    case marketPreview(LANMarketPreview)
    case busCommand(RemoteVisitorBusRequest)
    case busCommandReply(RemoteVisitorBusReply)
    case busPreviewRequest(UUID, ID)
    case busPreviewReply(UUID, ID, VisitorBusPreview?)
    case busStatusRequest(UUID, UUID)
    case busStatusReply(UUID, UUID, VisitorBusAction?)
    case residentInstructionPreviewRequest(UUID, ID, [VisitorGiftRequest])
    case residentInstructionPreview(LANRemoteResidentInstructionPreview)
    case residentInstruction(RemoteResidentInstructionRequest)
    case residentInstructionReply(RemoteResidentInstructionReply)
    case deferredResidentReward(DeferredRemoteResidentReward)
    case villageAction(RemoteVillageActionRequest)
    case villageActionReply(RemoteVillageActionReply)
    case fairAction(RemoteFairActionRequest)
    case fairActionReply(RemoteFairActionReply)
    case scavengerSearchRequest(RemoteScavengerHuntSearchRequest)
    case scavengerSearchReply(RemoteScavengerHuntSearchReply)
    case scavengerSearchSettlement(RemoteScavengerHuntSearchSettlement)
    case scavengerSearchSettlementAcknowledgement(UUID, ID)

    var permitsRecovery: Bool {
        switch self {
        case .request, .delivery, .rejection, .acknowledgement, .failed, .routeFailed, .ready,
             .residentInstruction, .residentInstructionReply, .deferredResidentReward,
             .villageAction, .villageActionReply, .fairAction, .fairActionReply,
             .scavengerSearchRequest, .scavengerSearchReply,
             .scavengerSearchSettlement, .scavengerSearchSettlementAcknowledgement:
            true
        case .marketPreviewRequest, .marketPreview, .busCommand, .busCommandReply,
             .busPreviewRequest, .busPreviewReply, .busStatusRequest, .busStatusReply,
             .residentInstructionPreviewRequest, .residentInstructionPreview:
            false
        }
    }

    var requestID: UUID {
        switch self {
        case .request(let request): request.requestID
        case .delivery(let delivery): delivery.requestID
        case .rejection(let rejection): rejection.requestID
        case .acknowledgement(let id, _), .failed(let id, _), .routeFailed(let id, _, _), .ready(let id),
             .marketPreviewRequest(let id, _), .residentInstructionPreviewRequest(let id, _, _): id
        case .marketPreview(let preview): preview.requestID
        case .busCommand(let request): request.requestID
        case .busCommandReply(let reply): reply.request.requestID
        case .busStatusRequest(let id, _), .busStatusReply(let id, _, _),
             .busPreviewRequest(let id, _), .busPreviewReply(let id, _, _): id
        case .residentInstructionPreview(let preview): preview.requestID
        case .residentInstruction(let request): request.requestID
        case .residentInstructionReply(let reply): reply.requestID
        case .deferredResidentReward(let delivery): delivery.reply.requestID
        case .villageAction(let request): request.requestID
        case .villageActionReply(let reply): reply.request.requestID
        case .fairAction(let request): request.requestID
        case .fairActionReply(let reply): reply.request.requestID
        case .scavengerSearchRequest(let request): request.requestID
        case .scavengerSearchReply(let reply): reply.requestID
        case .scavengerSearchSettlement(let settlement): settlement.requestID
        case .scavengerSearchSettlementAcknowledgement(let requestID, _): requestID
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
        case .marketPreviewRequest(_, let marketID):
            return marketID > 0
        case .marketPreview(let preview):
            return preview.isValid
        case .busCommand(let request):
            return request.isValid && request.sourceID == source && request.destinationID == destination
        case .busCommandReply(let reply):
            return reply.isValid && reply.request.destinationID == source &&
                reply.request.sourceID == destination
        case .busPreviewRequest(_, let origin):
            return origin >= 0
        case .busPreviewReply(_, let origin, let preview):
            guard origin >= 0 else { return false }
            guard let preview else { return true }
            return preview.arrivalMinutes.isFinite && preview.arrivalMinutes >= 0 &&
                Int64(exactly: ceil(preview.arrivalMinutes)) != nil &&
                preview.stops.contains(where: { $0.buildingID == origin })
        case .busStatusReply(_, _, let action):
            return action?.isValidRemotePresentation ?? true
        case .busStatusRequest:
            return true
        case .residentInstructionPreviewRequest(_, let residentID, let carrying):
            return residentID > 0 && Set(carrying).count == carrying.count &&
                carrying.allSatisfy(\.isValidCarriedKind)
        case .residentInstructionPreview(let preview):
            return preview.isValid && preview.sourceID == source &&
                preview.destinationID == destination
        case .residentInstruction(let request):
            return request.isValid && request.sourceID == source &&
                request.destinationID == destination
        case .residentInstructionReply(let reply):
            return reply.isValid && reply.destinationID == source &&
                reply.sourceID == destination
        case .deferredResidentReward(let delivery):
            return delivery.isValid && delivery.reply.destinationID == source &&
                delivery.reply.sourceID == destination
        case .villageAction(let request):
            return request.isValid && request.sourceID == source &&
                request.destinationID == destination
        case .villageActionReply(let reply):
            return reply.request.isValid && reply.request.destinationID == source &&
                reply.request.sourceID == destination
        case .fairAction(let request):
            return request.isValid && request.sourceID == source && request.destinationID == destination
        case .fairActionReply(let reply):
            return reply.isValid && reply.request.destinationID == source &&
                reply.request.sourceID == destination
        case .scavengerSearchRequest(let request):
            return request.isValid && request.sourceID == source &&
                request.destinationID == destination
        case .scavengerSearchReply(let reply):
            return reply.isValid && reply.destinationID == source &&
                reply.sourceID == destination
        case .scavengerSearchSettlement(let settlement):
            return settlement.isValid && settlement.sourceID == source &&
                settlement.destinationID == destination
        case .scavengerSearchSettlementAcknowledgement:
            return true
        case .acknowledgement(_, let reaction):
            return reaction?.isValid ?? true
        case .failed, .ready:
            return true
        }
    }
}

struct LANRemoteResidentInstructionPreview: Codable, Sendable {
    let requestID: UUID
    let sourceID: String
    let destinationID: String
    let residentID: ID
    let preview: RemoteResidentInstructionPreview
    let giftRequests: [VisitorGiftRequest]?
    let giftError: VisitorCommerceError?

    var isValid: Bool {
        residentID > 0 && !sourceID.isEmpty && !destinationID.isEmpty &&
            sourceID != destinationID && preview.isValid &&
            (giftRequests == nil) != (giftError == nil) &&
            (giftRequests.map { Set($0).count == $0.count && $0.allSatisfy(\.isValidCarriedKind) } ?? true)
    }
}

struct LANMarketPreview: Codable, Sendable {
    enum Failure: Codable, Sendable {
        case unavailable
        case engine(VisitorCommerceError)
    }

    let requestID: UUID
    let marketID: ID
    let day: Int
    let offers: [VisitorMarketOffer]?
    let failure: Failure?

    var isValid: Bool {
        guard marketID > 0, day > 0, (offers == nil) != (failure == nil) else { return false }
        guard let offers else { return true }
        return offers.count <= 10 && Set(offers.map(\.stall)).count == offers.count &&
            offers.allSatisfy {
                $0.marketID == marketID && (0..<10).contains($0.stall) && $0.sellerID > 0 &&
                    $0.price > 0 && $0.remaining > 0 &&
                    ($0.foodInventory?.isValid ?? true) &&
                    ($0.craftedSubtype == nil || $0.craftedSubtype?.itemKind == $0.item)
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

    enum Posture: Codable, Equatable, Sendable {
        case seated
        case sleeping
        case mounted(horseID: ID)
        case bus(index: Int)
    }

    enum Interior: Codable, Equatable, Sendable {
        case building(id: ID, floor: Int, barn: Bool)
        case market(id: ID)
        case castle(place: String)
        case hotel(location: VisitorHotelLocation, floor: Int)

        var isValid: Bool {
            switch self {
            case .building(let id, let floor, _): return id > 0 && floor >= -1
            case .market(let id): return id > 0
            case .castle(let place): return !place.isEmpty && place.count <= 100
            case .hotel(let location, let floor):
                guard floor >= 1 else { return false }
                if case .room(let room) = location { return room > 0 }
                return location != .outside
            }
        }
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
    var posture: Posture? = nil
    var interior: Interior? = nil

    var isValid: Bool {
        let requiresPosition = phase == .visitingPeer || phase == .travellingToPeer || phase == .returningHome
        if let posture {
            guard phase == .home || phase == .visitingPeer else { return false }
            if case .mounted(let horseID) = posture, horseID <= 0 { return false }
            if case .bus(let index) = posture {
                guard (0...1).contains(index), interior == nil else { return false }
            }
            if case .sleeping = posture {
                guard case .hotel(location: .room, floor: _) = interior else { return false }
            }
        }
        if let interior {
            guard interior.isValid,
                  (phase == .home || phase == .visitingPeer),
                  x != nil, y != nil, z != nil else { return false }
            if case .mounted = posture { return false }
        }
        return !visitorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            visitorName.count <= 20 && progress.isFinite && (0...1).contains(progress) &&
            yaw.isFinite && abs(yaw) <= 1_000_000 &&
            (phase != .visitingPeer ||
                (villageID.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                    $0.count <= 128 } == true)) &&
            VisitorColorHex.normalized(skinHex) != nil &&
            VisitorColorHex.normalized(hairHex) != nil &&
            VisitorColorHex.normalized(clothesHex) != nil &&
            (x.map { $0.isFinite && abs($0) <= 3_000_000 } ?? !requiresPosition) &&
            (y.map { $0.isFinite && abs($0) <= 1_000 } ?? !requiresPosition) &&
            (z.map { $0.isFinite && abs($0) <= 3_000_000 } ?? !requiresPosition)
    }
}

enum LANMultiplayerIssue {
    case hosting
    case discovery
    case connection
    case incompatibleVersion
    case walkUnavailable
    case clockUnavailable
    case fairResidentsTravelling
    case fairWalkAdmission
    case fairIncomingResidents
    case fairIncomingWalk

    var localizationKey: String {
        switch self {
        case .hosting: "settings.multi.hostError"
        case .discovery: "settings.multi.scanError"
        case .connection: "settings.multi.joinError"
        case .incompatibleVersion: "settings.multi.version"
        case .walkUnavailable: "settings.multi.walkError"
        case .clockUnavailable: "settings.multi.clockError"
        case .fairResidentsTravelling: "settings.multi.fairWait"
        case .fairWalkAdmission: "settings.multi.fairWalk"
        case .fairIncomingResidents: "fair.net.guestTrip"
        case .fairIncomingWalk: "fair.net.guestWalk"
        }
    }
}

@MainActor
final class LANMultiplayerService: ObservableObject {
    private enum Constants {
        static let protocolVersion = 44
        static let snapshotSchemaVersion = 92
        static let railCrossingRegistrationVersion = 2
        static let railTrainStopVersion = 2
        static let railTrainStopHeartbeatNanoseconds: UInt64 = 1_000_000_000
        static let railTrainStopTimeout: TimeInterval = 3
        static let maximumRegisteredCrossings = 512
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
        let isRecoveryOnly: Bool
        let railCrossingRegistrationVersion: Int?
        let railTrainStopVersion: Int?
    }

    private struct RailTrainStopMessage: Codable {
        enum Action: String, Codable {
            case stop
            case check
            case stopped
        }

        let action: Action
        let epoch: UUID
        let sessionID: UUID
        let nonce: UUID
        let report: RailTrainStoppedReport?
    }

    private struct RailCrossingMessage: Codable {
        enum Action: String, Codable {
            case challenge
            case clear
            case invalidate
            case trainRequest
            case trainCancel
            case trainWaiting
            case trainRejected
            case trainCancelled
        }

        let action: Action
        let epoch: UUID
        var crossings: [String]? = nil
        var claimID: UUID? = nil
    }

    private struct PeerMessage: Codable {
        enum Kind: String, Codable {
            case layout
            case roster
            case snapshot
            case traveller
            case railCrossingRegistration
            case railTrainStop
            case hotelAction
            case hotelActionResponse
            case visitorTransfer
            case hotelSleepReady
            case hotelSleepPrepare
            case hotelSleepPrepared
            case hotelSleepPrepareCancel
            case hotelSleepStart
            case hotelSleepFinished
            case hotelSleepComplete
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
        var railCrossingRegistration: RailCrossingMessage? = nil
        var railTrainStop: RailTrainStopMessage? = nil
        var hotelAction: LANHotelActionRequest? = nil
        var hotelActionResponse: LANHotelActionResponse? = nil
        var visitorTransfer: LANVisitorTransferMessage? = nil
        var hotelSleepReady: Bool? = nil
        var hotelSleepRound: UUID? = nil
        var hotelSleepFailureReason: LANHotelSleepFailureReason? = nil
        var hotelSleepDestinations: [String: String]? = nil
        var hotelSleepReadinessID: UUID? = nil
        var hotelSleepReadinessIDs: [String: UUID]? = nil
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
        var isRecoveryOnly = false
        var supportsRailCrossingRegistration = false
        var supportsRailTrainStop = false
        var expectedHostSessionID: UUID?
        var connectionReady = false
        var localRecoveryAtHandshake: Bool?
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
    @Published private(set) var hasIncomingConnections = false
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
    @Published private(set) var hotelSleepFailure: LANHotelSleepFailure?
    @Published private(set) var discoveredVillages: [LANDiscoveredVillage] = []
    @Published private(set) var connectedClients: [LANConnectedVillage] = []
    @Published private(set) var reservedVillages: [LANReservedVillage] = []
    @Published private(set) var sessionVillages: [LANSessionVillage] = []
    @Published private(set) var participantSnapshots: [String: WorldSnapshot] = [:]
    @Published private(set) var participantTravellers: [String: LANTravellerPresentation] = [:]
    private var travellerReceivedAt: [String: TimeInterval] = [:]
    @Published private(set) var railCrossingRegistration: LANRailCrossingRegistration?
    @Published private(set) var railTrainReservation: LANRailTrainReservation?
    private var railTrainHoldLifecycle = RailTrainHoldLifecycle()
    var railTrainMovementHeld: Bool { railTrainHoldLifecycle.isHeld }
    private(set) var railTrainStopRound: RailTrainStopRound?
    @Published private(set) var hostClockObservation: LANHostClockObservation?
    @Published private(set) var isClockSynchronizing = false
    @Published private(set) var issue: LANMultiplayerIssue?

    var onHotelActionRequest: ((String, String, LANHotelActionRequest) -> LANHotelActionResponse)?
    var onHotelActionResponse: ((LANHotelActionResponse, String) -> Bool)?
    var onPendingHotelBookingClaim: (() -> VisitorRemoteHotelClaim?)?
    var onParticipantsDisconnected: ((String, Int, [String]) -> Void)?
    var onVisitorTransfer: ((String, LANVisitorTransferMessage) -> Result<LANVisitorTransferMessage?, LANVisitorTransferMessage.Failure>)?
    var onResidentInstructionPreviewFailure: ((UUID, String) -> Bool)?
    var onMarketPreviewFailure: ((UUID, String) -> Bool)?
    var onRemoteBusFailure: ((UUID, String, LANVisitorTransferMessage.Failure) -> Bool)?
    var onPendingRemoteBusCommand: (() -> RemoteVisitorBusRequest?)?
    var onPendingVisitorRequests: (() -> [RemoteVisitorAcquisitionRequest]?)?
    var onPendingVisitorDeliveries: ((String) -> [RemoteVisitorDelivery]?)?
    var onPendingRemoteResidentInstructions: (() -> [RemoteResidentInstructionRequest]?)?
    var onPendingDeferredResidentRewards: (() -> [DeferredRemoteResidentReward]?)?
    var onPendingRemoteVillageActions: (() -> [RemoteVillageActionRequest]?)?
    var onPrepareRemoteFairRecovery: (() -> Bool)?
    var onPendingRemoteFairActions: (() -> [RemoteFairActionRequest]?)?
    var onPendingRemoteScavengerHuntSearches: (() -> [RemoteScavengerHuntSearchRequest]?)?
    var onPendingRemoteScavengerHuntSearchSettlements: (() -> [RemoteScavengerHuntSearchSettlement]?)?
    var onMultiplayerHotelSleepPrepare: (([String]) -> Result<Void, LANHotelSleepFailureReason>)?
    var onMultiplayerHotelSleepStart: (([String]) -> Result<Void, LANHotelSleepFailureReason>)?
    var onMultiplayerHotelSleepStop: (() -> Result<Void, LANHotelSleepFailureReason>)?
    var onMultiplayerHotelSleepComplete: (() -> Void)?
    var onHotelSleepAfterLastPlayerDisconnect: (() -> Result<Void, LANHotelSleepFailureReason>)?
    var onHostClockReading: (() -> LANClockReading?)?
    var onClockAlignment: ((LANClockAlignmentTarget) async -> Result<Void, MultiplayerClockAlignmentFailure>)?
    var openToLAN: Bool { isStartingHost || isHosting }
    var hasConnectedPeers: Bool { connectedHost != nil || !connectedClients.isEmpty }
    var hasPlayablePeers: Bool {
        guard let localParticipantID,
              let local = sessionVillages.first(where: { $0.participantID == localParticipantID }),
              local.isConnected, !local.isRecoveryOnly else { return false }
        return sessionVillages.contains {
            $0.participantID != localParticipantID && $0.isConnected && !$0.isRecoveryOnly
        }
    }
    var connectedPlayerCount: Int {
        if hasPlayablePeers { return sessionVillages.filter { $0.isConnected && !$0.isRecoveryOnly }.count }
        return 1
    }
    var railConnection: LANRailConnection? {
        guard let localParticipantID,
              hasPlayablePeers || (isHosting && !reservedVillages.isEmpty && localSnapshot?.isGameOver != true)
        else { return nil }
        let villages = (isHosting ? hostSessionVillages() : sessionVillages).map { village in
            LANSessionVillage(participantID: village.participantID, name: village.name,
                              layout: village.layout, isConnected: village.isConnected && !village.isRecoveryOnly,
                              reservedStationX: village.reservedStationX, isRecoveryOnly: village.isRecoveryOnly)
        }
        guard villages.count > 1 else { return nil }
        return LANRailConnection(localParticipantID: localParticipantID, villages: villages)
    }
    var railLayoutUnavailable: Bool {
        guard let connection = railConnection else { return false }
        return connection.placements() == nil
    }

    /// Host-frame observations of the existing presentation stream. Unknown,
    /// stale or absent reports never mean that a track is clear. Even recent
    /// reports do not cover all actors or authorize any movement.
    func railHostObservations(maximumAge: TimeInterval) -> [LANRailHostObservation]? {
        guard isHosting, maximumAge.isFinite, maximumAge > 0,
              let localParticipantID, let connection = railConnection,
              let placements = connection.placements() else { return nil }
        let now = ProcessInfo.processInfo.systemUptime
        return connection.villages.map { village in
            let sample = railHostSamples[village.participantID]
            let isCurrentConnection: Bool
            if village.participantID == localParticipantID {
                isCurrentConnection = sample != nil && sample?.connectionID == nil
            } else if let peerID = sample?.connectionID, let peer = peers[peerID] {
                isCurrentConnection = peer.role == .incomingClient && peer.connectionReady &&
                    !peer.isRecoveryOnly && peer.participantID == village.participantID
            } else {
                isCurrentConnection = false
            }
            return LANRailHostObservation.resolve(village: village, sample: sample, sessionID: localSessionID,
                                                  topology: connection, placements: placements,
                                                  isCurrentConnection: isCurrentConnection, now: now,
                                                  maximumAge: maximumAge)
        }
    }

    private var railHostSamples: [String: RailHostSample] = [:]

    private struct RailTrainStopContext {
        let epoch: UUID
        let sessionID: UUID
        let topology: LANRailConnection
        let hostPeerID: UUID?
        var nonce: UUID? = nil
    }

    private var railTrainStopContext: RailTrainStopContext?
    private var seenRailTrainStopEpochs: Set<UUID> = []
    private var railTrainStopChecks: [UUID: (nonce: UUID, sentAt: TimeInterval)] = [:]
    private var railTrainStopHeartbeat: Task<Void, Never>?

    private func recordRailHostSample(participantID: String, connectionID: UUID?,
                                      presentation: LANTravellerPresentation?) {
        guard isHosting, let topology = railConnection, topology.placements() != nil else {
            railHostSamples.removeValue(forKey: participantID)
            return
        }
        if railTrainStopRound?.reports[participantID]?.kind == .noTrain,
           Self.isTrainPresentation(presentation) {
            invalidateRailTrainStop()
        }
        // A changed pose invalidates queue-era clear reports; presentation
        // samples can disprove clearance but can never establish it.
        if railCrossingRegistration != nil,
           railHostSamples[participantID]?.presentation != presentation {
            invalidateRailCrossingRegistration(invalidateTrainStop: false)
        }
        railHostSamples[participantID] = RailHostSample(
            sessionID: localSessionID, connectionID: connectionID, topology: topology,
            receivedAt: ProcessInfo.processInfo.systemUptime, presentation: presentation
        )
    }

    /// Local emergency hold only: no registration, peer coordination or
    /// authorization. Once held, even recovery and disconnect relocation
    /// must remain stopped. There is deliberately no resume operation until a
    /// coordinated protocol can account for elapsed travel time and occupancy.
    /// This does not make activating a physical crossing safe.
    func holdRailTrainMovement() {
        railTrainHoldLifecycle.hold()
    }

    /// Only enforces the local hold; executing the closure is not a host grant.
    /// Fence queue-only registration before an actual train advance, rather
    /// than waiting for its next throttled presentation update.
    func performRailTrainMovementIfUnheld<T>(_ movement: () throws -> T) rethrows -> T? {
        guard !railTrainMovementHeld else { return nil }
        if railCrossingRegistration != nil {
            let topology = railConnection
            let participantID = sessionParticipantID
            let generation = sessionGameGeneration
            invalidateRailCrossingRegistration(invalidateTrainStop: false)
            // Sending the invalidation can synchronously remove a failed peer.
            guard !railTrainMovementHeld, railConnection == topology,
                  sessionParticipantID == participantID,
                  sessionGameGeneration == generation else { return nil }
        }
        return try movement()
    }

    /// Explicit staging request only. A complete stop round does not make
    /// a crossing safe, clear pedestrians, or permit train movement.
    @discardableResult
    func requestRailTrainStop() -> UUID? {
        guard isHosting, hasPlayablePeers, !isClockSynchronizing, hostClockStarted,
              !railTrainMovementHeld,
              railTrainStopContext == nil, railTrainStopRound == nil,
              let localParticipantID, localParticipantID == sessionParticipantID,
              localGameGeneration == sessionGameGeneration,
              let topology = railConnection, topology.placements() != nil,
              topology.villages.allSatisfy({
                  $0.isConnected && !$0.isRecoveryOnly && $0.layout != nil
              }) else { return nil }
        let clients = peers.values.filter { $0.role == .incomingClient }
        guard !clients.isEmpty, clients.count + 1 == topology.villages.count,
              clients.allSatisfy({
                  $0.connectionReady && !$0.isRecoveryOnly && $0.supportsRailTrainStop &&
                      $0.villageName != nil && $0.participantID != nil && $0.layout != nil
              }) else { return nil }
        var members = [localParticipantID: localSessionID]
        for peer in clients {
            guard let participantID = peer.participantID, members[participantID] == nil else { return nil }
            members[participantID] = peer.id
        }
        guard Set(members.keys) == Set(topology.villages.map(\.participantID)) else { return nil }
        let epoch = UUID()
        guard let round = RailTrainStopRound(epoch: epoch, sessionID: localSessionID,
                                              members: members) else { return nil }
        let context = RailTrainStopContext(epoch: epoch, sessionID: localSessionID,
                                           topology: topology, hostPeerID: nil)
        holdRailTrainMovement()
        railTrainStopRound = round
        railTrainStopContext = context
        seenRailTrainStopEpochs.insert(epoch)
        for peer in clients {
            sendRailTrainStopCheck(to: peer, context: context, action: .stop)
        }
        railTrainStopHeartbeat = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: Constants.railTrainStopHeartbeatNanoseconds) }
                catch { return }
                guard let self, self.maintainRailTrainStop() else { return }
            }
        }
        return epoch
    }

    /// Train-only diagnostic; it is not permission to move or open a crossing.
    func railTrainStopReportsCurrent(epoch: UUID) -> Bool {
        guard let context = railTrainStopContext, context.epoch == epoch,
              let round = railTrainStopRound, currentRailTrainStopClients(context, round) != nil else {
            return false
        }
        return round.allStopped(now: ProcessInfo.processInfo.systemUptime,
                                maximumAge: Constants.railTrainStopTimeout)
    }

    /// Host-frame diagnostic for all currently held trains. The footprints
    /// must cover the entire train in every orientation. This is not a grant:
    /// stationary reports do not cover pedestrians, other actors, or future
    /// movement, and an idle report cannot establish physical clearance.
    func stoppedRailTrainIntersection(epoch: UUID, geometry: RailCrossingGeometry,
                                      trainHalfLength: Double, trainHalfWidth: Double,
                                      routeHalfWidth: Double) -> RailCrossingGeometry.TrainIntersection {
        guard let context = railTrainStopContext, context.epoch == epoch,
              let round = railTrainStopRound,
              currentRailTrainStopClients(context, round) != nil else { return .unknown }
        return round.trainIntersection(topology: context.topology, geometry: geometry,
                                       now: ProcessInfo.processInfo.systemUptime,
                                       maximumAge: Constants.railTrainStopTimeout,
                                       trainHalfLength: trainHalfLength, trainHalfWidth: trainHalfWidth,
                                       routeHalfWidth: routeHalfWidth)
    }

    /// Called by the train flow only after it has observed and frozen the
    /// actual local journey, or established that no local train exists.
    func confirmLocalRailTrainStopped(_ report: RailTrainStoppedReport) {
        guard railTrainMovementHeld, var context = railTrainStopContext,
              localParticipantID == sessionParticipantID, localGameGeneration == sessionGameGeneration,
              let participantID = localParticipantID, railConnection == context.topology,
              report.matches(topology: context.topology, participantID: participantID) else { return }
        if report.kind == .noTrain, Self.isTrainPresentation(localTraveller) { return }
        let now = ProcessInfo.processInfo.systemUptime
        if isHosting {
            guard context.hostPeerID == nil, context.sessionID == localSessionID,
                  var round = railTrainStopRound,
                  round.confirm(epoch: context.epoch, sessionID: context.sessionID,
                                participantID: participantID, connectionID: localSessionID,
                                report: report, receivedAt: now) else {
                invalidateRailTrainStop()
                return
            }
            railTrainStopRound = round
        } else {
            guard let nonce = context.nonce, let peerID = context.hostPeerID, peerID == clientPeerID,
                  let peer = peers[peerID], peer.connectionReady, !peer.isRecoveryOnly,
                  peer.supportsRailTrainStop, peer.expectedHostSessionID == context.sessionID else { return }
            let message = RailTrainStopMessage(action: .stopped, epoch: context.epoch,
                                               sessionID: context.sessionID, nonce: nonce, report: report)
            send(PeerMessage(kind: .railTrainStop, railTrainStop: message), to: peerID)
            context.nonce = nil
        }
        railTrainStopContext = context
    }

    private func currentRailTrainStopClients(_ context: RailTrainStopContext,
                                             _ round: RailTrainStopRound) -> [Peer]? {
        guard isHosting, railTrainMovementHeld, context.hostPeerID == nil,
              context.sessionID == localSessionID, round.sessionID == context.sessionID,
              round.epoch == context.epoch, !round.isInvalidated,
              localParticipantID == sessionParticipantID, localGameGeneration == sessionGameGeneration,
              railConnection == context.topology, let localParticipantID else { return nil }
        let clients = peers.values.filter { $0.role == .incomingClient }
        guard clients.count + 1 == round.members.count,
              round.members[localParticipantID] == localSessionID,
              clients.allSatisfy({ peer in
                  guard let id = peer.participantID else { return false }
                  return peer.connectionReady && !peer.isRecoveryOnly && peer.supportsRailTrainStop &&
                      round.members[id] == peer.id
              }) else { return nil }
        return clients
    }

    private static func isTrainPresentation(_ traveller: LANTravellerPresentation?) -> Bool {
        guard let traveller else { return false }
        return traveller.phase == .travellingToPeer || traveller.phase == .returningHome
    }

    private func sendRailTrainStopCheck(to peer: Peer, context: RailTrainStopContext,
                                        action: RailTrainStopMessage.Action) {
        let nonce = UUID()
        railTrainStopChecks[peer.id] = (nonce, ProcessInfo.processInfo.systemUptime)
        let message = RailTrainStopMessage(action: action, epoch: context.epoch,
                                           sessionID: context.sessionID, nonce: nonce, report: nil)
        send(PeerMessage(kind: .railTrainStop, railTrainStop: message), to: peer.id)
    }

    private func maintainRailTrainStop() -> Bool {
        guard let context = railTrainStopContext, let round = railTrainStopRound,
              let clients = currentRailTrainStopClients(context, round) else {
            invalidateRailTrainStop()
            return false
        }
        let now = ProcessInfo.processInfo.systemUptime
        for peer in clients {
            if let check = railTrainStopChecks[peer.id] {
                guard now >= check.sentAt, now - check.sentAt <= Constants.railTrainStopTimeout else {
                    invalidateRailTrainStop()
                    return false
                }
            } else {
                sendRailTrainStopCheck(to: peer, context: context, action: .check)
            }
        }
        return true
    }

    private func invalidateRailTrainStop() {
        railTrainStopHeartbeat?.cancel()
        railTrainStopHeartbeat = nil
        railTrainStopChecks.removeAll()
        railTrainStopContext = nil
        railTrainStopRound?.invalidate()
        // The local train hold is intentionally retained.
    }

    /// Registration is not a movement grant. The caller must supply the complete
    /// topology; no crossing or train currently calls this method.
    @discardableResult
    func beginRailCrossingRegistration(crossings: Set<String>) -> Bool {
        guard isHosting, hasPlayablePeers, railCrossingRegistration == nil,
              let localParticipantID, localParticipantID == sessionParticipantID,
              localGameGeneration == sessionGameGeneration,
              railConnection?.placements() != nil,
              hostSessionVillages().allSatisfy({
                  $0.isConnected && !$0.isRecoveryOnly && $0.layout != nil
              }),
              !crossings.isEmpty, crossings.count <= Constants.maximumRegisteredCrossings else { return false }
        let clients = peers.values.filter { $0.role == .incomingClient }
        guard !clients.isEmpty, clients.allSatisfy({
            $0.villageName != nil && $0.participantID != nil && !$0.isRecoveryOnly &&
                $0.connectionReady && $0.supportsRailCrossingRegistration && $0.layout != nil
        }) else { return false }
        let members = Set(clients.compactMap(\.participantID) + [localParticipantID])
        guard members.count == clients.count + 1 else { return false }
        var interlock = RailCrossingInterlock()
        do {
            try interlock.setMembers(members)
            try interlock.setCrossings(crossings)
        } catch {
            return false
        }
        railCrossingInterlock = interlock
        railCrossingRegistration = LANRailCrossingRegistration(epoch: interlock.epoch, crossings: crossings)
        let challenge = RailCrossingMessage(action: .challenge, epoch: interlock.epoch,
                                            crossings: crossings.sorted())
        for client in clients {
            send(PeerMessage(kind: .railCrossingRegistration, railCrossingRegistration: challenge), to: client.id)
        }
        return railCrossingRegistration?.epoch == interlock.epoch
    }

    /// Full pedestrian and resident enforcement is not available yet.
    /// Do not issue clear evidence from partial or presentation-only state.
    @discardableResult
    func confirmRailCrossingClear(epoch: UUID) -> Bool {
        false
    }

    /// D-925 permits the temporary exception only in the player's own village.
    /// Remote fair access still requires the complete crossing interlock.
    var remoteFairCrossingAccessAvailable: Bool { false }

    /// Diagnostic registration state only, not a safety or departure decision.
    var railCrossingConfirmedMembers: Set<String> {
        railCrossingInterlock?.confirmedMembers ?? []
    }

    /// This queues a request, never a permission to enter or move.
    @discardableResult
    func requestRailTrainReservation(epoch: UUID) -> UUID? {
        guard railCrossingRegistration?.epoch == epoch, railTrainReservation == nil,
              let localParticipantID, localParticipantID == sessionParticipantID,
              localGameGeneration == sessionGameGeneration else { return nil }
        let id = UUID()
        if isHosting {
            guard queueRailTrainReservation(id: id, participantID: localParticipantID, epoch: epoch) else {
                return nil
            }
            railTrainReservation = LANRailTrainReservation(id: id, epoch: epoch, state: .waiting)
        } else {
            guard let peerID = clientPeerID, let peer = peers[peerID],
                  peer.connectionReady, peer.villageName != nil,
                  peer.supportsRailCrossingRegistration else { return nil }
            railTrainReservation = LANRailTrainReservation(id: id, epoch: epoch, state: .requested)
            let request = RailCrossingMessage(action: .trainRequest, epoch: epoch, claimID: id)
            send(PeerMessage(kind: .railCrossingRegistration, railCrossingRegistration: request), to: peerID)
        }
        return railTrainReservation?.id == id && railCrossingRegistration?.epoch == epoch ? id : nil
    }

    @discardableResult
    func cancelRailTrainReservation(id: UUID, epoch: UUID) -> Bool {
        guard let reservation = railTrainReservation, reservation.id == id, reservation.epoch == epoch,
              railCrossingRegistration?.epoch == epoch else { return false }
        if reservation.state == .rejected {
            railTrainReservation = nil
            return true
        }
        if isHosting {
            guard let localParticipantID,
                  cancelQueuedRailTrainReservation(id: id, participantID: localParticipantID, epoch: epoch)
            else { return false }
            railTrainReservation = nil
        } else {
            guard reservation.state != .cancelling, let peerID = clientPeerID, let peer = peers[peerID],
                  peer.connectionReady, peer.supportsRailCrossingRegistration else { return false }
            railTrainReservation?.state = .cancelling
            let cancel = RailCrossingMessage(action: .trainCancel, epoch: epoch, claimID: id)
            send(PeerMessage(kind: .railCrossingRegistration, railCrossingRegistration: cancel), to: peerID)
        }
        return true
    }

    private func queueRailTrainReservation(id: UUID, participantID: String, epoch: UUID) -> Bool {
        guard isHosting, railCrossingRegistration?.epoch == epoch,
              var interlock = railCrossingInterlock, interlock.epoch == epoch else { return false }
        if let existing = interlock.waiting.first(where: { $0.id == id }) {
            return existing.participantID == participantID && existing.kind == .train &&
                existing.crossings == interlock.crossings
        }
        let claim = RailCrossingInterlock.Claim(id: id, participantID: participantID,
                                                kind: .train, crossings: interlock.crossings)
        do {
            guard try interlock.request(claim, epoch: epoch) == .waiting else {
                invalidateRailCrossingRegistration()
                return false
            }
            railCrossingInterlock = interlock
            return true
        } catch {
            return false
        }
    }

    private func cancelQueuedRailTrainReservation(id: UUID, participantID: String, epoch: UUID) -> Bool {
        guard isHosting, railCrossingRegistration?.epoch == epoch,
              var interlock = railCrossingInterlock else { return false }
        do {
            try interlock.cancelWaiting(id: id, participantID: participantID, epoch: epoch)
            railCrossingInterlock = interlock
            return true
        } catch {
            return false
        }
    }

    func invalidateRailCrossingRegistration(invalidateTrainStop: Bool = true) {
        if invalidateTrainStop { invalidateRailTrainStop() }
        railTrainHoldLifecycle.invalidateRecovery()
        railHostSamples.removeAll()
        guard let registration = railCrossingRegistration else { return }
        railCrossingRegistration = nil
        railCrossingInterlock = nil
        railTrainReservation = nil
        let invalidation = RailCrossingMessage(action: .invalidate, epoch: registration.epoch)
        let message = PeerMessage(kind: .railCrossingRegistration, railCrossingRegistration: invalidation)
        if isHosting {
            for peer in peers.values where peer.role == .incomingClient &&
                peer.villageName != nil && peer.supportsRailCrossingRegistration {
                send(message, to: peer.id)
            }
        } else if let id = clientPeerID, peers[id]?.supportsRailCrossingRegistration == true {
            send(message, to: id)
        }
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
    private var railCrossingInterlock: RailCrossingInterlock?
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
        retryOperation = .hosting(name)
        localLayout = layout
        issue = nil
        latestHotelActionResponse = nil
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
        invalidateRailCrossingRegistration()
        for pending in Array(pendingHotelActions.values) {
            finishHotelAction(hotelActionFailure(pending.request, .deliveryUnknown), pending: pending)
        }
        if isHosting { resolveHotelSleepAfterSessionEnds() }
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
        travellerReceivedAt = [:]
        localTraveller = nil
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
        retryOperation = .connecting(village, name, layout)
        issue = nil
        latestHotelActionResponse = nil
        isConnectingTo = village.name
        currentClientVillageName = name
        localLayout = layout
        sessionParticipantID = localParticipantID
        sessionGameGeneration = localGameGeneration
        let connection = NWConnection(to: village.endpoint, using: .tcp)
        let peer = Peer(id: UUID(), connection: connection, role: .outgoingHost)
        peer.expectedHostSessionID = village.id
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
        invalidateRailCrossingRegistration()
        localLayout = layout
        if isHosting {
            broadcastHostLayout()
        } else if connectedHost != nil, let clientPeerID {
            sendLocalState(to: clientPeerID)
        }
    }

    func updateLocalParticipantID(_ id: String?, generation: Int) {
        let trimmedID = id?.trimmingCharacters(in: .whitespacesAndNewlines)
        let nextID = trimmedID?.isEmpty == false ? trimmedID : nil
        if nextID != localParticipantID || generation != localGameGeneration {
            invalidateRailCrossingRegistration()
            localTraveller = nil
            localSnapshot = nil
            localSnapshotData = nil
        }
        localParticipantID = nextID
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
        if localSnapshot?.isGameOver != snapshot.isGameOver {
            invalidateRailCrossingRegistration()
        }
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
            if let localParticipantID { railHostSamples.removeValue(forKey: localParticipantID) }
            issue = .connection
            return
        }
        // A train can first appear at its departure station before its first
        // advance. Fence registrations on clients as well as on the host;
        // neither a position nor this invalidation grants crossing access.
        if railCrossingRegistration != nil,
           let traveller, traveller.phase == .travellingToPeer || traveller.phase == .returningHome {
            invalidateRailCrossingRegistration(invalidateTrainStop: false)
        }
        if let localParticipantID {
            recordRailHostSample(participantID: localParticipantID, connectionID: nil, presentation: traveller)
        }
        guard traveller != localTraveller else { return }
        localTraveller = traveller
        if isHosting {
            broadcastHostTraveller()
        } else if let clientPeerID, let localParticipantID {
            sendTraveller(traveller, sourceParticipantID: localParticipantID, to: clientPeerID)
        }
    }

    /// Send a current position immediately before a fair action, including
    /// when the visitor has remained still since the previous presentation.
    func sendFairTravellerPosition(destinationID: String) -> Bool {
        guard hasPlayablePeers, !isClockSynchronizing,
              let localParticipantID, let traveller = localTraveller,
              traveller.isValid, traveller.phase == .visitingPeer,
              traveller.villageID == destinationID, traveller.interior == nil,
              traveller.posture == nil else { return false }
        if isHosting {
            broadcastHostTraveller()
        } else if let clientPeerID, connectedHost != nil {
            sendTraveller(traveller, sourceParticipantID: localParticipantID, to: clientPeerID)
        } else {
            return false
        }
        return true
    }

    func remoteFairVisitorPosition(_ participantID: String) -> (x: Double, z: Double)? {
        let now = ProcessInfo.processInfo.systemUptime
        guard hasPlayablePeers, !isClockSynchronizing, let localParticipantID,
              sessionVillages.contains(where: {
                  $0.participantID == participantID && $0.isConnected && !$0.isRecoveryOnly
              }), let receivedAt = travellerReceivedAt[participantID],
              now >= receivedAt, now - receivedAt <= 10,
              let traveller = participantTravellers[participantID], traveller.isValid,
              traveller.phase == .visitingPeer, traveller.villageID == localParticipantID,
              traveller.interior == nil, traveller.posture == nil,
              let x = traveller.x, let z = traveller.z else { return nil }
        return (x, z)
    }

    @discardableResult
    func requestRemoteHotelAction(_ action: LANHotelAction, destinationParticipantID: String,
                                  playerName: String, requestID: UUID = UUID()) -> UUID? {
        guard hasConnectedPeers, let localParticipantID,
              destinationParticipantID != localParticipantID,
              sessionVillages.contains(where: {
                  $0.participantID == destinationParticipantID && $0.isConnected
              }),
              !requiresRecovery(sourceID: localParticipantID, destinationID: destinationParticipantID) ||
                action.permitsRecovery,
              let targetID = hotelMessagePeer(for: destinationParticipantID) else { return nil }
        guard pendingHotelActions[requestID] == nil else { return nil }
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
              !requiresRecovery(sourceID: localParticipantID, destinationID: destinationID) || payload.permitsRecovery,
              let peerID = hotelMessagePeer(for: destinationID) else { return false }
        send(PeerMessage(kind: .visitorTransfer, sourceParticipantID: localParticipantID,
                         destinationParticipantID: destinationID, visitorTransfer: payload), to: peerID)
        return true
    }

    func resumeVisitorTransfers() {
        guard hasConnectedPeers else { return }
        refreshRemoteHotelBookingClaim()
        for village in sessionVillages where village.isConnected && village.participantID != localParticipantID &&
            canExchangeTransfers(with: village.participantID) {
            _ = sendVisitorTransfer(.ready(UUID()), destinationID: village.participantID)
            replayVisitorTransfers(to: village.participantID)
        }
    }

    private func canExchangeTransfers(with participantID: String) -> Bool {
        guard let local = sessionVillages.first(where: { $0.participantID == localParticipantID }),
              let remote = sessionVillages.first(where: { $0.participantID == participantID }),
              local.isConnected, remote.isConnected else { return false }
        if local.isRecoveryOnly || remote.isRecoveryOnly { return true }
        return !isClockSynchronizing && (!isHosting || hostClockStarted)
    }

    private func requiresRecovery(sourceID: String, destinationID: String) -> Bool {
        sessionVillages.contains {
            ($0.participantID == sourceID || $0.participantID == destinationID) && $0.isRecoveryOnly
        }
    }

    func refreshRemoteHotelBookingClaim() {
        guard hasConnectedPeers, let claim = onPendingHotelBookingClaim?(),
              canExchangeTransfers(with: claim.destinationID),
              sessionVillages.contains(where: {
                  $0.participantID == claim.destinationID && $0.isConnected
              }),
              !pendingHotelActions.values.contains(where: {
                  $0.sourceID == localParticipantID &&
                      ($0.request.requestID == claim.requestID ||
                       $0.request.action == .bookingStatus(claim.requestID))
              }),
              let name = currentClientVillageName ?? hostVillageName else { return }
        _ = requestRemoteHotelAction(.bookingStatus(claim.requestID),
                                     destinationParticipantID: claim.destinationID, playerName: name)
    }

    private func refreshHotelClaimAfterPeerReady(_ participantID: String) {
        guard let claim = onPendingHotelBookingClaim?(), claim.destinationID == participantID else {
            if hotelClaimRefreshAfterPending == participantID { hotelClaimRefreshAfterPending = nil }
            return
        }
        if pendingHotelActions.values.contains(where: {
            $0.sourceID == localParticipantID && $0.destinationID == participantID &&
                ($0.request.requestID == claim.requestID ||
                 $0.request.action == .bookingStatus(claim.requestID))
        }) {
            hotelClaimRefreshAfterPending = participantID
            return
        }
        hotelClaimRefreshAfterPending = nil
        refreshRemoteHotelBookingClaim()
    }

    private func replayVisitorTransfers(to participantID: String) {
        guard hasConnectedPeers, canExchangeTransfers(with: participantID),
              onPrepareRemoteFairRecovery?() != false,
              let requests = onPendingVisitorRequests?(),
              let deliveries = onPendingVisitorDeliveries?(participantID),
              let instructions = onPendingRemoteResidentInstructions?(),
              let deferredRewards = onPendingDeferredResidentRewards?(),
              let villageActions = onPendingRemoteVillageActions?(),
              let fairActions = onPendingRemoteFairActions?(),
              let searches = onPendingRemoteScavengerHuntSearches?(),
              let searchSettlements = onPendingRemoteScavengerHuntSearchSettlements?() else { return }
        for request in requests where request.destinationID == participantID {
            _ = sendVisitorTransfer(.request(request), destinationID: participantID)
        }
        for delivery in deliveries {
            _ = sendVisitorTransfer(.delivery(delivery), destinationID: participantID)
        }
        for request in instructions where request.destinationID == participantID {
            _ = sendVisitorTransfer(.residentInstruction(request), destinationID: participantID)
        }
        for delivery in deferredRewards where delivery.reply.sourceID == participantID {
            _ = sendVisitorTransfer(.deferredResidentReward(delivery), destinationID: participantID)
        }
        for request in villageActions where request.destinationID == participantID {
            _ = sendVisitorTransfer(.villageAction(request), destinationID: participantID)
        }
        for request in fairActions where request.destinationID == participantID {
            _ = sendVisitorTransfer(.fairAction(request), destinationID: participantID)
        }
        if let request = onPendingRemoteBusCommand?(), request.destinationID == participantID {
            _ = sendVisitorTransfer(.busCommand(request), destinationID: participantID)
        }
        for request in searches where request.destinationID == participantID {
            _ = sendVisitorTransfer(.scavengerSearchRequest(request), destinationID: participantID)
        }
        for settlement in searchSettlements where settlement.destinationID == participantID {
            _ = sendVisitorTransfer(.scavengerSearchSettlement(settlement), destinationID: participantID)
        }
    }

    @discardableResult
    func reportLocalHotelSleepReady(_ ready: Bool, destinationID: String? = nil) -> Bool {
        guard hasPlayablePeers, !isMultiplayerHotelSleepStarted,
              let localParticipantID else { return false }
        if !ready { stopRemoteHotelSleepVerification() }
        if preparedHotelSleepDestinations != nil {
            guard !ready else { return false }
            if isHosting, let round = hotelSleepRound {
                abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
                return true
            }
        }
        let destination = destinationID ?? localParticipantID
        guard !ready || destination == localParticipantID || sessionVillages.contains(where: {
            $0.participantID == destination && $0.isConnected && !$0.isRecoveryOnly
        }) else { return false }
        isLocalHotelSleepReady = ready
        localHotelSleepDestination = ready ? destination : nil
        localHotelSleepReadinessID = ready ? UUID() : nil
        if ready { hotelSleepCancelledWhileWaiting = false }
        if isHosting {
            if ready {
                readyHotelSleepParticipants.insert(localParticipantID)
                readyHotelSleepDestinations[localParticipantID] = destination
                readyHotelSleepReadinessIDs[localParticipantID] = localHotelSleepReadinessID
            } else {
                readyHotelSleepParticipants.remove(localParticipantID)
                readyHotelSleepDestinations.removeValue(forKey: localParticipantID)
                readyHotelSleepReadinessIDs.removeValue(forKey: localParticipantID)
            }
            startMultiplayerHotelSleepIfReady()
        } else if let clientPeerID {
            send(PeerMessage(kind: .hotelSleepReady, destinationParticipantID: ready ? destination : nil,
                             hotelSleepReady: ready, hotelSleepReadinessID: localHotelSleepReadinessID),
                 to: clientPeerID)
        } else {
            isLocalHotelSleepReady = false
            localHotelSleepDestination = nil
            localHotelSleepReadinessID = nil
            return false
        }
        if ready, isLocalHotelSleepReady, destination != localParticipantID {
            startRemoteHotelSleepVerification()
        }
        return true
    }

    func reportLocalHotelSleepFinished() {
        guard isMultiplayerHotelSleepStarted, let round = hotelSleepRound,
              let localParticipantID, hotelSleepParticipants.contains(localParticipantID),
              hotelSleepFinishedParticipants.insert(localParticipantID).inserted else { return }
        if isHosting {
            completeHotelSleepIfReady(round: round)
        } else if let clientPeerID {
            send(PeerMessage(kind: .hotelSleepFinished, hotelSleepRound: round), to: clientPeerID)
        }
    }

    func reportLocalHotelSleepFailure(_ reason: LANHotelSleepFailureReason = .saveFailed) {
        guard isMultiplayerHotelSleepStarted || isLocalHotelSleepReady else { return }
        let cancelledWhileWaiting = !isHosting && isLocalHotelSleepReady && !isMultiplayerHotelSleepStarted
        let round = hotelSleepRound ?? UUID()
        abortHotelSleep(round: round, reason: reason, notifyPeers: true)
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
        guard isHosting, !railTrainMovementHeld else {
            connection.cancel()
            return
        }
        invalidateRailCrossingRegistration()
        let peer = Peer(id: UUID(), connection: connection, role: .incomingClient)
        peers[peer.id] = peer
        hasIncomingConnections = true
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
        guard let peer = peers[id] else { return }
        switch state {
        case .ready:
            peer.connectionReady = true
            sendHandshake(for: id)
            receiveNext(for: id)
        case .waiting:
            peer.connectionReady = false
            invalidateRailCrossingRegistration()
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
        guard let localName, let localParticipantID, let localSnapshot,
              localParticipantID == sessionParticipantID,
              localGameGeneration == sessionGameGeneration else {
            removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
            return
        }
        let sessionSize = isHosting
            ? 1 + peers.values.filter { $0.role == .incomingClient }.count
            : 2
        let handshake = Handshake(protocolVersion: Constants.protocolVersion, villageName: localName,
                                  participantID: localParticipantID,
                                  layout: localLayout, sessionSize: sessionSize,
                                  isRecoveryOnly: localSnapshot.isGameOver,
                                  railCrossingRegistrationVersion: Constants.railCrossingRegistrationVersion,
                                  railTrainStopVersion: Constants.railTrainStopVersion)
        peer.localRecoveryAtHandshake = localSnapshot.isGameOver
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
    private var readyHotelSleepDestinations: [String: String] = [:]
    private var readyHotelSleepReadinessIDs: [String: UUID] = [:]
    private var localHotelSleepDestination: String?
    private var localHotelSleepReadinessID: UUID?
    private var hotelSleepVerificationTask: Task<Void, Never>?
    private var hotelSleepVerification: (requestID: UUID, readinessID: UUID)?
    private var hotelSleepRound: UUID?
    private var hotelSleepParticipants = Set<String>()
    private var hotelSleepFinishedParticipants = Set<String>()
    private var hotelSleepCancelledWhileWaiting = false
    private var preparedHotelSleepDestinations: [String: String]?
    private var preparedHotelSleepReadinessIDs: [String: UUID]?
    private var preparedHotelSleepParticipants = Set<String>()
    private var hotelSleepPreparationTimeout: Task<Void, Never>?
    private struct PendingHotelAction {
        let request: LANHotelActionRequest
        let sourceID: String
        let destinationID: String
    }
    private var pendingHotelActions: [UUID: PendingHotelAction] = [:]
    private var hotelActionTimeouts: [UUID: Task<Void, Never>] = [:]
    private var hotelClaimRefreshAfterPending: String?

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
                      let localSnapshot, peer.localRecoveryAtHandshake == localSnapshot.isGameOver,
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

                peer.isRecoveryOnly = handshake.isRecoveryOnly || localSnapshot.isGameOver
                peer.supportsRailCrossingRegistration =
                    handshake.railCrossingRegistrationVersion == Constants.railCrossingRegistrationVersion
                peer.supportsRailTrainStop = handshake.railTrainStopVersion == Constants.railTrainStopVersion
                if isHosting, peer.role == .incomingClient, !peer.isRecoveryOnly {
                    if isMultiplayerHotelSleepStarted, let round = hotelSleepRound {
                        abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
                    } else if !isLocalHotelSleepReady,
                              case .failure(.saveFailed) = onMultiplayerHotelSleepStop?() {
                        hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: .saveFailed)
                    }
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
                    isClockSynchronizing = !peer.isRecoveryOnly
                    clientClockAnchor = nil
                    clientClockComplete = false
                    sendLocalState(to: id)
                    if !peer.isRecoveryOnly {
                        guard requestHostClockReading() else {
                            removePeer(id, issue: .clockUnavailable)
                            return
                        }
                    }
                } else {
                    peer.requiresInitialClockAlignment = !peer.isRecoveryOnly && !hostClockStarted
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
                    if peer.layout != message.layout {
                        invalidateRailCrossingRegistration()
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
                    if sessionVillages != villages {
                        invalidateRailCrossingRegistration()
                    }
                    let connected = Set(villages.filter { $0.isConnected && !$0.isRecoveryOnly }.map(\.participantID))
                    let departed = sessionVillages.filter {
                        $0.isConnected && !$0.isRecoveryOnly && $0.participantID != sessionParticipantID &&
                            !connected.contains($0.participantID)
                    }.map(\.participantID).sorted()
                    if let sessionParticipantID, let sessionGameGeneration, !departed.isEmpty {
                        onParticipantsDisconnected?(sessionParticipantID, sessionGameGeneration, departed)
                    }
                    sessionVillages = villages
                    connectedHostSessionSize = max(1, villages.filter { $0.isConnected && !$0.isRecoveryOnly }.count)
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
                    travellerReceivedAt = travellerReceivedAt.filter {
                        participantTravellers[$0.key] != nil && connected.contains($0.key)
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
                    if let previous = participantSnapshots[sourceID],
                       previous.isGameOver != snapshot.isGameOver {
                        invalidateRailCrossingRegistration()
                    }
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
                    travellerReceivedAt[sourceID] = message.traveller == nil
                        ? nil : ProcessInfo.processInfo.systemUptime
                    if isHosting, peer.role == .incomingClient,
                       peer.connectionReady, !peer.isRecoveryOnly {
                        recordRailHostSample(participantID: sourceID, connectionID: peer.id,
                                             presentation: message.traveller)
                    }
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
                case .railCrossingRegistration:
                    if let registration = message.railCrossingRegistration {
                        handleRailCrossingRegistration(registration, from: peer)
                    }
                case .railTrainStop:
                    if let stop = message.railTrainStop {
                        handleRailTrainStop(stop, from: peer)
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
                          !requiresRecovery(sourceID: sourceID, destinationID: destinationID) ||
                            request.action.permitsRecovery,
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
                    if requiresRecovery(sourceID: sourceID, destinationID: destinationID) &&
                        !payload.permitsRecovery {
                        if destinationID == localParticipantID {
                            _ = sendVisitorTransfer(.failed(payload.requestID, .unavailable), destinationID: sourceID)
                        } else {
                            send(PeerMessage(kind: .visitorTransfer, sourceParticipantID: localParticipantID,
                                             destinationParticipantID: sourceID,
                                             visitorTransfer: .routeFailed(payload.requestID, destinationID, .unavailable)),
                                 to: id)
                        }
                        continue
                    }
                    if destinationID == localParticipantID {
                        if case .ready = payload {
                            replayVisitorTransfers(to: sourceID)
                            refreshHotelClaimAfterPeerReady(sourceID)
                        } else if case let .routeFailed(requestID, targetID, failure) = payload {
                            if sourceID == peer.participantID,
                               (onResidentInstructionPreviewFailure?(requestID, targetID) == true ||
                                onMarketPreviewFailure?(requestID, targetID) == true ||
                                onRemoteBusFailure?(requestID, targetID, failure) == true) {
                                continue
                            }
                            let pendingVisitor = onPendingVisitorRequests?()?.contains(where: {
                                      $0.requestID == requestID && $0.destinationID == targetID
                                  }) ?? false
                            let pendingDelivery = onPendingVisitorDeliveries?(targetID)?.contains(where: {
                                $0.requestID == requestID
                            }) ?? false
                            let pendingInstruction = onPendingRemoteResidentInstructions?()?.contains(where: {
                                $0.requestID == requestID && $0.destinationID == targetID
                            }) ?? false
                            let pendingDeferredReward = onPendingDeferredResidentRewards?()?.contains(where: {
                                $0.reply.requestID == requestID && $0.reply.sourceID == targetID
                            }) ?? false
                            let pendingVillageAction = onPendingRemoteVillageActions?()?.contains(where: {
                                $0.requestID == requestID && $0.destinationID == targetID
                            }) ?? false
                            let pendingFairAction = onPendingRemoteFairActions?()?.contains(where: {
                                $0.requestID == requestID && $0.destinationID == targetID
                            }) ?? false
                            let pendingSearch = onPendingRemoteScavengerHuntSearches?()?.contains(where: {
                                $0.requestID == requestID && $0.destinationID == targetID
                            }) ?? false
                            let pendingSearchSettlement = onPendingRemoteScavengerHuntSearchSettlements?()?.contains(where: {
                                $0.requestID == requestID && $0.destinationID == targetID
                            }) ?? false
                            guard sourceID == peer.participantID,
                                  pendingVisitor || pendingDelivery || pendingInstruction || pendingDeferredReward || pendingVillageAction || pendingFairAction || pendingSearch ||
                                    pendingSearchSettlement else { continue }
                            latestVisitorTransferFailure = LANVisitorTransferFailure(
                                requestID: requestID, sourceID: targetID, failure: failure)
                        } else if case let .failed(requestID, failure) = payload {
                            if onResidentInstructionPreviewFailure?(requestID, sourceID) == true ||
                                onMarketPreviewFailure?(requestID, sourceID) == true ||
                                onRemoteBusFailure?(requestID, sourceID, failure) == true {
                                continue
                            }
                            let pendingRequest = onPendingVisitorRequests?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            let pendingDelivery = onPendingVisitorDeliveries?(sourceID)?.contains {
                                $0.requestID == requestID
                            } ?? false
                            let pendingInstruction = onPendingRemoteResidentInstructions?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            let pendingDeferredReward = onPendingDeferredResidentRewards?()?.contains {
                                $0.reply.requestID == requestID && $0.reply.sourceID == sourceID
                            } ?? false
                            let pendingVillageAction = onPendingRemoteVillageActions?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            let pendingFairAction = onPendingRemoteFairActions?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            let pendingSearch = onPendingRemoteScavengerHuntSearches?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            let pendingSearchSettlement = onPendingRemoteScavengerHuntSearchSettlements?()?.contains {
                                $0.requestID == requestID && $0.destinationID == sourceID
                            } ?? false
                            guard pendingRequest || pendingDelivery || pendingInstruction || pendingDeferredReward || pendingVillageAction || pendingFairAction || pendingSearch ||
                                pendingSearchSettlement else { continue }
                            latestVisitorTransferFailure = LANVisitorTransferFailure(
                                requestID: requestID, sourceID: sourceID, failure: failure)
                        } else if !canExchangeTransfers(with: sourceID) {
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
                            } else if case .delivery = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .residentInstruction = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .deferredResidentReward = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .villageAction = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .fairAction = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .scavengerSearchRequest = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .scavengerSearchSettlement = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .residentInstructionPreviewRequest = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .marketPreviewRequest = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .busCommand = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .busStatusRequest = payload {
                                send(PeerMessage(kind: .visitorTransfer,
                                                 sourceParticipantID: localParticipantID,
                                                 destinationParticipantID: sourceID,
                                                 visitorTransfer: .routeFailed(
                                                    payload.requestID, destinationID, .unavailable)),
                                     to: id)
                            } else if case .busPreviewRequest = payload {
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
                    guard peer.role == .incomingClient, !peer.isRecoveryOnly,
                          let ready = message.hotelSleepReady,
                          let participantID = peer.participantID else {
                        removePeer(id, issue: peer.role == .outgoingHost ? .connection : nil)
                        return
                    }
                    if isMultiplayerHotelSleepStarted {
                        if !ready, hotelSleepParticipants.contains(participantID), let round = hotelSleepRound {
                            abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
                        }
                        continue
                    }
                    if let destinations = preparedHotelSleepDestinations,
                       let readinessIDs = preparedHotelSleepReadinessIDs,
                       let round = hotelSleepRound {
                        if !ready || message.destinationParticipantID != destinations[participantID] ||
                            message.hotelSleepReadinessID != readinessIDs[participantID] {
                            abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
                        }
                        continue
                    }
                    if ready {
                        guard let destination = message.destinationParticipantID,
                              let readinessID = message.hotelSleepReadinessID,
                              sessionVillages.contains(where: {
                                  $0.participantID == destination && $0.isConnected && !$0.isRecoveryOnly
                              }) else {
                            abortHotelSleep(round: UUID(), reason: .unavailable, notifyPeers: true)
                            continue
                        }
                        readyHotelSleepParticipants.insert(participantID)
                        readyHotelSleepDestinations[participantID] = destination
                        readyHotelSleepReadinessIDs[participantID] = readinessID
                    } else {
                        readyHotelSleepParticipants.remove(participantID)
                        readyHotelSleepDestinations.removeValue(forKey: participantID)
                        readyHotelSleepReadinessIDs.removeValue(forKey: participantID)
                    }
                    startMultiplayerHotelSleepIfReady()
                case .hotelSleepPrepare:
                    guard peer.role == .outgoingHost, let round = message.hotelSleepRound,
                          let destinations = message.hotelSleepDestinations,
                          let readinessIDs = message.hotelSleepReadinessIDs,
                          let localParticipantID else {
                        removePeer(id)
                        return
                    }
                    if hotelSleepCancelledWhileWaiting {
                        hotelSleepRound = round
                        send(PeerMessage(kind: .hotelSleepAbort, hotelSleepRound: round,
                                         hotelSleepFailureReason: .saveFailed), to: id)
                        continue
                    }
                    guard !isMultiplayerHotelSleepStarted else {
                        removePeer(id)
                        return
                    }
                    guard preparedHotelSleepDestinations == nil else {
                        if hotelSleepRound == round { continue }
                        removePeer(id)
                        return
                    }
                    let connectedIDs = Set(sessionVillages.filter { $0.isConnected && !$0.isRecoveryOnly }.map(\.participantID))
                    if !isLocalHotelSleepReady ||
                        destinations[localParticipantID] != localHotelSleepDestination ||
                        readinessIDs[localParticipantID] != localHotelSleepReadinessID ||
                        Set(destinations.keys) != connectedIDs ||
                        Set(readinessIDs.keys) != connectedIDs ||
                        !Set(destinations.values).isSubset(of: connectedIDs) {
                        abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
                        continue
                    }
                    hotelSleepRound = round
                    hotelSleepParticipants = connectedIDs
                    let localGuests = destinations.filter {
                        $0.value == localParticipantID && $0.key != localParticipantID
                    }.map(\.key).sorted()
                    switch onMultiplayerHotelSleepPrepare?(localGuests) ?? .failure(.unavailable) {
                    case .failure(let reason):
                        abortHotelSleep(round: round, reason: reason, notifyPeers: true)
                    case .success:
                        preparedHotelSleepDestinations = destinations
                        preparedHotelSleepReadinessIDs = readinessIDs
                        send(PeerMessage(kind: .hotelSleepPrepared, hotelSleepRound: round), to: id)
                    }
                case .hotelSleepPrepared:
                    guard peer.role == .incomingClient, let round = message.hotelSleepRound,
                          let participantID = peer.participantID else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    guard round == hotelSleepRound, preparedHotelSleepDestinations != nil,
                          hotelSleepParticipants.contains(participantID) else { continue }
                    preparedHotelSleepParticipants.insert(participantID)
                    startPreparedHotelSleepIfReady()
                case .hotelSleepPrepareCancel:
                    guard peer.role == .outgoingHost, let round = message.hotelSleepRound else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    guard round == hotelSleepRound, preparedHotelSleepDestinations != nil else { continue }
                    cancelHotelSleepPreparation(notifyPeers: false)
                case .hotelSleepStart:
                    guard peer.role == .outgoingHost, let round = message.hotelSleepRound,
                          let destinations = message.hotelSleepDestinations,
                          let readinessIDs = message.hotelSleepReadinessIDs,
                          let localParticipantID else {
                        removePeer(id)
                        return
                    }
                    guard round == hotelSleepRound, destinations == preparedHotelSleepDestinations,
                          readinessIDs == preparedHotelSleepReadinessIDs else { continue }
                    let connectedIDs = Set(sessionVillages.filter { $0.isConnected && !$0.isRecoveryOnly }.map(\.participantID))
                    guard isLocalHotelSleepReady,
                          destinations[localParticipantID] == localHotelSleepDestination,
                          readinessIDs[localParticipantID] == localHotelSleepReadinessID,
                          Set(destinations.keys) == connectedIDs,
                          Set(readinessIDs.keys) == connectedIDs,
                          Set(destinations.values).isSubset(of: connectedIDs) else {
                        abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
                        continue
                    }
                    beginMultiplayerHotelSleep(round: round, destinations: destinations)
                case .hotelSleepFinished:
                    guard peer.role == .incomingClient, let round = message.hotelSleepRound,
                          let participantID = peer.participantID else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    guard isHosting, isMultiplayerHotelSleepStarted, round == hotelSleepRound,
                          hotelSleepParticipants.contains(participantID) else { continue }
                    hotelSleepFinishedParticipants.insert(participantID)
                    completeHotelSleepIfReady(round: round)
                case .hotelSleepComplete:
                    guard peer.role == .outgoingHost, let round = message.hotelSleepRound,
                          let localParticipantID else {
                        removePeer(id, issue: .connection)
                        return
                    }
                    guard isMultiplayerHotelSleepStarted, round == hotelSleepRound,
                          hotelSleepFinishedParticipants.contains(localParticipantID) else { continue }
                    finishHotelSleepRound()
                case .hotelSleepAbort:
                    guard let round = message.hotelSleepRound, let reason = message.hotelSleepFailureReason else {
                        removePeer(id)
                        return
                    }
                    if peer.role == .incomingClient {
                        guard let participantID = peer.participantID,
                              round == hotelSleepRound ||
                                (!isMultiplayerHotelSleepStarted &&
                                 readyHotelSleepParticipants.contains(participantID)) else { continue }
                        abortHotelSleep(round: hotelSleepRound ?? round, reason: reason, notifyPeers: true)
                    } else {
                        guard round == hotelSleepRound ||
                                (!isMultiplayerHotelSleepStarted &&
                                 (isLocalHotelSleepReady || hotelSleepCancelledWhileWaiting)) else { continue }
                        abortHotelSleep(round: round, reason: reason, notifyPeers: false)
                    }
                case .clockRequest:
                    guard peer.role == .incomingClient, !peer.isRecoveryOnly,
                          let requestID = message.clockRequestID else {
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
        if let verification = hotelSleepVerification, verification.requestID == response.requestID {
            hotelSleepVerification = nil
            guard isLocalHotelSleepReady, !isMultiplayerHotelSleepStarted,
                  localHotelSleepReadinessID == verification.readinessID,
                  localHotelSleepDestination == pending.destinationID else { return }
            if !response.succeeded {
                if preparedHotelSleepDestinations != nil, response.failure != .saveFailed { return }
                let reason: LANHotelSleepFailureReason = response.failure == .saveFailed ? .saveFailed : .unavailable
                failRemoteHotelSleepVerification(readinessID: verification.readinessID, reason: reason)
            }
            return
        }
        if pending.sourceID == localParticipantID {
            latestHotelActionResponse = response
            let accepted = onHotelActionResponse?(response, pending.destinationID) ?? false
            if hotelClaimRefreshAfterPending == pending.destinationID {
                refreshHotelClaimAfterPeerReady(pending.destinationID)
            }
            if response.succeeded, accepted, case .sleep = response.action {
                if !reportLocalHotelSleepReady(true, destinationID: pending.destinationID) {
                    let reason = stopHotelSleepReason(.unavailable)
                    hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: reason)
                }
            }
        } else if isHosting, let peerID = hotelMessagePeer(for: pending.sourceID) {
            sendHotelActionResponse(response, sourceID: pending.destinationID,
                                    destinationID: pending.sourceID, to: peerID)
        }
    }

    private func startRemoteHotelSleepVerification() {
        stopRemoteHotelSleepVerification()
        hotelSleepVerificationTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(nanoseconds: 5_000_000_000) }
                catch { return }
                guard let self, self.isLocalHotelSleepReady, !self.isMultiplayerHotelSleepStarted,
                      let destination = self.localHotelSleepDestination,
                      let readinessID = self.localHotelSleepReadinessID else { return }
                guard let name = self.currentClientVillageName ?? self.hostVillageName else {
                    self.failRemoteHotelSleepVerification(readinessID: readinessID, reason: .unavailable)
                    return
                }
                guard self.hotelSleepVerification == nil,
                      self.preparedHotelSleepDestinations == nil else { continue }
                let requestID = UUID()
                self.hotelSleepVerification = (requestID, readinessID)
                if self.requestRemoteHotelAction(.sleep, destinationParticipantID: destination,
                                                 playerName: name, requestID: requestID) == nil {
                    self.hotelSleepVerification = nil
                    self.failRemoteHotelSleepVerification(readinessID: readinessID, reason: .unavailable)
                    return
                }
            }
        }
    }

    private func stopRemoteHotelSleepVerification() {
        hotelSleepVerificationTask?.cancel()
        hotelSleepVerificationTask = nil
        if let verification = hotelSleepVerification {
            pendingHotelActions.removeValue(forKey: verification.requestID)
            hotelActionTimeouts.removeValue(forKey: verification.requestID)?.cancel()
            hotelSleepVerification = nil
        }
    }

    private func failRemoteHotelSleepVerification(readinessID: UUID, reason: LANHotelSleepFailureReason) {
        guard isLocalHotelSleepReady, !isMultiplayerHotelSleepStarted,
              localHotelSleepReadinessID == readinessID else { return }
        if reason == .saveFailed {
            reportLocalHotelSleepFailure()
            return
        }
        _ = reportLocalHotelSleepReady(false)
        hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: stopHotelSleepReason(reason))
    }

    private func handleRailTrainStop(_ message: RailTrainStopMessage, from peer: Peer) {
        guard peer.connectionReady, !peer.isRecoveryOnly, peer.supportsRailTrainStop,
              localParticipantID == sessionParticipantID,
              localGameGeneration == sessionGameGeneration else { return }
        switch message.action {
        case .stop:
            guard !isHosting, peer.role == .outgoingHost, clientPeerID == peer.id,
                  peer.expectedHostSessionID == message.sessionID, message.report == nil,
                  !railTrainMovementHeld, railTrainStopContext == nil,
                  !seenRailTrainStopEpochs.contains(message.epoch),
                  let topology = railConnection, topology.placements() != nil,
                  topology.villages.allSatisfy({
                      $0.isConnected && !$0.isRecoveryOnly && $0.layout != nil
                  }) else { return }
            seenRailTrainStopEpochs.insert(message.epoch)
            holdRailTrainMovement()
            railTrainStopContext = RailTrainStopContext(epoch: message.epoch,
                                                       sessionID: message.sessionID,
                                                       topology: topology, hostPeerID: peer.id,
                                                       nonce: message.nonce)
        case .check:
            guard !isHosting, peer.role == .outgoingHost, clientPeerID == peer.id,
                  peer.expectedHostSessionID == message.sessionID, message.report == nil,
                  railTrainMovementHeld, var context = railTrainStopContext,
                  context.hostPeerID == peer.id, context.epoch == message.epoch,
                  context.sessionID == message.sessionID, railConnection == context.topology,
                  context.nonce == nil else { return }
            context.nonce = message.nonce
            railTrainStopContext = context
        case .stopped:
            guard isHosting, peer.role == .incomingClient,
                  let context = railTrainStopContext, context.hostPeerID == nil,
                  context.epoch == message.epoch, context.sessionID == message.sessionID,
                  context.sessionID == localSessionID, railConnection == context.topology,
                  let participantID = peer.participantID, let report = message.report,
                  let check = railTrainStopChecks[peer.id], check.nonce == message.nonce,
                  var round = railTrainStopRound else { return }
            let now = ProcessInfo.processInfo.systemUptime
            guard now >= check.sentAt, now - check.sentAt <= Constants.railTrainStopTimeout else {
                invalidateRailTrainStop()
                return
            }
            if report.kind == .noTrain,
               let sample = railHostSamples[participantID], sample.sessionID == context.sessionID,
               sample.connectionID == peer.id, Self.isTrainPresentation(sample.presentation) {
                invalidateRailTrainStop()
                return
            }
            guard report.matches(topology: context.topology, participantID: participantID),
                  round.confirm(epoch: message.epoch, sessionID: message.sessionID,
                                participantID: participantID, connectionID: peer.id,
                                report: report, receivedAt: now) else {
                invalidateRailTrainStop()
                return
            }
            railTrainStopChecks.removeValue(forKey: peer.id)
            railTrainStopRound = round
        }
    }

    private func handleRailCrossingRegistration(_ message: RailCrossingMessage, from peer: Peer) {
        guard peer.connectionReady, peer.supportsRailCrossingRegistration else { return }
        switch message.action {
        case .challenge:
            guard peer.role == .outgoingHost, clientPeerID == peer.id,
                  message.claimID == nil,
                  railCrossingRegistration == nil,
                  localParticipantID == sessionParticipantID,
                  localGameGeneration == sessionGameGeneration,
                  railConnection?.placements() != nil,
                  let crossings = message.crossings, !crossings.isEmpty,
                  crossings.count <= Constants.maximumRegisteredCrossings,
                  Set(crossings).count == crossings.count else { return }
            var validation = RailCrossingInterlock()
            guard (try? validation.setCrossings(Set(crossings))) != nil else { return }
            railCrossingRegistration = LANRailCrossingRegistration(epoch: message.epoch,
                                                                    crossings: Set(crossings))
        case .clear:
            // Existing peers cannot certify the still-unimplemented
            // pedestrian/resident movement boundaries.
            return
        case .invalidate:
            guard message.crossings == nil, message.claimID == nil,
                  railCrossingRegistration?.epoch == message.epoch,
                  (isHosting && peer.role == .incomingClient) ||
                    (!isHosting && peer.role == .outgoingHost && clientPeerID == peer.id) else { return }
            invalidateRailCrossingRegistration()
        case .trainRequest, .trainCancel:
            guard isHosting, peer.role == .incomingClient, message.crossings == nil,
                  let participantID = peer.participantID, let claimID = message.claimID else { return }
            let succeeded: Bool
            let action: RailCrossingMessage.Action
            if message.action == .trainRequest {
                succeeded = queueRailTrainReservation(id: claimID, participantID: participantID, epoch: message.epoch)
                action = succeeded ? .trainWaiting : .trainRejected
            } else {
                succeeded = cancelQueuedRailTrainReservation(id: claimID, participantID: participantID,
                                                             epoch: message.epoch)
                action = succeeded ? .trainCancelled : .trainRejected
            }
            let response = RailCrossingMessage(action: action, epoch: message.epoch, claimID: claimID)
            send(PeerMessage(kind: .railCrossingRegistration, railCrossingRegistration: response), to: peer.id)
        case .trainWaiting, .trainRejected, .trainCancelled:
            guard !isHosting, peer.role == .outgoingHost, clientPeerID == peer.id,
                  message.crossings == nil, let claimID = message.claimID,
                  railCrossingRegistration?.epoch == message.epoch,
                  let reservation = railTrainReservation,
                  reservation.id == claimID, reservation.epoch == message.epoch else { return }
            switch message.action {
            case .trainWaiting:
                if reservation.state == .requested { railTrainReservation?.state = .waiting }
            case .trainRejected:
                railTrainReservation?.state = .rejected
            case .trainCancelled:
                if reservation.state == .cancelling { railTrainReservation = nil }
            default:
                break
            }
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
            $0.role == .incomingClient && $0.villageName != nil && !$0.isRecoveryOnly
        }.count
        let villages = hostSessionVillages()
        if sessionVillages != villages { railHostSamples.removeAll() }
        if preparedHotelSleepDestinations != nil,
           Set(villages.filter { $0.isConnected && !$0.isRecoveryOnly }.map(\.participantID)) != hotelSleepParticipants {
            cancelHotelSleepPreparation(notifyPeers: true)
        }
        sessionVillages = villages
        if let placements = railConnection?.placements() {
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
                                  layout: localLayout, isConnected: true, reservedStationX: nil,
                                  isRecoveryOnly: localSnapshot?.isGameOver == true)] +
            reservedVillages.map {
                let peer = connectedPeers[$0.id]
                return LANSessionVillage(participantID: $0.id, name: $0.name,
                                         layout: peer == nil ? $0.layout : peer?.layout,
                                         isConnected: peer != nil, reservedStationX: $0.reservedStationX,
                                         isRecoveryOnly: localSnapshot?.isGameOver == true || peer?.isRecoveryOnly == true)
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
        guard isHosting, !isMultiplayerHotelSleepStarted, preparedHotelSleepDestinations == nil,
              let localParticipantID else { return }
        let clients = peers.values.filter {
            $0.role == .incomingClient && $0.villageName != nil && $0.participantID != nil && !$0.isRecoveryOnly
        }
        let clientParticipantIDs = clients.compactMap(\.participantID)
        guard !clients.isEmpty,
              clientParticipantIDs.count == clients.count,
              readyHotelSleepParticipants.contains(localParticipantID),
              clientParticipantIDs.allSatisfy(readyHotelSleepParticipants.contains),
              Set(readyHotelSleepDestinations.keys) == Set(clientParticipantIDs + [localParticipantID]),
              Set(readyHotelSleepReadinessIDs.keys) == Set(clientParticipantIDs + [localParticipantID]) else { return }
        let round = UUID()
        hotelSleepRound = round
        hotelSleepParticipants = Set(clientParticipantIDs + [localParticipantID])
        hotelSleepFinishedParticipants.removeAll()
        let destinations = readyHotelSleepDestinations
        let readinessIDs = readyHotelSleepReadinessIDs
        let localGuests = destinations.filter { $0.value == localParticipantID && $0.key != localParticipantID }
            .map(\.key).sorted()
        switch onMultiplayerHotelSleepPrepare?(localGuests) ?? .failure(.unavailable) {
        case .success: break
        case .failure(let reason):
            abortHotelSleep(round: round, reason: reason, notifyPeers: true)
            return
        }
        preparedHotelSleepDestinations = destinations
        preparedHotelSleepReadinessIDs = readinessIDs
        preparedHotelSleepParticipants = [localParticipantID]
        hotelSleepPreparationTimeout = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: Constants.hotelActionTimeout) }
            catch { return }
            guard let self, self.hotelSleepRound == round,
                  self.preparedHotelSleepDestinations != nil else { return }
            self.abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
        }
        for peer in clients {
            send(PeerMessage(kind: .hotelSleepPrepare, hotelSleepRound: round,
                             hotelSleepDestinations: destinations, hotelSleepReadinessIDs: readinessIDs), to: peer.id)
        }
    }

    private func startPreparedHotelSleepIfReady() {
        guard isHosting, let round = hotelSleepRound, let localParticipantID,
              let destinations = preparedHotelSleepDestinations,
              let readinessIDs = preparedHotelSleepReadinessIDs else { return }
        let clients = peers.values.filter {
            $0.role == .incomingClient && $0.villageName != nil && $0.participantID != nil && !$0.isRecoveryOnly
        }
        let connectedIDs = Set(clients.compactMap(\.participantID) + [localParticipantID])
        guard connectedIDs == hotelSleepParticipants,
              destinations == readyHotelSleepDestinations,
              readinessIDs == readyHotelSleepReadinessIDs else {
            cancelHotelSleepPreparation(notifyPeers: true)
            startMultiplayerHotelSleepIfReady()
            return
        }
        guard preparedHotelSleepParticipants == connectedIDs else { return }
        let localGuests = destinations.filter { $0.value == localParticipantID && $0.key != localParticipantID }
            .map(\.key).sorted()
        switch onMultiplayerHotelSleepStart?(localGuests) ?? .failure(.unavailable) {
        case .success: break
        case .failure(let reason):
            abortHotelSleep(round: round, reason: reason, notifyPeers: true)
            return
        }
        stopRemoteHotelSleepVerification()
        clearHotelSleepPreparation()
        readyHotelSleepParticipants.removeAll()
        readyHotelSleepDestinations.removeAll()
        readyHotelSleepReadinessIDs.removeAll()
        localHotelSleepDestination = nil
        localHotelSleepReadinessID = nil
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = true
        for peer in clients {
            send(PeerMessage(kind: .hotelSleepStart, hotelSleepRound: round,
                             hotelSleepDestinations: destinations, hotelSleepReadinessIDs: readinessIDs), to: peer.id)
        }
    }

    private func clearHotelSleepPreparation() {
        hotelSleepPreparationTimeout?.cancel()
        hotelSleepPreparationTimeout = nil
        preparedHotelSleepDestinations = nil
        preparedHotelSleepReadinessIDs = nil
        preparedHotelSleepParticipants.removeAll()
    }

    private func cancelHotelSleepPreparation(notifyPeers: Bool) {
        guard preparedHotelSleepDestinations != nil, let round = hotelSleepRound else { return }
        if notifyPeers {
            for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil && !peer.isRecoveryOnly {
                send(PeerMessage(kind: .hotelSleepPrepareCancel, hotelSleepRound: round), to: peer.id)
            }
        }
        clearHotelSleepPreparation()
        hotelSleepRound = nil
        hotelSleepParticipants.removeAll()
    }

    private func beginMultiplayerHotelSleep(round: UUID, destinations: [String: String]) {
        hotelSleepRound = round
        guard let localParticipantID else {
            abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
            return
        }
        let localGuests = destinations.filter { $0.value == localParticipantID && $0.key != localParticipantID }
            .map(\.key).sorted()
        switch onMultiplayerHotelSleepStart?(localGuests) ?? .failure(.unavailable) {
        case .success: break
        case .failure(let reason):
            abortHotelSleep(round: round, reason: reason, notifyPeers: true)
            return
        }
        stopRemoteHotelSleepVerification()
        clearHotelSleepPreparation()
        localHotelSleepDestination = nil
        localHotelSleepReadinessID = nil
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = true
    }

    private func completeHotelSleepIfReady(round: UUID) {
        guard isHosting, isMultiplayerHotelSleepStarted, hotelSleepRound == round,
              !hotelSleepParticipants.isEmpty,
              hotelSleepFinishedParticipants == hotelSleepParticipants else { return }
        for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil && !peer.isRecoveryOnly {
            send(PeerMessage(kind: .hotelSleepComplete, hotelSleepRound: round), to: peer.id)
        }
        finishHotelSleepRound()
    }

    private func finishHotelSleepRound() {
        isMultiplayerHotelSleepStarted = false
        isLocalHotelSleepReady = false
        hotelSleepRound = nil
        hotelSleepParticipants.removeAll()
        hotelSleepFinishedParticipants.removeAll()
        onMultiplayerHotelSleepComplete?()
    }

    private func stopHotelSleepReason(_ reason: LANHotelSleepFailureReason) -> LANHotelSleepFailureReason {
        if case .failure(.saveFailed) = onMultiplayerHotelSleepStop?() { return .saveFailed }
        return reason
    }

    private func abortHotelSleep(round: UUID, reason: LANHotelSleepFailureReason, notifyPeers: Bool) {
        let effectiveReason = stopHotelSleepReason(reason)
        if notifyPeers {
            if isHosting {
                for peer in peers.values where peer.role == .incomingClient && peer.villageName != nil && !peer.isRecoveryOnly {
                    send(PeerMessage(kind: .hotelSleepAbort, hotelSleepRound: round,
                                     hotelSleepFailureReason: effectiveReason), to: peer.id)
                }
            } else if let clientPeerID {
                send(PeerMessage(kind: .hotelSleepAbort, hotelSleepRound: round,
                                 hotelSleepFailureReason: effectiveReason), to: clientPeerID)
            }
        }
        stopRemoteHotelSleepVerification()
        clearHotelSleepPreparation()
        readyHotelSleepParticipants.removeAll()
        readyHotelSleepDestinations.removeAll()
        readyHotelSleepReadinessIDs.removeAll()
        localHotelSleepDestination = nil
        localHotelSleepReadinessID = nil
        hotelSleepRound = nil
        hotelSleepParticipants.removeAll()
        hotelSleepFinishedParticipants.removeAll()
        hotelSleepCancelledWhileWaiting = false
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = false
        hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: effectiveReason)
    }

    private func resetHotelSleepState(clearPendingActions: Bool = true) {
        stopRemoteHotelSleepVerification()
        clearHotelSleepPreparation()
        readyHotelSleepParticipants.removeAll()
        readyHotelSleepDestinations.removeAll()
        readyHotelSleepReadinessIDs.removeAll()
        localHotelSleepDestination = nil
        localHotelSleepReadinessID = nil
        if clearPendingActions {
            pendingHotelActions.removeAll()
            hotelActionTimeouts.values.forEach { $0.cancel() }
            hotelActionTimeouts.removeAll()
            hotelClaimRefreshAfterPending = nil
        }
        isLocalHotelSleepReady = false
        isMultiplayerHotelSleepStarted = false
        hotelSleepRound = nil
        hotelSleepParticipants.removeAll()
        hotelSleepFinishedParticipants.removeAll()
        hotelSleepCancelledWhileWaiting = false
    }

    private func resolveHotelSleepAfterSessionEnds() {
        if isMultiplayerHotelSleepStarted {
            let reason = stopHotelSleepReason(.unavailable)
            if reason == .saveFailed {
                hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: reason)
            }
            return
        }
        guard isLocalHotelSleepReady, !isMultiplayerHotelSleepStarted else { return }
        if localHotelSleepDestination == localParticipantID, localParticipantID != nil {
            startHotelSleepAfterLastPlayerDisconnect()
        } else {
            hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: stopHotelSleepReason(.unavailable))
        }
    }

    private func startHotelSleepAfterLastPlayerDisconnect() {
        if case .failure(let reason) = onHotelSleepAfterLastPlayerDisconnect?() ?? .failure(.unavailable) {
            hotelSleepFailure = LANHotelSleepFailure(id: UUID(), reason: reason)
        }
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
        if isHosting, !peers.values.contains(where: {
            $0.role == .incomingClient && $0.villageName != nil && !$0.isRecoveryOnly
        }) {
            resetHotelSleepState(clearPendingActions: false)
        }
    }

    private func removePeer(_ id: UUID, issue: LANMultiplayerIssue? = nil) {
        guard let peer = peers.removeValue(forKey: id) else { return }
        if peer.role == .incomingClient {
            hasIncomingConnections = peers.values.contains { $0.role == .incomingClient }
        }
        invalidateRailCrossingRegistration()
        if let sessionParticipantID, let sessionGameGeneration {
            let departed: [String]
            if peer.role == .outgoingHost {
                departed = sessionVillages.filter {
                    $0.isConnected && !$0.isRecoveryOnly && $0.participantID != sessionParticipantID
                }.map(\.participantID).sorted()
            } else if !peer.isRecoveryOnly, let participantID = peer.participantID {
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
            readyHotelSleepDestinations.removeValue(forKey: participantID)
            readyHotelSleepReadinessIDs.removeValue(forKey: participantID)
            if isHosting, isMultiplayerHotelSleepStarted,
               hotelSleepParticipants.contains(participantID), let round = hotelSleepRound {
                abortHotelSleep(round: round, reason: .unavailable, notifyPeers: true)
            } else if readyHotelSleepDestinations.values.contains(participantID) {
                abortHotelSleep(round: hotelSleepRound ?? UUID(), reason: .unavailable, notifyPeers: true)
            } else if isHosting, hotelSleepParticipants.contains(participantID),
                      preparedHotelSleepDestinations != nil {
                cancelHotelSleepPreparation(notifyPeers: true)
            }
            participantSnapshots.removeValue(forKey: participantID)
            participantSnapshotData.removeValue(forKey: participantID)
            participantTravellers.removeValue(forKey: participantID)
            travellerReceivedAt.removeValue(forKey: participantID)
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
            resolveHotelSleepAfterSessionEnds()
            resetHotelSleepState()
            localTraveller = nil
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
            travellerReceivedAt = [:]
            pendingClockRequest = nil
            hostClockObservation = nil
            isConnectingTo = nil
        }
        if peer.role == .incomingClient, !hostClockStarted,
           !peers.values.contains(where: {
               $0.role == .incomingClient && $0.villageName != nil && !$0.isRecoveryOnly
           }) {
            hostClockStartup?.cancel()
            hostClockStartup = nil
            hostClockStartupID = nil
            isClockSynchronizing = false
        }
        if isHosting, peer.role == .incomingClient, !peer.isRecoveryOnly, peer.villageName != nil,
           peer.participantID != nil, !isMultiplayerHotelSleepStarted,
           let localParticipantID, readyHotelSleepParticipants.contains(localParticipantID),
           !peers.values.contains(where: {
               $0.role == .incomingClient && $0.villageName != nil && $0.participantID != nil && !$0.isRecoveryOnly
           }) {
            startHotelSleepAfterLastPlayerDisconnect()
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
