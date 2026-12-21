extension World {
    struct RestaurantStock: Codable, Sendable {
        struct Contribution: Codable, Sendable {
            var houseID: ID
            var food: FoodInventory
        }

        var day: Int
        var restaurantID: ID
        var employeeIDs: [ID]
        var contributions: [Contribution]
    }
}
