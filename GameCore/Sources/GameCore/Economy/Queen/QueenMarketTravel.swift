import Foundation

extension GameEngine {
    /// D-535: a lever requests opening only while the bridge is closed.
    @discardableResult
    public func openCastleBridge() -> Bool {
        guard !world.gameOver, world.failure == nil, world.castleBridge.state == .closed else { return false }
        triggerCastleBridge()
        return true
    }

    func advanceJester() {
        guard world.minute >= Balance.queenBreakfastMinute, world.minute < Balance.queenBedtimeMinute else { return }
        let elapsed = world.minute - Balance.queenBreakfastMinute
        let cycleLength = Balance.jesterPerformanceMinutes + Balance.jesterRestMinutes
        let cycle = elapsed / cycleLength
        let phase = elapsed % cycleLength
        let trip = world.queenMarketTrip
        let away = trip?.day == world.day &&
            (trip?.phase == .outbound || trip?.phase == .waiting || trip?.phase == .returning) ||
            (world.queenVisitTrip?.day == world.day &&
             [.outbound, .visiting, .returning].contains(world.queenVisitTrip?.phase))
        let queenRoom = world.queenCourt?.room ?? .throneRoom
        if world.jesterState?.day != world.day || world.jesterState?.cycle != cycle {
            var rng = SplitMix64.derived(seed: world.seed, world.day, cycle)
            let animations = [JesterAnimation.handstand, .juggling, .playingWithFood]
            let otherRooms: [CastleRoom] = Array(repeating: .kitchen, count: 3)
                + Array(repeating: .staffQuarters, count: 7) + Array(repeating: .dungeon, count: 2)
            let animation = animations[Int.random(in: animations.indices, using: &rng)]
            let room = away ? otherRooms[Int.random(in: otherRooms.indices, using: &rng)] : queenRoom
            world.jesterState = .init(day: world.day, cycle: cycle, room: room, animation: animation,
                                      attended: phase == 0 && !away, goodMood: false)
        }
        guard var jester = world.jesterState else { return }
        if phase < Balance.jesterPerformanceMinutes {
            if away { jester.attended = false }
            else { jester.room = queenRoom }
        } else if phase == Balance.jesterPerformanceMinutes && jester.attended {
            jester.goodMood = true
        }
        world.jesterState = jester
    }

    func triggerCastleBridge() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let previousState = world.castleBridge.state
        defer {
            if world.castleBridge.state != previousState { outdoorWalkPlacementMap = nil }
        }
        switch world.castleBridge.state {
        case .closed, .closing:
            world.castleBridge.state = .opening
            world.castleBridge.changedAt = now
            world.castleBridge.openUntil = nil
        case .opening: break
        case .open:
            world.castleBridge.openUntil = now + Balance.bridgeOpenMinutes
        }
    }

    func advanceCastleBridge() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let previousState = world.castleBridge.state
        defer {
            if world.castleBridge.state != previousState { outdoorWalkPlacementMap = nil }
        }
        switch world.castleBridge.state {
        case .opening where now - world.castleBridge.changedAt >= Balance.bridgeTransitionMinutes:
            world.castleBridge.state = .open
            world.castleBridge.changedAt = now
            world.castleBridge.openUntil = now + Balance.bridgeOpenMinutes
        case .open where now >= (world.castleBridge.openUntil ?? now):
            world.castleBridge.state = .closing
            world.castleBridge.changedAt = now
            world.castleBridge.openUntil = nil
        case .closing where now - world.castleBridge.changedAt >= Balance.bridgeTransitionMinutes:
            world.castleBridge.state = .closed
            world.castleBridge.changedAt = now
        default: break
        }
    }

    func advanceQueenCourt() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let trip = world.queenMarketTrip
        let away = trip?.day == world.day &&
            (trip?.phase == .outbound || trip?.phase == .waiting || trip?.phase == .returning) ||
            (world.queenVisitTrip?.day == world.day &&
             [.outbound, .visiting, .returning].contains(world.queenVisitTrip?.phase))
        var court = world.queenCourt ?? World.QueenCourt(
            room: .throneRoom, nextChange: nil, wasAway: false,
            rng: SplitMix64.derived(seed: world.seed, 0x4351))
        if away {
            court.wasAway = true
            court.nextChange = nil
        } else if world.minute < Balance.queenBreakfastMinute || world.minute >= Balance.queenBedtimeMinute {
            court.room = .bedroom
            court.nextChange = nil
            court.wasAway = false
        } else if world.minute < Balance.queenEarliestDepartureMinute ||
                    (world.minute >= Balance.dinnerMinute && world.minute < Balance.queenDinnerEndMinute) {
            court.room = .diningHall
            court.nextChange = nil
            court.wasAway = false
        } else if court.nextChange == nil || court.wasAway {
            court.nextChange = now + Int.random(in: Balance.queenRoomMinimumMinutes...Balance.queenRoomMaximumMinutes,
                                                using: &court.rng)
            court.wasAway = false
        } else if let next = court.nextChange, now >= next {
            let rooms = CastleRoom.allCases.filter { $0 != court.room }
            court.room = rooms[Int.random(in: rooms.indices, using: &court.rng)]
            court.nextChange = now + Int.random(in: Balance.queenRoomMinimumMinutes...Balance.queenRoomMaximumMinutes,
                                                using: &court.rng)
        }
        world.queenCourt = court
    }

    private func queenMarketDay(_ id: ID?) -> World.MarketDay? {
        (world.marketDays ?? []).first { $0.buildingID == id }
    }

    private func queenFirstMarketFeasible(_ day: World.MarketDay, from position: GridPoint) -> Bool {
        guard !day.queenShoppingDone, day.offers.contains(where: { $0.remaining > 0 }),
              let market = world.buildings.first(where: { $0.id == day.buildingID }),
              let outward = route(position, market.position),
              let back = route(market.position, world.main.position) else { return false }
        if world.queenMarketTrip?.usesCarriage == true {
            guard carriageJourney(from: position, to: market.position, formerTravelMinutes: outward.minutes,
                                  purpose: .shopping) != nil,
                  carriageJourney(from: market.position, to: world.main.position,
                                  formerTravelMinutes: back.minutes, purpose: .shopping) != nil else { return false }
        }
        let travel = Int(ceil(outward.minutes))
        let departure = day.closeMinute - Balance.queenArrivalBeforeClose - travel
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let bridgeWait: Int
        switch world.castleBridge.state {
        case .open: bridgeWait = 0
        case .opening:
            bridgeWait = max(0, Balance.bridgeTransitionMinutes - (now - world.castleBridge.changedAt))
        case .closed, .closing: bridgeWait = Balance.bridgeTransitionMinutes
        }
        return departure >= world.minute + bridgeWait &&
            queenCanReachFirstMarket(close: day.closeMinute, outwardMinutes: travel,
                                     returnMinutes: Int(ceil(back.minutes)))
    }

    // A sell-out may move closing later, making an initially impossible first trip possible.
    func reconsiderFirstQueenMarket() {
        guard var trip = world.queenMarketTrip, trip.day == world.day, trip.phase == .done,
              trip.visited.isEmpty, trip.position == world.main.position,
              world.fairResidentMovementBoundary?.holdsQueenTrips != true else { return }
        let candidates = (world.marketDays ?? []).filter {
            queenFirstMarketFeasible($0, from: trip.position)
        }.sorted { $0.buildingID < $1.buildingID }
        guard let day = candidates.count == 1 ? candidates.first : candidates.randomElement(using: &world.rng) else { return }
        trip.phase = .planned
        trip.marketID = day.buildingID
        trip.plannedClose = nil
        trip.departureMinute = nil
        trip.bridgeRequested = false
        world.queenMarketTrip = trip
    }

    private func deliverQueenPurchases(legacyDueOnly: Bool = false) {
        guard var days = world.marketDays else { return }
        for i in days.indices {
            if legacyDueOnly {
                guard days[i].queenShoppingDone, let arrival = days[i].queenReturn,
                      arrival <= world.minute else { continue }
            }
            let foodAmount = days[i].queenFood
            let foods = (days[i].queenFoodInventory ?? .distributed(foodAmount))
                .reconciled(to: foodAmount)
            guard let foods, addFood(foods) else {
                world.simulationError = "Cannot deliver market food to the main building."
                return
            }
            days[i].queenFood = 0
            days[i].queenFoodInventory = FoodInventory()
            world.queenWood += days[i].queenWood; days[i].queenWood = 0
            world.queenIron += days[i].queenIron; days[i].queenIron = 0
            world.queenStone += days[i].queenStone; days[i].queenStone = 0
            world.queenTools.append(contentsOf: days[i].queenTools); days[i].queenTools = []
            world.queenBricks += days[i].queenBricks; days[i].queenBricks = 0
            for item in days[i].queenProducts ?? [] {
                if item.product == .nails { world.queenNails += item.quantity }
                else {
                    world.queenGoods += item.quantity
                    adjustProducts(&world.queenIdentifiedGoods, product: item.product, amount: item.quantity, subtype: item.subtype)
                }
            }
            days[i].queenProducts = []
            world.queenFences += (days[i].queenFarmItems ?? []).filter { $0 == .fence }.count
            world.queenGrindingStones += (days[i].queenFarmItems ?? []).filter { $0 == .grindingStone }.count
            days[i].queenFarmItems = []
            days[i].queenReturn = nil
        }
        world.marketDays = days
    }

    private func queenReturnHome(_ trip: inout World.QueenMarketTrip) {
        if trip.position == world.main.position {
            trip.phase = .done
            trip.journey = nil
            trip.marketID = nil
            deliverQueenPurchases()
        } else if trip.usesCarriage == true,
                  let oldRoute = route(world.buildings.first(where: { $0.id == trip.marketID })?.position ?? trip.position,
                                       world.main.position),
                  let journey = carriageJourney(from: trip.position, to: world.main.position,
                                                formerTravelMinutes: oldRoute.minutes, purpose: .shopping) {
            trip.marketID = nil
            trip.journey = journey
            trip.phase = .returning
            trip.bridgeRequested = false
        } else if trip.usesCarriage != true,
                  let path = route(trip.position, world.main.position) {
            trip.marketID = nil
            trip.journey = World.Journey(purpose: .shopping, points: path.points)
            trip.phase = .returning
            trip.bridgeRequested = false
        } else {
            world.simulationError = "Queen cannot find a route home."
        }
        if world.failure == nil { world.finishQueenMarketMoodDay() }
    }

    private func queenNextMarket(_ trip: inout World.QueenMarketTrip) {
        let currentMarketPosition = world.buildings.first(where: { $0.id == trip.marketID })?.position ?? trip.position
        let candidates = (world.marketDays ?? []).compactMap { day -> (World.MarketDay, GridRoute.Route, World.Journey)? in
            guard !trip.visited.contains(day.buildingID), !day.queenShoppingDone,
                  day.offers.contains(where: { $0.remaining > 0 }),
                  let market = world.buildings.first(where: { $0.id == day.buildingID }),
                  let outward = route(currentMarketPosition, market.position),
                  let back = route(market.position, world.main.position) else { return nil }
            let journey: World.Journey
            if trip.usesCarriage == true {
                guard let carriageOutward = carriageJourney(
                    from: trip.position, to: market.position,
                    formerTravelMinutes: outward.minutes, purpose: .shopping
                ), carriageJourney(from: market.position, to: world.main.position,
                                   formerTravelMinutes: back.minutes, purpose: .shopping) != nil else { return nil }
                journey = carriageOutward
            } else {
                journey = World.Journey(purpose: .shopping, points: outward.points)
            }
            let arrival = world.minute + Int(ceil(outward.minutes))
            let shopping = max(arrival, day.closeMinute - Balance.queenShoppingBeforeClose)
            guard arrival < day.closeMinute,
                  shopping + Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes <= Balance.dinnerMinute else { return nil }
            return (day, outward, journey)
        }.sorted {
            $0.1.minutes == $1.1.minutes ? $0.0.buildingID < $1.0.buildingID : $0.1.minutes < $1.1.minutes
        }
        guard let candidate = candidates.first else { queenReturnHome(&trip); return }
        trip.marketID = candidate.0.buildingID
        trip.journey = candidate.2
        trip.phase = .outbound
    }

    func advanceQueenMarketTravel() {
        reconsiderFirstQueenMarket()
        guard var trip = world.queenMarketTrip, trip.day == world.day else {
            // Legacy saves may already contain purchased goods in transit.
            deliverQueenPurchases(legacyDueOnly: true)
            return
        }
        if trip.phase == .planned {
            if let selected = queenMarketDay(trip.marketID), selected.closeMinute == trip.plannedClose,
               selected.offers.contains(where: { $0.remaining > 0 }), let departure = trip.departureMinute,
               world.minute < departure - Balance.bridgeTransitionMinutes {
                return
            }
            func feasible(_ day: World.MarketDay) -> Bool {
                queenFirstMarketFeasible(day, from: trip.position)
            }
            if queenMarketDay(trip.marketID).map({ !feasible($0) }) ?? true {
                let alternatives = (world.marketDays ?? []).filter { $0.buildingID != trip.marketID && feasible($0) }
                trip.marketID = (alternatives.count == 1 ? alternatives.first : alternatives.randomElement(using: &world.rng))?.buildingID
            }
            guard let day = queenMarketDay(trip.marketID),
                  let market = world.buildings.first(where: { $0.id == trip.marketID }),
                  let outward = route(trip.position, market.position),
                  feasible(day) else {
                trip.phase = .done
                world.queenMarketTrip = trip
                return
            }
            let departure = day.closeMinute - Balance.queenArrivalBeforeClose - Int(ceil(outward.minutes))
            if trip.departureMinute != departure {
                trip.bridgeRequested = false
            }
            trip.plannedClose = day.closeMinute
            trip.departureMinute = departure
            if world.minute >= departure - Balance.bridgeTransitionMinutes && !trip.bridgeRequested {
                triggerCastleBridge()
                trip.bridgeRequested = true
            }
            if world.minute >= departure && world.castleBridge.state == .open {
                if trip.usesCarriage == true {
                    guard let journey = carriageJourney(
                        from: trip.position, to: market.position,
                        formerTravelMinutes: outward.minutes, purpose: .shopping
                    ) else {
                        trip.phase = .done
                        world.queenMarketTrip = trip
                        return
                    }
                    trip.journey = journey
                } else {
                    trip.journey = World.Journey(purpose: .shopping, points: outward.points)
                }
                trip.phase = .outbound
                // Opt-in fair boundary: cancel the trip rather than start into it.
                if let boundary = world.fairResidentMovementBoundary, boundary.holdsQueenTrips {
                    if boundary.stopsQueenStart(points: queenMarketPotentialPoints(trip)) {
                        trip.phase = .done
                        trip.journey = nil
                        world.queenMarketTrip = trip
                        return
                    }
                }
            }
            world.queenMarketTrip = trip
            return
        }
        guard trip.phase == .outbound || trip.phase == .returning, var journey = trip.journey else { return }
        var time = 1.0
        while journey.next < journey.points.count && time > 0 {
            let b = journey.points[journey.next]
            if trip.phase == .returning && journey.remainingOnEdge == 0 {
                guard prepareQueenReturnBridge(next: b, usesCarriage: trip.usesCarriage == true,
                                               requested: &trip.bridgeRequested) else { break }
            }
            if journey.remainingOnEdge == 0 {
                journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
            }
            let elapsed = min(time, journey.remainingOnEdge)
            time -= elapsed
            journey.remainingOnEdge -= elapsed
            if journey.remainingOnEdge < 1e-10 {
                journey.remainingOnEdge = 0
                trip.position = b
                journey.next += 1
            }
        }
        if journey.next >= journey.points.count {
            trip.journey = nil
            if trip.phase == .returning {
                trip.phase = .done
                deliverQueenPurchases()
            } else {
                trip.phase = .waiting
                if let id = trip.marketID, !trip.visited.contains(id) { trip.visited.append(id) }
            }
        } else {
            trip.journey = journey
        }
        world.queenMarketTrip = trip
    }

    func finishQueenMarketMinute() {
        guard var trip = world.queenMarketTrip, trip.day == world.day, trip.phase == .waiting else { return }
        let currentMarketPosition = world.buildings.first(where: { $0.id == trip.marketID })?.position ?? trip.position
        guard let day = queenMarketDay(trip.marketID),
              let back = route(currentMarketPosition, world.main.position),
              trip.usesCarriage != true ||
                carriageJourney(from: trip.position, to: world.main.position,
                                formerTravelMinutes: back.minutes, purpose: .shopping) != nil else {
            queenReturnHome(&trip)
            world.queenMarketTrip = trip
            return
        }
        if day.queenShoppingDone || world.minute >= day.closeMinute ||
            world.minute + Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes >= Balance.dinnerMinute {
            queenNextMarket(&trip)
        }
        world.queenMarketTrip = trip
    }
}
