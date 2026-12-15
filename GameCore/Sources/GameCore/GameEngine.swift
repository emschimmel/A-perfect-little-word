/// Reasons a D-494 player-requested cat could not be added.
public enum AddCatError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case houseNotFound
    case houseFull
    case nameUnavailable
    case idExhausted
}

/// Advances the clock, work and meal subset of the D-397 event order.
public final class GameEngine {
    public internal(set) var world: World
    var visitorActionRunning = false
    var stagingFarmInterruption = false
    private struct ImmigrationLanguageOptions {
        let available: [String]
        let selected: String
    }
    private var immigrationLanguageOptions: ImmigrationLanguageOptions?

    public init(world: World) {
        self.world = world
        validateJourneyPaces()
        migrateCastleStable()
        migrateFarmTypes()
        keepBroodingFamiliesInside()
        // Older saves can contain the superseded one-hour D-390 delay.
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        for i in self.world.people.indices {
            if let until = self.world.people[i].slipDelayUntil {
                self.world.people[i].slipDelayUntil = min(until, now + Balance.slipTravelDelayMinutes)
            }
        }
        if self.world.minute == 0 {
            assessHousingTaxIfNeeded()
        }
    }

    var departureMinute: Int {
        Balance.departureMinute - (WorldCalendar.season(day: world.day) == .winter ? Balance.winterDepartureMarginMinutes : 0)
    }
    public convenience init(seed: UInt64, language: NameLanguage = .english) {
        self.init(world: World(seed: seed, language: language))
    }

    /// D-595: a saved journey pace is either absent (pre-D-595, D-392 pace) or
    /// positive and finite. Never rewrite it; reject a corrupt value instead.
    private func validateJourneyPaces() {
        func valid(_ pace: Double?) -> Bool { pace.map { $0.isFinite && $0 > 0 } ?? true }
        let journeys = world.people.map(\.journey) +
            [world.queenMarketTrip?.journey, world.queenVisitTrip?.journey, world.queenVisitTrip?.returnJourney]
        let animalJourneys = world.cats.map(\.journey) + world.mice.map(\.journey)
        let chickenPaces = world.coops.flatMap { $0.foragingGroups ?? [] }.map(\.movedPace)
        guard journeys.allSatisfy({ valid($0?.walkingMinutesPerHouseWidth) }),
              animalJourneys.allSatisfy({ valid($0?.walkingMinutesPerHouseWidth) }),
              chickenPaces.allSatisfy(valid) else {
            world.simulationError = "Saved movement pace is invalid."
            return
        }
    }

    private func migrateCastleStable() {
        guard world.castleStable == nil else { return }
        let idCount = ID(Balance.stableHorseCount + 1)
        guard world.nextID > 0, world.nextID <= ID.max - idCount else {
            world.simulationError = "Cannot allocate castle stable identifiers."
            return
        }
        let horseIDs = (0..<Balance.stableHorseCount).map { world.nextID + ID($0) }
        world.castleStable = .init(horseIDs: horseIDs,
                                   keeperID: world.nextID + ID(Balance.stableHorseCount))
        world.nextID += idCount
    }

    public var snapshot: WorldSnapshot { world.snapshot() }

    public func setQueenStrictness(_ level: QueenStrictness) {
        guard !world.gameOver else { return }
        world.strictness = level
        evaluateChildInterventions()
    }

    @discardableResult
    public func setImmigrationEnabled(_ enabled: Bool) -> Bool {
        guard !world.gameOver, world.failure == nil else { return false }
        return setImmigrationSchedulingEnabled(enabled)
    }

    @discardableResult
    public func setImmigrationLanguageOptions(available: [String], selected: String) -> Bool {
        let normalized = Array(Set(available.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty })).sorted()
        guard normalized.count > 1,
              normalized.contains(where: { Self.baseLanguageCode($0) == Self.baseLanguageCode(selected) }) else {
            return false
        }
        immigrationLanguageOptions = ImmigrationLanguageOptions(available: normalized, selected: selected)
        return true
    }

    func randomImmigrantLanguage(using rng: inout SplitMix64) -> String? {
        guard let options = immigrationLanguageOptions else { return nil }
        let selectedBase = Self.baseLanguageCode(options.selected)
        let candidates = options.available.filter { Self.baseLanguageCode($0) != selectedBase }
        guard !candidates.isEmpty else { return nil }
        return candidates[Int.random(in: candidates.indices, using: &rng)]
    }

    private static func baseLanguageCode(_ identifier: String) -> String {
        identifier.replacingOccurrences(of: "_", with: "-")
            .split(separator: "-", maxSplits: 1)
            .first
            .map(String.init)?
            .lowercased() ?? identifier.lowercased()
    }

    /// Set a D-417 risk step. Invalid values and unknown houses are rejected.
    @discardableResult
    public func setGeneralRisk(_ level: Int) -> Bool {
        guard (0...Balance.riskMaximum).contains(level), !world.gameOver else { return false }
        world.generalRiskLevel = level
        return true
    }

    @discardableResult
    public func setHouseholdRisk(houseID: ID, _ level: Int) -> Bool {
        guard (0...Balance.riskMaximum).contains(level), !world.gameOver,
              let index = world.houses.firstIndex(where: { $0.id == houseID }) else { return false }
        world.houses[index].riskLevel = level
        return true
    }

    /// Advances in-game minutes, stopping immediately at game over (D-151).
    /// A zero or negative request does not change the state.
    @discardableResult
    public func advance(minutes: Int) -> WorldSnapshot {
        guard minutes > 0, !world.gameOver, world.failure == nil else { return snapshot }
        world.newEvents = []
        if world.coopScheduledDay != world.day { startCoopDay() }
        updateVacantHouses()
        var remaining = minutes
        while remaining > 0 && !world.gameOver && world.failure == nil {
            world.minute += 1
            remaining -= 1
            advanceVisitorCraftingMinute()
            advanceCastleBridge()
            advanceDivineCraftMinute()
            advanceDivineGatheringMinute()
            advanceDivineFarmMinute()
            if world.minute >= Balance.firstWeatherChangeMinute &&
               (world.minute - Balance.firstWeatherChangeMinute) % Balance.weatherChangeMinutes == 0 {
                applyWinterSlips()
            }
            if world.minute == Balance.queenBreakfastMinute {
                let portion = Balance.queenFoodPerDay / Balance.mealsPerDay
                withdrawQueenFood(portion, for: .breakfast)
            }
            if (world.minute > Balance.dinnerMinute || world.minute <= departureMinute),
               world.people.contains(where: {
                   !$0.isDead && $0.journey?.purpose == .home &&
                       (($0.job?.kind == .market && $0.job?.finished == true) ||
                        $0.visitorReturningHome == true)
               }) {
                advanceWorkMinute(returnsOnly: true)
            }
            if world.minute == Balance.minutesPerDay {
                world.minute = Balance.minutesPerDay - 1
                let unpaidWageForecast = forecastUnpaidWages(for: world.day + 1)
                endWorkDay()
                let completedProductStock = world.productSalesToday?.day == world.day
                    ? World.ProductStockDay(day: world.day, amounts: productStocks()) : nil
                let pending = (world.marketDays ?? []).compactMap { day -> World.MarketDay? in
                    let offers = day.offers.filter { offer in
                        world.people.contains {
                            $0.id == offer.sellerID && !$0.isDead && $0.job?.kind == .market &&
                                $0.job?.finished == true && $0.journey?.purpose == .home
                        }
                    }
                    guard !offers.isEmpty else { return nil }
                    return World.MarketDay(buildingID: day.buildingID, closeMinute: 0,
                                           offers: offers, queenArrival: nil, queenReturn: nil,
                                           queenShoppingDone: true)
                }
                finishMarketDay()
                if !pending.isEmpty { world.marketDays = pending }
                finishFirstMarketWork()
                finishBuildingUseDay()
                finishFarmCareDay()
                finishConstructionDay()
                world.queenSpentToday = 0
                world.productSalesYesterday = world.productSalesToday?.day == world.day ? world.productSalesToday : nil
                world.productStockYesterday = completedProductStock
                world.productSalesToday = .init(day: world.day + 1, amounts: [])
                world.day += 1
                world.minute = 0
                world.morningFoodWagePlan = nil
                updateVacantHouses()
                world.dailyDataDay = world.day
                for i in world.people.indices {
                    world.people[i].earnedYesterday = world.people[i].earnedToday
                    world.people[i].earnedToday = 0
                    world.people[i].productionToday = []
                    world.people[i].schoolAttendedToday = false
                    if world.people[i].residentFarmSettlement != nil {
                        world.people[i].workedToday = false
                        world.people[i].collectedToday = 0
                        world.people[i].collectedKind = nil
                    }
                }
                expireTools()
                replenishObjects()
                startCoopDay()
                resolveChildMoves()
                resolveFamilyMoves()
                resolveAdultMoves()
                evaluateChildInterventions()
                resolveChildMoves()
                updateChildSafety(resolveAdoption: true)
                if !world.gameOver, world.failure == nil,
                   world.immigrationNextArrivalDay == world.day {
                    switch completeScheduledImmigrationArrival() {
                    case .success:
                        break
                    case .failure(.noBuildingSite) where world.day < Int.max:
                        world.immigrationNextArrivalDay = world.day + 1
                    case .failure(let error):
                        world.simulationError = "Immigration could not be completed: \(error)"
                    }
                }
                if !world.gameOver, world.failure == nil { checkBirths(); evaluateChildInterventions() }
                if !world.gameOver, world.failure == nil { assessHousingTaxIfNeeded(forecast: unpaidWageForecast) }
                scheduleFirstMarketIfNeeded()
            } else if world.minute == Balance.breakfastMinute {
                meal(isBreakfast: true, queenAlreadyFed: true)
                if !world.gameOver {
                    for i in world.people.indices where world.people[i].divineSleeping == true &&
                        world.people[i].position == nil && world.people[i].journey == nil {
                        world.people[i].divineSleeping = nil
                    }
                    prepareFirstMarket()
                    assignJobs()
                    planMorningFoodWages()
                }
            } else if world.minute == departureMinute {
                startJourneys()
                reconcileFoodWageCredits()
                releaseDepartingMarketSellers()
            } else if world.minute > departureMinute && world.minute <= Balance.dinnerMinute {
                if world.minute == Balance.workStartMinute {
                    applyDeferredResidentWorkOrders()
                }
                releaseDepartingMarketSellers()
                let farmArrivals = prepareFarmArrivals()
                if !farmArrivals.isEmpty { allocateWorkplaceTools() }
                advanceFarmWorkMinute(arrivals: farmArrivals)
                advanceWorkMinute()
                allocateWorkplaceTools()
                advanceQueenVisit()
                if world.queenVisitTrip?.day != world.day || world.queenVisitTrip?.phase == .done {
                    advanceQueenMarketTravel()
                }
                advanceMarketMinute()
                finishQueenMarketMinute()
                if world.minute == Balance.dinnerMinute {
                    payWagesAndQueenDinner()
                    world.morningFoodWagePlan = nil
                    meal(isBreakfast: false, queenAlreadyFed: true)
                }
            }
            if !world.gameOver {
                advanceQueenCourt(); advanceJester(); advanceCoops(); advanceAnimals()
                reconcileFoodWageCredits()
                updateChildSafety(resolveAdoption: false); updateVacantHouses()
            }
            if !world.gameOver && world.minute > Balance.dinnerMinute {
                retryUnpaidFoodWagesIfFundable()
            }
            if !world.gameOver, var prohibitions = world.foodWageProhibitions, !prohibitions.isEmpty {
                liftFundableFoodWageProhibitions(&prohibitions)
                world.foodWageProhibitions = prohibitions
            }
        }
        return snapshot
    }

    func delayedBySlip(_ person: World.Person) -> Bool {
        guard let until = person.slipDelayUntil else { return false }
        return (world.day - 1) * Balance.minutesPerDay + world.minute < until
    }

    // Food credited as wages cannot exceed what remains in the household.
    // Reconcile after withdrawals before subsequent food arrivals, so newly
    // delivered food is not mistaken for an earlier wage.
    private func reconcileFoodWageCredits() {
        guard var credits = world.foodWageCredits else { return }
        for i in credits.indices {
            let food = world.houses.first { $0.id == credits[i].houseID }?.food ?? 0
            credits[i].amount = min(max(0, credits[i].amount), max(0, food))
        }
        world.foodWageCredits = credits
    }

    // D-390: roll for each adult outdoors at each weather change in worker-ID order.
    func applyWinterSlips() {
        let conditions = WorldCalendar.conditions(seed: world.seed, day: world.day, minute: world.minute)
        guard conditions.slipChance > 0 else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, person.kind == .adult, let position = person.position,
                  let job = person.job, !job.finished || person.journey != nil else { continue }
            let inside = person.journey == nil && world.buildings.contains { $0.id == job.buildingID && $0.position == position && ![.farmPlants, .farmAnimals, .market].contains($0.type) }
            guard !inside, world.rng.nextUnit() < conditions.slipChance else { continue }
            let absoluteMinute = (world.day - 1) * Balance.minutesPerDay + world.minute
            let delay = person.journey == nil ? 0 : Balance.slipTravelDelayMinutes
            if delay > 0 {
                world.people[i].slipDelayUntil = max(absoluteMinute, person.slipDelayUntil ?? absoluteMinute) + delay
            }
            // D-427 Q22: a slip has normal severity.
            emit(.slippedOnIce, severity: .normal, person: person, details: [
                EventFact(key: "temperature", text: nil, number: conditions.temperature, entityID: nil),
                EventFact(key: "delayMinutes", text: nil, number: delay, entityID: nil),
                EventFact(key: "x", text: nil, number: position.x, entityID: nil),
                EventFact(key: "y", text: nil, number: position.y, entityID: nil)])
        }
    }

    private func meal(isBreakfast: Bool, queenAlreadyFed: Bool = false) {
        // Queen consumes any partial portion; she cannot die (D-173).
        let queenPortion = Balance.queenFoodPerDay / Balance.mealsPerDay
        if !queenAlreadyFed { withdrawQueenFood(queenPortion, for: isBreakfast ? .breakfast : .dinner) }
        var served = Set<ID>()
        if !isBreakfast {
            for index in world.people.indices where !world.people[index].isDead &&
                world.people[index].visitorReturningHome == true &&
                world.people[index].divineSleeping != true &&
                world.people[index].journey?.purpose == .home {
                world.people[index].visitorDeferredDinnerDay = world.day
            }
        }
        for houseIndex in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            let residents = world.people.indices.filter {
                !world.people[$0].isDead && world.people[$0].homeID == world.houses[houseIndex].id
                    && world.people[$0].job?.divineCraft == nil
                    && world.people[$0].job?.divineGathering == nil
                    && !(world.people[$0].divineSleeping == true &&
                         (world.people[$0].position != nil || world.people[$0].journey != nil))
                    && (isBreakfast || world.people[$0].visitorDeferredDinnerDay != world.day)
            }.sorted { world.people[$0].id < world.people[$1].id }
            func portion(_ index: Int) -> Int {
                if world.people[index].kind == .adult { return Balance.adultFoodPerDay / Balance.mealsPerDay }
                return isBreakfast ? Balance.childBreakfastFood : Balance.childDinnerFood
            }
            var order = residents
            let total = residents.reduce(0) { $0 + portion($1) }
            if total > world.houses[houseIndex].food {
                // D-161: rank by missed meals, shuffle only equal-priority groups.
                let ranks = Set(residents.map { world.people[$0].missedMeals }).sorted(by: >)
                order = ranks.flatMap { rank -> [Int] in
                    var tied = residents.filter { world.people[$0].missedMeals == rank }
                    tied.shuffle(using: &world.rng)
                    return tied
                }
            }
            for index in order {
                let amount = portion(index)
                if world.houses[houseIndex].food >= amount {
                    world.houses[houseIndex].food -= amount
                    served.insert(world.people[index].id)
                }
            }
            if !isBreakfast && !residents.isEmpty {
                let conditions = WorldCalendar.conditions(seed: world.seed, day: world.day, minute: world.minute)
                // Independent deterministic stream: presentation must not change meal
                // priority or any other gameplay randomness. The result is saved.
                var choice = SplitMix64.derived(seed: world.seed ^ 0x4449_4E4E_4552, world.day,
                                                Int(world.houses[houseIndex].id))
                let location: DinnerLocation = Self.canDineOutside(conditions) && Bool.random(using: &choice)
                    ? .garden : .diningRoom
                world.houses[houseIndex].dinner = .init(
                    day: world.day, location: location,
                    servedPersonIDs: residents.map { world.people[$0].id }.filter { served.contains($0) })
            }
        }
        reconcileFoodWageCredits()
        // Evaluate all deaths and notifications in stable worker ID order (D-397).
        for index in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[index].isDead else { continue }
            if !isBreakfast && world.people[index].visitorDeferredDinnerDay == world.day { continue }
            applyMealOutcome(index, served: served.contains(world.people[index].id))
            if world.gameOver { return }
        }
    }

    private func applyMealOutcome(_ index: Int, served: Bool) {
        if served {
            if world.people[index].missedMeals > 0 {
                world.people[index].missedMeals = 0
                emit(.starvationRecovery, severity: .normal, person: world.people[index])
            }
            return
        }
        world.people[index].missedMeals += 1
        let person = world.people[index]
        if person.missedMeals >= Balance.fatalMissedMeals {
            let originalHome = world.people[index].homeID
            if person.job?.kind == .market, person.job?.finished == true,
               person.journey?.purpose == .home,
               let offer = world.allMarketOffers.first(where: { $0.sellerID == person.id }) {
                world.people[index].homeID = offer.houseID
            }
            handleDeathInventory(index)
            world.people[index].homeID = originalHome
            world.people[index].isDead = true
            settleMarketReservationOnDeath(for: world.people[index].id)
            emit(.villagerDeath, severity: .critical, person: person, cause: "starvation")
            if world.people.allSatisfy(\.isDead) {
                world.gameOver = true
                emit(.gameOver, severity: .critical)
            }
        } else {
            emit(.starvationWarning, severity: .high, person: person, count: person.missedMeals)
        }
    }

    func serveDeferredVisitorDinner(_ index: Int) {
        guard world.people[index].visitorDeferredDinnerDay != nil, !world.people[index].isDead,
              let house = world.houses.firstIndex(where: { $0.id == world.people[index].homeID }) else { return }
        // TODO(design): clarify priority and ordering if a deferred dinner
        // overlaps another meal or several residents arrive at once.
        let portion = world.people[index].kind == .adult
            ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childDinnerFood
        let served = world.houses[house].food >= portion
        if served { world.houses[house].food -= portion }
        world.people[index].visitorDeferredDinnerDay = nil
        reconcileFoodWageCredits()
        applyMealOutcome(index, served: served)
    }

    static func canDineOutside(_ conditions: WorldCalendar.Conditions) -> Bool {
        conditions.temperature > Balance.dinnerOutdoorMinimumExclusiveCelsius &&
            conditions.weather != .rain && conditions.weather != .storm
    }

    func buildingFacts(_ building: World.Building) -> [EventFact] {
        [EventFact(key: "building", text: building.name, number: nil, entityID: building.id),
         EventFact(key: "buildingType", text: building.type.rawValue, number: nil, entityID: nil),
         EventFact(key: "level", text: nil, number: building.level, entityID: nil)]
    }

    func emit(_ kind: EventKind, severity: EventSeverity, person: World.Person? = nil,
                      count: Int? = nil, cause: String? = nil, skill: Skill? = nil,
                      details: [EventFact] = []) {
        var facts = details
        if let person {
            facts.append(EventFact(key: "subject", text: person.name, number: nil, entityID: person.id))
            if let house = world.houses.first(where: { $0.id == person.homeID }) {
                facts.append(EventFact(key: "house", text: house.name, number: nil, entityID: house.id))
            }
            if let point = person.position {
                facts.append(EventFact(key: "locationX", text: nil, number: point.x, entityID: nil))
                facts.append(EventFact(key: "locationY", text: nil, number: point.y, entityID: nil))
            }
        }
        if let count {
            let key = kind == .starvationWarning ? "missedMeals" : (kind == .gatheringChest ? "amount" : "level")
            facts.append(EventFact(key: key, text: nil, number: count, entityID: nil))
        }
        if let skill { facts.append(EventFact(key: "skill", text: skill.rawValue, number: nil, entityID: nil)) }
        if let cause { facts.append(EventFact(key: "cause", text: cause, number: nil, entityID: nil)) }
        let eventSeverity: EventSeverity
        switch kind {
        case .catCatchesMouse, .mouseAppearsOrDies, .buildingWorkStarted, .marketTrade, .jobOrStudyAssignment, .catAssignedOrRehomed, .coopLifecycle: eventSeverity = .low
        case .queenIntervention: eventSeverity = .high
        default: eventSeverity = severity
        }
        let event = GameEventView(id: world.nextID, day: world.day, minuteOfDay: world.minute,
                                  kind: kind, defaultSeverity: eventSeverity, facts: facts)
        world.nextID += 1
        world.events.append(event)
        world.newEvents.append(event)
    }
}
