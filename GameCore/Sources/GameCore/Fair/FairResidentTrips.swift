import Foundation

extension GameEngine {
    func hasConstrainedFairTrip(_ residentID: ID) -> Bool {
        (world.fairResidentTrips ?? []).contains {
            $0.movementBoundarySite != nil &&
                ($0.adultID == residentID || $0.childIDs.contains(residentID))
        }
    }

    func isFairResidentBusy(_ residentID: ID) -> Bool {
        (world.fairResidentTrips ?? []).contains {
            $0.adultID == residentID || $0.childIDs.contains(residentID)
        }
    }

    private func hasFairRestaurantCommitment(_ residentID: ID) -> Bool {
        world.allRestaurantBreakfastPlans.contains { plan in
            plan.day == world.day &&
                world.buildings.contains { $0.id == plan.restaurantID && $0.type == .restaurant } &&
                ((plan.employeeIDs.contains(residentID) &&
                (world.minute <= Balance.dinnerMinute ||
                 plan.bookings.contains { $0.phase == .planned || $0.phase == .dining } ||
                 (world.restaurantStocks ?? []).contains {
                     $0.day == world.day && $0.restaurantID == plan.restaurantID
                 })) ||
                plan.bookings.contains {
                    $0.personIDs.contains(residentID) &&
                        ($0.phase == .planned || $0.phase == .dining)
                })
        } || (world.restaurantStocks ?? []).contains {
            $0.day == world.day && $0.employeeIDs.contains(residentID)
        }
    }

    /// D-893: choose at most one household group once it is free.
    /// Children have a higher configured initiative weight than adults;
    /// staying home remains an available choice.
    func startFairResidentTrips() {
        guard fairResidentSoloEnabled, WorldCalendar.isFairOpen(day: world.day, minute: world.minute),
              world.houses.contains(where: { $0.fairConsideredDay != world.day }),
              case let .reserved(site) = fairSiteAvailability() else { return }
        let staged = GameEngine(projecting: world)
        staged.fairResidentSoloEnabled = true
        staged.startFairResidentTrips(on: site)
        guard staged.world.failure == nil else {
            world.simulationError = staged.world.failure
            return
        }
        world = staged.world
    }

    private func startFairResidentTrips(on site: FairSite) {
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            guard house.fairConsideredDay != world.day,
                  !(world.fairResidentTrips ?? []).contains(where: {
                      $0.homeID == house.id && $0.staffSide == nil
                  }) else { continue }
            let beforeDinner = world.minute <= Balance.dinnerMinute
            guard beforeDinner || world.minute >= Balance.dinnerEndMinute else { continue }
            let members = world.people.filter { !$0.isDead && $0.homeID == house.id }
                .sorted { $0.id < $1.id }
            guard !members.isEmpty, !members.contains(where: { $0.fairVisit?.day == world.day }) else { continue }
            let available = members.filter { person in
                (beforeDinner || (house.dinner?.day == world.day &&
                    house.dinner?.servedPersonIDs.contains(person.id) == true)) &&
                    (person.position == nil || person.position == house.position) &&
                    person.journey == nil && person.residentBusTrip == nil &&
                    person.newspaperFoodTrip == nil && person.plannedBusDeparture == nil &&
                    person.visitorDeferredWork == nil && person.visitorDeferredDinnerDay == nil &&
                    person.divineSleeping != true &&
                    person.pregnancyDueDay == nil && person.job?.finished != false &&
                    !isFairResidentBusy(person.id) &&
                    !hasFairRestaurantCommitment(person.id)
            }
            let adults = available.filter { $0.kind == .adult }
            let children = members.filter { $0.kind == .child }
            guard !adults.isEmpty, children.allSatisfy({ child in
                available.contains { $0.id == child.id }
            }) else { continue }
            guard let route = fairResidentRoute(from: house.position, site: site),
                  let longestStallPath = site.residentStallPath(for: .west),
                  longestStallPath.first == route.points.last,
                  route.minutes.isFinite, route.minutes < Double(Int.max) else { continue }
            let longestJourney = World.Journey(purpose: .fair, points: longestStallPath)
            let longestStallMinutes = (0..<(longestStallPath.count - 1)).reduce(0.0) {
                $0 + world.journeyStepMinutes(longestJourney, at: $1)
            }
            let longestTravel = ceil(route.minutes) + ceil(longestStallMinutes) + 2
            guard longestTravel.isFinite, longestTravel < Double(Int.max) else {
                world.simulationError = "Invalid fair trip duration."
                return
            }
            if beforeDinner {
                let (arrival, overflow) = world.minute.addingReportingOverflow(Int(longestTravel))
                guard !overflow, arrival <= Balance.dinnerMinute else { continue }
            }
            guard let houseIndex = world.houses.firstIndex(where: { $0.id == house.id }) else {
                world.simulationError = "Fair household is missing."
                return
            }
            world.houses[houseIndex].fairConsideredDay = world.day
            let (childWeight, childOverflow) =
                children.count.multipliedReportingOverflow(by: Balance.fairChildInitiativeWeight)
            let (peopleWeight, peopleOverflow) = adults.count.addingReportingOverflow(childWeight)
            let (totalWeight, totalOverflow) = peopleWeight.addingReportingOverflow(1)
            guard Balance.fairChildInitiativeWeight > 1, !childOverflow, !peopleOverflow,
                  !totalOverflow, totalWeight > 1 else {
                world.simulationError = "Invalid fair attendance choice."
                return
            }
            let choice = Int.random(in: 0..<totalWeight, using: &world.rng)
            guard choice != 0 else { continue }
            let selectedChild = choice > adults.count
            let escort = selectedChild ? adults[0] : adults[choice - 1]
            let childIDs = (selectedChild || (!children.isEmpty && adults.count == 1))
                ? children.map(\.id) : []
            let (count, countOverflow) = childIDs.count.addingReportingOverflow(1)
            let (charge, chargeOverflow) = count.multipliedReportingOverflow(by: Balance.fairAdmissionPrice)
            guard !countOverflow, !chargeOverflow, charge >= 0 else {
                world.simulationError = "Invalid fair admission total."
                return
            }
            let stallSide: FairFoodStallSide = Bool.random(using: &world.rng) ? .west : .east
            switch fairHouseIndex(for: house.id, spending: charge) {
            case .success: break
            case .failure(.insufficientFunds): continue
            case .failure(let error):
                world.simulationError = "Cannot evaluate fair admission: \(error)."
                return
            }
            guard let stallPoints = site.residentStallPath(for: stallSide),
                  stallPoints.first == route.points.last else { continue }
            let stallJourney = World.Journey(purpose: .fair, points: stallPoints)
            let stallMinutes = (0..<(stallPoints.count - 1)).reduce(0.0) {
                $0 + world.journeyStepMinutes(stallJourney, at: $1)
            }
            let totalMinutes = ceil(route.minutes) + ceil(stallMinutes) + 2
            guard totalMinutes.isFinite, totalMinutes < Double(Int.max) else {
                world.simulationError = "Invalid fair trip duration."
                return
            }
            let travelMinutes = Int(totalMinutes)
            let (roundTrip, overflow) = travelMinutes.multipliedReportingOverflow(by: 2)
            let (earliestReturn, addOverflow) = world.minute.addingReportingOverflow(roundTrip)
            guard !overflow, !addOverflow, earliestReturn < Balance.fairCloseMinute - 1 else { continue }
            let returnMinute = Balance.fairCloseMinute - travelMinutes - 1
            var trip = World.FairResidentTrip(day: world.day, adultID: escort.id, childIDs: childIDs,
                homeID: house.id, outwardPoints: route.points, stallPoints: stallPoints,
                returnMinute: returnMinute, phase: .outbound)
            trip.movementBoundarySite = site
            let ids = [escort.id] + childIDs
            for id in ids {
                guard let i = world.people.firstIndex(where: { $0.id == id }) else {
                    world.simulationError = "Fair group member is missing."
                    return
                }
                world.people[i].position = house.position
                world.people[i].journey = .init(purpose: .fair, points: route.points)
            }
            world.fairResidentTrips = (world.fairResidentTrips ?? []) + [trip]
        }
    }

    func advanceFairResidentTrips() {
        guard !(world.fairResidentTrips ?? []).isEmpty else { return }
        guard fairResidentSoloEnabled else {
            world.simulationError = "A resident fair trip cannot proceed while fair visits are disabled."
            return
        }
        let staged = GameEngine(projecting: world)
        staged.fairResidentSoloEnabled = true
        staged.fairResidentRidesEnabled = fairResidentRidesEnabled
        staged.advanceFairResidentTripsInPlace()
        guard staged.world.failure == nil else {
            world.simulationError = staged.world.failure
            return
        }
        world = staged.world
    }

    private func advanceFairResidentTripsInPlace() {
        guard let trips = world.fairResidentTrips, !trips.isEmpty else { return }
        // Settle staff arrivals and departures before customers in the same minute.
        let saved = trips.filter { $0.staffSide != nil } + trips.filter { $0.staffSide == nil }
        var remaining: [World.FairResidentTrip] = []
        let staffSides = saved.compactMap(\.staffSide)
        guard Set(staffSides).count == staffSides.count else {
            world.simulationError = "More than one resident is assigned to a fair stall."
            return
        }
        let ridingCount = saved.filter { $0.phase == .riding }.count
        guard ridingCount <= 1,
              ridingCount == 0 || world.fairState?.remoteRideReservation == nil else {
            world.simulationError = "More than one fair ride is active."
            return
        }
        var rideOccupied = ridingCount == 1 || world.fairState?.remoteRideReservation != nil
        for (index, savedTrip) in saved.enumerated() {
            world.fairResidentTrips = remaining + saved[index...]
            var trip = savedTrip
            if trip.movementBoundarySite == nil, trip.day == world.day {
                trip.movementBoundarySite = world.fairSiteReservation
            }
            guard (trip.day == world.day || (trip.movementBoundarySite != nil && trip.day < world.day)),
                  let adult = world.people.firstIndex(where: { $0.id == trip.adultID }),
                  world.people[adult].kind == .adult else {
                world.simulationError = "A fair group has lost its adult escort."
                return
            }
            if world.people[adult].isDead,
               Set([trip.adultID] + trip.childIDs).count == trip.childIDs.count + 1,
               trip.childIDs.allSatisfy({ id in
                   world.people.contains { $0.id == id && $0.isDead }
               }) {
                world.people[adult].journey = nil
                if trip.phase == .riding { rideOccupied = false }
                continue
            }
            if world.people[adult].isDead {
                guard Set([trip.adultID] + trip.childIDs).count == trip.childIDs.count + 1,
                      trip.childIDs.allSatisfy({ id in
                          world.people.contains { $0.id == id && $0.kind == .child }
                      }) else {
                    world.simulationError = "A fair group has lost its adult escort."
                    return
                }
                world.people[adult].journey = nil
            }
            trip.childIDs = trip.childIDs.filter { id in
                world.people.contains { $0.id == id && !$0.isDead }
            }
            let ids = (world.people[adult].isDead ? [] : [trip.adultID]) + trip.childIDs
            guard Set(ids).count == ids.count,
                  let indices = fairGroupIndices(ids), validFairTripRoute(trip) else {
                world.simulationError = "Invalid saved fair group."
                return
            }
            if world.people[adult].isDead && ![.fromStall, .returning].contains(trip.phase) {
                let wasRiding = trip.phase == .riding
                guard redirectFairGroupHome(&trip, indices: indices) else { return }
                if wasRiding { rideOccupied = false }
            }
            // D-865/D-920: delays must not send a group farther into the fair
            // after its planned departure, nor start service or a ride after closing.
            if ![.fromStall, .returning, .visiting].contains(trip.phase),
               (trip.day != world.day || world.minute >= trip.returnMinute ||
                !WorldCalendar.isFairOpen(day: world.day, minute: world.minute)) {
                if indices.contains(where: { delayedBySlip(world.people[$0]) }) {
                    remaining.append(trip)
                    continue
                }
                let wasRiding = trip.phase == .riding
                let stopAtGate = trip.phase == .toStall
                guard redirectFairGroupHome(&trip, indices: indices, stopAtGate: stopAtGate) else { return }
                if wasRiding { rideOccupied = false }
                remaining.append(trip)
                continue
            }
            switch trip.phase {
            case .outbound, .toStall, .toRide, .fromRide, .fromStall, .returning:
                guard advanceFairGroup(indices) else { return }
                if world.people[indices[0]].journey != nil {
                    remaining.append(trip)
                    continue
                }
                if trip.phase == .returning {
                    settleHomeArrivals(indices.map { ($0, 1.0) }, allowErrand: false)
                    guard world.failure == nil else { return }
                    continue
                }
                if trip.phase == .fromStall {
                    guard beginFairReturn(&trip, indices: indices) else { return }
                    remaining.append(trip)
                    continue
                }
                if trip.phase == .toRide {
                    trip.phase = .waitingForRide
                    remaining.append(trip)
                    continue
                }
                if trip.phase == .fromRide {
                    trip.phase = .visiting
                    remaining.append(trip)
                    continue
                }
                if trip.phase == .toStall {
                    guard let site = trip.movementBoundarySite ?? world.fairSiteReservation,
                          let side = FairFoodStallSide.allCases.first(where: {
                              trip.stallPoints == site.residentStallPath(for: $0)
                          }) else {
                        world.simulationError = "Cannot find the fair group's food stall."
                        return
                    }
                    if trip.movementBoundarySite != nil &&
                        (trip.day != world.day || !WorldCalendar.isFairOpen(day: world.day, minute: world.minute)),
                       let points = trip.stallPoints {
                        for i in indices {
                            world.people[i].journey = .init(purpose: .fair, points: Array(points.reversed()))
                        }
                        trip.phase = .fromStall
                        remaining.append(trip)
                        continue
                    }
                    if trip.staffSide != nil {
                        trip.phase = .visiting
                        remaining.append(trip)
                        continue
                    }
                    guard serveFairResidentFood(ids: ids, side: side) else { return }
                    buyFairSouvenirs(adultID: trip.adultID, childIDs: trip.childIDs)
                    guard world.failure == nil else { return }
                    if !beginFairRideApproach(&trip, indices: indices, side: side) {
                        guard world.failure == nil else { return }
                        trip.phase = .visiting
                    }
                    remaining.append(trip)
                    continue
                }
                if trip.movementBoundarySite != nil &&
                    (trip.day != world.day || !WorldCalendar.isFairOpen(day: world.day, minute: world.minute)) {
                    guard beginFairReturn(&trip, indices: indices) else { return }
                    remaining.append(trip)
                    continue
                }
                if trip.staffSide != nil {
                    guard let points = trip.stallPoints else {
                        world.simulationError = "A fair employee has no stall route."
                        return
                    }
                    for i in indices { world.people[i].journey = .init(purpose: .fair, points: points) }
                    trip.phase = .toStall
                    remaining.append(trip)
                    continue
                }
                switch recordFairResidentArrival(adultID: trip.adultID, childIDs: trip.childIDs) {
                case .success:
                    if let points = trip.stallPoints {
                        for i in indices { world.people[i].journey = .init(purpose: .fair, points: points) }
                        trip.phase = .toStall
                    } else {
                        buyFairSouvenirs(adultID: trip.adultID, childIDs: trip.childIDs)
                        guard world.failure == nil else { return }
                        trip.phase = .visiting
                    }
                case .failure(.insufficientFunds), .failure(.fairClosed), .failure(.siteUnavailable):
                    guard beginFairReturn(&trip, indices: indices) else { return }
                case .failure(let error):
                    world.simulationError = "Cannot admit fair group: \(error)."
                    return
                }
                remaining.append(trip)
            case .waitingForRide:
                guard let points = trip.ridePoints, let attraction = trip.rideAttraction,
                      indices.allSatisfy({ world.people[$0].journey == nil &&
                          world.people[$0].position == points.last }) else {
                    world.simulationError = "A fair group was interrupted at the ride."
                    return
                }
                let backMinutes = fairJourneyMinutes(Array(points.reversed()))
                let (rideEnd, overflow) = world.minute.addingReportingOverflow(Balance.fairResidentRideMinutes)
                guard !overflow, let backMinutes else {
                    world.simulationError = "Invalid resident fair ride duration."
                    return
                }
                let (stallArrival, arrivalOverflow) = rideEnd.addingReportingOverflow(backMinutes + 1)
                if arrivalOverflow || stallArrival >= trip.returnMinute ||
                    (trip.movementBoundarySite != nil &&
                     (world.day != trip.day || !WorldCalendar.isFairOpen(day: world.day, minute: world.minute))) {
                    for i in indices {
                        world.people[i].journey = .init(purpose: .fair, points: Array(points.reversed()))
                    }
                    trip.phase = .fromRide
                } else if fairResidentRidesEnabled && !rideOccupied {
                    guard ids.allSatisfy({ id in world.people.contains {
                        $0.id == id && !$0.isDead && $0.fairVisit?.day == world.day
                    } }) else {
                        world.simulationError = "An unadmitted resident cannot start a fair ride."
                        return
                    }
                    guard case .success = recordFairRideStarts(attraction, count: ids.count) else {
                        world.simulationError = "Cannot record resident fair ride starts."
                        return
                    }
                    trip.rideStartMinute = world.minute
                    trip.rideEndMinute = rideEnd
                    trip.phase = .riding
                    rideOccupied = true
                }
                remaining.append(trip)
            case .riding:
                guard let points = trip.ridePoints, let end = trip.rideEndMinute,
                      indices.allSatisfy({ world.people[$0].journey == nil &&
                          world.people[$0].position == points.last }) else {
                    world.simulationError = "An active resident fair ride was interrupted."
                    return
                }
                if world.minute >= end || (trip.movementBoundarySite != nil && world.day > trip.day) {
                    for i in indices {
                        world.people[i].journey = .init(purpose: .fair, points: Array(points.reversed()))
                    }
                    trip.phase = .fromRide
                    rideOccupied = false
                }
                remaining.append(trip)
            case .visiting:
                guard indices.allSatisfy({ world.people[$0].journey == nil &&
                    world.people[$0].position == (trip.stallPoints?.last ?? trip.outwardPoints.last) }) else {
                    world.simulationError = "A fair group was interrupted before leaving."
                    return
                }
                if world.minute >= trip.returnMinute ||
                    (trip.movementBoundarySite != nil && world.day > trip.day) {
                    if let points = trip.stallPoints {
                        for i in indices {
                            world.people[i].journey = .init(purpose: .fair, points: Array(points.reversed()))
                        }
                        trip.phase = .fromStall
                    } else {
                        guard beginFairReturn(&trip, indices: indices) else { return }
                    }
                }
                remaining.append(trip)
            }
        }
        world.fairResidentTrips = remaining.isEmpty ? nil : remaining
    }

    func startFairRestaurantEmployees() {
        guard fairResidentSoloEnabled, world.minute >= Balance.dinnerEndMinute,
              WorldCalendar.isFairOpen(day: world.day, minute: world.minute),
              world.people.contains(where: { !$0.isDead && $0.restaurantWorkedDay != nil }),
              Set((world.fairResidentTrips ?? []).compactMap(\.staffSide)).count < FairFoodStallSide.allCases.count,
              case let .reserved(site) = fairSiteAvailability() else { return }
        guard let stalls = world.fairState?.foodStalls, stalls.isValid,
              stalls.stalls.allSatisfy({ $0.id < world.nextID && $0.staffID < world.nextID }) else {
            world.simulationError = "Invalid fair food stalls for resident staffing."
            return
        }
        let staged = GameEngine(projecting: world)
        staged.startFairRestaurantEmployees(on: site)
        guard staged.world.failure == nil else {
            world.simulationError = staged.world.failure
            return
        }
        world = staged.world
    }

    private func startFairRestaurantEmployees(on site: FairSite) {
        for side in FairFoodStallSide.allCases {
            guard !(world.fairResidentTrips ?? []).contains(where: { $0.staffSide == side }),
                  let stallPoints = site.residentStallPath(for: side),
                  let stallMinutes = fairJourneyMinutes(stallPoints) else { continue }
            let candidates = world.people.filter { person in
                guard !person.isDead, person.kind == .adult, let worked = person.restaurantWorkedDay,
                      worked <= world.day, skill(person, .cooking) >= Balance.restaurantMinimumCookingLevel,
                      person.pregnancyDueDay == nil,
                      person.job?.finished != false, person.position == nil ||
                        world.houses.contains(where: { $0.id == person.homeID && $0.position == person.position }),
                      person.journey == nil, person.residentBusTrip == nil,
                      person.newspaperFoodTrip == nil, person.plannedBusDeparture == nil,
                      person.visitorDeferredWork == nil, person.visitorDeferredDinnerDay == nil,
                      person.divineSleeping != true, !isFairResidentBusy(person.id),
                      let home = world.houses.first(where: { $0.id == person.homeID }),
                      home.dinner?.day == world.day,
                      home.dinner?.servedPersonIDs.contains(person.id) == true,
                      !hasFairRestaurantCommitment(person.id) else { return false }
                let childrenNeedingHomeAdult = world.people.contains { child in
                    guard !child.isDead, child.homeID == home.id, child.kind == .child else { return false }
                    // A child on a fair trip remains with its recorded escort.
                    return !(world.fairResidentTrips ?? []).contains { trip in
                        trip.childIDs.contains(child.id) && world.people.contains {
                            $0.id == trip.adultID && !$0.isDead && $0.kind == .adult
                        }
                    }
                }
                return !childrenNeedingHomeAdult || world.people.contains { guardian in
                    !guardian.isDead && guardian.id != person.id && guardian.homeID == home.id &&
                        guardian.kind == .adult && (guardian.position == nil || guardian.position == home.position) &&
                        guardian.journey == nil && guardian.residentBusTrip == nil &&
                        guardian.newspaperFoodTrip == nil && guardian.plannedBusDeparture == nil &&
                        guardian.visitorDeferredWork == nil && guardian.visitorDeferredDinnerDay == nil &&
                        guardian.job?.finished != false && !isFairResidentBusy(guardian.id) &&
                        !hasFairRestaurantCommitment(guardian.id)
                }
            }.sorted { $0.id < $1.id }
            for person in candidates {
                guard let home = world.houses.first(where: { $0.id == person.homeID }),
                      let route = fairResidentRoute(from: home.position, site: site),
                      route.points.last == stallPoints.first,
                      route.minutes.isFinite, route.minutes > 0,
                      route.minutes < Double(Balance.fairCloseMinute),
                      let i = world.people.firstIndex(where: { $0.id == person.id }) else { continue }
                let (travelToStall, overflow) = Int(ceil(route.minutes)).addingReportingOverflow(stallMinutes)
                let (travel, extraOverflow) = travelToStall.addingReportingOverflow(2)
                guard !overflow, !extraOverflow else {
                    world.simulationError = "Invalid fair employee travel duration."
                    return
                }
                guard travel < Balance.fairCloseMinute,
                      world.minute + 2 * travel < Balance.fairCloseMinute - 1 else { continue }
                var trip = World.FairResidentTrip(day: world.day, adultID: person.id, childIDs: [],
                    homeID: home.id, outwardPoints: route.points, stallPoints: stallPoints, staffSide: side,
                    returnMinute: Balance.fairCloseMinute - travel - 1, phase: .outbound)
                trip.movementBoundarySite = site
                world.people[i].position = home.position
                world.people[i].journey = .init(purpose: .fair, points: route.points)
                world.fairResidentTrips = (world.fairResidentTrips ?? []) + [trip]
                break
            }
        }
    }

    private func fairJourneyMinutes(_ points: [GridPoint]) -> Int? {
        guard points.count > 1 else { return nil }
        let journey = World.Journey(purpose: .fair, points: points)
        let duration = (0..<(points.count - 1)).reduce(0.0) {
            $0 + world.journeyStepMinutes(journey, at: $1)
        }
        guard duration.isFinite, duration > 0, duration < Double(Int.max - 1) else { return nil }
        return Int(ceil(duration))
    }

    private func beginFairRideApproach(_ trip: inout World.FairResidentTrip,
                                       indices: [Int], side: FairFoodStallSide) -> Bool {
        guard Balance.fairResidentRideMinutes > 0 else {
            world.simulationError = "Invalid resident fair ride duration."
            return false
        }
        guard indices.count <= 8, let site = world.fairSiteReservation,
              let points = site.residentRidePath(for: side),
              indices.allSatisfy({ world.people[$0].position == points.first &&
                  world.people[$0].journey == nil }),
              let travel = fairJourneyMinutes(points) else { return false }
        let (roundTrip, overflow) = travel.multipliedReportingOverflow(by: 2)
        let (rideAndTravel, sumOverflow) = roundTrip.addingReportingOverflow(Balance.fairResidentRideMinutes)
        let (finish, finishOverflow) = world.minute.addingReportingOverflow(rideAndTravel)
        guard !overflow, !sumOverflow, !finishOverflow, finish < trip.returnMinute - 3 else { return false }
        trip.rideAttraction = indices.count == 1 && Bool.random(using: &world.rng) ? .rollerCoaster : .carousel
        trip.ridePoints = points
        for i in indices { world.people[i].journey = .init(purpose: .fair, points: points) }
        trip.phase = .toRide
        return true
    }

    private func fairGroupIndices(_ ids: [ID]) -> [Int]? {
        var result: [Int] = []
        for id in ids {
            guard let i = world.people.firstIndex(where: { $0.id == id && !$0.isDead }) else { return nil }
            result.append(i)
        }
        return result
    }

    private func validFairTripRoute(_ trip: World.FairResidentTrip) -> Bool {
        guard let site = trip.movementBoundarySite ?? world.fairSiteReservation, let cells = site.cells,
              trip.outwardPoints.count >= 2,
              trip.returnMinute >= Balance.dinnerEndMinute,
              trip.returnMinute < Balance.fairCloseMinute else { return false }
        if trip.movementBoundarySite == nil {
            guard let home = world.houses.first(where: { $0.id == trip.homeID }),
                  trip.outwardPoints.first == home.position else { return false }
        }
        if let stallPoints = trip.stallPoints,
           !FairFoodStallSide.allCases.contains(where: { stallPoints == site.residentStallPath(for: $0) }) {
            return false
        }
        if let side = trip.staffSide {
            guard trip.childIDs.isEmpty, trip.stallPoints == site.residentStallPath(for: side),
                  trip.rideAttraction == nil, trip.ridePoints == nil,
                  trip.rideStartMinute == nil, trip.rideEndMinute == nil else { return false }
        }
        if let ridePoints = trip.ridePoints {
            guard let stallPoints = trip.stallPoints, trip.rideAttraction != nil,
                  FairFoodStallSide.allCases.contains(where: {
                      stallPoints == site.residentStallPath(for: $0) &&
                          ridePoints == site.residentRidePath(for: $0)
                  }), trip.childIDs.count < 8,
                  trip.rideAttraction != .rollerCoaster || trip.childIDs.isEmpty else { return false }
        } else if trip.rideAttraction != nil || trip.rideStartMinute != nil || trip.rideEndMinute != nil {
            return false
        }
        if [.toRide, .waitingForRide, .riding, .fromRide].contains(trip.phase), trip.ridePoints == nil {
            return false
        }
        if trip.phase == .riding {
            guard let start = trip.rideStartMinute, let end = trip.rideEndMinute,
                  start >= Balance.fairOpenMinute, end > start, end < trip.returnMinute else { return false }
        }
        if (trip.phase == .toStall || trip.phase == .fromStall) && trip.stallPoints == nil { return false }
        let (x, xOverflow) = site.origin.x.addingReportingOverflow(FairSite.residentGateOffset)
        let (y, yOverflow) = site.origin.y.subtractingReportingOverflow(1)
        guard !xOverflow, !yOverflow,
              trip.outwardPoints.last == GridPoint(x: x, y: site.origin.y),
              trip.outwardPoints[trip.outwardPoints.count - 2] == GridPoint(x: x, y: y),
              trip.outwardPoints.dropLast().allSatisfy({ !cells.contains($0) }) else { return false }
        for (a, b) in zip(trip.outwardPoints, trip.outwardPoints.dropFirst()) {
            let dx = abs(Double(a.x) - Double(b.x)), dy = abs(Double(a.y) - Double(b.y))
            guard dx <= 1, dy <= 1, dx + dy > 0 else { return false }
            if dx != 0 && dy != 0,
               cells.contains(GridPoint(x: a.x, y: b.y)) ||
                cells.contains(GridPoint(x: b.x, y: a.y)) { return false }
        }
        return true
    }

    private func advanceFairGroup(_ indices: [Int]) -> Bool {
        guard let first = indices.first, var journey = world.people[first].journey,
              journey.purpose == .fair, journey.next >= 1, journey.next <= journey.points.count,
              journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
              journey.pace.isFinite, journey.pace > 0,
              indices.allSatisfy({ i in
                  guard let other = world.people[i].journey else { return false }
                  return other.purpose == .fair && other.points == journey.points &&
                      other.next == journey.next && other.remainingOnEdge == journey.remainingOnEdge &&
                      other.walkingMinutesPerHouseWidth == journey.walkingMinutesPerHouseWidth &&
                      other.stepMinutes == journey.stepMinutes &&
                      world.people[i].position == journey.points[journey.next - 1]
              }) else {
            world.simulationError = "Invalid or interrupted fair group journey."
            return false
        }
        // D-410/D-427 Q22: keep the group together while any member slips.
        if indices.contains(where: { delayedBySlip(world.people[$0]) }) { return true }
        var time = 1.0
        while journey.next < journey.points.count && time > 0 {
            let from = journey.points[journey.next - 1], to = journey.points[journey.next]
            let dx = abs(Double(to.x) - Double(from.x)), dy = abs(Double(to.y) - Double(from.y))
            guard dx <= 1, dy <= 1, dx + dy > 0 else {
                world.simulationError = "Invalid fair journey edge."
                return false
            }
            let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
            guard duration.isFinite, duration > 0, journey.remainingOnEdge <= duration else {
                world.simulationError = "Invalid fair journey progress."
                return false
            }
            if world.fairResidentMovementBoundary?.stops(journey, position: world.people[first].position, in: world) == true { break }
            if journey.remainingOnEdge == 0 { journey.remainingOnEdge = duration }
            let step = min(time, journey.remainingOnEdge)
            time -= step
            journey.remainingOnEdge -= step
            if journey.remainingOnEdge < 1e-10 {
                journey.remainingOnEdge = 0
                for i in indices { world.people[i].position = to }
                journey.next += 1
            }
        }
        for i in indices {
            world.people[i].journey = journey.next == journey.points.count ? nil : journey
        }
        return true
    }

    private func redirectFairGroupHome(_ trip: inout World.FairResidentTrip,
                                       indices: [Int], stopAtGate: Bool = false) -> Bool {
        guard let first = indices.first else {
            world.simulationError = "A returning fair group has no surviving members."
            return false
        }
        let outwardReturn = Array(trip.outwardPoints.reversed())
        let stallReturn = trip.stallPoints.map { Array($0.reversed()) }
        let rideReturn = trip.ridePoints.map { Array($0.reversed()) }
        var points: [GridPoint]
        var remaining = 0.0
        switch trip.phase {
        case .outbound, .toStall, .toRide, .fromRide:
            guard let journey = world.people[first].journey,
                  journey.purpose == .fair, journey.next >= 1, journey.next < journey.points.count,
                  journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                  indices.allSatisfy({ i in
                      guard let other = world.people[i].journey else { return false }
                      return other.purpose == .fair && other.points == journey.points &&
                          other.next == journey.next && other.remainingOnEdge == journey.remainingOnEdge &&
                          other.walkingMinutesPerHouseWidth == journey.walkingMinutesPerHouseWidth &&
                          other.stepMinutes == journey.stepMinutes &&
                          world.people[i].position == journey.points[journey.next - 1]
                  }) else {
                world.simulationError = "Invalid returning fair journey."
                return false
            }
            let expected: [GridPoint]?
            switch trip.phase {
            case .outbound: expected = trip.outwardPoints
            case .toStall: expected = trip.stallPoints
            case .toRide: expected = trip.ridePoints
            case .fromRide: expected = rideReturn
            default: expected = nil
            }
            guard journey.points == expected else {
                world.simulationError = "Invalid returning fair route."
                return false
            }
            if trip.phase == .fromRide {
                points = Array(journey.points[(journey.next - 1)...])
                if journey.remainingOnEdge > 0 {
                    guard let value = world.currentPaceEdgeMinutes(journey.remainingOnEdge,
                                                                  onCurrentEdgeOf: journey) else {
                        world.simulationError = "Invalid returning fair journey progress."
                        return false
                    }
                    remaining = value
                }
            } else {
                points = Array(journey.points.prefix(journey.next).reversed())
                if journey.remainingOnEdge > 0 {
                    let duration = world.journeyStepMinutes(journey, at: journey.next - 1)
                    guard let value = world.currentPaceEdgeMinutes(duration - journey.remainingOnEdge,
                                                                  onCurrentEdgeOf: journey) else {
                        world.simulationError = "Invalid returning fair journey progress."
                        return false
                    }
                    if value > 0 {
                        points.insert(journey.points[journey.next], at: 0)
                        remaining = value
                    }
                }
            }
        case .visiting:
            guard let position = trip.stallPoints?.last ?? trip.outwardPoints.last,
                  indices.allSatisfy({ world.people[$0].position == position && world.people[$0].journey == nil })
            else {
                world.simulationError = "Invalid returning fair visit."
                return false
            }
            points = [position]
        case .waitingForRide, .riding:
            guard let position = trip.ridePoints?.last,
                  indices.allSatisfy({ world.people[$0].position == position && world.people[$0].journey == nil })
            else {
                world.simulationError = "Invalid returning fair ride."
                return false
            }
            points = [position]
        case .fromStall, .returning:
            return true
        }

        func append(_ segment: [GridPoint]?) -> Bool {
            guard let segment, points.last == segment.first else { return false }
            points.append(contentsOf: segment.dropFirst())
            return true
        }
        if [.waitingForRide, .riding].contains(trip.phase), !append(rideReturn) {
            world.simulationError = "Cannot leave a fair ride."
            return false
        }
        if [.toRide, .fromRide, .waitingForRide, .riding].contains(trip.phase), !append(stallReturn) {
            world.simulationError = "Cannot return a fair group from the stall."
            return false
        }
        if trip.phase == .visiting, trip.stallPoints != nil, !append(stallReturn) {
            world.simulationError = "Cannot return a fair group from the stall."
            return false
        }
        if trip.phase != .outbound && !stopAtGate, !append(outwardReturn) {
            world.simulationError = "Cannot return a fair group to its home."
            return false
        }
        var journey = World.Journey(purpose: .fair, points: points)
        journey.remainingOnEdge = remaining
        for i in indices {
            world.people[i].position = points[0]
            world.people[i].journey = journey
        }
        trip.phase = stopAtGate ? .fromStall : .returning
        return true
    }

    private func beginFairReturn(_ trip: inout World.FairResidentTrip, indices: [Int]) -> Bool {
        guard let position = trip.outwardPoints.last,
              indices.allSatisfy({ world.people[$0].position == position && world.people[$0].journey == nil }),
              trip.movementBoundarySite != nil || world.houses.contains(where: {
                  $0.id == trip.homeID && trip.outwardPoints.first == $0.position
              }) else {
            world.simulationError = "Cannot safely return a fair group."
            return false
        }
        let reversed = Array(trip.outwardPoints.reversed())
        for i in indices { world.people[i].journey = .init(purpose: .fair, points: reversed) }
        trip.phase = .returning
        return true
    }

    private func buyFairSouvenirs(adultID: ID, childIDs: [ID]) {
        guard Balance.fairSouvenirPurchaseChance.isFinite,
              (0...1).contains(Balance.fairSouvenirPurchaseChance) else {
            world.simulationError = "Invalid fair souvenir purchase chance."
            return
        }
        for recipient in [adultID] + childIDs {
            guard world.rng.nextUnit() < Balance.fairSouvenirPurchaseChance,
                  let kind = FairSouvenirKind.allCases.randomElement(using: &world.rng) else { continue }
            switch purchaseFairResidentSouvenir(buyerID: adultID, recipientID: recipient, kind: kind) {
            case .success, .failure(.insufficientFunds): break
            case .failure(let error):
                world.simulationError = "Cannot complete fair souvenir purchase: \(error)."
                return
            }
        }
    }
}
