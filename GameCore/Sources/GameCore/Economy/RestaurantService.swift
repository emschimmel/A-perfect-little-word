extension GameEngine {
    private func restaurantEmployeesPresent(building: World.Building) -> Bool {
        world.people.contains {
            !$0.isDead && $0.kind == .adult && $0.job?.kind == .restaurant &&
                $0.job?.buildingID == building.id && $0.job?.finished == false &&
                $0.position == building.position && $0.journey == nil && $0.residentBusTrip == nil
        }
    }

    /// Marks an actual opening only when one whole meal has physically arrived.
    private func recordRestaurantOpenings() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day),
              world.minute >= Balance.restaurantOpenMinute, world.minute < Balance.restaurantCloseMinute,
              var stocks = world.restaurantStocks else { return }
        for index in stocks.indices.sorted(by: { stocks[$0].restaurantID < stocks[$1].restaurantID }) {
            let stock = stocks[index]
            guard stock.day == world.day, stock.openedDay != world.day,
                  let building = world.buildings.first(where: { $0.id == stock.restaurantID && $0.type == .restaurant }),
                  restaurantEmployeesPresent(building: building) else { continue }
            var rng = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
            if restaurantFoodAfterMeal(stock.contributions.filter { $0.phase == .atRestaurant }, using: &rng) != nil {
                stocks[index].openedDay = world.day
            }
        }
        world.restaurantStocks = stocks
    }

    /// Called after resident movement for this minute. Work must arrange the
    /// guest journey and keep diners at their table until the session ends.
    func advanceRestaurantDinnerSessions() {
        recordRestaurantOpenings()
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for saved in world.allRestaurantBreakfastPlans where saved.day == world.day {
            advanceRestaurantDinnerSessions(plan: saved)
            if world.failure != nil || world.gameOver { return }
        }
    }

    private func advanceRestaurantDinnerSessions(plan saved: World.RestaurantBreakfastPlan) {
        var plan = saved
        guard
              let building = world.buildings.first(where: { $0.id == plan.restaurantID && $0.type == .restaurant }),
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for index in plan.bookings.indices where plan.bookings[index].phase == .dining {
            let booking = plan.bookings[index]
            let present = booking.personIDs.allSatisfy { id in world.people.contains {
                $0.id == id && !$0.isDead && $0.homeID == booking.houseID &&
                    $0.position == building.position && $0.journey == nil && $0.residentBusTrip == nil
            } }
            let stock = (world.restaurantStocks ?? []).first { $0.restaurantID == building.id && $0.day == world.day }
            let attended = stock != nil && restaurantEmployeesPresent(building: building)
            guard present, attended, let end = booking.endsMinute else {
                finishRestaurantDinner(&plan, index: index, succeeded: false)
                if world.failure != nil || world.gameOver { return }
                continue
            }
            if world.minute >= end {
                let result = settleRestaurantMeal(restaurantID: building.id, houseID: booking.houseID,
                                                  guestIDs: booking.personIDs, finishing: true)
                if case .success = result {
                    finishRestaurantDinner(&plan, index: index, succeeded: true)
                } else {
                    finishRestaurantDinner(&plan, index: index, succeeded: false)
                }
                if world.failure != nil || world.gameOver { return }
            }
        }

        guard world.minute >= Balance.restaurantOpenMinute, world.minute <= Balance.dinnerMinute,
              (world.restaurantStocks ?? []).contains(where: {
                  $0.restaurantID == building.id && $0.day == world.day && $0.openedDay == world.day
              }) else {
            world.updateRestaurantBreakfastPlan(plan)
            return
        }
        let duration = Balance.restaurantDinnerDurationMinutes // D-724
        let (end, overflow) = world.minute.addingReportingOverflow(duration)
        guard !overflow, end <= Balance.restaurantCloseMinute else {
            world.updateRestaurantBreakfastPlan(plan)
            return
        }
        for index in plan.bookings.indices where plan.bookings[index].phase == .planned {
            let booking = plan.bookings[index]
            let employeeIDs = Set(world.allRestaurantBreakfastPlans.filter { $0.day == world.day }.flatMap(\.employeeIDs))
                .union(world.people.filter { !$0.isDead && $0.job?.kind == .restaurant &&
                    $0.job?.finished == false }.map(\.id))
            let remainingMembers = world.people.filter {
                !$0.isDead && $0.homeID == booking.houseID && ($0.kind == .adult || $0.kind == .child) &&
                    !employeeIDs.contains($0.id)
            }.map(\.id).sorted()
            guard remainingMembers == booking.personIDs.sorted(),
                  booking.personIDs.allSatisfy({ id in world.people.contains {
                      $0.id == id && !$0.isDead && $0.position == building.position &&
                          $0.journey == nil && $0.residentBusTrip == nil
                  } }) else { continue }
            let occupied = plan.bookings.filter { $0.phase == .dining }
            guard occupied.count < Balance.restaurantTables(level: building.level) else { break }
            let groundCount = occupied.filter { !($0.terrace ?? false) && ($0.floor ?? 0) == 0 }.count
            let terraceCount = occupied.filter { $0.terrace == true }.count
            let upperFloorCount = occupied.filter { !($0.terrace ?? false) && ($0.floor ?? 0) == 1 }.count
            let terrace: Bool
            let floor: Int
            if groundCount < 2 {
                terrace = false
                floor = 0
            } else if terraceCount < 2, world.restaurantTerracePosition(for: building) != nil {
                terrace = true
                floor = 0
            } else if upperFloorCount < 2, building.level >= 20 {
                terrace = false
                floor = 1
            } else {
                continue
            }
            // Preview every active booking plus the new one on a copy: there
            // must be enough whole food and money for all occupied tables.
            let staged = GameEngine(projecting: world)
            var valid = true
            for other in occupied + [booking] {
                if case .failure = staged.settleRestaurantMeal(restaurantID: building.id,
                    houseID: other.houseID, guestIDs: other.personIDs) { valid = false; break }
            }
            guard valid else { continue }
            plan.bookings[index].phase = .dining
            plan.bookings[index].endsMinute = end
            plan.bookings[index].terrace = terrace
            plan.bookings[index].floor = floor
            var dinners = world.restaurantDinners ?? []
            dinners.append(.init(restaurantID: building.id, houseID: booking.houseID,
                personIDs: booking.personIDs, terrace: terrace, floor: floor,
                day: world.day, endsMinute: end))
            world.restaurantDinners = dinners
        }
        world.updateRestaurantBreakfastPlan(plan)
    }

    private func finishRestaurantDinner(_ plan: inout World.RestaurantBreakfastPlan,
                                        index: Int, succeeded: Bool) {
        let booking = plan.bookings[index]
        plan.bookings[index].phase = succeeded ? .eaten : .failed
        if succeeded {
            let members = world.people.filter {
                !$0.isDead && $0.homeID == booking.houseID
            }.map(\.id).sorted()
            for id in members {
                world.registerRestaurantMoodBoost(personID: id)
            }
            world.refreshMoodTracking()
            plan.bookings[index].moodBoostRecorded = true
        }
        let day = world.day
        let restaurantID = plan.restaurantID
        world.restaurantDinners?.removeAll {
            $0.day == day && $0.restaurantID == restaurantID && $0.houseID == booking.houseID
        }
        world.updateRestaurantBreakfastPlan(plan)
        // The ordinary 18:00 meal handles earlier completions and failures.
        guard world.minute > Balance.dinnerMinute else { return }
        for id in booking.personIDs.sorted() {
            guard let person = world.people.firstIndex(where: { $0.id == id && !$0.isDead }) else { continue }
            applyMealOutcome(person, served: succeeded)
            if world.gameOver || world.failure != nil { break }
        }
    }
}
