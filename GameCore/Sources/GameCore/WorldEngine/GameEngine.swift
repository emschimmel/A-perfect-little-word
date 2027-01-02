import Foundation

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
    public private(set) var visitorHotelMigrationFailure: String?
    public private(set) var skillMigrationFailure: String?
    public private(set) var constructionMigrationFailure: String?
    // Transient only; never included in World or a saved game.
    var outdoorWalkPlacementMap: (map: OutdoorWalkMap, worldState: Data)?
    // Transient route memoization; keyed by the current building/obstacle layout.
    var chickenNestRouteBlocked: Set<GridPoint>?
    var chickenNestRoutes: [ChickenNestRouteKey: GridRoute.Route] = [:]
    var chickenNestUnreachable: Set<ChickenNestRouteKey> = []
    var cachedRouteBlocked: Set<GridPoint>?
    var cachedRouteRoads: Set<GridPoint>?
    var cachedFairRouteSite: FairSite?
    var cachedFairRouteCells: Set<GridPoint> = []
    var cachedRoutes: [WorldRouteKey: GridRoute.Route] = [:]
    var cachedUnreachableRoutes: Set<WorldRouteKey> = []
    var cachedBusRoute: BusRoute.Cache?
    var scavengerPlacementProof: ScavengerPlacementProof?
    var scavengerBoundaryLastAttempt: (worldState: Data, day: ScavengerHuntDayState)?
    var visitorActionRunning = false
    // A caller explicitly enables local trips, including during multiplayer
    // under D-925; an active trip cannot be disabled partway through.
    var fairResidentSoloEnabled = false
    var fairResidentRidesEnabled = false
    var stagingFarmInterruption = false
    var stagingDivineCraftInterruption = false
    var stagingGatheringInterruption = false
    var stagingOrdinaryBuilderInterruption = false
    var stagingSchoolInterruption = false
    var stagingNormalizedResidentOrder = false
    var stagingHomeArrival = false
    /// D-617: while the divine minute loops run, zero-distance home arrivals
    /// (fraction 0) are only recorded here and settled together afterwards.
    var collectingZeroFractionArrivals = false
    var pendingZeroFractionArrivals: [ID] = []
    /// D-617: market pickups (collecting phase) that reached home this minute,
    /// with their arrival fraction; settled together with the other arrivals.
    var pendingMarketPickups: [(id: ID, elapsed: Double)] = []
    var residentBusStopWindows: [ResidentBusStopWindow] = []
    var newspaperFinishedThisMinute: Set<ID> = []
    // Non-nil only on a disposable D-971 opportunity preview.
    var sameDayReplanOpportunityProbe: [String]? = nil
    /// Residents whose D-617 group arrival finished with an errand still due.
    var errandDueAfterGroup: [ID] = []
    private struct ImmigrationLanguageOptions {
        let available: [String]
        let selected: String
    }
    private var immigrationLanguageOptions: ImmigrationLanguageOptions?

    /// Internal forecasts operate on an already-initialized world copy and
    /// must not assess midnight tax while constructing that copy.
    init(projecting world: World) {
        self.world = world
    }

    /// Stage a fair transaction from this already-initialized engine without
    /// treating it as a save reload. The caller must commit or discard it.
    public func copyForFairTransaction() -> GameEngine {
        let copy = GameEngine(projecting: world)
        copy.fairResidentSoloEnabled = fairResidentSoloEnabled
        copy.fairResidentRidesEnabled = fairResidentRidesEnabled
        copy.visitorActionRunning = visitorActionRunning
        copy.immigrationLanguageOptions = immigrationLanguageOptions
        return copy
    }

    public init(world: World) {
        self.world = world
        if self.world.fairResidentMovementBoundary?.isValid == false {
            self.world.simulationError = "Invalid saved fair resident movement boundary."
        }
        // A saved open setting cannot attest to conditions after a reload.
        // The owner must explicitly set it again; this is not a LAN grant.
        if self.world.fairResidentMovementBoundary != nil {
            self.world.fairResidentMovementBoundary?.stopsNewEntry = true
        }
        recoverGiftedDepartingSellerFailure()
        reconcileFairCalendar()
        migrateKnownFamily()
        migrateSkillProgress()
        if self.world.skillProgressVersion != 1 {
            skillMigrationFailure = self.world.failure ?? "Skill progress migration failed."
        }
        if let deferred = self.world.deferredConstructionProject {
            if self.world.constructionProject?.building.id == deferred.building.id ||
                (self.world.additionalConstructionProjects ?? []).contains(where: {
                    $0.building.id == deferred.building.id
                }) {
                self.world.simulationError = "Duplicate saved construction project."
                constructionMigrationFailure = self.world.simulationError
            } else {
                self.world.additionalConstructionProjects = (self.world.additionalConstructionProjects ?? []) + [deferred]
                self.world.deferredConstructionProject = nil
            }
            let projectIDs = self.world.allConstructionProjects.map(\.building.id) +
                [self.world.firstMarketProject?.building.id].compactMap { $0 }
            if Set(projectIDs).count != projectIDs.count {
                self.world.simulationError = "Duplicate saved construction project."
                constructionMigrationFailure = self.world.simulationError
            }
        }
        if self.world.roadWideningVersion == nil {
            if var migrated = RoadWideningMigration.prepare(self.world) {
                migrated.roadWideningVersion = 2
                self.world = migrated
            } else {
                self.world.simulationError = "Road widening migration could not preserve the saved village and journeys."
            }
        }
        if self.world.schoolLessonTrackingStartedDay == nil {
            if self.world.minute > Balance.workStartMinute {
                let (nextDay, overflow) = self.world.day.addingReportingOverflow(1)
                if overflow {
                    self.world.simulationError = "Cannot establish school attendance tracking day."
                } else {
                    self.world.schoolLessonTrackingStartedDay = nextDay
                }
            } else {
                self.world.schoolLessonTrackingStartedDay = self.world.day
            }
        }
        validateJourneyPaces()
        migrateFruitTrees()
        migrateCastleStable()
        migrateTrainStation()
        migrateMeadows()
        migrateBusService()
        visitorHotelMigrationFailure = migrateVisitorHotel()
        reconcileFairSite()
        validateVisitorBusAction()
        migrateFarmTypes()
        migrateCoopLifecycle()
        migrateFoodInventories()
        recoverLegacyFarmStockFailure()
        migrateMarketPropertyOwnership()
        settleLegacyVisitorCraftingOnLoad()
        migrateCraftedSubtypes()
        keepBroodingFamiliesInside()
        // Older saves can contain the superseded one-hour D-390 delay.
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        for i in self.world.people.indices {
            if let until = self.world.people[i].slipDelayUntil {
                self.world.people[i].slipDelayUntil = min(until, now + Balance.slipTravelDelayMinutes)
            }
        }
        if self.world.minute == 0 && WorldCalendar.isFeastDay(day: self.world.day) {
            _ = prepareFeastDay()
        }
        if self.world.minute == 0 {
            assessHousingTaxIfNeeded()
        }
        self.world.refreshChildWishTracking()
        if self.world.minute % 60 == 0 {
            self.world.refreshMoodTracking() // D-823: hourly fallback tick
        }
        restoreNewspaperForLegacySave()
        reconcileScavengerBoundary()
    }

    var departureMinute: Int {
        Balance.departureMinute - (WorldCalendar.season(day: world.day) == .winter ? Balance.winterDepartureMarginMinutes : 0)
    }
    public convenience init(seed: UInt64, language: NameLanguage = .english, start: GameStartConfiguration = .standard) {
        self.init(world: World(seed: seed, language: language, start: start))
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

    @discardableResult
    public func setFairResidentSoloEnabled(_ enabled: Bool) -> Bool {
        if !enabled && !(world.fairResidentTrips ?? []).isEmpty { return false }
        fairResidentSoloEnabled = enabled
        return true
    }

    public func setFairResidentRidesEnabled(_ enabled: Bool) {
        fairResidentRidesEnabled = enabled
    }

    public func setQueenFocus(_ focus: QueenFocus) {
        guard !world.gameOver, world.failure == nil else { return }
        world.queenFocus = focus
    }

    public func setQueenStrictness(_ level: QueenStrictness) {
        guard !world.gameOver, world.failure == nil else { return }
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
        guard visitorHotelMigrationFailure == nil else { return snapshot }
        guard minutes > 0, !world.gameOver, world.failure == nil else { return snapshot }
        world.newEvents = []
        if WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) {
            guard prepareFeastDay() else { return snapshot }
            releaseDepartingMarketSellers()
            if world.failure != nil { return snapshot }
        }
        if world.coopScheduledDay != world.day {
            startCoopDay()
            beginChickenNestVisitsAtCurrentTime()
        }
        else { migrateChickenNestSchedulesIfNeeded() }
        updateVacantHouses()
        var remaining = minutes
        while remaining > 0 && !world.gameOver && world.failure == nil {
            prepareEarlyBreakfastPlan()
            if world.failure != nil { break }
            advanceBusMinute()
            if world.failure != nil { break }
            world.minute += 1
            remaining -= 1
            newspaperFinishedThisMinute = []
            updateNewspaperPublication()
            advanceNewspaperFoodTrips()
            if world.failure != nil { break }
            expireVisitorHotelBooking()
            guard let preparation = prepareSimulationMinute() else { break }
            departForPlannedBusCommutes()
            if world.failure != nil { break }
            if world.minute >= Balance.firstWeatherChangeMinute &&
               (world.minute - Balance.firstWeatherChangeMinute) % Balance.weatherChangeMinutes == 0 {
                applyWinterSlips()
            }
            if world.minute == Balance.queenBreakfastMinute {
                let feastMealBought = WorldCalendar.isFeastDay(day: world.day) &&
                    purchaseFeastMeal(buyerID: world.main.id, buyerHouseID: nil,
                                      meal: .breakfast, foodPoints: Balance.queenFoodPerDay,
                                      queenBuyer: true)
                if !feastMealBought {
                    let portion = Balance.queenFoodPerDay / Balance.mealsPerDay
                    withdrawQueenFood(portion, for: .breakfast)
                }
            }
            if WorldCalendar.isFeastDay(day: world.day),
               world.minute >= Balance.restaurantCloseMinute {
                purchaseFeastGoodsForQueen()
                if world.failure != nil { break }
            }
            // A session ending exactly at closing settles before its employee
            // starts the return journey (D-724).
            if world.minute == Balance.restaurantCloseMinute {
                advanceRestaurantDinnerSessions()
                if world.failure != nil || world.gameOver { break }
            }
            let earlyWorkMinuteRuns = world.earlyDepartureDay == world.day &&
                !earlyDepartureResidentIDs().isEmpty &&
                world.minute > Balance.earliestHouseholdDepartureMinute &&
                world.minute < departureMinute
            // The full early work pass also advances bus trips and returns.
            // Never advance those travellers twice in the same minute.
            if !earlyWorkMinuteRuns &&
                (preparation.returnsOnlyRuns || ((world.minute > Balance.dinnerMinute || world.minute <= departureMinute) &&
                 world.people.contains(where: {
                     !$0.isDead && $0.journey?.purpose == .home &&
                         (($0.job?.kind == .market && $0.job?.finished == true) ||
                          $0.visitorReturningHome == true)
                 }))) {
                advanceWorkMinute(returnsOnly: true)
                if world.failure != nil || world.gameOver { break }
            }
            advanceFairResidentTrips()
            if let site = world.fairSiteReservation { world.updateFairSecondStallOpening(site: site) }
            if world.failure != nil || world.gameOver { break }
            if world.minute == Balance.minutesPerDay {
                if !finishDayAndStartNext() { break }
            } else if world.minute == Balance.earliestHouseholdBreakfastMinute,
                      world.earlyBreakfastPlanDay == world.day,
                      !earlyBreakfastHouseholdIDs().isEmpty {
                meal(isBreakfast: true, queenAlreadyFed: true,
                     householdIDs: earlyBreakfastHouseholdIDs())
            } else if world.minute == Balance.breakfastMinute {
                if !startBreakfastAndWork() { break }
                let earlyResidents = earlyDepartureResidentIDs()
                if !earlyResidents.isEmpty {
                    startJourneys(onlyResidentIDs: earlyResidents)
                    if world.failure != nil { break }
                }
            } else if world.minute == departureMinute {
                let earlyResidents = earlyDepartureResidentIDs()
                let regularResidents = earlyResidents.isEmpty ? nil : Set(world.people
                    .filter { !$0.isDead && $0.job != nil && !earlyResidents.contains($0.id) }
                    .map(\.id))
                startJourneys(onlyResidentIDs: regularResidents,
                              prepareMarkets: earlyResidents.isEmpty)
                reconcileFoodWageCredits()
                collectingZeroFractionArrivals = true
                releaseDepartingMarketSellers()
                collectingZeroFractionArrivals = false
                if world.failure != nil { break }
                settlePendingZeroFractionArrivals()
                if world.failure != nil || world.gameOver { break }
            } else if earlyWorkMinuteRuns {
                advanceWorkMinute()
                if world.failure != nil || world.gameOver { break }
            } else if world.minute > departureMinute && world.minute <= Balance.dinnerMinute {
                if !advanceScheduledWorkMinute(divineMarketArrivals: preparation.divineMarketArrivals) { break }
            }
            if world.minute > Balance.dinnerMinute && world.minute < Balance.minutesPerDay {
                advanceRestaurantDinnerSessions()
                if world.failure != nil || world.gameOver { break }
            }
            if !finishSimulationMinute() { break }
            world.refreshChildWishTracking()
            world.refreshMoodTracking()
        }
        reconcileScavengerBoundary()
        return snapshot
    }

    private func prepareSimulationMinute() -> (divineMarketArrivals: [(ID, Double)], returnsOnlyRuns: Bool)? {
        if world.minute == Balance.sunriseMinute { resolveScavengerHuntSunrise() }
        advanceVisitorCraftingMinute()
        advanceCastleBridge()
        collectingZeroFractionArrivals = true
        pendingZeroFractionArrivals = []
        pendingMarketPickups = []
        advanceDivineCraftMinute()
        advanceDivineGatheringMinute()
        advanceDivineFarmMinute()
        // D-761: pause divine market orders without consuming their reservation.
        let divineMarketArrivals = WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day)
            ? [] : advanceDivineMarketMinute()
        if world.failure != nil {
            collectingZeroFractionArrivals = false
            pendingZeroFractionArrivals = []
            pendingMarketPickups = []
            return nil
        }
        advanceDivineConstructionMinute()
        advanceOrdinaryBuilderExperience()
        advanceOrdinaryWorkExperience()
        recordSchoolLessonMinute()
        advanceDivineSchoolOrders()
        collectingZeroFractionArrivals = false
        // D-616/D-617: settle zero-fraction arrivals here only if no work
        // minute will settle them with ordinary arrivals.
        let returnsOnlyRuns = restaurantEveningMinuteRuns() ||
            ((world.minute > Balance.dinnerMinute || world.minute <= departureMinute) &&
            world.people.contains(where: {
                !$0.isDead && ($0.residentBusTrip != nil || ($0.journey?.purpose == .home &&
                    (($0.job?.kind == .market && $0.job?.finished == true) ||
                     $0.visitorReturningHome == true)))
            }))
        let mainWorkMinuteRuns = world.minute > departureMinute && world.minute <= Balance.dinnerMinute
        if world.failure == nil, !(returnsOnlyRuns || mainWorkMinuteRuns) {
            settlePendingZeroFractionArrivals(includeAllPickups: true)
        }
        guard world.failure == nil, !world.gameOver else { return nil }
        return (divineMarketArrivals, returnsOnlyRuns)
    }

    private func restaurantEveningMinuteRuns() -> Bool {
        guard world.minute > Balance.dinnerMinute, world.minute < Balance.minutesPerDay,
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return false }
        return world.allRestaurantBreakfastPlans.contains {
            $0.day == world.day && !$0.bookings.isEmpty
        } ||
            world.people.contains {
                !$0.isDead && $0.job?.kind == .restaurant &&
                    ($0.job?.finished == false || $0.journey != nil || $0.residentBusTrip != nil)
            }
    }

    private func advanceScheduledWorkMinute(divineMarketArrivals: [(ID, Double)]) -> Bool {
        if world.minute == Balance.workStartMinute { applyDeferredResidentWorkOrders() }
        collectingZeroFractionArrivals = true
        releaseDepartingMarketSellers()
        collectingZeroFractionArrivals = false
        if world.failure != nil { return false }
        let farmArrivals = prepareFarmArrivals()
        if !farmArrivals.isEmpty { allocateWorkplaceTools() }
        advanceFarmWorkMinute(arrivals: farmArrivals)
        advanceWorkMinute(divineMarketArrivals: divineMarketArrivals)
        if world.failure != nil || world.gameOver { return false }
        replanUnproductiveGatherersAtHome()
        if world.failure != nil || world.gameOver { return false }
        advanceRestaurantDinnerSessions()
        if world.failure != nil || world.gameOver { return false }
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
            if world.failure != nil { return false }
        }
        return true
    }

    private func finishSimulationMinute() -> Bool {
        if !world.gameOver {
            world.applyPendingHouseStorageMoodsAtHome()
            if world.failure != nil { return false }
            advanceQueenCourt(); advanceJester(); advanceCoops(); advanceAnimals()
            reconcileFoodWageCredits()
            updateChildSafety(resolveAdoption: false)
            if world.failure != nil { return false }
            updateVacantHouses()
            startFairRestaurantEmployees()
            if world.failure != nil { return false }
            startFairResidentTrips()
            if let site = world.fairSiteReservation { world.updateFairSecondStallOpening(site: site) }
            if world.failure != nil { return false }
        }
        if !pendingMarketPickups.isEmpty || !pendingZeroFractionArrivals.isEmpty {
            world.simulationError = "Home arrivals were not settled before the end of the minute."
            return false
        }
        if !world.gameOver && world.minute > Balance.dinnerMinute {
            retryUnpaidFoodWagesIfFundable()
        }
        if !world.gameOver, var prohibitions = world.foodWageProhibitions, !prohibitions.isEmpty {
            liftFundableFoodWageProhibitions(&prohibitions)
            world.foodWageProhibitions = prohibitions
        }
        reconcileScavengerBoundary()
        return true
    }

    private func startBreakfastAndWork() -> Bool {
        let earlyHouses = earlyBreakfastHouseholdIDs()
        let laterHouses = Set(world.houses.map(\.id).filter { !earlyHouses.contains($0) })
        meal(isBreakfast: true, queenAlreadyFed: true, householdIDs: laterHouses)
        guard world.failure == nil else { return false }
        guard !world.gameOver else { return true }
        prepareIndependencePlans()
        prepareChildWishPlans()
        prepareQueenResidentPlans()
        for i in world.people.indices where world.people[i].divineSleeping == true &&
            world.people[i].position == nil && world.people[i].journey == nil {
            world.people[i].divineSleeping = nil
        }
        prepareFirstMarket()
        assignJobs()
        // Orders spanning breakfast already occupy market places.
        // Replan unstarted ordinary assignments before departure.
        let orderedMarkets = world.people.filter {
            !$0.isDead && $0.job?.finished == false && $0.job?.divineMarket != nil &&
                $0.job?.buildingID != nil
        }.sorted { $0.id < $1.id }.compactMap { person in
            person.job?.buildingID.map { (person.id, $0) }
        }
        for (residentID, marketID) in orderedMarkets {
            switch stagedSameDayReplanning(afterOrderBy: residentID, at: marketID) {
            case .success(let replanned): world = replanned
            case .failure(let gap):
                world.simulationError = "Cannot replan morning market assignments: \(gap)"
            }
            if world.failure != nil { return false }
        }
        guard world.failure == nil else { return false }
        planMorningFoodWages()
        planRestaurantBreakfast()
        startNewspaperFoodTrips()
        guard world.failure == nil else { return false }
        world.earlyDepartureDay = world.day
        world.earlyDepartureResidentIDs = calculateEarlyDepartureResidentIDs().sorted()
        return true
    }

    private func finishDayAndStartNext() -> Bool {
        world.minute = Balance.minutesPerDay - 1
        let unpaidWageForecast = forecastUnpaidWages(for: world.day + 1)
        return finishDayAndStartNext(unpaidWageForecast: unpaidWageForecast)
    }

    private func finishDayAndStartNext(unpaidWageForecast: Set<ID>) -> Bool {
        endWorkDay()
        let completedProductStock = world.productSalesToday?.day == world.day
            ? World.ProductStockDay(day: world.day, amounts: productStocks()) : nil
        let pending = (world.marketDays ?? []).compactMap { day -> World.MarketDay? in
            let offers = day.offers.filter { offer in
                world.people.contains {
                    $0.id == offer.sellerID && !$0.isDead && $0.job?.kind == .market &&
                        (($0.job?.finished == true &&
                          ($0.journey?.purpose == .home || $0.residentBusTrip != nil ||
                           $0.visitorReturningHome == true)) ||
                         ($0.job?.divineMarket != nil && $0.job?.finished == false) ||
                         (WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day + 1) &&
                          $0.job?.finished == false))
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
        world.finishQueenMarketMoodDay()
        if world.failure != nil { return false }
        world.queenSpentToday = 0
        world.productSalesYesterday = world.productSalesToday?.day == world.day ? world.productSalesToday : nil
        world.productStockYesterday = completedProductStock
        world.productSalesToday = .init(day: world.day + 1, amounts: [])
        if WorldCalendar.isFeastDay(day: world.day), !settleFeastDay() { return false }
        finishHouseholdFoodProductionDay()
        world.day += 1
        world.minute = 0
        reconcileFairCalendar()
        reconcileFairSite()
        if WorldCalendar.isFeastDay(day: world.day), !prepareFeastDay() { return false }
        if WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) {
            releaseDepartingMarketSellers()
            guard world.failure == nil else { return false }
        }
        let newDay = world.day
        world.divineBuilderWageClaims?.removeAll { $0.paid && $0.workDay < newDay }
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
        prepareIndependencePlans()
        prepareChildWishPlans()
        resolveAdultMoves()
        guard world.failure == nil else { return false }
        evaluateChildInterventions()
        guard world.failure == nil else { return false }
        resolveChildMoves()
        updateChildSafety(resolveAdoption: true)
        guard world.failure == nil else { return false }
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
        guard world.failure == nil else { return false }
        scheduleFirstMarketIfNeeded()
        return true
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
                  person.residentBusTrip?.phase != .riding,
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

    private func meal(isBreakfast: Bool, queenAlreadyFed: Bool = false,
                      householdIDs: Set<ID>? = nil) {
        func includesHousehold(_ id: ID) -> Bool {
            householdIDs?.contains(id) ?? true
        }
        func includesPerson(_ person: World.Person) -> Bool {
            guard let homeID = person.homeID else {
                return householdIDs == nil || world.minute >= Balance.breakfastMinute
            }
            return includesHousehold(homeID)
        }
        world.restaurantDinners = (world.restaurantDinners ?? []).filter { $0.day == world.day && $0.endsMinute > world.minute }
        // Queen consumes any partial portion; she cannot die (D-173).
        let queenPortion = Balance.queenFoodPerDay / Balance.mealsPerDay
        if !queenAlreadyFed { withdrawQueenFood(queenPortion, for: isBreakfast ? .breakfast : .dinner) }
        let restaurantBookings = isBreakfast ? [] : world.allRestaurantBreakfastPlans
            .filter { $0.day == world.day }.flatMap(\.bookings)
        let restaurantEaten = Set(restaurantBookings.filter { $0.phase == .eaten }.flatMap(\.personIDs))
        let restaurantDining = Set(restaurantBookings.filter { $0.phase == .dining }.flatMap(\.personIDs))
        let fairEaten = isBreakfast ? Set<ID>() : Set(world.people.filter {
            $0.fairMealDay == world.day && !$0.isDead
        }.map(\.id))
        // Old saves may contain a completed meal whose mood boost was deferred
        // until dinner. Newly completed meals record it at the restaurant.
        if !isBreakfast {
            for var plan in world.allRestaurantBreakfastPlans where plan.day == world.day {
                var changed = false
                for index in plan.bookings.indices where plan.bookings[index].phase == .eaten &&
                    plan.bookings[index].moodBoostRecorded != true {
                    for personID in plan.bookings[index].personIDs.sorted() {
                        world.registerRestaurantMoodBoost(personID: personID)
                    }
                    plan.bookings[index].moodBoostRecorded = true
                    changed = true
                }
                if changed {
                    world.refreshMoodTracking()
                    world.updateRestaurantBreakfastPlan(plan)
                }
            }
        }
        var served = restaurantEaten
        served.formUnion(fairEaten)
        if let feast = world.feastDayState, feast.day == world.day {
            let feastMeal: FeastDayState.Meal = isBreakfast ? .breakfast : .dinner
            served.formUnion(feast.mealPurchases.filter { $0.meal == feastMeal }.map(\.buyerID))
        }
        // A dinner owed from an earlier day to a resident who is still travelling
        // home is settled as missed before this meal begins (oldest first, stable
        // ID order): it is never served physically afterwards and never counted
        // twice. A resident who arrived home already had it served and cleared.
        for index in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard includesPerson(world.people[index]) else { continue }
            guard let owed = world.people[index].visitorDeferredDinnerDay, owed < world.day else { continue }
            world.people[index].visitorDeferredDinnerDay = nil
            guard !world.people[index].isDead else { continue }
            applyMealOutcome(index, served: false)
            if world.gameOver || world.failure != nil { return }
        }
        if !isBreakfast {
            for index in world.people.indices where !world.people[index].isDead &&
                world.people[index].visitorReturningHome == true &&
                world.people[index].divineSleeping != true &&
                world.people[index].visitorDeferredDinnerDay == nil &&
                world.people[index].journey?.purpose == .home {
                world.people[index].visitorDeferredDinnerDay = world.day
            }
        }
        for houseIndex in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            guard includesHousehold(world.houses[houseIndex].id) else { continue }
            let residents = residentsPresentAtHome(houseIndex).filter {
                isBreakfast || (world.people[$0].visitorDeferredDinnerDay != world.day &&
                    !restaurantEaten.contains(world.people[$0].id) &&
                    !fairEaten.contains(world.people[$0].id))
            }
            if isBreakfast, world.newspaperIssue?.publicationDay == world.day {
                for resident in residents {
                    world.people[resident].newspaperReadDay = world.day
                }
            }
            func portion(_ index: Int) -> Int {
                if world.people[index].kind == .adult { return Balance.adultFoodPerDay / Balance.mealsPerDay }
                return isBreakfast ? Balance.childBreakfastFood : Balance.childDinnerFood
            }
            var order = residents
            let total = residents.reduce(0) { $0 + portion($1) }
            guard var mealStock = houseFoodInventory(at: houseIndex) else {
                world.simulationError = "Invalid household food at house \(world.houses[houseIndex].id)."
                return
            }
            var mealRNG = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)

            // TODO(design): define how households choose when dining out is possible.
            // Integration: breakfast choice and real guest journeys
            // must precede restaurant service. Residents at home cannot dine
            // at a restaurant merely because one has food and a free table.

            var allCanEat = total <= mealStock.total
            if allCanEat {
                for resident in residents {
                    if mealStock.total < portion(resident) ||
                        mealStock.consumeWholeItems(portion(resident), using: &mealRNG) == nil {
                        allCanEat = false
                        break
                    }
                }
            }
            if !allCanEat {
                // D-161: rank by missed meals, shuffle only equal-priority groups.
                let ranks = Set(residents.map { world.people[$0].missedMeals }).sorted(by: >)
                order = ranks.flatMap { rank -> [Int] in
                    var tied = residents.filter { world.people[$0].missedMeals == rank }
                    tied.shuffle(using: &world.rng)
                    return tied
                }
            }
            for index in order {
                if served.contains(world.people[index].id) { continue }
                let amount = portion(index)
                if world.houses[houseIndex].food >= amount {
                    guard consumeFood(amount, fromHouse: houseIndex) != nil else {
                        world.simulationError = "Cannot consume household food at house \(world.houses[houseIndex].id)."
                        return
                    }
                    served.insert(world.people[index].id)
                } else if WorldCalendar.isFeastDay(day: world.day),
                          purchaseFeastMeal(
                            buyerID: world.people[index].id,
                            buyerHouseID: world.houses[houseIndex].id,
                            meal: isBreakfast ? .breakfast : .dinner,
                            foodPoints: world.people[index].kind == .adult
                                ? Balance.adultFoodPerDay : Balance.childFoodPerDay
                          ) {
                    served.insert(world.people[index].id)
                }
            }
            if !isBreakfast && residents.contains(where: { served.contains(world.people[$0].id) }) {
                awardHomeDinnerCookingExperience(houseIndex)
                if world.failure != nil { return }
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
            guard includesPerson(world.people[index]),
                  !world.people[index].isDead else { continue }
            if !isBreakfast && world.people[index].visitorDeferredDinnerDay == world.day { continue }
            if !isBreakfast && restaurantDining.contains(world.people[index].id) { continue }
            // D-726 (seasonal feast): a stale restaurant assignment cannot
            // supply the ordinary free employee meal while restaurants are closed.
            let person = world.people[index]
            let restaurantDinner = !isBreakfast &&
                !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) &&
                person.job?.kind == .restaurant && person.job?.finished == false &&
                person.journey == nil && person.residentBusTrip == nil &&
                (world.restaurantStocks ?? []).contains {
                    $0.day == world.day && $0.restaurantID == person.job?.buildingID &&
                    $0.openedDay == world.day
                } &&
                world.buildings.contains {
                    $0.id == person.job?.buildingID && $0.type == .restaurant &&
                    person.position == $0.position
                }
            applyMealOutcome(index, served: served.contains(world.people[index].id) || restaurantDinner)
            if world.gameOver || world.failure != nil { return }
        }
    }

    private func residentsPresentAtHome(_ houseIndex: Int) -> [Int] {
        let home = world.houses[houseIndex]
        return world.people.indices.filter {
            let person = world.people[$0]
            guard !person.isDead, person.homeID == home.id, person.journey == nil,
                  person.position == nil || person.position == home.position else { return false }
            if let job = person.job, !job.finished, job.buildingID == home.id,
               job.divineConstruction?.workStarted == true {
                return false
            }
            return true
        }.sorted { world.people[$0].id < world.people[$1].id }
    }

    private func awardHomeDinnerCookingExperience(_ houseIndex: Int, excluding: Set<ID> = []) {
        let adults = residentsPresentAtHome(houseIndex).filter {
            world.people[$0].kind == .adult && !excluding.contains(world.people[$0].id)
        }
        guard !adults.isEmpty else { return }
        var rng = world.homeCookingRNG ?? SplitMix64(seed: world.seed ^ 0x434F_4F4B_494E_4758)
        let cook = adults.count == 1 ? adults[0] : adults[Int.random(in: 0..<adults.count, using: &rng)]
        awardResidentXP(cook, skill: .cooking, amount: Balance.homeDinnerCookingXP)
        if world.failure == nil { world.homeCookingRNG = rng }
    }

    func applyMealOutcome(_ index: Int, served: Bool) {
        if served {
            // D-823: eating recovers hunger mood.
            if world.people[index].missedMeals > 0 {
                world.people[index].missedMeals = 0
                world.refreshMoodTracking()
                emit(.starvationRecovery, severity: .normal, person: world.people[index])
            }
            return
        }
        world.people[index].missedMeals += 1
        world.refreshMoodTracking()
        let person = world.people[index]
        if person.missedMeals >= Balance.fatalMissedMeals {
            guard handleDeathInventory(index) else { return }
            world.people[index].isDead = true
            world.people[index].pregnancyDueDay = nil
            world.people[index].pregnancyBabySex = nil
            world.people[index].pregnancyFatherID = nil
            world.refreshIndependenceMoods()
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

    /// Atomic D-161 service of deferred dinners for residents who physically
    /// arrived home at the same instant: per household (ID order), if food is
    /// short rank by missed meals (longest first) and shuffle only equal
    /// groups with the saved RNG; outcomes are applied in resident ID order.
    func serveSimultaneousDeferredDinners(_ indices: [Int], excludingCookingResidents: Set<ID> = []) {
        guard !indices.isEmpty else { return }
        let staged = GameEngine(world: world)
        staged.world = world
        staged.applySimultaneousDeferredDinners(indices, excludingCookingResidents: excludingCookingResidents)
        guard staged.world.failure == nil else {
            world.simulationError = staged.world.failure
            return
        }
        world = staged.world
    }

    private func applySimultaneousDeferredDinners(_ indices: [Int], excludingCookingResidents: Set<ID>) {
        let owing = indices.filter { index in
            let person = world.people[index]
            return person.visitorDeferredDinnerDay != nil && !person.isDead &&
                world.houses.contains { $0.id == person.homeID }
        }
        var served = Set<ID>()
        let houseIDs = Set(owing.compactMap { world.people[$0].homeID }).sorted()
        for houseID in houseIDs {
            guard let houseIndex = world.houses.firstIndex(where: { $0.id == houseID }) else { continue }
            let residents = owing.filter { world.people[$0].homeID == houseID }
                .sorted { world.people[$0].id < world.people[$1].id }
            func portion(_ index: Int) -> Int {
                world.people[index].kind == .adult
                    ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childDinnerFood
            }
            var order = residents
            let (total, overflow) = residents.reduce((0, false)) { acc, index in
                let sum = acc.0.addingReportingOverflow(portion(index))
                return (sum.partialValue, acc.1 || sum.overflow)
            }
            if overflow || total > world.houses[houseIndex].food {
                let ranks = Set(residents.map { world.people[$0].missedMeals }).sorted(by: >)
                order = ranks.flatMap { rank -> [Int] in
                    var tied = residents.filter { world.people[$0].missedMeals == rank }
                    if tied.count > 1 { tied.shuffle(using: &world.rng) }
                    return tied
                }
            }
            for index in order {
                let amount = portion(index)
                if world.houses[houseIndex].food >= amount {
                    guard consumeFood(amount, fromHouse: houseIndex) != nil else {
                        world.simulationError = "Cannot consume household food at house \(houseID)."
                        return
                    }
                    served.insert(world.people[index].id)
                }
            }
            if residents.contains(where: { served.contains(world.people[$0].id) }) {
                awardHomeDinnerCookingExperience(houseIndex, excluding: excludingCookingResidents)
                if world.failure != nil { return }
            }
        }
        for index in owing { world.people[index].visitorDeferredDinnerDay = nil }
        reconcileFoodWageCredits()
        for index in owing.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[index].isDead else { continue }
            applyMealOutcome(index, served: served.contains(world.people[index].id))
            if world.gameOver || world.failure != nil { return }
        }
    }

    func serveDeferredVisitorDinner(_ index: Int) {
        guard world.people[index].visitorDeferredDinnerDay != nil, !world.people[index].isDead,
              let house = world.houses.firstIndex(where: { $0.id == world.people[index].homeID }) else { return }
        // D-617: simultaneous arrivals are grouped in `settleHomeArrivals`
        // (travelled arrivals and the divine minute loops' fraction-0 arrivals).
        // This direct path remains for arrivals outside the minute loop (order
        // API) and for the market pickup delivery, which are single events.
        let portion = world.people[index].kind == .adult
            ? Balance.adultFoodPerDay / Balance.mealsPerDay : Balance.childDinnerFood
        let served = world.houses[house].food >= portion
        if served, consumeFood(portion, fromHouse: house) == nil {
            world.simulationError = "Cannot consume household food at house \(world.houses[house].id)."
            return
        }
        if served {
            awardHomeDinnerCookingExperience(house)
            if world.failure != nil { return }
        }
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
