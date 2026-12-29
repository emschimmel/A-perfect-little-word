import Foundation

/// Saved hotel location is independent of resident locations.
public enum VisitorHotelLocation: Codable, Equatable, Sendable {
    case outside, lounge, hall, room(Int)
}

public struct VisitorHotelBooking: Codable, Equatable, Sendable {
    public let room: Int
    public let checkoutDay: Int
    public let checkoutMinute: Int
    public let price: Int
}

public struct VisitorHotelRemoteGuest: Codable, Equatable, Identifiable, Sendable {
    public let playerID: String
    public var playerName: String
    public var booking: VisitorHotelBooking?
    public var location: VisitorHotelLocation
    public var forcedCheckout: Bool

    public var id: String { playerID }
    var hasValidRoom: Bool {
        guard case .room(let room) = location else { return true }
        return booking?.room == room
    }
}

public struct VisitorHotelState: Codable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case position, entranceRoad, nextRoom, booking, location, forcedCheckout, remoteGuests
    }

    public let position: GridPoint
    public let entranceRoad: GridPoint
    public var nextRoom: Int
    public var booking: VisitorHotelBooking?
    public var location: VisitorHotelLocation
    public var forcedCheckout: Bool
    public var remoteGuests: [VisitorHotelRemoteGuest] = []

    public func floorCount(connectedPlayerCount: Int) -> Int {
        let playerFloorCount = (max(1, connectedPlayerCount) - 1) / Balance.hotelRoomsPerFloor + 1
        let highestBookedRoom = (remoteGuests.compactMap { $0.booking?.room } +
            (booking.map { [$0.room] } ?? [])).max() ?? 1
        let bookedFloorCount = (highestBookedRoom - 1) / Balance.hotelRoomsPerFloor + 1
        return max(playerFloorCount, bookedFloorCount)
    }

    public init(position: GridPoint, entranceRoad: GridPoint, nextRoom: Int,
                booking: VisitorHotelBooking?, location: VisitorHotelLocation,
                forcedCheckout: Bool, remoteGuests: [VisitorHotelRemoteGuest] = []) {
        self.position = position
        self.entranceRoad = entranceRoad
        self.nextRoom = nextRoom
        self.booking = booking
        self.location = location
        self.forcedCheckout = forcedCheckout
        self.remoteGuests = remoteGuests
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        position = try container.decode(GridPoint.self, forKey: .position)
        entranceRoad = try container.decode(GridPoint.self, forKey: .entranceRoad)
        nextRoom = try container.decode(Int.self, forKey: .nextRoom)
        booking = try container.decodeIfPresent(VisitorHotelBooking.self, forKey: .booking)
        location = try container.decode(VisitorHotelLocation.self, forKey: .location)
        forcedCheckout = try container.decode(Bool.self, forKey: .forcedCheckout)
        remoteGuests = (try container.decodeIfPresent([VisitorHotelRemoteGuest].self, forKey: .remoteGuests) ?? [])
            .sorted { $0.playerID < $1.playerID }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(position, forKey: .position)
        try container.encode(entranceRoad, forKey: .entranceRoad)
        try container.encode(nextRoom, forKey: .nextRoom)
        try container.encodeIfPresent(booking, forKey: .booking)
        try container.encode(location, forKey: .location)
        try container.encode(forcedCheckout, forKey: .forcedCheckout)
        try container.encode(remoteGuests.sorted { $0.playerID < $1.playerID }, forKey: .remoteGuests)
    }
}

public enum VisitorHotelError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, hotelUnavailable, actionAlreadyActive
    case invalidLocation, roomUnavailable, sleepUnavailable, dayOverflow, requestConflict
}

struct RemoteHotelBookingReceipt: Codable, Equatable, Sendable {
    let requestID: UUID
    let playerID: String
    let booking: VisitorHotelBooking?
}

public struct VisitorRemoteHotelClaim: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let destinationID: String
    public let booking: VisitorHotelBooking?
}

extension GameEngine {
    public var visitorHotel: VisitorHotelState? { world.hotel }
    public var visitorRemoteHotelClaim: VisitorRemoteHotelClaim? { world.visitorRemoteHotelClaim }

    func migrateVisitorHotel() -> String? {
        guard world.failure == nil else { return nil }
        if let hotel = world.hotel {
            let remoteIDs = hotel.remoteGuests.map(\.playerID)
            let bookedRooms = hotel.remoteGuests.compactMap { $0.booking?.room } +
                (hotel.booking.map { [$0.room] } ?? [])
            let receipts = world.remoteHotelBookingReceipts ?? []
            guard world.visitorRemoteHotelClaim.map({
                      !$0.destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                          $0.destinationID.count <= 128 &&
                          ($0.booking.map { $0.room >= 1 && $0.price == Balance.hotelStayPrice &&
                              $0.checkoutMinute == Balance.hotelCheckoutMinute } ?? true)
                  }) ?? true,
                  Set(receipts.map(\.requestID)).count == receipts.count,
                  receipts.allSatisfy({
                      !$0.playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                          $0.playerID.count <= 128 &&
                          ($0.booking.map { $0.room >= 1 && $0.price == Balance.hotelStayPrice &&
                              $0.checkoutMinute == Balance.hotelCheckoutMinute } ?? true)
                  }),
                  world.visitorRemoteHotelClaim == nil || hotel.booking == nil,
                  hotel.nextRoom >= 1,
                  world.roads.contains(hotel.entranceRoad),
                  !world.roads.contains(hotel.position),
                  abs(Double(hotel.position.x) - Double(hotel.entranceRoad.x)) +
                    abs(Double(hotel.position.y) - Double(hotel.entranceRoad.y)) == 1,
                  Set(remoteIDs).count == remoteIDs.count,
                  hotel.remoteGuests.allSatisfy({
                      !$0.playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                          !$0.playerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                          $0.booking.map { $0.room >= 1 && $0.price == Balance.hotelStayPrice &&
                                  $0.checkoutMinute == Balance.hotelCheckoutMinute } ?? true &&
                              $0.hasValidRoom
                  }),
                  hotel.booking.map({ $0.room >= 1 && $0.price == Balance.hotelStayPrice &&
                      $0.checkoutMinute == Balance.hotelCheckoutMinute }) ?? true,
                  Set(bookedRooms).count == bookedRooms.count else {
                return "Hotel save state is invalid."
            }
            expireVisitorHotelBooking()
            return nil
        }
        guard (world.remoteHotelBookingReceipts ?? []).isEmpty,
              world.visitorRemoteHotelClaim == nil else {
            return "Hotel save state is invalid."
        }
        var occupied = busOccupiedCells()
        occupied.formUnion(world.fairSiteClearance)
        if let bus = world.busService { occupied.formUnion(bus.stationFootprint) }
        let roads = Set(world.roads)
        let directions = [(0, -1), (-1, 0), (1, 0), (0, 1)]
        for point in world.newBuildingPositions() where !occupied.contains(point) {
            for (dx, dy) in directions {
                let (x, ox) = point.x.addingReportingOverflow(dx)
                let (y, oy) = point.y.addingReportingOverflow(dy)
                let road = GridPoint(x: x, y: y)
                guard !ox, !oy, roads.contains(road) else { continue }
                world.hotel = VisitorHotelState(position: point, entranceRoad: road, nextRoom: 1,
                                                booking: nil, location: .outside, forcedCheckout: false)
                return nil
            }
        }
        if let site = busRoadExtension(roads: roads, occupied: occupied) {
            world = site.world
            world.hotel = VisitorHotelState(position: site.station, entranceRoad: site.road, nextRoom: 1,
                                            booking: nil, location: .outside, forcedCheckout: false)
            return nil
        }
        return "Hotel migration could not find a safe road-connected site."
    }

    func expireVisitorHotelBooking() {
        guard var hotel = world.hotel else { return }
        var changed = false
        if let booking = hotel.booking, booking.isExpired(day: world.day, minute: world.minute) {
            if hotel.location == .room(booking.room) {
                hotel.location = .hall
                hotel.forcedCheckout = true
            }
            hotel.booking = nil
            changed = true
        }
        for index in hotel.remoteGuests.indices {
            guard let booking = hotel.remoteGuests[index].booking,
                  booking.isExpired(day: world.day, minute: world.minute) else { continue }
            if hotel.remoteGuests[index].location == .room(booking.room) {
                hotel.remoteGuests[index].location = .hall
                hotel.remoteGuests[index].forcedCheckout = true
            }
            hotel.remoteGuests[index].booking = nil
            changed = true
        }
        if changed {
            hotel.remoteGuests.sort { $0.playerID < $1.playerID }
            world.hotel = hotel
        }
    }

    @discardableResult
    public func bookVisitorHotel(connectedPlayerCount: Int = 1) -> Result<VisitorHotelBooking, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        expireVisitorHotelBooking()
        guard var hotel = world.hotel else { return .failure(.hotelUnavailable) }
        guard hotel.location == .lounge else { return .failure(.invalidLocation) }
        if let booking = hotel.booking { return .success(booking) }
        guard world.visitorRemoteHotelClaim == nil else { return .failure(.hotelUnavailable) }
        guard let room = allocateHotelRoom(in: &hotel, connectedPlayerCount: connectedPlayerCount) else {
            return .failure(.roomUnavailable)
        }
        guard let booking = makeHotelBooking(room: room) else { return .failure(.dayOverflow) }
        hotel.booking = booking
        hotel.forcedCheckout = false
        world.hotel = hotel
        return .success(booking)
    }

    // world.visitorAction belongs to the village owner, not this remote guest.
    @discardableResult
    public func bookRemoteVisitorHotel(playerID: String, playerName: String,
                                       connectedPlayerCount: Int) -> Result<VisitorHotelBooking, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !playerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.invalidLocation)
        }
        expireVisitorHotelBooking()
        guard var hotel = world.hotel else { return .failure(.hotelUnavailable) }
        guard let guestIndex = hotel.remoteGuests.firstIndex(where: { $0.playerID == playerID }),
              hotel.remoteGuests[guestIndex].location == .lounge else {
            return .failure(.invalidLocation)
        }
        if let booking = hotel.remoteGuests[guestIndex].booking { return .success(booking) }
        guard let room = allocateHotelRoom(in: &hotel, connectedPlayerCount: connectedPlayerCount) else {
            return .failure(.roomUnavailable)
        }
        guard let booking = makeHotelBooking(room: room) else { return .failure(.dayOverflow) }
        hotel.remoteGuests[guestIndex].playerName = playerName
        hotel.remoteGuests[guestIndex].booking = booking
        hotel.remoteGuests[guestIndex].forcedCheckout = false
        world.hotel = hotel
        return .success(booking)
    }

    @discardableResult
    public func bookRemoteVisitorHotel(requestID: UUID, playerID: String, playerName: String,
                                       connectedPlayerCount: Int) -> Result<VisitorHotelBooking, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, playerID.count <= 128,
              !playerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.invalidLocation)
        }
        expireVisitorHotelBooking()
        if let receipt = (world.remoteHotelBookingReceipts ?? []).first(where: { $0.requestID == requestID }) {
            guard receipt.playerID == playerID else { return .failure(.requestConflict) }
            guard let booking = receipt.booking,
                  world.hotel?.remoteGuests.first(where: { $0.playerID == playerID })?.booking == booking else {
                return .failure(.hotelUnavailable)
            }
            return .success(booking)
        }
        let result = bookRemoteVisitorHotel(playerID: playerID, playerName: playerName,
                                            connectedPlayerCount: connectedPlayerCount)
        let booking: VisitorHotelBooking?
        switch result {
        case .success(let value): booking = value
        case .failure: booking = nil
        }
        world.remoteHotelBookingReceipts = (world.remoteHotelBookingReceipts ?? []) +
            [RemoteHotelBookingReceipt(requestID: requestID, playerID: playerID, booking: booking)]
        return result
    }

    public func reserveRemoteVisitorHotelBooking(requestID: UUID, destinationID: String)
        -> Result<VisitorRemoteHotelClaim, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard !destinationID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              destinationID.count <= 128 else {
            return .failure(.hotelUnavailable)
        }
        expireVisitorHotelBooking()
        guard let hotel = world.hotel, hotel.booking == nil else { return .failure(.hotelUnavailable) }
        if let claim = world.visitorRemoteHotelClaim {
            guard claim.destinationID == destinationID else { return .failure(.hotelUnavailable) }
            return .success(claim)
        }
        let claim = VisitorRemoteHotelClaim(requestID: requestID, destinationID: destinationID, booking: nil)
        world.visitorRemoteHotelClaim = claim
        return .success(claim)
    }

    public func reconcileRemoteVisitorHotelBooking(requestID: UUID, playerID: String)
        -> Result<VisitorHotelBooking?, VisitorHotelError> {
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard !playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, playerID.count <= 128,
              world.hotel != nil else { return .failure(.hotelUnavailable) }
        if world.gameOver {
            if let receipt = (world.remoteHotelBookingReceipts ?? []).first(where: {
                $0.requestID == requestID
            }) {
                guard receipt.playerID == playerID else { return .failure(.requestConflict) }
            } else {
                let booking = world.hotel?.remoteGuests.first(where: { $0.playerID == playerID })?.booking
                world.remoteHotelBookingReceipts = (world.remoteHotelBookingReceipts ?? []) +
                    [RemoteHotelBookingReceipt(requestID: requestID, playerID: playerID, booking: booking)]
            }
            return .success(world.hotel?.remoteGuests.first(where: { $0.playerID == playerID })?.booking)
        }
        expireVisitorHotelBooking()
        if let receipt = (world.remoteHotelBookingReceipts ?? []).first(where: { $0.requestID == requestID }) {
            guard receipt.playerID == playerID else { return .failure(.requestConflict) }
        } else {
            let booking = world.hotel?.remoteGuests.first(where: { $0.playerID == playerID })?.booking
            world.remoteHotelBookingReceipts = (world.remoteHotelBookingReceipts ?? []) +
                [RemoteHotelBookingReceipt(requestID: requestID, playerID: playerID, booking: booking)]
        }
        return .success(world.hotel?.remoteGuests.first(where: { $0.playerID == playerID })?.booking)
    }

    public func settleRemoteVisitorHotelClaim(requestID: UUID, destinationID: String,
                                               booking: VisitorHotelBooking?)
        -> Result<Void, VisitorHotelError> {
        guard let claim = world.visitorRemoteHotelClaim, claim.requestID == requestID,
              claim.destinationID == destinationID else { return .failure(.requestConflict) }
        if let booking {
            guard booking.room >= 1, booking.price == Balance.hotelStayPrice,
                  booking.checkoutMinute == Balance.hotelCheckoutMinute else {
                return .failure(.requestConflict)
            }
            world.visitorRemoteHotelClaim = VisitorRemoteHotelClaim(
                requestID: requestID, destinationID: destinationID, booking: booking)
        } else {
            world.visitorRemoteHotelClaim = nil
        }
        return .success(())
    }

    @discardableResult
    public func moveRemoteVisitorInHotel(playerID: String, playerName: String,
                                         to location: VisitorHotelLocation) -> Result<Void, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        expireVisitorHotelBooking()
        guard var hotel = world.hotel else { return .failure(.hotelUnavailable) }
        guard !playerID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !playerName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.invalidLocation)
        }
        let guestIndex: Int
        if let existing = hotel.remoteGuests.firstIndex(where: { $0.playerID == playerID }) {
            guestIndex = existing
        } else if location == .lounge {
            hotel.remoteGuests.append(VisitorHotelRemoteGuest(playerID: playerID,
                playerName: playerName, booking: nil, location: .outside,
                forcedCheckout: false))
            guestIndex = hotel.remoteGuests.count - 1
        } else {
            return .failure(.invalidLocation)
        }
        var guest = hotel.remoteGuests[guestIndex]
        if case .room(let room) = location {
            guard guest.booking?.room == room else { return .failure(.roomUnavailable) }
        }
        if guest.location == location { return .success(()) }
        let validTransition: Bool
        switch (guest.location, location) {
        case (.outside, .lounge), (.lounge, .outside), (.lounge, .hall), (.hall, .lounge),
             (.hall, .room), (.room, .hall):
            validTransition = true
        default:
            validTransition = false
        }
        guard validTransition else { return .failure(.invalidLocation) }
        guest.playerName = playerName
        guest.location = location
        guest.forcedCheckout = false
        hotel.remoteGuests[guestIndex] = guest
        hotel.remoteGuests.sort { $0.playerID < $1.playerID }
        world.hotel = hotel
        return .success(())
    }

    @discardableResult
    public func returnDisconnectedHotelGuests(playerIDs: [String]) -> Bool {
        guard var hotel = world.hotel, !playerIDs.isEmpty else { return false }
        let disconnected = Set(playerIDs)
        var changed = false
        for index in hotel.remoteGuests.indices where disconnected.contains(hotel.remoteGuests[index].playerID) {
            if hotel.remoteGuests[index].location != .outside || hotel.remoteGuests[index].forcedCheckout {
                hotel.remoteGuests[index].location = .outside
                hotel.remoteGuests[index].forcedCheckout = false
                changed = true
            }
        }
        if changed { world.hotel = hotel }
        return changed
    }

    @discardableResult
    public func remoteVisitorHotelSleepDuration(playerID: String) -> Result<Int, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        expireVisitorHotelBooking()
        guard let hotel = world.hotel else { return .failure(.hotelUnavailable) }
        guard let guest = hotel.remoteGuests.first(where: { $0.playerID == playerID }),
              let booking = guest.booking, guest.location == .room(booking.room),
              let remaining = sleepDuration(for: booking) else {
            return .failure(.sleepUnavailable)
        }
        return .success(remaining)
    }

    @discardableResult
    public func moveVisitorInHotel(to location: VisitorHotelLocation) -> Result<Void, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard var hotel = world.hotel else { return .failure(.hotelUnavailable) }
        if case .room(let room) = location {
            guard hotel.booking?.room == room else { return .failure(.roomUnavailable) }
        }
        switch (hotel.location, location) {
        case (.outside, .lounge), (.lounge, .outside), (.lounge, .hall), (.hall, .lounge),
             (.hall, .room), (.room, .hall):
            hotel.location = location
            hotel.forcedCheckout = false
            world.hotel = hotel
            return .success(())
        default:
            return .failure(.invalidLocation)
        }
    }

    @discardableResult
    public func visitorHotelSleepDuration() -> Result<Int, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard let hotel = world.hotel else { return .failure(.hotelUnavailable) }
        guard let booking = hotel.booking, world.day <= booking.checkoutDay else {
            return .failure(.sleepUnavailable)
        }
        guard hotel.location == .room(booking.room) else { return .failure(.sleepUnavailable) }
        guard let remaining = sleepDuration(for: booking) else { return .failure(.sleepUnavailable) }
        return .success(remaining)
    }

    @discardableResult
    public func sleepInVisitorHotel() -> Result<Void, VisitorHotelError> {
        let remaining: Int
        switch visitorHotelSleepDuration() {
        case .failure(let error):
            return .failure(error)
        case .success(let duration):
            remaining = duration
        }
        advance(minutes: remaining)
        if world.gameOver { return .failure(.gameOver) }
        if world.failure != nil { return .failure(.simulationFailed) }
        return .success(())
    }

    private func makeHotelBooking(room: Int) -> VisitorHotelBooking? {
        let (checkoutDay, overflow) = world.day.addingReportingOverflow(1)
        guard !overflow else { return nil }
        return VisitorHotelBooking(room: room, checkoutDay: checkoutDay,
                                   checkoutMinute: Balance.hotelCheckoutMinute,
                                   price: Balance.hotelStayPrice)
    }

    private func sleepDuration(for booking: VisitorHotelBooking) -> Int? {
        guard !booking.isExpired(day: world.day, minute: world.minute) else { return nil }
        let remaining = world.day == booking.checkoutDay
            ? Balance.hotelWakeMinute - world.minute
            : Balance.minutesPerDay - world.minute + Balance.hotelWakeMinute
        return remaining > 0 ? remaining : nil
    }

    private func allocateHotelRoom(in hotel: inout VisitorHotelState,
                                   connectedPlayerCount: Int) -> Int? {
        guard connectedPlayerCount > 0 else { return nil }
        let floorCount = hotel.floorCount(connectedPlayerCount: connectedPlayerCount)
        let (roomCapacity, overflow) = floorCount.multipliedReportingOverflow(by: Balance.hotelRoomsPerFloor)
        guard !overflow, roomCapacity > 0 else { return nil }
        let occupied = Set(
            (hotel.booking.map { [$0.room] } ?? []) +
                hotel.remoteGuests.compactMap { $0.booking?.room }
        )
        var room = (hotel.nextRoom - 1) % roomCapacity + 1
        for _ in 0..<roomCapacity {
            if !occupied.contains(room) {
                hotel.nextRoom = room == roomCapacity ? 1 : room + 1
                return room
            }
            room = room == roomCapacity ? 1 : room + 1
        }
        return nil
    }
}

private extension VisitorHotelBooking {
    func isExpired(day: Int, minute: Int) -> Bool {
        day > checkoutDay || (day == checkoutDay && minute >= checkoutMinute)
    }
}
