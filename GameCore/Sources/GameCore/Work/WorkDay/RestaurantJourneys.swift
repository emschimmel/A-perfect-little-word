import Foundation

extension GameEngine {
    /// Begin a planned carrier's physical journey and reserve the plan as one
    /// transaction. A failed route never leaves food marked as in transit.
    func startRestaurantWorkerJourney(_ i: Int, building: World.Building) {
        guard world.people.indices.contains(i), let start = world.people[i].position else { return }
        guard route(start, building.position) != nil ||
                residentBusPlan(from: start, to: building.position) != nil else {
            if case .failure(let error) = recoverRestaurantFoodForCarrier(world.people[i].id) {
                world.simulationError = "Cannot recover restaurant food after a failed route: \(error)."
                return
            }
            world.people[i].job?.finished = true
            return
        }
        let staged = GameEngine(projecting: world)
        let id = staged.world.people[i].id
        let plan = staged.world.allRestaurantBreakfastPlans.first { $0.restaurantID == building.id && $0.day == staged.world.day }
        let isCarrier = plan?.day == staged.world.day && plan?.restaurantID == building.id &&
            (plan?.contributions.contains { $0.carrierID == id } ?? false)
        if isCarrier {
            if !(staged.world.restaurantStocks ?? []).contains(where: { $0.restaurantID == building.id }) {
                guard case .success = staged.activateRestaurantBreakfastPlan(restaurantID: building.id) else { return }
            }
            guard case .success = staged.beginRestaurantFoodDelivery(restaurantID: building.id, carrierID: id)
            else { return }
        }
        staged.send(i, to: building.position, purpose: .workplace, target: building.id)
        guard staged.world.people[i].journey != nil || staged.world.people[i].residentBusTrip != nil else { return }
        world = staged.world
    }

    func startRestaurantWorkerReturn(_ i: Int, home: World.House) {
        guard world.people.indices.contains(i), let start = world.people[i].position else { return }
        guard route(start, home.position) != nil ||
                residentBusPlan(from: start, to: home.position) != nil else {
            if case .failure(let error) = recoverRestaurantFoodForCarrier(world.people[i].id) {
                world.simulationError = "Cannot recover restaurant food after a failed return: \(error)."
                return
            }
            world.people[i].job?.finished = true
            return
        }
        let staged = GameEngine(projecting: world)
        let id = staged.world.people[i].id
        if let stock = (staged.world.restaurantStocks ?? []).first(where: {
            $0.restaurantID == staged.world.people[i].job?.buildingID &&
                $0.contributions.contains { $0.carrierID == id && $0.phase == .atRestaurant }
        }) {
            guard case .success = staged.beginRestaurantFoodReturn(restaurantID: stock.restaurantID, carrierID: id)
            else { return }
        }
        staged.send(i, to: home.position, purpose: .home)
        guard staged.world.people[i].journey != nil || staged.world.people[i].residentBusTrip != nil else { return }
        world = staged.world
    }

    /// A planned household leaves together only when all members are
    /// physically home and the opened restaurant is reachable by dinner.
    func startRestaurantGuestJourneys() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for saved in world.allRestaurantBreakfastPlans where saved.day == world.day {
            startRestaurantGuestJourneys(plan: saved)
            if world.failure != nil || world.gameOver { return }
        }
    }

    private func startRestaurantGuestJourneys(plan saved: World.RestaurantBreakfastPlan) {
        var plan = saved
        guard
              let building = world.buildings.first(where: { $0.id == plan.restaurantID && $0.type == .restaurant })
        else { return }
        if world.minute > Balance.dinnerMinute {
            for index in plan.bookings.indices where plan.bookings[index].phase == .planned {
                plan.bookings[index].phase = .failed
            }
            world.updateRestaurantBreakfastPlan(plan)
        }
        for booking in plan.bookings {
            guard let home = world.houses.first(where: { $0.id == booking.houseID }) else { continue }
            let indices = booking.personIDs.sorted().compactMap { id in
                world.people.firstIndex(where: { $0.id == id && !$0.isDead && $0.homeID == home.id })
            }
            guard indices.count == booking.personIDs.count else { continue }
            if booking.phase == .planned, world.minute >= Balance.restaurantOpenMinute,
               world.minute <= Balance.dinnerMinute,
               (world.restaurantStocks ?? []).contains(where: {
                   $0.restaurantID == building.id && $0.openedDay == world.day
               }),
               world.people.contains(where: {
                   !$0.isDead && $0.job?.kind == .restaurant &&
                       $0.job?.buildingID == building.id && $0.job?.finished == false &&
                       $0.position == building.position && $0.journey == nil && $0.residentBusTrip == nil
               }),
               indices.allSatisfy({ i in
                   let p = world.people[i]
                   return p.journey == nil && p.residentBusTrip == nil &&
                       (p.position == nil || p.position == home.position) &&
                       (p.job == nil || p.job?.finished == true) && p.divineSleeping != true
               }),
               let departure = residentLatestDeparture(from: home.position, to: building.position,
                   earliest: world.minute, by: Balance.dinnerMinute), world.minute >= departure {
                let staged = GameEngine(projecting: world)
                for i in indices {
                    if staged.world.people[i].position == nil { staged.world.people[i].position = home.position }
                    staged.send(i, to: building.position, purpose: .workplace, target: building.id)
                }
                if indices.allSatisfy({ staged.world.people[$0].journey != nil ||
                    staged.world.people[$0].residentBusTrip != nil }) {
                    world = staged.world
                }
            } else if booking.phase == .eaten || booking.phase == .failed {
                for i in indices where world.people[i].position == building.position &&
                    world.people[i].journey == nil && world.people[i].residentBusTrip == nil {
                    send(i, to: home.position, purpose: .home)
                }
            }
        }
    }

    /// Existing saved booking and journey data identify guest trips; no new
    /// transient flag is needed when a world is saved mid-edge or on a bus.
    func isRestaurantGuestJourney(_ person: World.Person) -> Bool {
        guard let plan = world.allRestaurantBreakfastPlans.first(where: {
                  $0.day == world.day && $0.bookings.contains(where: { $0.personIDs.contains(person.id) })
              }),
              let booking = plan.bookings.first(where: { $0.personIDs.contains(person.id) }),
              booking.phase != .dining,
              let building = world.buildings.first(where: { $0.id == plan.restaurantID }) else { return false }
        if let trip = person.residentBusTrip {
            return (trip.purpose == .workplace && trip.destination == building.position) ||
                ((booking.phase == .eaten || booking.phase == .failed) && trip.purpose == .home)
        }
        guard let journey = person.journey else { return false }
        return (journey.purpose == .workplace && journey.points.last == building.position) ||
            ((booking.phase == .eaten || booking.phase == .failed) && journey.purpose == .home)
    }

    /// Consume the same minute budget and edge pace as ordinary Work journeys.
    func advanceRestaurantGuestJourney(_ i: Int) -> Double? {
        guard let budget = advanceResidentBusTravel(i), !delayedBySlip(world.people[i]),
              var journey = world.people[i].journey else { return nil }
        var time = budget
        while journey.next < journey.points.count && time > 0 {
            if world.fairResidentMovementBoundary?.stops(journey, position: world.people[i].position, in: world) == true { break }
            if journey.remainingOnEdge == 0 {
                journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
            }
            let step = min(time, journey.remainingOnEdge)
            time -= step
            journey.remainingOnEdge -= step
            if journey.remainingOnEdge < 1e-10 {
                journey.remainingOnEdge = 0
                world.people[i].position = journey.points[journey.next]
                journey.next += 1
            }
        }
        guard journey.next >= journey.points.count else {
            world.people[i].journey = journey
            return nil
        }
        world.people[i].journey = nil
        if world.people[i].residentBusTrip?.phase == .walking { world.people[i].residentBusTrip = nil }
        return journey.purpose == .home ? 1 - time : nil
    }
}
