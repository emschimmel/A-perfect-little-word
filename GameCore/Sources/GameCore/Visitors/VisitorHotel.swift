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

public struct VisitorHotelState: Codable, Equatable, Sendable {
    public let position: GridPoint
    public let entranceRoad: GridPoint
    public var nextRoom: Int
    public var booking: VisitorHotelBooking?
    public var location: VisitorHotelLocation
    public var forcedCheckout: Bool
}

public enum VisitorHotelError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, hotelUnavailable, actionAlreadyActive
    case invalidLocation, roomUnavailable, sleepUnavailable, dayOverflow
}

extension GameEngine {
    public var visitorHotel: VisitorHotelState? { world.hotel }

    func migrateVisitorHotel() -> String? {
        guard world.failure == nil else { return nil }
        if let hotel = world.hotel {
            guard (1...3).contains(hotel.nextRoom),
                  world.roads.contains(hotel.entranceRoad),
                  !world.roads.contains(hotel.position),
                  abs(Double(hotel.position.x) - Double(hotel.entranceRoad.x)) +
                    abs(Double(hotel.position.y) - Double(hotel.entranceRoad.y)) == 1,
                  hotel.booking.map({ (1...3).contains($0.room) && $0.price == Balance.hotelStayPrice &&
                      $0.checkoutMinute == Balance.hotelCheckoutMinute }) ?? true else {
                return "Hotel save state is invalid."
            }
            expireVisitorHotelBooking()
            return nil
        }
        var occupied = busOccupiedCells()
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
        guard var hotel = world.hotel, let booking = hotel.booking,
              world.day > booking.checkoutDay ||
                (world.day == booking.checkoutDay && world.minute >= booking.checkoutMinute) else { return }
        if hotel.location == .room(booking.room) {
            hotel.location = .hall
            hotel.forcedCheckout = true
        }
        hotel.booking = nil
        world.hotel = hotel
    }

    @discardableResult
    public func bookVisitorHotel() -> Result<VisitorHotelBooking, VisitorHotelError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard world.visitorAction == nil else { return .failure(.actionAlreadyActive) }
        guard var hotel = world.hotel else { return .failure(.hotelUnavailable) }
        guard hotel.location == .lounge else { return .failure(.invalidLocation) }
        if let booking = hotel.booking { return .success(booking) }
        let (checkoutDay, overflow) = world.day.addingReportingOverflow(1)
        guard !overflow else { return .failure(.dayOverflow) }
        let booking = VisitorHotelBooking(room: hotel.nextRoom, checkoutDay: checkoutDay,
                                          checkoutMinute: Balance.hotelCheckoutMinute,
                                          price: Balance.hotelStayPrice)
        hotel.booking = booking
        hotel.nextRoom = hotel.nextRoom == 3 ? 1 : hotel.nextRoom + 1
        hotel.forcedCheckout = false
        world.hotel = hotel
        return .success(booking)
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
        let remaining: Int
        if world.day == booking.checkoutDay {
            remaining = Balance.hotelWakeMinute - world.minute
        } else {
            remaining = Balance.minutesPerDay - world.minute + Balance.hotelWakeMinute
        }
        guard remaining > 0 else { return .failure(.sleepUnavailable) }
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
}
