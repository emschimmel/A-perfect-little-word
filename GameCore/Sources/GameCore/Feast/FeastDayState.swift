/// Intermediate D-726 state for integration into the saved World. It is not
/// used by the day loop or projected to the UI until those owners wire it in.
///
/// The caller supplies the employee roster and stall locations; this type
/// does not choose workers, allocate space, route residents, or reserve goods.
struct FeastDayState: Codable, Sendable {
    struct RestaurantEmployee: Codable, Sendable, Equatable {
        let restaurantID: ID
        let personID: ID
    }

    enum StallKind: Codable, Sendable, Equatable {
        case goods
        case food(restaurantID: ID)
    }

    enum Location: Codable, Sendable, Equatable {
        case square(GridPoint)
        case street(GridPoint)
    }

    struct Stall: Codable, Sendable, Equatable {
        let id: ID
        let sellerID: ID
        let kind: StallKind
        let location: Location
        // Collected coins are retained here until their allocation is settled.
        var unsettledCoins: Int = 0
    }

    enum Meal: String, Codable, Sendable {
        case breakfast, dinner
    }

    struct MealPurchase: Codable, Sendable {
        let id: ID
        let stallID: ID
        let buyerID: ID
        let meal: Meal
        let minute: Int
        let price: Int
        // Audit of consumed food, not additional stock.
        let food: FoodInventory
    }

    enum PlanError: Error, Equatable {
        case notFeastDay, invalidID, invalidState, duplicateID, duplicateEmployee, rosterMismatch
    }

    enum PurchaseError: Error, Equatable {
        case notFeastDay, invalidID, duplicatePurchase, unavailableStall
        case invalidMoney, insufficientMoney, invalidFood, insufficientFood, overflow
    }

    let day: Int
    private(set) var stalls: [Stall]
    private(set) var mealPurchases: [MealPurchase] = []

    /// Validate, but do not choose, the roster or placement. D-726 requires
    /// one food stall for each restaurant employee. The caller must establish
    /// the actual roster and supply usable, reachable square/street positions.
    static func plan(day: Int, restaurantEmployees: [RestaurantEmployee],
                     stalls: [Stall]) -> Result<FeastDayState, PlanError> {
        guard day > 0, WorldCalendar.isFeastDay(day: day) else {
            return .failure(.notFeastDay)
        }
        guard restaurantEmployees.allSatisfy({ $0.personID > 0 && $0.restaurantID > 0 }),
              stalls.allSatisfy({ stall in
                  guard stall.id > 0, stall.sellerID > 0 else { return false }
                  if case .food(let restaurantID) = stall.kind { return restaurantID > 0 }
                  return true
              }) else { return .failure(.invalidID) }
        guard stalls.allSatisfy({ $0.unsettledCoins == 0 }) else {
            return .failure(.invalidState)
        }
        guard Set(stalls.map(\.id)).count == stalls.count else {
            return .failure(.duplicateID)
        }
        guard Set(restaurantEmployees.map(\.personID)).count == restaurantEmployees.count else {
            return .failure(.duplicateEmployee)
        }
        let expected = restaurantEmployees.sorted { $0.personID < $1.personID }
        let actual = stalls.compactMap { stall -> RestaurantEmployee? in
            guard case .food(let restaurantID) = stall.kind else { return nil }
            return .init(restaurantID: restaurantID, personID: stall.sellerID)
        }.sorted { $0.personID < $1.personID }
        guard actual == expected else { return .failure(.rosterMismatch) }
        return .success(.init(day: day, stalls: stalls.sorted { $0.id < $1.id }))
    }

    /// One already-coordinated meal sale, committed atomically to the supplied
    /// budget, reserved stock and this state. The caller must verify physical
    /// attendance, the eligible buyer, the source/ownership of the reserved
    /// stock, and that this meal obligation is still eligible for settlement.
    /// IDs must be allocated by the world; the caller must commit the saved
    /// state, budget and food together, and retain any unsettled coins.
    ///
    /// TODO(design): the decision does not specify which meal a purchase
    /// replaces or the ingredients/amount of a feast meal. The caller must
    /// supply those choices; this hook does not choose them or create food.
    mutating func purchaseMeal(
        purchaseID: ID, stallID: ID, buyerID: ID, meal: Meal,
        currentDay: Int, minute: Int,
        portion: FoodInventory, buyerBudget: inout Int, reservedFood: inout FoodInventory
    ) -> Result<Void, PurchaseError> {
        guard currentDay == day, WorldCalendar.isFeastDay(day: day),
              (0..<Balance.minutesPerDay).contains(minute) else { return .failure(.notFeastDay) }
        guard purchaseID > 0, stallID > 0, buyerID > 0 else { return .failure(.invalidID) }
        guard !mealPurchases.contains(where: { $0.id == purchaseID }) else {
            return .failure(.duplicatePurchase)
        }
        let matches = stalls.indices.filter { stalls[$0].id == stallID }
        guard matches.count == 1, let index = matches.first,
              stalls[index].sellerID > 0,
              case .food(let restaurantID) = stalls[index].kind, restaurantID > 0 else {
            return .failure(.unavailableStall)
        }
        let feastMealPrice = Balance.feastMealPricePerPerson
        guard buyerBudget >= 0, stalls[index].unsettledCoins >= 0 else {
            return .failure(.invalidMoney)
        }
        guard buyerBudget >= feastMealPrice else { return .failure(.insufficientMoney) }
        guard reservedFood.isValid, portion.isValid, portion.total > 0,
              reservedFood.amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }),
              portion.amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }) else {
            return .failure(.invalidFood)
        }
        var remaining = reservedFood
        for amount in portion.amounts where amount.quantity > 0 {
            guard remaining.remove(amount.quantity, of: amount.kind) else {
                return .failure(.insufficientFood)
            }
        }
        let (coins, overflow) = stalls[index].unsettledCoins.addingReportingOverflow(feastMealPrice)
        guard !overflow else { return .failure(.overflow) }
        let purchase = MealPurchase(id: purchaseID, stallID: stallID, buyerID: buyerID,
                                    meal: meal, minute: minute, price: feastMealPrice, food: portion)
        buyerBudget -= feastMealPrice
        reservedFood = remaining
        stalls[index].unsettledCoins = coins
        mealPurchases.append(purchase)
        return .success(())
    }

    /// Meal outcome integration must use this before applying a missed meal or
    /// consuming household food for the same resident and obligation.
    func hasPurchasedMeal(personID: ID, meal: Meal) -> Bool {
        mealPurchases.contains { $0.buyerID == personID && $0.meal == meal }
    }
}
