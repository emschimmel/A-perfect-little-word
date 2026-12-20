extension GameEngine {
    /// Apply every household money receipt to housing-tax debt before it can
    /// enter the spendable household budget (D-229).
    @discardableResult
    func creditHouseholdBudget(houseID: ID, amount: Int) -> Int {
        guard amount > 0, let index = world.houses.firstIndex(where: { $0.id == houseID }) else { return 0 }
        let remainder = applyHousingDebtToReceipt(houseID: houseID, amount: amount)
        world.houses[index].budget += remainder
        return remainder
    }

    @discardableResult
    func applyHousingDebtToReceipt(houseID: ID, amount: Int) -> Int {
        guard amount > 0, let index = world.houses.firstIndex(where: { $0.id == houseID }) else { return 0 }
        let debt = max(0, world.houses[index].housingTaxDebt ?? 0)
        let repayment = min(amount, debt)
        world.houses[index].housingTaxDebt = debt - repayment
        world.queenEarned += repayment
        return amount - repayment
    }

    /// Housing-tax collection is a transfer to the queen. Any unpaid portion
    /// stays attached to the house and is never charged interest (D-226–D-234).
    func collectHousingTax(houseID: ID, amount: Int) {
        guard amount > 0, let index = world.houses.firstIndex(where: { $0.id == houseID }) else { return }
        let payment = min(amount, max(0, world.houses[index].budget))
        world.houses[index].budget -= payment
        world.queenEarned += payment
        world.houses[index].housingTaxDebt = max(0, world.houses[index].housingTaxDebt ?? 0) + amount - payment
    }

    func wagePriorityOrder(_ candidates: [Int]) -> [Int] {
        let ranks = Set(candidates.map { world.people[$0].missedMeals }).sorted(by: >)
        return ranks.flatMap { rank -> [Int] in
            var tied = candidates.filter { world.people[$0].missedMeals == rank }
                .sorted { world.people[$0].id < world.people[$1].id }
            tied.shuffle(using: &world.rng)
            return tied
        }
    }

    /// Record the actual choice, not the separate pre-midnight tax forecast.
    func planMorningFoodWages() {
        let ids = world.people.filter {
            !$0.isDead && ($0.job?.kind == .teacher || $0.job?.kind == .builder)
        }.map(\.id).sorted()
        world.morningFoodWagePlan = .init(day: world.day, personIDs: ids)
    }

    /// A claim on stock, not a transfer: breakfast can consume it and the
    /// 18:00 allocation applies the actual priority and whole-wage rules.
    var morningFoodWageReservation: Int {
        guard world.strictness != .extremelyStrict,
              world.minute >= Balance.queenBreakfastMinute, world.minute < Balance.dinnerMinute,
              world.morningFoodWagePlan?.day == world.day else { return 0 }
        return min(max(0, world.queenFood), outstandingPlannedFoodWages)
    }

    enum QueenFoodUse {
        case breakfast, dinner, wage, other
    }

    /// Only non-meal, non-wage withdrawals must leave the morning claim
    /// untouched. Meals retain D-305's explicit breakfast and dinner priority.
    @discardableResult
    func withdrawQueenFood(_ requested: Int, for use: QueenFoodUse) -> Int {
        let held = use == .other ? morningFoodWageReservation : 0
        let amount = min(max(0, requested), max(0, world.queenFood - held))
        if amount > 0, consumeQueenFood(amount) == nil {
            world.simulationError = "Cannot consume food from the main building."
            return 0
        }
        return amount
    }

    var outstandingPlannedFoodWages: Int {
        guard world.strictness != .extremelyStrict else { return 0 }
        let ids: Set<ID>
        if let plan = world.morningFoodWagePlan, plan.day == world.day {
            ids = Set(plan.personIDs)
        } else if world.workStateDay == world.day && world.minute >= Balance.breakfastMinute {
            // Legacy saves did not persist the morning plan.
            ids = Set(world.people.compactMap { person in
                person.job?.kind == .teacher || person.job?.kind == .builder ? person.id : nil
            })
        } else {
            // D-604 claims remain due even before today's jobs are planned.
            ids = []
        }
        let paid = Set(world.foodWagePaidIDs ?? [])
        if !(world.divineBuilderWageClaims ?? []).isEmpty {
            let claims = (world.divineBuilderWageClaims ?? []).filter { claim in
                !claim.paid && claim.dueDay <= world.day &&
                    world.people.contains { $0.id == claim.personID && !$0.isDead }
            }
            let planned = world.people.filter { person in
                ids.contains(person.id) && !paid.contains(person.id) && !person.isDead &&
                    (person.job?.kind == .teacher || person.job?.kind == .builder) &&
                    !(world.divineBuilderWageClaims ?? []).contains {
                        $0.personID == person.id && $0.workDay == world.day
                    }
            }.count
            let (count, countOverflow) = planned.addingReportingOverflow(claims.count)
            let (amount, amountOverflow) = count.multipliedReportingOverflow(by: Balance.foodWage)
            return countOverflow || amountOverflow ? Int.max : amount
        }
        return world.people.filter {
            ids.contains($0.id) && !paid.contains($0.id) && !$0.isDead &&
                ($0.job?.kind == .teacher || $0.job?.kind == .builder)
        }.count * Balance.foodWage
    }

    var queenPrioritizesMarketFood: Bool {
        world.queenFood < Balance.mealsPerDay *
            (outstandingPlannedFoodWages + Balance.queenFoodPerDay / Balance.mealsPerDay)
    }

    /// Estimate unpaid food wages using only stock present before midnight;
    /// this fixes tax exemptions for the whole day (D-241/D-245/D-249).
    func forecastUnpaidWages(for day: Int) -> Set<ID> {
        let planner = provisionalWagePlan(for: day)
        // The provisional assignment is not an actual choice. Only random
        // draws used to decide the real tax exemptions belong to the save.
        planner.world.rng = world.rng
        let unpaid = planner.unpaidWagesForPlannedJobs()
        world.rng = planner.world.rng
        return unpaid
    }

    func provisionalWagePlan(for day: Int) -> GameEngine {
        var estimate = world
        estimate.day = day
        estimate.minute = 1
        if day > world.day {
            estimate.foodWageCredits = []
            estimate.foodWagePaidIDs = []
            if world.productSalesToday?.day == world.day {
                estimate.productSalesYesterday = world.productSalesToday
                estimate.productStockYesterday = .init(day: world.day, amounts: productStocks())
            } else {
                estimate.productSalesYesterday = nil
                estimate.productStockYesterday = nil
            }
        }
        let planner = GameEngine(world: estimate)
        planner.world.minute = 0
        planner.assignJobs(forecast: true)
        // Assignment can reserve resources on the copy; the wage forecast
        // must use actual stock available before midnight, not those reserves.
        planner.world.houses = world.houses
        planner.world.queenFood = world.queenFood
        return planner
    }

    func unpaidWagesForPlannedJobs() -> Set<ID> {
        let candidates = world.people.indices.filter {
            let person = world.people[$0]
            return !person.isDead &&
                (person.job?.kind == .teacher || person.job?.kind == .builder) &&
                world.houses.contains(where: { $0.id == person.homeID })
        }
        if (world.divineBuilderWageClaims ?? []).contains(where: { !$0.paid && $0.dueDay <= world.day }) {
            // Project the same whole-wage and donor allocation as payment.
            // This copy never commits food, taxes, prohibitions, or jobs.
            let estimate = GameEngine(projecting: world)
            estimate.world.minute = Balance.dinnerMinute
            let candidateSet = Set(candidates)
            for i in estimate.world.people.indices {
                estimate.world.people[i].workedToday = candidateSet.contains(i)
            }
            estimate.payWagesWithDivineBuilderClaims(projecting: true)
            world.rng = estimate.world.rng
            let paid = Set(estimate.world.foodWagePaidIDs ?? [])
            return Set(candidates.compactMap { index in
                let id = world.people[index].id
                return paid.contains(id) ? nil : id
            })
        }
        guard world.strictness == .extremelyStrict else {
            var available = max(0, world.queenFood)
            if world.strictness == .veryStrict {
                available = max(0, available - Balance.queenFoodPerDay / Balance.mealsPerDay)
            }
            let payable = available / Balance.foodWage
            if payable == 0 { return Set(candidates.map { world.people[$0].id }) }
            if payable >= candidates.count { return [] }
            let ordered = wagePriorityOrder(candidates)
            return Set(ordered.dropFirst(payable).map { world.people[$0].id })
        }

        let credits = world.foodWageCredits ?? []
        var stocks = Dictionary(uniqueKeysWithValues: world.houses.map { house in
            let credited = credits.first(where: { $0.houseID == house.id })?.amount ?? 0
            return (house.id, max(0, house.food - credited))
        })
        if !candidates.contains(where: { index in
            let homeID = world.people[index].homeID
            return world.houses.filter { $0.id != homeID }.reduce(0) { $0 + (stocks[$1.id] ?? 0) } >= Balance.foodWage
        }) {
            return Set(candidates.map { world.people[$0].id })
        }
        let ordered = wagePriorityOrder(candidates)
        var unpaid = Set<ID>()
        for recipient in ordered {
            guard let homeID = world.people[recipient].homeID else { continue }
            let eligible = world.houses.filter { $0.id != homeID }.map(\.id).sorted()
            let total = eligible.reduce(0) { $0 + (stocks[$1] ?? 0) }
            guard total >= Balance.foodWage else {
                unpaid.insert(world.people[recipient].id)
                continue
            }
            let ranks = Set(eligible.map { stocks[$0] ?? 0 }).sorted(by: >)
            let donors = ranks.flatMap { rank -> [ID] in
                var tied = eligible.filter { (stocks[$0] ?? 0) == rank }.sorted()
                tied.shuffle(using: &world.rng)
                return tied
            }
            var left = Balance.foodWage
            for donor in donors {
                let amount = min(left, stocks[donor] ?? 0)
                stocks[donor, default: 0] -= amount
                left -= amount
                if left == 0 { break }
            }
        }
        return unpaid
    }

    /// Apply the once-per-day assessment after midnight residence changes.
    /// The recorded original house is used if an exempt worker is later paid.
    func assessHousingTaxIfNeeded(forecast: Set<ID>? = nil) {
        guard world.housingTaxAssessedDay != world.day else { return }
        let unpaidWages = forecast ?? forecastUnpaidWages(for: world.day)
        var assessments: [World.HousingTaxAssessment] = []
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            let adults = world.people.filter {
                !$0.isDead && $0.kind == .adult && $0.homeID == house.id
            }.sorted { $0.id < $1.id }
            var due = 0
            for adult in adults {
                let exempt = unpaidWages.contains(adult.id)
                assessments.append(.init(personID: adult.id, houseID: house.id, wageExempt: exempt))
                if !exempt { due += 1 }
            }
            collectHousingTax(houseID: house.id, amount: due)
        }
        world.housingTaxAssessments = assessments
        world.housingTaxExemptionsResolved = true
        world.housingTaxAssessedDay = world.day
        world.foodWagePaidIDs = []
        world.foodWageCredits = []
    }

    /// Charge an exempt worker's deferred tax to the house they occupied at
    /// 00:00, even if they have moved since (D-248).
    func collectDeferredWageTax(for personID: ID) {
        guard let assessment = world.housingTaxAssessments?.first(where: {
            $0.personID == personID && $0.wageExempt
        }), world.houses.contains(where: { $0.id == assessment.houseID }) else { return }
        collectHousingTax(houseID: assessment.houseID, amount: 1)
    }

    /// A house is vacant only when nobody is assigned, not when residents travel.
    func updateVacantHouses() {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        var collapsed = false
        for i in world.houses.indices.reversed() {
            let id = world.houses[i].id
            if world.people.contains(where: { !$0.isDead && $0.homeID == id }) {
                if world.houses[i].vacantSince != nil {
                    world.houses[i].occupiedSince = now
                }
                world.houses[i].vacantSince = nil
                continue
            }
            world.houses[i].occupiedSince = nil
            if world.houses[i].vacantSince == nil { world.houses[i].vacantSince = now }
            guard let since = world.houses[i].vacantSince, now - since >= Balance.houseVacancyMinutes else { continue }
            let house = world.houses[i]
            let wool = house.wool ?? 0
            let queenWool = world.queenWool ?? 0
            let (combinedWool, woolOverflow) = queenWool.addingReportingOverflow(wool)
            guard wool >= 0, queenWool >= 0, !woolOverflow else {
                world.simulationError = "Cannot transfer wool from collapsing house \(house.id)."
                return
            }
            guard let food = houseFoodInventory(at: i), addFood(food) else {
                world.simulationError = "Cannot transfer food from collapsing house \(house.id)."
                return
            }
            world.houses.remove(at: i)
            for c in world.cats.indices where world.cats[c].homeID == house.id {
                world.cats[c].position = house.position
            }
            world.queenWood += house.wood
            world.queenIron += house.iron
            world.queenStone += house.stone
            world.queenGoods += house.goods
            world.queenWool = combinedWool
            for item in house.identifiedGoods ?? [] {
                adjustProducts(&world.queenIdentifiedGoods, product: item.product, amount: item.quantity)
            }
            world.queenNails += house.nails
            world.queenBricks += house.bricks
            world.queenFences += (house.farmItems ?? []).filter { $0 == .fence }.count
            world.queenGrindingStones += (house.farmItems ?? []).filter { $0 == .grindingStone }.count
            world.queenTools.append(contentsOf: house.tools)
            world.queenEarned += house.budget
            emit(.buildingCollapse, severity: .high, details: [
                EventFact(key: "building", text: house.name, number: house.level, entityID: house.id),
                EventFact(key: "buildingType", text: BuildingType.house.rawValue, number: nil, entityID: nil)
            ])
            collapsed = true
        }
        if collapsed { assignCats(createMissing: false) }
    }
}
