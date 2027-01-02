import Foundation

extension World {
    struct RestaurantConstructionPlan: Codable, Sendable {
        struct Participant: Codable, Equatable, Sendable {
            var personID: ID
            var houseID: ID
            var buildingSkill: Int
            var influence: RiskInfluenceView
        }

        struct Context: Codable, Equatable, Sendable {
            var site: GridPoint
            var participants: [Participant]
            var restaurantIDs: [ID]
            var foodEnterpriseIDs: [ID]
            var pendingProjectIDs: [ID]
            var focus: QueenFocus
            var strictness: QueenStrictness
        }

        var context: Context
        var interest: OrdinaryWorkPlan.Interest
    }

    struct ConstructionProject: Codable, Sendable {
        var building: Building
        var isNew: Bool
        var targetLevel: Int
        var payerHouseID: ID?
        var wood: Int
        var iron: Int
        var masonry: Int
        var workUnits = 0
        var idleDays = 0
        var needsRestartPayment = false
        var workUnitRemainder: Double? = nil
        var skillGains = 0
        // Missing in older saves. Keep idle-day accounting when the builder
        // has already been redirected after crediting minute-based work.
        var divineWorkedDay: Int? = nil
    }
}

extension GameEngine {
    // D-314/D-717: luxury-driven automatic house upgrade completes an ongoing builder
    // upgrade of the same house once and clears work progress.
    func resolveLuxuryHouseUpgradeCollision(houseID: ID) {
        func clear(_ project: World.ConstructionProject?) -> World.ConstructionProject? {
            guard let project else { return nil }
            if project.building.id == houseID, !project.isNew, project.building.type == .house,
               let house = world.houses.first(where: { $0.id == houseID }),
               house.level >= project.targetLevel {
                return nil
            }
            return project
        }
        world.constructionProject = clear(world.constructionProject)
        world.deferredConstructionProject = clear(world.deferredConstructionProject)
        world.additionalConstructionProjects = (world.additionalConstructionProjects ?? []).compactMap { clear($0) }
    }

    func builderWorkUnits(_ person: World.Person) -> Int {
        guard let job = person.job else { return 0 }
        return Balance.builderBaseWorkUnits + max(0, job.skill - 1)
    }

    func creditedBuilderWork(_ workers: [World.Person], remainder: Double?) -> (units: Int, remainder: Double)? {
        let priorRemainder = remainder ?? 0
        guard priorRemainder.isFinite, priorRemainder >= 0, priorRemainder < 1 else { return nil }
        let work = workers.reduce(priorRemainder) { total, person in
            total + Double(builderWorkUnits(person)) *
                min(1, max(0, person.job?.newspaperWorkFraction ?? 1)) * world.fairWorkMultiplier(for: person)
        }
        guard work.isFinite, work >= 0, work < Double(Int.max) else { return nil }
        let units = Int(work.rounded(.down))
        return (units, work - Double(units))
    }

    func projectMaterials(level: Int, skill: Int) -> (Int, Int, Int) {
        let multiplier = Balance.constructionDiscountScale - (min(Balance.maximumWorkSkill, max(Balance.minimumWorkSkill, skill)) - 1)
        func amount(_ base: Int) -> Int { (base * level * multiplier + Balance.constructionDiscountScale - 1) / Balance.constructionDiscountScale }
        return (amount(Balance.constructionWoodPerLevel), amount(Balance.constructionIronPerLevel), amount(Balance.constructionMasonryPerLevel))
    }

    func houseUpgradeMaterials(level: Int, skill: Int) -> (Int, Int, Int) {
        let costs = projectMaterials(level: level, skill: skill)
        return level <= Balance.woodOnlyHouseUpgradeMaximumLevel ? (costs.0, 0, 0) : costs
    }

    func payProject(_ project: World.ConstructionProject) -> Bool {
        let coins = project.targetLevel * Balance.constructionCoinsPerLevel
        if let id = project.payerHouseID {
            guard let h = world.houses.firstIndex(where: { $0.id == id }), world.houses[h].budget >= coins,
                  world.houses[h].wood >= project.wood, world.houses[h].iron >= project.iron,
                  world.houses[h].bricks >= project.masonry else { return false }
            world.houses[h].budget -= coins; world.queenEarned += coins
            world.houses[h].wood -= project.wood; world.houses[h].iron -= project.iron; world.houses[h].bricks -= project.masonry
        } else {
            let isFarmUpgrade = !project.isNew && [.farmPlants, .farmAnimals].contains(project.building.type)
            let fences = isFarmUpgrade && project.targetLevel >= Balance.farmFenceUpgradeLevel ? Balance.farmSpecialItemsPerUpgrade : 0
            let stones = isFarmUpgrade && project.targetLevel >= Balance.farmGrindingStoneUpgradeLevel ? Balance.farmSpecialItemsPerUpgrade : 0
            guard world.queenFences >= fences, world.queenGrindingStones >= stones,
                  world.queenWood >= project.wood, world.queenIron >= project.iron,
                  (project.isNew ? world.queenStone : world.queenBricks) >= project.masonry else { return false }
            world.queenWood -= project.wood; world.queenIron -= project.iron
            world.queenFences -= fences; world.queenGrindingStones -= stones
            if project.isNew { world.queenStone -= project.masonry } else { world.queenBricks -= project.masonry }
            world.queenSpent += coins; world.queenSpentToday += coins
        }
        return true
    }

    func startConstructionProject(_ project: World.ConstructionProject) -> Bool {
        guard world.constructionProject(id: project.building.id) == nil,
              world.firstMarketProject?.building.id != project.building.id else {
            world.simulationError = "Duplicate construction project \(project.building.id)."
            return false
        }
        guard payProject(project) else { return false }
        guard world.addConstructionProject(project) else {
            world.simulationError = "Could not record construction project \(project.building.id)."
            return false
        }
        return true
    }

    // D-418/D-421: estimate work plus material acquisition, not just ready
    // projects. Future supply and seller availability are only projections.
    // D-427 Q9: retain these estimates until playtesting.
    func housingPriority(for house: World.House) -> Double {
        world.riskEffect(for: house) / Balance.riskEffectReference
    }

    func birthBlockedByHousing(_ house: World.House) -> Bool {
        guard world.occupiedHouseSlots(house.id) >= Balance.houseCapacity(level: house.level),
              house.level < Balance.maximumHouseLevel else { return false }
        let adults = world.people.filter {
            !$0.isDead && $0.kind == .adult && $0.homeID == house.id
        }
        return adults.contains {
            $0.sex == .female && $0.pregnancyDueDay == nil &&
                !world.suitableFathers(for: $0, among: adults).isEmpty
        }
    }

    func housingDemand() -> Bool {
        world.houses.contains { house in
            housingPriority(for: house) >= Balance.housingPriorityFraction &&
            householdWantsUpgrade(house) &&
            world.people.contains { !$0.isDead && $0.homeID == house.id && $0.kind == .adult }
        }
    }

    // An empty house only creates usable capacity if a resident can actually
    // move into it before the D-36 vacancy collapse. A full parental couple
    // alone cannot use it to create a birth slot without splitting up.
    func newHouseCanFreeSlot() -> Bool {
        world.people.contains { person in
            guard !person.isDead, person.kind == .adult, person.wantsOwnHome == true,
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { return false }
            let remaining = world.people.filter { !$0.isDead && $0.homeID == home.id && $0.id != person.id }
            guard !remaining.contains(where: { $0.kind == .child }) || remaining.contains(where: { $0.kind == .adult }) else { return false }
            // A slot only helps a birth when the original house still has the
            // eligible parent(s). Extreme strictness permits a lone woman.
            let adults = remaining.filter { $0.kind == .adult }
            let canHaveChildren = adults.contains {
                $0.sex == .female && (!world.suitableFathers(for: $0, among: adults).isEmpty ||
                    (world.strictness == .extremelyStrict && adults.count == 1))
            }
            guard canHaveChildren else { return false }
            return true // D-427: a mover takes nothing along, so no food or money condition
        }
    }

    // D-421: reserve only what is needed for the next new house; gathering
    // and ordinary market trades remain the sources of those materials.
    func newHouseMaterialShortfall() -> (wood: Int, iron: Int, stone: Int)? {
        let queenNeedsHouse = queenResidentNeedsNewHouse()
        guard queenNeedsHouse || (housingDemand() && newHouseCanFreeSlot() &&
            world.houses.allSatisfy({ house in
                world.occupiedHouseSlots(house.id) >= Balance.houseCapacity(level: house.level)
            })) else { return nil }
        if queenNeedsHouse, let project = world.houses.compactMap({ house -> World.ConstructionProject? in
            guard case let .moveAdult(personID)? = house.queenResidentPlan?.housingChoice,
                  let person = world.people.first(where: { !$0.isDead && $0.id == personID }) else {
                return nil
            }
            let id = person.independenceMood?.plannedHouseID ?? person.queenResidentPlannedHouseID
            return id.flatMap { world.constructionProject(id: $0) }
        }).first {
            guard project.needsRestartPayment else { return nil }
            return (max(0, project.wood - world.queenWood),
                    max(0, project.iron - world.queenIron),
                    max(0, project.masonry - world.queenStone))
        }
        let best = world.people.filter { !$0.isDead && $0.kind == .adult }.map { skill($0, .buildingEfficiency) }.max() ?? 0
        guard best >= Balance.minimumWorkSkill else { return nil }
        let costs = projectMaterials(level: Balance.starterLevel, skill: best)
        return (max(0, costs.0 - world.queenWood), max(0, costs.1 - world.queenIron), max(0, costs.2 - world.queenStone))
    }

    func maximumHousingPriority() -> Bool {
        queenResidentNeedsNewHouse() || world.houses.contains { house in
            housingPriority(for: house) >= Balance.housingMaximumPriorityFraction && householdWantsUpgrade(house)
        }
    }

    func estimatedSupplyDays(_ missing: Int, resource: ResourceKind, excluding houseID: ID?) -> Double {
        guard missing > 0 else { return 0 }
        guard world.buildings.contains(where: { $0.type == .market }) else { return .infinity }
        let householdStock = world.houses.filter { $0.id != houseID }.reduce(0) { total, house in
            switch resource {
            case .wood: return total + house.wood
            case .iron: return total + house.iron
            case .stone: return total + house.stone
            case .luxury: return total + house.bricks
            default: return total
            }
        }
        let offered = world.allMarketOffers.filter { offer in
            offer.houseID != houseID && offer.resource == resource &&
                (resource != .luxury || (offer.tool == nil && offer.farmItem == nil && offer.product == nil))
        }.reduce(0) { $0 + $1.remaining }
        let stock = householdStock + offered
        let remaining = max(0, missing - stock)
        if remaining == 0 { return Double(Balance.housingMarketLeadDays) }
        let producingSkill: Skill
        switch resource {
        case .wood: producingSkill = .woodGathering
        case .iron: producingSkill = .ironGathering
        case .stone: producingSkill = .stoneGathering
        case .luxury: producingSkill = .stoneWorking
        default: return .infinity
        }
        let required = resource == .luxury ? Balance.brickCraftMinimumSkill : Balance.minimumWorkSkill
        let producers = world.people.filter { !$0.isDead && $0.kind == .adult && skill($0, producingSkill) >= required }
        guard !producers.isEmpty else { return .infinity }
        let dailyYield: Int
        if resource == .luxury {
            guard let building = world.buildings.filter({ $0.type == .stoneMasonry }).max(by: { $0.level < $1.level }),
                  let best = producers.map({ skill($0, .stoneWorking) }).max(),
                  let output = WorkRules.output(.craft, effectiveSkill: best, buildingLevel: building.level, mainBuildingLevel: world.mainLevel) else { return .infinity }
            dailyYield = output
        } else {
            let neededType: BuildingType = resource == .wood ? .woodGathererOffice : (resource == .iron ? .ironGathererOffice : .stoneGathererOffice)
            guard world.buildings.contains(where: { $0.type == neededType }) else { return .infinity }
            dailyYield = Balance.gathererDailyYield
        }
        return Double(Balance.housingMarketLeadDays) + ceil(Double(remaining) / Double(dailyYield))
    }

    private func estimatedHousingSupplyDays(
        _ missing: Int, resource: ResourceKind, home: World.House
    ) -> Double {
        guard missing > 0 else { return 0 }
        let market = estimatedSupplyDays(missing, resource: resource, excluding: home.id)
        let kind: World.WorkKind
        let buildingType: BuildingType
        let minimum: Int
        switch resource {
        case .wood:
            kind = .wood; buildingType = .woodGathererOffice; minimum = Balance.minimumWorkSkill
        case .iron:
            kind = .iron; buildingType = .ironGathererOffice; minimum = Balance.minimumWorkSkill
        case .stone:
            kind = .stone; buildingType = .stoneGathererOffice; minimum = Balance.minimumWorkSkill
        case .luxury:
            kind = .craftStone; buildingType = .stoneMasonry; minimum = Balance.brickCraftMinimumSkill
        default:
            return market
        }
        let workers = world.people.filter {
            !$0.isDead && $0.kind == .adult && $0.homeID == home.id &&
                skill($0, kind.skill) >= minimum
        }
        guard let level = workers.map({ skill($0, kind.skill) }).max() else { return market }
        let buildings = world.buildings.filter { building in
            guard building.type == buildingType,
                  let outward = residentTravelMinutes(from: home.position, to: building.position,
                                                      departingAt: departureMinute),
                  outward <= Double(Balance.workStartMinute - departureMinute) else { return false }
            return residentLatestDeparture(from: building.position, to: home.position,
                                           earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil
        }
        guard !buildings.isEmpty else { return market }
        if resource == .luxury {
            guard let output = buildings.compactMap({
                WorkRules.output(.craft, effectiveSkill: level, buildingLevel: $0.level,
                                 mainBuildingLevel: world.mainLevel)
            }).max(), output > 0 else { return market }
            let workDays = ceil(Double(missing) / Double(output))
            guard workDays < Double(Int.max / max(1, Balance.craftingInputPerWorker)) else { return market }
            let input = Int(workDays) * Balance.craftingInputPerWorker
            let stone = estimatedHousingSupplyDays(max(0, input - home.stone), resource: .stone, home: home)
            return min(market, stone + workDays)
        }
        guard let object = kind.objectKind,
              world.gatherables.filter({ $0.kind == object }).count >= Balance.objectsPerWorkday,
              object.fullDayYield > 0 else { return market }
        return min(market, ceil(Double(missing) / Double(object.fullDayYield)))
    }

    func estimatedQueenHousingSupplyDays(_ missing: Int, resource: ResourceKind) -> Double {
        guard missing > 0 else { return 0 }
        if world.buildings.contains(where: { $0.type == .market }) {
            return estimatedSupplyDays(missing, resource: resource, excluding: nil)
        }
        guard !world.firstMarketBuilt,
              let position = world.firstMarketProject?.building.position ?? world.newBuildingPosition()
        else { return .infinity }
        let eligibleDay: Int
        if world.firstMarketProject != nil {
            eligibleDay = world.day
        } else if let saved = world.firstMarketEligibleDay {
            eligibleDay = saved
        } else {
            guard world.day < Int.max, world.people.contains(where: { person in
                !person.isDead && person.kind == .adult && world.houses.contains { house in
                    house.id == person.homeID && (house.food > 0 || house.wood > 0 || house.iron > 0 ||
                        house.stone > 0 || house.goods > 0 || house.nails > 0 || house.bricks > 0 ||
                        !house.tools.isEmpty || !(house.farmItems ?? []).isEmpty)
                }
            }) else { return .infinity }
            eligibleDay = world.day + 1
        }
        let bestRate = world.people.compactMap { person -> Double? in
            guard !person.isDead, person.kind == .adult,
                  let home = world.houses.first(where: { $0.id == person.homeID }),
                  let outward = residentTravelMinutes(from: home.position, to: position,
                                                      departingAt: departureMinute),
                  outward <= Double(Balance.workStartMinute - departureMinute),
                  residentLatestDeparture(from: position, to: home.position,
                                          earliest: Balance.workStartMinute,
                                          by: Balance.dinnerMinute) != nil else { return nil }
            let level = skill(person, .buildingEfficiency)
            guard level >= Balance.minimumWorkSkill else { return nil }
            return Double(Balance.builderBaseWorkUnits + max(0, level - 1))
        }.max()
        guard let bestRate, bestRate > 0 else { return .infinity }
        let project = world.firstMarketProject
        let credited = project.map { Double($0.workUnits) + ($0.workUnitRemainder ?? 0) } ?? 0
        let buildDays = ceil(max(0, Double(Balance.firstMarketWorkUnits) - credited) / bestRate)
        let projection = GameEngine(projecting: world)
        let market = project?.building ?? World.Building(
            id: world.nextID, name: "", type: .market, position: position)
        projection.world.buildings.append(market)
        let supply = projection.estimatedSupplyDays(missing, resource: resource, excluding: nil)
        return Double(max(0, eligibleDay - world.day)) + buildDays + supply
    }

    func estimatedHousingBuilderDelay(_ builder: World.Person) -> Double? {
        let wakesAtBreakfast = world.minute == Balance.breakfastMinute &&
            builder.position == nil && builder.journey == nil
        guard !builder.isDead, builder.kind == .adult,
              builder.divineSleeping != true || wakesAtBreakfast,
              !isFairResidentBusy(builder.id), !hasOngoingSpecialWork(builder),
              !returningMarketSeller(builder), !returningVisitorOrder(builder),
              !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                               personID: builder.id, kind: .builder) else { return nil }
        return Double(max(0, (builder.pregnancyDueDay ?? world.day) - world.day))
    }

    func housingCompletionEstimates(home: World.House, builder: World.Person) -> (newHouse: Double, upgrade: Double) {
        let level = skill(builder, .buildingEfficiency)
        guard level >= Balance.minimumWorkSkill,
              let builderDelay = estimatedHousingBuilderDelay(builder),
              let builderHome = world.houses.first(where: { $0.id == builder.homeID }) else {
            return (.infinity, .infinity)
        }
        let rate = Double(Balance.builderBaseWorkUnits + max(0, level - 1))
        let costs = projectMaterials(level: Balance.starterLevel, skill: level)
        var newTime = Double.infinity
        if let position = world.newBuildingPosition(),
           let outward = residentTravelMinutes(from: builderHome.position, to: position, departingAt: departureMinute),
           outward <= Double(Balance.workStartMinute - departureMinute),
           residentLatestDeparture(from: position, to: builderHome.position,
                                   earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil {
            let wait = max(estimatedQueenHousingSupplyDays(max(0, costs.0 - world.queenWood), resource: .wood),
                           estimatedQueenHousingSupplyDays(max(0, costs.1 - world.queenIron), resource: .iron),
                           estimatedQueenHousingSupplyDays(max(0, costs.2 - world.queenStone), resource: .stone))
            newTime = max(wait, builderDelay) + ceil(Double(Balance.builderBaseWorkUnits) / rate)
        }
        var upgradeTime = Double.infinity
        if home.level < Balance.maximumHouseLevel,
           let outward = residentTravelMinutes(from: builderHome.position, to: home.position,
                                               departingAt: departureMinute),
           outward <= Double(Balance.workStartMinute - departureMinute),
           residentLatestDeparture(from: home.position, to: builderHome.position,
                                   earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil {
            let existing = world.constructionProject(id: home.id)
            let occupied = world.occupiedHouseSlots(home.id)
            var target = home.level + 1, totalWood = 0, totalIron = 0, totalBricks = 0, totalCoins = 0
            var workDays = 0.0
            while target <= Balance.maximumHouseLevel {
                let project = existing.flatMap { $0.targetLevel == target && !$0.isNew ? $0 : nil }
                if project == nil || project?.needsRestartPayment == true {
                    let c = project.map { ($0.wood, $0.iron, $0.masonry) } ??
                        houseUpgradeMaterials(level: target, skill: level)
                    totalWood += c.0; totalIron += c.1; totalBricks += c.2
                    totalCoins += target * Balance.constructionCoinsPerLevel
                }
                let required = Double(min(target, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits)
                let credited = project.map { Double($0.workUnits) + ($0.workUnitRemainder ?? 0) } ?? 0
                workDays += ceil(max(0, required - credited) / rate)
                if Balance.houseCapacity(level: target) > occupied { break }
                target += 1
            }
            if target <= Balance.maximumHouseLevel {
                let coinShortfall = max(0, totalCoins - home.budget)
                let income = world.people.filter { !$0.isDead && $0.homeID == home.id }
                    .reduce(0.0) { $0 + Double(max(0, $1.earnedYesterday ?? 0)) }
                let moneyWait: Double
                if coinShortfall == 0 {
                    moneyWait = 0
                } else if income > 0 {
                    let debt = max(0, home.housingTaxDebt ?? 0)
                    moneyWait = ceil((Double(coinShortfall) + Double(debt)) / income)
                } else {
                    moneyWait = .infinity
                }
                let wait = max(estimatedHousingSupplyDays(max(0, totalWood - home.wood), resource: .wood, home: home),
                               estimatedHousingSupplyDays(max(0, totalIron - home.iron), resource: .iron, home: home),
                               estimatedHousingSupplyDays(max(0, totalBricks - home.bricks), resource: .luxury, home: home),
                               moneyWait)
                upgradeTime = max(wait, builderDelay) + workDays
            }
        }
        return (newTime, upgradeTime)
    }

    private enum HousingConstructionChoice {
        case project(World.ConstructionProject)
        case blocked
        case continueToVillage
    }

    func estimatedHouseholdFoodIncome(yesterday: Int, maximum: Int, risk: Int) -> Double? {
        guard yesterday >= 0, maximum >= 0, (0...Balance.riskMaximum).contains(risk) else { return nil }
        return Double(yesterday) + (Double(maximum) - Double(yesterday)) *
            Double(risk) / Double(Balance.riskMaximum)
    }

    /// D-785: each household estimates what its currently available adults
    /// could produce, subject to the existing food-work candidates and slots.
    func maximumHouseholdFoodProduction(_ houseIndex: Int) -> Int {
        let house = world.houses[houseIndex]
        let prohibitions = world.foodWageProhibitions ?? []
        var huntersOnly = 0
        var plantersOnly = 0
        var both = 0
        var huntingBuildings: Set<ID> = []
        for person in world.people.sorted(by: { $0.id < $1.id }) {
            guard !person.isDead, person.kind == .adult, person.homeID == house.id,
                  person.pregnancyDueDay == nil, person.divineSleeping != true,
                  !hasOngoingSpecialWork(person), !returningMarketSeller(person),
                  !returningVisitorOrder(person) else { continue }
            let (candidates, _) = autonomousWorkCandidates(
                person: person, houseIndex: houseIndex, isSeller: false, hungry: false,
                foodShortage: false, decisionStrictness: { .friendly },
                isBlocked: { _, _ in false })
            let hunting = !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .hunting)
                ? candidates.filter { $0.kind == .hunting } : []
            let planting = !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .plant)
                && candidates.contains { $0.kind == .plant }
            huntingBuildings.formUnion(hunting.compactMap { $0.building?.id })
            switch (!hunting.isEmpty, planting) {
            case (true, true): both += 1
            case (true, false): huntersOnly += 1
            case (false, true): plantersOnly += 1
            case (false, false): break
            }
        }
        let huntingSlots = world.buildings.filter { huntingBuildings.contains($0.id) }
            .reduce(0) { $0 + Balance.workerCapacity(level: $1.level) }
        let animalSlots = world.gatherables.filter { $0.kind == .wildAnimal }.count / Balance.objectsPerWorkday
        let plantSlots = world.gatherables.filter { $0.kind == .plant }.count / Balance.objectsPerWorkday
        let huntLimit = min(huntingSlots, animalSlots)
        let onlyHunting = min(huntersOnly, huntLimit)
        let sharedHunting = min(both, huntLimit - onlyHunting)
        let planting = min(plantSlots, plantersOnly + both - sharedHunting)
        return (onlyHunting + sharedHunting) * WorkRules.ObjectKind.wildAnimal.fullDayYield +
            planting * WorkRules.ObjectKind.plant.fullDayYield
    }

    func farmCompletionEstimate() -> Double? {
        var best: Double?
        for person in world.people.sorted(by: { $0.id < $1.id }) {
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                                 personID: person.id, kind: .builder),
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { continue }
            let level = skill(person, .buildingEfficiency)
            let options = workplaceCapacityOptions(.farm, builderLevel: level) { position in
                guard let outward = residentTravelMinutes(from: home.position, to: position,
                                                          departingAt: departureMinute),
                      outward <= Double(Balance.workStartMinute - departureMinute) else { return false }
                return residentLatestDeparture(from: position, to: home.position,
                                               earliest: Balance.workStartMinute,
                                               by: Balance.dinnerMinute) != nil
            }
            guard let days = options.build?.days else { continue }
            if best == nil || days < best! { best = days }
        }
        return best
    }

    func foodProductionDays(beforeFarmIn days: Double) -> Double {
        guard days.isFinite, days > 0 else { return days }
        let wholeDays = days.rounded(.down)
        let firstDayOffset = Double(max(1, world.day) - 1)
        let seasonDays = Double(Balance.daysPerSeason)
        let feastDays = ((firstDayOffset + wholeDays) / seasonDays).rounded(.down) -
            (firstDayOffset / seasonDays).rounded(.down)
        let fractionalDay = days - wholeDays
        let nextDayIsFeast = (firstDayOffset + wholeDays + 1)
            .truncatingRemainder(dividingBy: seasonDays) == 0
        return days - feastDays - (nextDayIsFeast ? fractionalDay : 0)
    }

    func predictedFoodShortageBeforeFarm() -> Bool {
        guard world.houses.contains(where: { $0.foodProductionYesterday != nil }),
              let days = farmCompletionEstimate(), days > 0 else { return false }
        let productionDays = foodProductionDays(beforeFarmIn: days)
        var deficit = 0.0
        var available = 0.0
        for index in world.houses.indices {
            let house = world.houses[index]
            let offer = Double(reachableMarketFoodOfferAmount(index))
            guard let yesterday = house.foodProductionYesterday else {
                available += offer
                continue
            }
            let need = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            let risk = house.riskLevel ?? 0
            let maximum = maximumHouseholdFoodProduction(index)
            guard let income = estimatedHouseholdFoodIncome(yesterday: yesterday, maximum: maximum, risk: risk) else {
                world.simulationError = "Invalid household food forecast data."
                return false
            }
            let balance = days.isFinite
                ? Double(house.food) + income * productionDays - Double(need) * days
                : Double(house.food) + (income - Double(need)) * days
            if balance < 0 {
                deficit -= balance
            } else if balance.isNaN {
                available += min(offer, Double(house.food))
            } else {
                available += min(offer, balance)
            }
        }
        return deficit > available
    }

    func urgentFarmConstruction() -> Bool {
        guard workplaceBuildings(.farm).isEmpty,
              world.people.contains(where: { !$0.isDead && $0.kind == .adult }) else { return false }
        guard villageFoodShortage() || predictedFoodShortageBeforeFarm() else { return false }
        let level = max(Balance.minimumWorkSkill, world.people.filter {
            !$0.isDead && $0.kind == .adult
        }.map { skill($0, .farming) }.max() ?? 0)
        guard let output = WorkRules.output(.farm, effectiveSkill: level,
                                            buildingLevel: Balance.starterLevel,
                                            mainBuildingLevel: world.mainLevel) else { return false }
        return output > max(WorkRules.ObjectKind.plant.fullDayYield, WorkRules.ObjectKind.wildAnimal.fullDayYield)
    }

    /// D-910: make the first farm's missing inputs available before the
    /// village has to rely exclusively on gathering. Household reserves and
    /// immediate food needs retain their existing priority.
    func firstFarmMaterialShortfall() -> (wood: Int, iron: Int, stone: Int)? {
        guard workplaceBuildings(.farm).isEmpty,
              !world.allConstructionProjects.contains(where: {
                  $0.isNew && WorkplaceGroup.farm.buildingTypes.contains($0.building.type)
              }),
              let builderSkill = world.people.filter({
                  !$0.isDead && $0.kind == .adult && $0.pregnancyDueDay == nil
              }).map({ skill($0, .buildingEfficiency) }).max(),
              builderSkill >= Balance.minimumWorkSkill else { return nil }
        let cost = projectMaterials(level: Balance.starterLevel, skill: builderSkill)
        return (max(0, cost.0 - world.queenWood),
                max(0, cost.1 - world.queenIron),
                max(0, cost.2 - world.queenStone))
    }

    func prepareConstruction(for worker: World.Person, housingOnly: Bool = false,
                             farmOnly: Bool = false,
                             reachability: ((GridPoint) -> Bool)? = nil) -> World.ConstructionProject? {
        guard let home = world.houses.first(where: { $0.id == worker.homeID }) else { return nil }
        func reachable(_ position: GridPoint) -> Bool {
            if let reachability { return reachability(position) }
            guard let outward = residentTravelMinutes(from: home.position, to: position,
                                                      departingAt: departureMinute),
                  outward <= Double(Balance.workStartMinute - departureMinute) else { return false }
            return residentLatestDeparture(from: position, to: home.position,
                                           earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil
        }
        let farmUrgent = !housingOnly && urgentFarmConstruction()
        let level = skill(worker, .buildingEfficiency)
        guard level >= Balance.minimumWorkSkill else { return nil }
        if farmUrgent,
           !world.allConstructionProjects.contains(where: {
               $0.isNew && WorkplaceGroup.farm.buildingTypes.contains($0.building.type)
           }),
           let project = prepareCapacityProject(.farm, builderLevel: level, reachable: reachable) {
            return project
        }
        let projects = world.allConstructionProjects.sorted {
            let a = farmUrgent && WorkplaceGroup.farm.buildingTypes.contains($0.building.type)
            let b = farmUrgent && WorkplaceGroup.farm.buildingTypes.contains($1.building.type)
            return a == b ? $0.building.id < $1.building.id : a
        }
        for var project in projects {
            if housingOnly && project.building.type != .house { continue }
            if farmOnly && !WorkplaceGroup.farm.buildingTypes.contains(project.building.type) { continue }
            if project.building.type != .house && !(project.isNew && project.building.type == .stoneMasonry) &&
                !(farmUrgent && WorkplaceGroup.farm.buildingTypes.contains(project.building.type)) &&
                housingDemand() && newHouseCanFreeSlot() { continue }
            if world.people.contains(where: {
                !$0.isDead && $0.job?.kind == .builder && $0.job?.finished == false &&
                    $0.job?.buildingID == project.building.id &&
                    (!(housingOnly || farmOnly) || $0.job?.divineConstruction != nil)
            }) || !reachable(project.building.position) { continue }
            if project.needsRestartPayment {
                guard payProject(project) else { continue }
                project.needsRestartPayment = false
                project.idleDays = 0
                guard world.updateConstructionProject(project) else {
                    world.simulationError = "Construction project disappeared during restart."
                    return nil
                }
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
            }
            return project
        }
        if farmOnly {
            return prepareCapacityProject(.farm, builderLevel: level, reachable: reachable)
        }
        switch prepareHousingConstruction(home: home, worker: worker, level: level, reachable: reachable) {
        case .project(let project): return project
        case .blocked: return nil
        case .continueToVillage: break
        }
        if housingOnly { return nil }
        // D-423/D-425: prerequisites remain eligible; reserve other projects
        // only when a new house can create a usable slot.
        return prepareVillageConstruction(level: level, reachable: reachable)
    }

    private func prepareHousingConstruction(
        home: World.House, worker: World.Person, level: Int, reachable: (GridPoint) -> Bool
    ) -> HousingConstructionChoice {
        if let position = world.newBuildingPosition(), reachable(position),
           let owner = world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }).first(where: {
               guard !world.people[$0].isDead, let mood = world.people[$0].independenceMood,
                     mood.plannedHouseID == nil, let plan = mood.plan,
                     plan.isPersonalInterestLeading, plan.constructionSite == position else { return false }
               return plan.eligibleBuilderIDs?.contains(worker.id) == true
           }) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateBuildingName(.house) {
                let building = World.Building(id: world.nextID, name: name, type: .house, position: position)
                let project = World.ConstructionProject(building: building, isNew: true,
                    targetLevel: Balance.starterLevel, payerHouseID: nil,
                    wood: costs.0, iron: costs.1, masonry: costs.2)
                if startConstructionProject(project) {
                    world.nextID += 1
                    world.people[owner].independenceMood?.plannedHouseID = building.id
                    emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
                         [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
                    return .project(project)
                }
            }
        }
        // D-846 (non-urgent, resident/autonomous): upgrade own house first when possible.
        if world.riskEffect(for: home) > 0,
           world.houses.allSatisfy({ house in
               world.occupiedHouseSlots(house.id) >= Balance.houseCapacity(level: house.level)
           }) {
            if householdWantsUpgrade(home), home.level < Balance.maximumHouseLevel,
               world.constructionProject(id: home.id) == nil {
                let target = home.level + 1, costs = houseUpgradeMaterials(level: target, skill: level)
                let building = World.Building(id: home.id, name: home.name, type: .house, position: home.position, level: home.level)
                let project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: home.id, wood: costs.0, iron: costs.1, masonry: costs.2)
                if startConstructionProject(project) { emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return .project(project) }
            }
            // Only build a new house when upgrade is not possible.
            if newHouseCanFreeSlot() {
                let costs = projectMaterials(level: Balance.starterLevel, skill: level)
                if let position = world.newBuildingPosition(), reachable(position),
                   world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
                   let name = generateBuildingName(.house) {
                    let building = World.Building(id: world.nextID, name: name, type: .house, position: position)
                    let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                    if startConstructionProject(project) {
                        world.nextID += 1
                        emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
                        return .project(project)
                    }
                }
                if housingPriority(for: home) >= Balance.housingPriorityFraction { return .blocked }
            }
        }
        // D-415: an affordable household upgrade comes before new village projects.
        if householdWantsUpgrade(home), home.level < Balance.maximumHouseLevel,
           world.constructionProject(id: home.id) == nil {
            let target = home.level + 1, costs = houseUpgradeMaterials(level: target, skill: level)
            let building = World.Building(id: home.id, name: home.name, type: .house, position: home.position, level: home.level)
            let project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: home.id, wood: costs.0, iron: costs.1, masonry: costs.2)
            if startConstructionProject(project) { emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return .project(project) }
        }
        // A household without an available builder can still fund its own
        // upgrade when another resident can reach and perform the work.
        for house in world.houses.sorted(by: { $0.id < $1.id }) where house.id != home.id {
            guard householdWantsUpgrade(house), house.level < Balance.maximumHouseLevel,
                  house.food >= householdDailyFoodNeed(house),
                  world.constructionProject(id: house.id) == nil, reachable(house.position),
                  !world.people.contains(where: {
                      !$0.isDead && $0.kind == .adult && $0.homeID == house.id &&
                          $0.pregnancyDueDay == nil && $0.divineSleeping != true &&
                          !hasOngoingSpecialWork($0) &&
                          skill($0, .buildingEfficiency) >= Balance.minimumWorkSkill
                  }) else { continue }
            let target = house.level + 1
            let costs = houseUpgradeMaterials(level: target, skill: level)
            let building = World.Building(id: house.id, name: house.name, type: .house,
                                          position: house.position, level: house.level)
            let project = World.ConstructionProject(building: building, isNew: false,
                targetLevel: target, payerHouseID: house.id, wood: costs.0,
                iron: costs.1, masonry: costs.2)
            if startConstructionProject(project) {
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
                     [EventFact(key: "targetLevel", text: nil, number: target, entityID: nil)])
                return .project(project)
            }
        }
        return .continueToVillage
    }

    private func prepareVillageConstruction(level: Int, reachable: (GridPoint) -> Bool) -> World.ConstructionProject? {
        // D-432: the last market never collapses; another is built when offers
        // exceed the markets' total sale places; D-434 assigns sellers to markets.
        if (!housingDemand() || !newHouseCanFreeSlot()), world.firstMarketBuilt, (!world.buildings.contains(where: { $0.type == .market }) || marketPlacesShort()),
           !world.allConstructionProjects.contains(where: { $0.isNew && $0.building.type == .market }),
           let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateBuildingName(.market) {
                let building = World.Building(id: world.nextID, name: name, type: .market, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if startConstructionProject(project) { world.nextID += 1; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        // D-412: a brickmaker needs a masonry workplace before they can work.
        if !world.buildings.contains(where: { $0.type == .stoneMasonry }),
           !world.allConstructionProjects.contains(where: { $0.isNew && $0.building.type == .stoneMasonry }),
           world.people.contains(where: { person in !person.isDead && skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill && world.houses.contains { $0.id == person.homeID && (upgradeShortfall($0)?.bricks ?? 0) > 0 } }),
           let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2,
               let name = generateBuildingName(.stoneMasonry) {
                let building = World.Building(id: world.nextID, name: name, type: .stoneMasonry, position: position)
                let project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
                if startConstructionProject(project) { world.nextID += 1; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        let full = !world.houses.isEmpty && world.houses.allSatisfy { house in
            world.occupiedHouseSlots(house.id) >= Balance.houseCapacity(level: house.level)
        }
        if full, newHouseCanFreeSlot(), let position = world.newBuildingPosition(), reachable(position) {
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            let building = World.Building(id: world.nextID, name: "", type: .house, position: position)
            var project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
            if world.queenWood >= costs.0, world.queenIron >= costs.1, world.queenStone >= costs.2, let name = generateBuildingName(.house) {
                project.building.name = name
                if startConstructionProject(project) { world.nextID += 1; emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
            }
        }
        // D-425: keep inputs for housing when a new house can free a slot.
        if housingDemand() && newHouseCanFreeSlot() { return nil }
        // D-724: restaurant construction requires a qualified adult.
        let canCookRestaurant = world.people.contains { !$0.isDead && $0.kind == .adult && skill($0, .cooking) >= Balance.restaurantMinimumCookingLevel }
        // D-487: a missing type needs no full workplace or blocked worker.
        let missing = Set(WorkplaceGroup.allCases.filter {
            ($0 != .restaurant || canCookRestaurant) &&
                workplaceBuildings($0).isEmpty && workplaceProductShortage($0)
        })
        var needed = WorkplaceCapacity.needed(world.workplaceDemandStreaks ?? []).union(missing)
        // D-910: plan the first farm even when gathering currently meets food
        // needs. prepareHousingConstruction has already handled own upgrades.
        let firstFarmNeeded = firstFarmMaterialShortfall() != nil
        if firstFarmNeeded {
            needed.insert(.farm)
        }
        // D-724: restaurant can be built when someone reaches Cooking level 10.
        if canCookRestaurant && workplaceBuildings(.restaurant).isEmpty {
            needed.insert(.restaurant)
        }
        // D-828: soft priority bonus from resident unhappiness / restaurant desire.
        if canCookRestaurant, restaurantBuildDesireScore() > 0,
           !world.allConstructionProjects.contains(where: { $0.isNew && $0.building.type == .restaurant }) {
            needed.insert(.restaurant)
        }
        if !needed.contains(.restaurant) {
            world.restaurantConstructionPlan = nil
        }
        // D-788: prefer the first restaurant among otherwise eligible workplaces.
        var groups = workplaceGroupsInOrder(needed)
        if firstFarmNeeded, let index = groups.firstIndex(of: .farm) {
            groups.remove(at: index)
            groups.append(.farm)
        }
        if canCookRestaurant, workplaceBuildings(.restaurant).isEmpty,
           let index = groups.firstIndex(of: .restaurant) {
            groups.remove(at: index)
            groups.insert(.restaurant, at: 0)
        }
        if firstFarmNeeded, let farm = groups.firstIndex(of: .farm),
           let restaurant = groups.firstIndex(of: .restaurant), farm > restaurant {
            groups.remove(at: farm)
            groups.insert(.farm, at: restaurant)
        }
        // D-828: when mood/desire is high, prioritize restaurant among eligible groups.
        if canCookRestaurant, restaurantBuildDesireScore() >= 2,
           !workplaceBuildings(.restaurant).isEmpty,
           let index = groups.firstIndex(of: .restaurant) {
            groups.remove(at: index)
            groups.insert(.restaurant, at: 0)
        }
        // D-427 Q7/D-449–D-452: additional capacity requires sustained need.
        for group in groups {
            if let project = prepareCapacityProject(group, builderLevel: level, reachable: reachable) { return project }
        }
        if let project = prepareAccessibilityProject(builderLevel: level, reachable: reachable) {
            return project
        }
        // D-427 Q6: otherwise upgrade the lowest-level workplace first.
        for building in world.buildings.sorted(by: { ($0.level, $0.id) < ($1.level, $1.id) }) where [.woodGathererOffice, .ironGathererOffice, .stoneGathererOffice, .huntingOffice, .woodWorker, .forge, .stoneMasonry, .farmPlants, .farmAnimals, .restaurant].contains(building.type) && building.level < Balance.maximumProductionBuildingLevel {
            guard reachable(building.position), world.constructionProject(id: building.id) == nil else { continue }
            let target = building.level + 1, costs = projectMaterials(level: target, skill: level)
            var project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
            project.skillGains = building.craftSkillGains
            if startConstructionProject(project) { emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)]); return project }
        }
        return nil
    }

    private func prepareAccessibilityProject(
        builderLevel: Int, reachable: (GridPoint) -> Bool
    ) -> World.ConstructionProject? {
        let costs = projectMaterials(level: Balance.starterLevel, skill: builderLevel)
        guard world.queenWood >= costs.0, world.queenIron >= costs.1,
              world.queenStone >= costs.2 else { return nil }
        let travelWindow = Balance.workStartMinute -
            (Balance.earliestHouseholdBreakfastMinute + Balance.householdBreakfastDuration)
        func canReach(_ home: GridPoint, _ destination: GridPoint, school: Bool) -> Bool {
            let departure = Balance.earliestHouseholdBreakfastMinute + Balance.householdBreakfastDuration
            guard let outward = residentTravelMinutes(from: home, to: destination, departingAt: departure),
                  outward <= Double(travelWindow) else { return false }
            let finish = school ? Balance.schoolEndMinute : Balance.workStartMinute
            return residentLatestDeparture(from: destination, to: home,
                                           earliest: finish, by: Balance.dinnerMinute) != nil
        }

        var demand: (home: World.House, building: World.Building)?
        for home in world.houses.sorted(by: { $0.id < $1.id }) {
            let residents = world.people.filter {
                !$0.isDead && $0.homeID == home.id && $0.pregnancyDueDay == nil &&
                    !hasOngoingSpecialWork($0) && $0.divineSleeping != true &&
                    !returningMarketSeller($0) && !returningVisitorOrder($0)
            }.sorted { $0.id < $1.id }
            for person in residents {
                if person.kind == .child {
                    let schools = world.buildings.filter { $0.type == .school }.sorted { $0.id < $1.id }
                    if let school = schools.first, !schools.contains(where: {
                        canReach(home.position, $0.position, school: true)
                    }) {
                        demand = (home, school)
                        break
                    }
                } else if person.kind == .adult,
                          let index = world.houses.firstIndex(where: { $0.id == home.id }) {
                    let conditions = autonomousHouseholdConditions(
                        person: person, house: home, economicRescue: false)
                    func candidates(limitTravel: Bool) -> [AutonomousWorkSelection.Candidate] {
                        autonomousWorkCandidates(
                            person: person, houseIndex: index,
                            isSeller: marketOfferResource(index) != nil,
                            hungry: conditions.hungry, decisionStrictness: { world.strictness },
                            fullTaskFeasible: { _, building in
                                guard let building else { return true }
                                if limitTravel {
                                    return canReach(home.position, building.position, school: false)
                                }
                                return true
                            }, isBlocked: { _, _ in false }
                        ).0
                    }
                    guard candidates(limitTravel: true).isEmpty else { continue }
                    let choices = candidates(limitTravel: false)
                    var rng = world.rng
                    let priorities = AutonomousWorkSelection.Priorities(
                        materials: nil, protectFoodProducer: false, hungry: conditions.hungry,
                        needsUpgradeWood: conditions.needsUpgradeWood,
                        canCraftBricks: conditions.canCraftBricks)
                    if let selected = AutonomousWorkSelection.choose(choices, priorities: priorities, rng: &rng),
                       let building = selected.building {
                        demand = (home, building)
                        break
                    }
                }
            }
            if demand != nil { break }
        }
        guard let demand else { return nil }
        let sites = world.newBuildingPositions().compactMap { position -> (GridPoint, Double)? in
            guard let outward = route(demand.home.position, position),
                  canReach(demand.home.position, position, school: demand.building.type == .school) else {
                return nil
            }
            return (position, outward.minutes)
        }
        guard let nearest = sites.map(\.1).min() else { return nil }
        let ties = sites.filter { $0.1 == nearest }.map(\.0)
        let position = ties[Int(world.seed % UInt64(ties.count))]
        guard reachable(position) else { return nil }
        guard let name = generateBuildingName(demand.building.type) else { return nil }
        var building = World.Building(id: world.nextID, name: name,
                                      type: demand.building.type, position: position)
        if [.farmPlants, .farmAnimals].contains(building.type) {
            building.farmType = demand.building.farmType
            building.farmStock = 0
        }
        let project = World.ConstructionProject(
            building: building, isNew: true, targetLevel: Balance.starterLevel,
            payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
        guard startConstructionProject(project) else { return nil }
        world.nextID += 1
        emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
             [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
        return project
    }

    func finishConstructionDay() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        recordWorkplaceCapacityDemand()
        for var project in world.allConstructionProjects.sorted(by: { $0.building.id < $1.building.id }) {
        let workers = world.people.filter {
            !$0.isDead && $0.workedToday && $0.job?.kind == .builder &&
                $0.job?.divineConstruction == nil && $0.job?.buildingID == project.building.id
        }
        if workers.isEmpty && project.divineWorkedDay != world.day {
            project.idleDays += 1
            if project.idleDays >= Balance.constructionIdleDays && !project.needsRestartPayment {
                project.workUnits = 0; project.workUnitRemainder = 0; project.needsRestartPayment = true
                emit(.constructionAbandoned, severity: .normal, details: buildingFacts(project.building))
            }
        } else {
            project.idleDays = 0
            guard let credit = creditedBuilderWork(workers, remainder: project.workUnitRemainder) else {
                world.simulationError = "Invalid fractional construction progress for building \(project.building.id)."
                return
            }
            project.workUnits += credit.units
            project.workUnitRemainder = credit.remainder
        }
        guard project.workUnits >= min(project.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits else {
            if !world.updateConstructionProject(project) { world.simulationError = "Construction project disappeared at day end." }
            continue
        }
        if project.isNew && project.building.type == .house {
            let now = (world.day - 1) * Balance.minutesPerDay + world.minute
            // D-849: new houses inherit the chosen/current general risk level.
            world.houses.append(.init(id: project.building.id, name: project.building.name,
                position: project.building.position, food: 0, budget: 0, vacantSince: now,
                riskLevel: world.generalRiskLevel ?? 0))
            world.registerQueenMoodBoost(durationMinutes: 360) // D-822: new house added
        } else if project.isNew {
            world.buildings.append(project.building)
        } else if let i = world.houses.firstIndex(where: { $0.id == project.building.id }) {
            world.houses[i].level = project.targetLevel
        } else if let i = world.buildings.firstIndex(where: { $0.id == project.building.id }) {
            world.buildings[i].level = project.targetLevel
            world.buildings[i].craftSkillGains = project.skillGains
        }
        if project.isNew || Balance.workerCapacity(level: project.targetLevel) > Balance.workerCapacity(level: project.building.level),
           let group = WorkplaceGroup.allCases.first(where: { $0.buildingTypes.contains(project.building.type) }) {
            world.workplaceDemandStreaks?.removeAll { $0.group == group }
        }
        world.removeConstructionProject(id: project.building.id)
        finishDivineOrdersForCompletedConstruction(projectID: project.building.id)
        emit(project.isNew ? .buildingCompleted : .buildingUpgradeCompleted, severity: .normal, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
        }
    }
}
