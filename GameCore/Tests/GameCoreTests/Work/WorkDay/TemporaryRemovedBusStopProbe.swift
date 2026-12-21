import Testing
@testable import GameCore

@Suite struct TemporaryRemovedBusStopProbe {
    @Test(arguments: [UInt64(1), 12, 42, 1337])
    func hundredDaySoak(seed: UInt64) {
        let engine = GameEngine(seed: seed)
        for _ in 0..<100 {
            engine.advance(minutes: Balance.minutesPerDay)
            if engine.world.gameOver || engine.world.failure != nil { break }
        }
        print("BUS-SOAK seed=\(seed) day=\(engine.world.day) alive=\(engine.world.people.filter { !$0.isDead }.count) gameOver=\(engine.world.gameOver) failure=\(engine.world.failure ?? "none")")
        #expect(engine.world.failure == nil)
    }

    @Test func stationCanBeOriginAndDestination() throws {
        let engine = GameEngine(seed: 42)
        let service = try #require(engine.world.busService)
        let stop = try #require(service.stops.first)
        let preview = try engine.visitorBusPreview(originStopID: 0).get()
        #expect(preview.arrivalMinutes == 0)
        _ = try engine.beginVisitorBusWait(originStopID: 0, destinationStopID: stop.buildingID,
                                           originX: 0, originZ: 0).get()
        guard case .bus(let atStation) = engine.world.visitorAction else {
            Issue.record("No bus action")
            return
        }
        #expect(atStation.phase == .riding)
        engine.world.visitorAction = nil
        _ = try engine.beginVisitorBusWait(originStopID: stop.buildingID, destinationStopID: 0,
                                           originX: 0, originZ: 0).get()
        engine.reconcileVisitorBusDestination()
        guard case .bus(let waiting) = engine.world.visitorAction else {
            Issue.record("No bus action")
            return
        }
        #expect(waiting.phase == .waiting)
        engine.visitorBusArrived(at: stop, laterStops: [])
        engine.visitorBusArrived(at: stop, laterStops: [])
        guard case .bus(let riding) = engine.world.visitorAction else {
            Issue.record("No bus action")
            return
        }
        #expect(riding.phase == .riding)
        let station = World.BusService.Stop(buildingID: 0, road: service.stationRoad,
            offsetX: service.station.x - service.stationRoad.x,
            offsetY: service.station.y - service.stationRoad.y)
        engine.visitorBusArrived(at: station, laterStops: [])
        guard case .bus(let arrived) = engine.world.visitorAction else {
            Issue.record("No bus action")
            return
        }
        #expect(arrived.phase == .arrived)
        #expect(arrived.arrivalStopID == 0)
    }

    @Test func removedApproachStopDoesNotBoardCurrentRound() {
        let engine = GameEngine(seed: 42)
        let destination = engine.world.houses[0].position
        for dx in -1...1 {
            for dy in -1...1 where dx != 0 || dy != 0 {
                engine.world.buildings.append(.init(
                    id: engine.world.nextID, name: "Block", type: .school,
                    position: GridPoint(x: destination.x + dx, y: destination.y + dy)))
                engine.world.nextID += 1
            }
        }
        let position = GridPoint(x: destination.x + 5, y: destination.y + 5)
        let removedID = engine.world.nextID
        let destinationID = engine.world.houses[0].id
        engine.world.people[0].position = position
        engine.world.people[0].journey = .init(purpose: .workplace, points: [position])
        engine.world.people[0].residentBusTrip = .init(
            originStopID: removedID, destinationStopID: destinationID,
            destination: destination, phase: .approaching,
            boardingDay: engine.world.day, boardingMinute: Double(engine.world.minute + 10))
        let stop = World.BusService.Stop(buildingID: removedID, road: position, offsetX: 0, offsetY: 1)
        engine.residentBusStopWindows = [.init(stop: stop, start: 0, end: 1, laterStops: [destinationID])]
        #expect(engine.route(position, destination) == nil)
        _ = engine.advanceResidentBusTravel(0)
        #expect(engine.world.people[0].residentBusTrip?.phase == .waiting)
        #expect(engine.world.people[0].position == position)
        #expect(engine.world.failure == nil)
    }
}
