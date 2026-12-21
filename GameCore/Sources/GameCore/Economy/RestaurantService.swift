extension GameEngine {
    private func restaurantEmployeesPresent(_ stock: World.RestaurantStock, building: World.Building) -> Bool {
        stock.employeeIDs.contains { id in
            world.people.contains {
                $0.id == id && !$0.isDead && $0.job?.kind == .restaurant &&
                    $0.job?.buildingID == building.id && $0.job?.finished == false &&
                    $0.position == building.position && $0.journey == nil && $0.residentBusTrip == nil
            }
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
                  restaurantEmployeesPresent(stock, building: building) else { continue }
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
        guard var plan = world.restaurantBreakfastPlan, plan.day == world.day,
              let building = world.buildings.first(where: { $0.id == plan.restaurantID && $0.type == .restaurant }),
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for index in plan.bookings.indices where plan.bookings[index].phase == .dining {
            let booking = plan.bookings[index]
            let present = booking.personIDs.allSatisfy { id in world.people.contains {
                $0.id == id && !$0.isDead && $0.homeID == booking.houseID &&
                    $0.position == building.position && $0.journey == nil && $0.residentBusTrip == nil
            } }
            let stock = (world.restaurantStocks ?? []).first { $0.restaurantID == building.id && $0.day == world.day }
            let attended = stock.map { restaurantEmployeesPresent($0, building: building) } ?? false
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
            world.restaurantBreakfastPlan = plan
            return
        }
        // D-724: one clock hour, independent of other game durations.
        let duration = Balance.minutesPerDay / 24
        let (end, overflow) = world.minute.addingReportingOverflow(duration)
        guard !overflow, end <= Balance.restaurantCloseMinute else {
            world.restaurantBreakfastPlan = plan
            return
        }
        for index in plan.bookings.indices where plan.bookings[index].phase == .planned {
            let booking = plan.bookings[index]
            let remainingMembers = world.people.filter {
                !$0.isDead && $0.homeID == booking.houseID && ($0.kind == .adult || $0.kind == .child) &&
                    !plan.employeeIDs.contains($0.id)
            }.map(\.id).sorted()
            guard remainingMembers == booking.personIDs.sorted(),
                  booking.personIDs.allSatisfy({ id in world.people.contains {
                      $0.id == id && !$0.isDead && $0.position == building.position &&
                          $0.journey == nil && $0.residentBusTrip == nil
                  } }) else { continue }
            let occupied = plan.bookings.filter { $0.phase == .dining }
            guard occupied.count < Balance.restaurantTables(level: building.level) else { break }
            // D-725: at most two tables per room. The fifth table needs a
            // floor identifier absent from the current snapshot contract.
            func hasRoom(_ terrace: Bool) -> Bool {
                let inRoom = occupied.filter { $0.terrace == terrace }
                return inRoom.dropFirst().first == nil
            }
            let terrace: Bool
            if hasRoom(false) {
                terrace = false
            } else if hasRoom(true), world.restaurantTerracePosition(for: building) != nil {
                terrace = true
            } else {
                // TODO(design): the level-10 third table has no decided room.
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
            var dinners = world.restaurantDinners ?? []
            dinners.append(.init(restaurantID: building.id, houseID: booking.houseID,
                personIDs: booking.personIDs, terrace: terrace, day: world.day, endsMinute: end))
            world.restaurantDinners = dinners
        }
        world.restaurantBreakfastPlan = plan
    }

    private func finishRestaurantDinner(_ plan: inout World.RestaurantBreakfastPlan,
                                        index: Int, succeeded: Bool) {
        let booking = plan.bookings[index]
        plan.bookings[index].phase = succeeded ? .eaten : .failed
        let day = world.day
        let restaurantID = plan.restaurantID
        world.restaurantDinners?.removeAll {
            $0.day == day && $0.restaurantID == restaurantID && $0.houseID == booking.houseID
        }
        world.restaurantBreakfastPlan = plan
        // The ordinary 18:00 meal handles earlier completions and failures.
        guard world.minute > Balance.dinnerMinute else { return }
        for id in booking.personIDs.sorted() {
            guard let person = world.people.firstIndex(where: { $0.id == id && !$0.isDead }) else { continue }
            applyMealOutcome(person, served: succeeded)
            if world.gameOver || world.failure != nil { break }
        }
    }
}
