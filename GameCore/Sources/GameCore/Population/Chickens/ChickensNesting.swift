import Foundation

extension GameEngine {
    func migrateChickenNestSchedulesIfNeeded() {
        for c in world.coops.indices where world.coops[c].layingPlans == nil {
            prepareChickenLaying(c)
            for hen in world.coops[c].animals.filter({ $0.kind == .hen }).sorted(by: { $0.id < $1.id }) {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
            }
            advanceChickenNests(c, advanceTravel: false)
        }
    }

    func beginChickenNestVisitsAtCurrentTime() {
        for c in world.coops.indices { advanceChickenNests(c, advanceTravel: false) }
    }

    func advanceCoops() {
        for c in world.coops.indices {
            matureChicks(c)
            guard world.failure == nil else { return }
        }
        keepBroodingFamiliesInside()
        for c in world.coops.indices {
            prepareChickenLaying(c)
            for hen in world.coops[c].animals.filter({ $0.kind == .hen }).sorted(by: { $0.id < $1.id }) {
                rollChickenLaying(c, henID: hen.id, day: world.day, manual: false)
                rollChickenLaying(c, henID: hen.id, day: world.day + 1, manual: false)
            }
            advanceChickenNests(c)
        }
        if world.minute == Balance.sunriseMinute { beginChickenForaging() }
        if world.minute > Balance.sunriseMinute && world.minute < Balance.sunsetMinute {
            for c in world.coops.indices where !(world.coops[c].foragingGroups ?? []).isEmpty {
                if world.coops[c].nextForagingMoveMinute == nil { scheduleChickenMove(c) }
                if let next = world.coops[c].nextForagingMoveMinute, world.minute >= next {
                    moveForagingGroup(c)
                    scheduleChickenMove(c)
                }
            }
        }
        if world.minute == Balance.sunsetMinute {
            for c in world.coops.indices {
                world.coops[c].foragingGroups?.removeAll { $0.nestJourney == nil }
                world.coops[c].nextForagingMoveMinute = nil
            }
        }
        for c in world.coops.indices {
            let due = world.coops[c].collections.filter { $0.minute <= world.minute }
                .sorted { $0.minute == $1.minute ? $0.id < $1.id : $0.minute < $1.minute }
            for visit in due {
                guard let i = world.people.firstIndex(where: { $0.id == visit.id && !$0.isDead }),
                      let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                      let coop = world.buildings.first(where: { $0.id == world.coops[c].buildingID }) else {
                    world.coops[c].collections.removeAll { $0.id == visit.id }
                    continue
                }
                guard world.people[i].position == nil, world.people[i].journey == nil,
                      world.people[i].residentBusTrip == nil, world.people[i].newspaperFoodTrip == nil,
                      world.people[i].divineSleeping != true, !isFairResidentBusy(world.people[i].id),
                      world.people[i].job == nil || world.people[i].job?.finished == true else {
                    if beginWorkEggErrand(i, coop: coop) ||
                        (world.failure == nil && beginPreRestaurantEggErrand(i, home: home, coop: coop)) {
                        world.coops[c].collections.removeAll { $0.id == visit.id }
                    }
                    if world.failure != nil { return }
                    continue
                }
                guard let outward = residentTravelMinutes(from: home.position, to: coop.position),
                      outward.isFinite, outward >= 0,
                      outward <= Double(Balance.dinnerMinute - world.minute),
                      let back = residentTravelMinutes(from: coop.position, to: home.position,
                                                       startingAfter: ceil(outward)),
                      back.isFinite, back >= 0,
                      ceil(outward) + ceil(back) <= Double(Balance.dinnerMinute - world.minute) else {
                    world.coops[c].collections.removeAll { $0.id == visit.id }
                    continue
                }
                world.coops[c].collections.removeAll { $0.id == visit.id }
                world.people[i].position = home.position
                if world.people[i].job == nil {
                    var job = World.Job(kind: .errand, buildingID: nil, skill: 0)
                    job.finished = true
                    world.people[i].job = job
                }
                send(i, to: coop.position, purpose: .eggs, target: coop.id)
            }
        }
    }

    func collectEggs(_ i: Int, coopID: ID, returnHome: Bool = true) {
        guard let c = world.coops.firstIndex(where: { $0.buildingID == coopID }),
              let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return }
        let eggs = world.coops[c].eggs.filter { $0.broodyHenID == nil && $0.blockedByHenID == nil }.sorted { $0.id < $1.id }
        let ids = Set(eggs.map(\.id))
        let coopFood = world.coops[c].foodStock ?? 0
        guard coopFood >= 0 else {
            world.simulationError = "Invalid chicken coop food stock."
            return
        }
        let taken = min(coopFood, Balance.coopFoodPerCollection)
        let (eggFood, eggOverflow) = ids.count.multipliedReportingOverflow(by: Balance.eggFood)
        let (amount, overflow) = eggFood.addingReportingOverflow(taken)
        let (newFood, houseOverflow) = world.houses[home].food.addingReportingOverflow(amount)
        let houseFoods = (world.houses[home].foodInventory ?? .distributed(world.houses[home].food))
            .reconciled(to: world.houses[home].food)
        let coopFoods = (world.coops[c].foodInventory ?? FoodInventory(amounts: coopFood > 0
            ? [FoodAmount(kind: .chickenLegs, quantity: coopFood)] : []))
            .reconciled(to: coopFood, addingMissingAs: .chickenLegs)
        guard !eggOverflow, !overflow, !houseOverflow,
              var updatedHouseFoods = houseFoods, var updatedCoopFoods = coopFoods,
              updatedCoopFoods.amounts.allSatisfy({ $0.kind == .chickenLegs }),
              updatedCoopFoods.remove(taken, of: .chickenLegs),
              updatedHouseFoods.add(taken, of: .chickenLegs),
              updatedHouseFoods.add(eggFood, of: .eggs) else {
            world.simulationError = "Chicken coop collection exceeds food capacity."
            return
        }
        world.houses[home].food = newFood
        world.houses[home].foodInventory = updatedHouseFoods
        world.coops[c].foodStock = coopFood - taken
        world.coops[c].foodInventory = updatedCoopFoods
        world.coops[c].eggs.removeAll { ids.contains($0.id) }
        for egg in eggs {
            emit(.coopLifecycle, severity: .low, person: world.people[i], details: coopFacts(c, action: "collected", eggID: egg.id))
        }
        if returnHome { send(i, to: world.houses[home].position, purpose: .home) }
    }

    // D-965: scheduled visits retain the ordinary selection and arrival order.
    func beginWorkEggErrand(_ i: Int, coop: World.Building) -> Bool {
        guard let origin = workErrandOrigin(i),
              workErrandFits(i, origin: origin, destination: coop.position),
              let job = world.people[i].job,
              // D-970: school and restaurant activities cannot be interrupted.
              job.kind != .teacher, job.kind != .student, job.kind != .restaurant,
              job.visitorCraftOrder != true, job.visitorGatheringOrder != true else { return false }
        let staged = stagedArrivalSettlementEngine()
        guard staged.retainWorkErrandCargo(i) else {
            world.simulationError = "Cannot preserve work cargo for resident \(world.people[i].id)."
            return false
        }
        staged.world.people[i].workErrandState = .init(
            day: world.day, origin: origin, marketID: nil, jobKind: job.kind,
            workplaceID: job.buildingID, phase: .toCoop, coopID: coop.id
        )
        staged.send(i, to: coop.position, purpose: .eggs, target: coop.id)
        guard staged.world.failure == nil,
              staged.world.people[i].journey != nil || staged.world.people[i].residentBusTrip != nil else {
            world.simulationError = staged.world.failure ??
                "Cannot start work errand for resident \(world.people[i].id)."
            return false
        }
        commitArrivalSettlementState(from: staged)
        return true
    }

    private func beginPreRestaurantEggErrand(
        _ i: Int, home: World.House, coop: World.Building
    ) -> Bool {
        let person = world.people[i]
        guard !person.isDead, person.journey == nil, person.residentBusTrip == nil,
              person.position == nil || person.position == home.position,
              person.workErrand == nil, person.newspaperFoodTrip == nil,
              person.plannedBusDeparture == nil, person.divineSleeping != true,
              person.visitorReturningHome != true, !hasOngoingSpecialWork(person),
              !isFairResidentBusy(person.id),
              let job = person.job, job.kind == .restaurant, !job.finished,
              let restaurant = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .restaurant }),
              !(world.restaurantStocks ?? []).contains(where: {
                  $0.day == world.day &&
                      $0.contributions.contains { $0.carrierID == person.id && $0.phase != .atRestaurant }
              }),
              !world.allRestaurantBreakfastPlans.contains(where: {
                  $0.day == world.day && $0.bookings.contains {
                      $0.personIDs.contains(person.id) && ($0.phase == .planned || $0.phase == .dining)
                  }
              }),
              let commute = residentTravelMinutes(from: home.position, to: restaurant.position),
              commute.isFinite, commute >= 0, commute < Double(Balance.restaurantOpenMinute),
              let outward = residentTravelMinutes(from: home.position, to: coop.position),
              outward.isFinite, outward >= 0, outward <= Double(Balance.dinnerMinute - world.minute),
              let back = residentTravelMinutes(from: coop.position, to: home.position,
                                               startingAfter: ceil(outward)),
              back.isFinite, back >= 0, back <= Double(Balance.dinnerMinute - world.minute)
        else { return false }
        let depart = Balance.restaurantOpenMinute - Int(ceil(commute))
        let duration = max(1, Int(ceil(outward))) + max(1, Int(ceil(back)))
        guard world.minute + duration < depart else { return false }
        let staged = stagedArrivalSettlementEngine()
        staged.world.people[i].position = home.position
        staged.world.people[i].workErrandState = .init(
            day: world.day, origin: home.position, marketID: nil, jobKind: job.kind,
            workplaceID: job.buildingID, phase: .toCoop, coopID: coop.id
        )
        staged.send(i, to: coop.position, purpose: .eggs, target: coop.id)
        guard staged.world.failure == nil,
              staged.world.people[i].journey != nil || staged.world.people[i].residentBusTrip != nil else {
            world.simulationError = staged.world.failure ??
                "Cannot start pre-restaurant egg errand for resident \(person.id)."
            return false
        }
        commitArrivalSettlementState(from: staged)
        return true
    }

    func settleWorkEggErrandArrival(_ i: Int, coopID: ID) {
        let staged = stagedArrivalSettlementEngine()
        guard var trip = staged.world.people[i].workErrandState,
              trip.phase == .toCoop, trip.coopID == coopID else {
            world.simulationError = "Invalid egg work errand for resident \(world.people[i].id)."
            return
        }
        staged.collectEggs(i, coopID: coopID, returnHome: false)
        guard staged.world.failure == nil else {
            world.simulationError = staged.world.failure
            return
        }
        trip.phase = .returning
        staged.world.people[i].workErrandState = trip
        staged.send(i, to: trip.origin, purpose: .workplace)
        guard staged.world.failure == nil,
              staged.world.people[i].journey != nil || staged.world.people[i].residentBusTrip != nil else {
            world.simulationError = staged.world.failure ??
                "Cannot return work errand resident \(world.people[i].id) to work."
            return
        }
        commitArrivalSettlementState(from: staged)
    }
}
