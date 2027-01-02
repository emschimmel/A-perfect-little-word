extension World {
    var allRestaurantBreakfastPlans: [RestaurantBreakfastPlan] {
        get { (restaurantBreakfastPlan.map { [$0] } ?? []) + (additionalRestaurantBreakfastPlans ?? []) }
        set {
            restaurantBreakfastPlan = newValue.first
            additionalRestaurantBreakfastPlans = newValue.count > 1 ? Array(newValue.dropFirst()) : nil
        }
    }

    mutating func updateRestaurantBreakfastPlan(_ plan: RestaurantBreakfastPlan) {
        var plans = allRestaurantBreakfastPlans
        guard let index = plans.firstIndex(where: { $0.restaurantID == plan.restaurantID && $0.day == plan.day }) else { return }
        plans[index] = plan
        allRestaurantBreakfastPlans = plans
    }

    struct RestaurantBreakfastPlan: Codable, Sendable {
        struct Booking: Codable, Sendable {
            enum Phase: String, Codable, Sendable { case planned, dining, eaten, failed }
            var houseID: ID
            var personIDs: [ID]
            var phase: Phase = .planned
            var endsMinute: Int? = nil
            var terrace: Bool? = nil
            var floor: Int? = nil
            var moodBoostRecorded: Bool? = nil
        }

        var day: Int
        var restaurantID: ID
        var employeeIDs: [ID]
        var contributions: [RestaurantFoodContribution]
        var bookings: [Booking]
    }

    struct RestaurantStock: Codable, Sendable {
        enum TransportPhase: String, Codable, Sendable {
            case reservedAtHome, toRestaurant, atRestaurant, toHome
        }

        struct Contribution: Codable, Sendable {
            var houseID: ID
            var food: FoodInventory
            // Nil in older saves; the physical location cannot be inferred.
            var carrierID: ID? = nil
            var phase: TransportPhase? = nil
            var arrivedMinute: Int? = nil
        }

        var day: Int
        var restaurantID: ID
        var employeeIDs: [ID]
        var contributions: [Contribution]
        var servedHouseIDs: [ID]? = nil
        var openedDay: Int? = nil
    }
}
