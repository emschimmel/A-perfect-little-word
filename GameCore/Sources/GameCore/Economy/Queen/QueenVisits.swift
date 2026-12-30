import Foundation

extension GameEngine {
    private func queenVisitOccupied(_ id: ID) -> Bool {
        if let house = world.houses.first(where: { $0.id == id }) {
            return world.people.contains { !$0.isDead && $0.homeID == house.id && $0.position == nil && $0.journey == nil }
        }
        guard let building = world.buildings.first(where: { $0.id == id }),
              building.type != .market else { return false }
        return world.people.contains {
            !$0.isDead && $0.job?.buildingID == id &&
                $0.position == building.position && $0.journey == nil
        }
    }

    private func queenMarketDeadline() -> Int {
        guard let trip = world.queenMarketTrip, trip.day == world.day, trip.phase == .planned else {
            return Balance.dinnerMinute
        }
        func departureDeadline(_ day: World.MarketDay) -> Int? {
            guard day.offers.contains(where: { $0.remaining > 0 }),
                  let market = world.buildings.first(where: { $0.id == day.buildingID }),
                  let outward = route(world.main.position, market.position),
                  let back = route(market.position, world.main.position),
                  world.queenMarketTrip?.usesCarriage != true ||
                    (carriageJourney(from: world.main.position, to: market.position,
                                     formerTravelMinutes: outward.minutes, purpose: .shopping) != nil &&
                     carriageJourney(from: market.position, to: world.main.position,
                                     formerTravelMinutes: back.minutes, purpose: .shopping) != nil),
                  queenCanReachFirstMarket(close: day.closeMinute,
                                           outwardMinutes: Int(ceil(outward.minutes)),
                                           returnMinutes: Int(ceil(back.minutes))) else { return nil }
            return day.closeMinute - Balance.queenArrivalBeforeClose -
                Int(ceil(outward.minutes)) - Balance.bridgeTransitionMinutes
        }
        let days = world.marketDays ?? []
        if let selected = days.first(where: { $0.buildingID == trip.marketID }),
           let deadline = departureDeadline(selected), deadline >= world.minute {
            return deadline
        }
        return days.compactMap(departureDeadline).filter { $0 >= world.minute }.min() ?? Balance.dinnerMinute
    }

    func advanceQueenVisit() {
        reconsiderFirstQueenMarket()
        if world.minute == 9 * 60, world.queenVisitTrip?.day != world.day {
            if let trip = world.queenMarketTrip, trip.day == world.day,
               [.outbound, .waiting, .returning].contains(trip.phase) {
                world.queenVisitTrip = .init(day: world.day, phase: .done, buildingID: nil,
                                             position: world.main.position, duration: 0)
                return
            }
            guard world.rng.nextUnit() < 0.5 else {
                world.queenVisitTrip = .init(day: world.day, phase: .done, buildingID: nil,
                                             position: world.main.position, duration: 0)
                return
            }
            let candidates: [(ID, GridPoint)] =
                world.houses.map { ($0.id, $0.position) } +
                world.buildings.filter { $0.type != .market }.map { ($0.id, $0.position) }
            let deadline = queenMarketDeadline()
            let duration = Int.random(in: 30...60, using: &world.rng)
            let eligible = candidates.compactMap { id, position -> (ID, GridPoint, World.Journey, World.Journey)? in
                guard queenVisitOccupied(id), let outward = route(world.main.position, position),
                      let back = route(position, world.main.position),
                      let carriageOutward = carriageJourney(from: world.main.position, to: position,
                                                            formerTravelMinutes: outward.minutes, purpose: .workplace),
                      let destinationRoadCell = carriageOutward.points.last,
                      let carriageBack = carriageJourney(from: destinationRoadCell, to: world.main.position,
                                                         formerTravelMinutes: back.minutes, purpose: .home),
                      world.minute + 2 * Balance.bridgeTransitionMinutes + Int(ceil(outward.minutes)) +
                        duration + Int(ceil(back.minutes)) <= deadline else { return nil }
                return (id, position, carriageOutward, carriageBack)
            }.sorted { $0.0 < $1.0 }
            guard let selected = eligible.randomElement(using: &world.rng) else {
                world.queenVisitTrip = .init(day: world.day, phase: .done, buildingID: nil,
                                             position: world.main.position, duration: 0)
                return
            }
            triggerCastleBridge()
            world.queenVisitTrip = .init(day: world.day, phase: .openingBridge, buildingID: selected.0,
                                         position: world.main.position, journey: selected.2,
                                         returnJourney: selected.3, duration: duration,
                                         bridgeRequested: true, usesCarriage: true)
        }
        guard var visit = world.queenVisitTrip, visit.day == world.day, visit.phase != .done else { return }
        let deadline = queenMarketDeadline()
        if visit.phase == .openingBridge {
            if visit.usesCarriage == true {
                guard visit.journey != nil, visit.returnJourney != nil else {
                    world.simulationError = "Queen carriage visit is missing its saved route."
                    return
                }
                if world.castleBridge.state == .open {
                    if let boundary = world.fairResidentMovementBoundary, boundary.holdsQueenTrips,
                       boundary.stopsQueenStart(points: queenVisitPotentialPoints(visit)) {
                        visit.phase = .done
                        visit.journey = nil
                        world.queenVisitTrip = visit
                        return
                    }
                    visit.phase = .outbound
                    visit.journey = currentPaceLeg(visit.journey)
                }
            } else {
                guard let id = visit.buildingID,
                  let target = world.houses.first(where: { $0.id == id })?.position ??
                    world.buildings.first(where: { $0.id == id })?.position,
                  let outward = route(visit.position, target), let back = route(target, world.main.position),
                  world.minute + Int(ceil(outward.minutes)) + visit.duration + Int(ceil(back.minutes)) +
                    Balance.bridgeTransitionMinutes <= deadline else {
                    visit.phase = .done
                    world.queenVisitTrip = visit
                    return
                }
                if world.castleBridge.state == .open {
                    if let boundary = world.fairResidentMovementBoundary, boundary.holdsQueenTrips,
                       boundary.stopsQueenStart(points: queenVisitPotentialPoints(visit)) {
                        visit.phase = .done
                        world.queenVisitTrip = visit
                        return
                    }
                    visit.phase = .outbound
                    visit.journey = .init(purpose: .workplace, points: outward.points)
                }
            }
        }
        if visit.usesCarriage == true {
            if visit.phase == .visiting {
                let backMinutes = currentPaceLeg(visit.returnJourney)?.stepMinutes?.reduce(0, +) ??
                    route(visit.position, world.main.position)?.minutes ?? .infinity
                if world.minute + Int(ceil(backMinutes)) + Balance.bridgeTransitionMinutes >= deadline ||
                    world.minute >= (visit.visitEnd ?? world.minute) {
                    visit.phase = .returning
                    visit.journey = currentPaceLeg(visit.returnJourney)
                    visit.bridgeRequested = false
                }
            }
        } else if visit.phase == .visiting || visit.phase == .outbound {
            guard let back = route(visit.position, world.main.position) else {
                world.simulationError = "Queen cannot find a route home from visit."
                return
            }
            if (visit.journey?.remainingOnEdge ?? 0) == 0 &&
                (world.minute + Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes >= deadline ||
                 (visit.phase == .visiting && world.minute >= (visit.visitEnd ?? world.minute))) {
                visit.phase = .returning
                visit.journey = .init(purpose: .home, points: back.points)
                visit.bridgeRequested = false
            }
        }
        if (visit.phase == .outbound || visit.phase == .returning), var journey = visit.journey {
            var time = 1.0
            while journey.next < journey.points.count && time > 0 {
                let b = journey.points[journey.next]
                if visit.usesCarriage != true && visit.phase == .outbound && journey.remainingOnEdge == 0,
                   let back = route(visit.position, world.main.position),
                   Double(world.minute) + (1 - time) + back.minutes + Double(Balance.bridgeTransitionMinutes) >= Double(deadline) {
                    visit.phase = .returning
                    journey = .init(purpose: .home, points: back.points)
                    visit.bridgeRequested = false
                    continue
                }
                if visit.phase == .returning && b == world.main.position && journey.remainingOnEdge == 0 {
                    if !visit.bridgeRequested { triggerCastleBridge(); visit.bridgeRequested = true }
                    guard world.castleBridge.state == .open else { break }
                }
                if journey.remainingOnEdge == 0 {
                    journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
                }
                let elapsed = min(time, journey.remainingOnEdge)
                time -= elapsed
                journey.remainingOnEdge -= elapsed
                if journey.remainingOnEdge < 1e-10 {
                    journey.remainingOnEdge = 0
                    visit.position = b
                    journey.next += 1
                }
            }
            if journey.next >= journey.points.count {
                visit.journey = nil
                if visit.phase == .returning {
                    visit.phase = .done
                } else if visit.usesCarriage == true, visit.returnJourney != nil,
                          visit.phase == .outbound, let id = visit.buildingID, queenVisitOccupied(id) {
                    visit.phase = .visiting
                    visit.visitEnd = world.minute + visit.duration
                } else if visit.usesCarriage == true, visit.returnJourney != nil {
                    visit.phase = .returning
                    visit.journey = currentPaceLeg(visit.returnJourney)
                    visit.bridgeRequested = false
                } else if let id = visit.buildingID, queenVisitOccupied(id) {
                    visit.phase = .visiting
                    visit.visitEnd = world.minute + visit.duration
                } else if let back = route(visit.position, world.main.position) {
                    visit.phase = .returning
                    visit.journey = .init(purpose: .home, points: back.points)
                    visit.bridgeRequested = false
                } else {
                    world.simulationError = "Queen cannot find a route home from empty visit."
                }
            } else {
                visit.journey = journey
            }
        }
        world.queenVisitTrip = visit
    }
}
