import Foundation

/// D-427 Q6/Q7 and D-449–D-452: need-based workplace capacity.
/// A workplace type needs more places when, on two consecutive in-game days,
/// (a) its products are short, (b) every existing workplace of the type is full
/// of people who actually worked there, and (c) qualified adults who wanted that
/// work got no place. The village then upgrades or builds, whichever gives an
/// extra place soonest.
enum WorkplaceGroup: String, Codable, Sendable, CaseIterable {
    case wood, iron, stone, hunting, woodCraft, forge, masonry, farm, restaurant

    var buildingTypes: [BuildingType] {
        switch self {
        case .wood: return [.woodGathererOffice]
        case .iron: return [.ironGathererOffice]
        case .stone: return [.stoneGathererOffice]
        case .hunting: return [.huntingOffice]
        case .woodCraft: return [.woodWorker]
        case .forge: return [.forge]
        case .masonry: return [.stoneMasonry]
        case .farm: return [.farmPlants, .farmAnimals]
        case .restaurant: return [.restaurant]
        }
    }

    var workKinds: [World.WorkKind] {
        switch self {
        case .wood: return [.wood]
        case .iron: return [.iron]
        case .stone: return [.stone]
        case .hunting: return [.hunting]
        case .woodCraft: return [.craftWood]
        case .forge: return [.craftIron]
        case .masonry: return [.craftStone]
        case .farm: return [.farm]
        case .restaurant: return [.restaurant]
        }
    }

    var skill: Skill { workKinds[0].skill }
}

extension World {
    /// Consecutive days of capacity demand for one workplace type (D-449).
    struct WorkplaceDemandStreak: Codable, Sendable, Equatable {
        var group: WorkplaceGroup
        var days: Int
    }

    struct BlockedWorkplaceChoice: Codable, Sendable, Equatable {
        var personID: ID
        var group: WorkplaceGroup
    }
}

enum WorkplaceCapacity {
    /// D-449: demand must persist for two consecutive in-game days.
    static let requiredDemandDays = 2

    /// A day without demand clears a type's streak; a day with demand extends it.
    static func advance(_ streaks: [World.WorkplaceDemandStreak], demand: Set<WorkplaceGroup>) -> [World.WorkplaceDemandStreak] {
        WorkplaceGroup.allCases.compactMap { group in
            guard demand.contains(group) else { return nil }
            let previous = streaks.first { $0.group == group }?.days ?? 0
            return World.WorkplaceDemandStreak(group: group, days: min(previous + 1, requiredDemandDays))
        }
    }

    static func needed(_ streaks: [World.WorkplaceDemandStreak]) -> Set<WorkplaceGroup> {
        Set(streaks.filter { $0.days >= requiredDemandDays }.map(\.group))
    }

    static func faster(build: WorkplaceCapacityOption?, upgrade: WorkplaceCapacityOption?) -> WorkplaceCapacityOption? {
        switch (build, upgrade) {
        // D-483: prefer the upgrade when both options take the same time.
        case let (b?, u?):
            return b.days < u.days ? b : u
        case let (b?, nil): return b
        case let (nil, u?): return u
        default: return nil
        }
    }
}

struct WorkplaceCapacityOption {
    var building: World.Building?
    var type: BuildingType
    var days: Double
}

extension GameEngine {
    func householdCanAffordRestaurantMeal(_ house: World.House) -> Bool {
        let members = world.people.filter {
            !$0.isDead && $0.homeID == house.id && ($0.kind == .adult || $0.kind == .child)
        }
        guard !members.isEmpty else { return false }
        let (price, overflow) = members.count.multipliedReportingOverflow(
            by: Balance.restaurantMealPricePerPerson)
        return !overflow && house.budget >= price
    }

    func workplaceBuildings(_ group: WorkplaceGroup) -> [World.Building] {
        world.buildings.filter { group.buildingTypes.contains($0.type) }.sorted { $0.id < $1.id }
    }

    /// D-450/D-956: include work credited after a successful work errand.
    func workplaceOccupancy(_ building: World.Building, group: WorkplaceGroup) -> Int {
        world.people.filter { person in
            guard !person.isDead else { return false }
            if person.hasGatheringErrandCredit(at: building.id, on: world.day) { return true }
            guard person.workedToday, let job = person.job else { return false }
            guard job.buildingID == building.id && group.workKinds.contains(job.kind) else { return false }
            if group == .restaurant { return person.restaurantWorkedDay == world.day }
            return person.afterSchoolGatheringWorked(day: world.day) ?? true
        }.count
    }

    /// D-450: full means every place of every existing workplace of the type is
    /// occupied by actual work. D-449 applies to an existing workplace type.
    func workplaceGroupFull(_ group: WorkplaceGroup) -> Bool {
        let buildings = workplaceBuildings(group)
        return !buildings.isEmpty && buildings.allSatisfy {
            workplaceOccupancy($0, group: group) >= Balance.workerCapacity(level: $0.level)
        }
    }

    func workplaceUnfilledWorkers(_ group: WorkplaceGroup) -> Int {
        guard world.blockedWorkplaceChoicesDay == world.day else { return 0 }
        return Set((world.blockedWorkplaceChoices ?? []).filter { $0.group == group }.map(\.personID)).count
    }

    func workplaceProductShortage(_ group: WorkplaceGroup) -> Bool {
        let products: [World.SoldProduct]
        switch group {
        case .wood: products = [.wood]
        case .iron: products = [.iron]
        case .stone: products = [.stone]
        case .hunting, .farm: products = [.food]
        case .woodCraft: products = [.woodDecoration, .furniture, .fence]
        case .forge: products = [.ironDecoration, .nails, .shovel, .pencil, .pickaxe, .gun]
        case .masonry: products = [.stoneDecoration, .bricks, .grindingStone]
        case .restaurant: products = []
        }
        if products.contains(where: { productDeficit($0).map { $0 > 0 } == true }) { return true }
        switch group {
        case .wood:
            return world.queenWood < Balance.constructionWoodPerLevel || world.houses.contains { (upgradeShortfall($0)?.wood ?? 0) > 0 }
        case .iron:
            return world.queenIron < Balance.constructionIronPerLevel || world.houses.contains { (upgradeShortfall($0)?.iron ?? 0) > 0 }
        case .stone:
            return world.queenStone < Balance.constructionMasonryPerLevel
        case .hunting, .farm:
            return world.houses.contains { !householdHasLearningFood($0) }
        case .woodCraft:
            return farmItemDemand(.fence)
        case .forge:
            return world.people.contains { !$0.isDead && demandedTool(for: $0) != nil } || woodCraftNeedsNails()
        case .masonry:
            return farmItemDemand(.grindingStone) || world.houses.contains { (upgradeShortfall($0)?.bricks ?? 0) > 0 }
        case .restaurant:
            let tables = workplaceBuildings(.restaurant).reduce(0) {
                $0 + Balance.restaurantTables(level: $1.level)
            }
            let interested = world.houses.filter { householdCanAffordRestaurantMeal($0) }.count
            return interested > tables
        }
    }

    private func woodCraftNeedsNails() -> Bool {
        world.people.contains { person in
            let level = skill(person, .woodWorking)
            guard !person.isDead, person.kind == .adult, level > Balance.woodworkingNailThreshold,
                  let home = world.houses.first(where: { $0.id == person.homeID }),
                  home.wood - (upgradeRequirements(home)?.wood ?? 0) >= Balance.craftingInputPerWorker else { return false }
            return workplaceBuildings(.woodCraft).contains { building in
                guard let output = WorkRules.output(.craft, effectiveSkill: level, buildingLevel: building.level,
                                                    mainBuildingLevel: world.mainLevel) else { return false }
                return home.nails < output
            }
        }
    }

    func workplaceCapacityDemand(_ group: WorkplaceGroup) -> Bool {
        workplaceProductShortage(group) && workplaceGroupFull(group) && workplaceUnfilledWorkers(group) > 0
    }

    /// Called at day end, before the day counter advances.
    func recordWorkplaceCapacityDemand() {
        let demand = Set(WorkplaceGroup.allCases.filter { workplaceCapacityDemand($0) })
        world.workplaceDemandStreaks = WorkplaceCapacity.advance(world.workplaceDemandStreaks ?? [], demand: demand)
    }

    /// Needing groups in the same seed-rotated order the former missing-type build used.
    func workplaceGroupsInOrder(_ groups: Set<WorkplaceGroup>) -> [WorkplaceGroup] {
        // Adding a restaurant must not change the existing seeded order on
        // days when no restaurant project is requested.
        let all = groups.contains(.restaurant) ? WorkplaceGroup.allCases :
            WorkplaceGroup.allCases.filter { $0 != .restaurant }
        let offset = Int(world.seed % UInt64(all.count))
        return (Array(all[offset...]) + Array(all[..<offset])).filter { groups.contains($0) }
    }

    private func workDays(level: Int, rate: Double) -> Double {
        ceil(Double(min(level, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits) / rate)
    }

    private func missingSupplyDays(wood: Int, iron: Int, masonry: Int, isNew: Bool) -> Double {
        max(estimatedSupplyDays(max(0, wood - world.queenWood), resource: .wood, excluding: nil),
            estimatedSupplyDays(max(0, iron - world.queenIron), resource: .iron, excluding: nil),
            estimatedSupplyDays(max(0, masonry - (isNew ? world.queenStone : world.queenBricks)), resource: isNew ? .stone : .luxury, excluding: nil))
    }

    private func estimatedFarmItemSupplyDays(_ required: Int, item: World.FarmItem) -> Double {
        let queen = item == .fence ? world.queenFences : world.queenGrindingStones
        let inTransit = (world.marketDays ?? []).reduce(0) { $0 + ($1.queenFarmItems ?? []).filter { $0 == item }.count }
        let missing = max(0, required - queen - inTransit)
        guard missing > 0 else { return 0 }
        guard world.buildings.contains(where: { $0.type == .market }) else { return .infinity }
        let stock = world.houses.reduce(0) { $0 + ($1.farmItems ?? []).filter { $0 == item }.count }
            + world.allMarketOffers.filter { $0.farmItem == item }.reduce(0) { $0 + $1.remaining }
            + world.people.reduce(0) { $0 + ($1.carriedFarmItems ?? []).filter { $0 == item }.count }
        let remaining = max(0, missing - stock)
        guard remaining > 0 else { return Double(Balance.housingMarketLeadDays) }
        let type: BuildingType = item == .fence ? .woodWorker : .stoneMasonry
        let craft: Skill = item == .fence ? .woodWorking : .stoneWorking
        guard let building = world.buildings.filter({ $0.type == type }).max(by: { $0.level < $1.level }),
              let best = world.people.filter({ !$0.isDead && $0.kind == .adult })
                .map({ skill($0, craft) }).filter({ $0 >= item.minimumSkill }).max(),
              let output = WorkRules.output(.craft, effectiveSkill: best, buildingLevel: building.level,
                                            mainBuildingLevel: world.mainLevel), output > 0 else { return .infinity }
        return Double(Balance.housingMarketLeadDays) + ceil(Double(remaining) / Double(output))
    }

    /// D-452: estimated days until an extra place exists, per way of getting one.
    /// An upgrade counts every level up to the first one with more places (D-427 Q6:
    /// the soonest wins; upgrades consider the lowest eligible level, then ID).
    func workplaceCapacityOptions(_ group: WorkplaceGroup, builderLevel: Int, reachable: (GridPoint) -> Bool) -> (build: WorkplaceCapacityOption?, upgrade: WorkplaceCapacityOption?) {
        guard builderLevel >= Balance.minimumWorkSkill else { return (nil, nil) }
        let rate = Double(Balance.builderBaseWorkUnits + max(0, builderLevel - 1))
        let existing = workplaceBuildings(group).sorted { ($0.level, $0.id) < ($1.level, $1.id) }
        var build: WorkplaceCapacityOption?
        let newType = existing.first?.type ?? group.buildingTypes[0]
        if let position = world.newBuildingPosition(), reachable(position) {
            let c = projectMaterials(level: Balance.starterLevel, skill: builderLevel)
            let wait = missingSupplyDays(wood: c.0, iron: c.1, masonry: c.2, isNew: true)
            build = WorkplaceCapacityOption(building: nil, type: newType, days: wait + workDays(level: Balance.starterLevel, rate: rate))
        }
        var upgrade: WorkplaceCapacityOption?
        for building in existing where building.level < Balance.maximumProductionBuildingLevel &&
            world.constructionProject(id: building.id) == nil && reachable(building.position) {
            let isFarm = [.farmPlants, .farmAnimals].contains(building.type)
            var target = building.level + 1, wood = 0, iron = 0, masonry = 0, fences = 0, stones = 0, days = 0.0
            var gains = false
            while target <= Balance.maximumProductionBuildingLevel {
                let c = projectMaterials(level: target, skill: builderLevel)
                wood += c.0; iron += c.1; masonry += c.2
                if isFarm && target >= Balance.farmFenceUpgradeLevel { fences += Balance.farmSpecialItemsPerUpgrade }
                if isFarm && target >= Balance.farmGrindingStoneUpgradeLevel { stones += Balance.farmSpecialItemsPerUpgrade }
                days += workDays(level: target, rate: rate)
                if Balance.workerCapacity(level: target) > Balance.workerCapacity(level: building.level) { gains = true; break }
                target += 1
            }
            guard gains else { continue }
            let wait = max(missingSupplyDays(wood: wood, iron: iron, masonry: masonry, isNew: false),
                           estimatedFarmItemSupplyDays(fences, item: .fence),
                           estimatedFarmItemSupplyDays(stones, item: .grindingStone))
            let total = wait + days
            upgrade = WorkplaceCapacityOption(building: building, type: building.type, days: total)
            break
        }
        return (build, upgrade)
    }

    /// Starts the faster capacity project for `group`, if it can be paid now.
    func prepareCapacityProject(_ group: WorkplaceGroup, builderLevel: Int, reachable: (GridPoint) -> Bool) -> World.ConstructionProject? {
        guard !world.allConstructionProjects.contains(where: {
            $0.isNew && group.buildingTypes.contains($0.building.type)
        }) else { return nil }
        var options = workplaceCapacityOptions(group, builderLevel: builderLevel, reachable: reachable)
        if group == .restaurant, let build = options.build, build.days.isFinite,
           WorkplaceCapacity.faster(build: build, upgrade: options.upgrade)?.building == nil,
           let site = world.newBuildingPosition(),
           !restaurantConstructionPermittedByVillagePlan(at: site) {
            options.build = nil
        }
        guard let chosen = WorkplaceCapacity.faster(build: options.build, upgrade: options.upgrade),
              chosen.days.isFinite else { return nil }
        var project: World.ConstructionProject
        if let building = chosen.building {
            let target = building.level + 1, c = projectMaterials(level: target, skill: builderLevel)
            project = World.ConstructionProject(building: building, isNew: false, targetLevel: target, payerHouseID: nil, wood: c.0, iron: c.1, masonry: c.2)
            project.skillGains = building.craftSkillGains
        } else {
            let c = projectMaterials(level: Balance.starterLevel, skill: builderLevel)
            guard let position = world.newBuildingPosition() else { return nil }
            let affordable = world.queenWood >= c.0 && world.queenIron >= c.1 && world.queenStone >= c.2
            guard affordable, let name = generateBuildingName(chosen.type) else { return nil }
            let building = World.Building(id: world.nextID, name: name, type: chosen.type, position: position)
            project = World.ConstructionProject(building: building, isNew: true, targetLevel: Balance.starterLevel, payerHouseID: nil, wood: c.0, iron: c.1, masonry: c.2)
        }
        if project.isNew && group == .farm {
            let types = FarmType.allCases
            let type = types[Int(world.rng.next() % UInt64(types.count))]
            project.building.farmType = type
            project.building.farmStock = 0
            project.building.type = type.buildingType
        }
        guard startConstructionProject(project) else { return nil }
        if project.isNew { world.nextID += 1 }
        emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) + [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
        return project
    }

    func restaurantConstructionPermittedByVillagePlan(at site: GridPoint) -> Bool {
        let restaurants = workplaceBuildings(.restaurant).map(\.id)
        let foodEnterprises = (workplaceBuildings(.hunting) + workplaceBuildings(.farm)).map(\.id).sorted()
        guard restaurants.count >= foodEnterprises.count else {
            world.restaurantConstructionPlan = nil
            return true
        }

        let participants = world.people.sorted { $0.id < $1.id }.compactMap { person -> World.RestaurantConstructionPlan.Participant? in
            let level = skill(person, .buildingEfficiency)
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                                   personID: person.id, kind: .builder),
                  level >= Balance.minimumWorkSkill,
                  let home = world.houses.first(where: { $0.id == person.homeID }),
                  let outward = residentTravelMinutes(from: home.position, to: site,
                                                       departingAt: departureMinute),
                  outward <= Double(Balance.workStartMinute - departureMinute),
                  residentLatestDeparture(from: site, to: home.position,
                                          earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil
            else { return nil }
            // D-945: only builders who can actually start this project
            // contribute their household's skill-weighted influence.
            let costs = projectMaterials(level: Balance.starterLevel, skill: level)
            guard world.queenWood >= costs.0, world.queenIron >= costs.1,
                  world.queenStone >= costs.2 else { return nil }
            return .init(personID: person.id, houseID: home.id, buildingSkill: level,
                         influence: world.riskInfluence(for: home))
        }
        guard !participants.isEmpty else {
            world.restaurantConstructionPlan = nil
            return false
        }
        let context = World.RestaurantConstructionPlan.Context(
            site: site, participants: participants, restaurantIDs: restaurants,
            foodEnterpriseIDs: foodEnterprises,
            pendingProjectIDs: world.allConstructionProjects.map { $0.building.id }.sorted(),
            focus: world.queenFocus ?? .none, strictness: world.strictness
        )
        if world.restaurantConstructionPlan?.context != context {
            let total = participants.reduce(0.0) { $0 + Double($1.buildingSkill) }
            let village = participants.reduce(0.0) { $0 + $1.influence.village * Double($1.buildingSkill) } / total
            let household = participants.reduce(0.0) { $0 + $1.influence.household * Double($1.buildingSkill) } / total
            let roll = world.rng.nextUnit()
            let interest: World.OrdinaryWorkPlan.Interest =
                roll < village ? .village : (roll < village + household ? .household : .queen)
            world.restaurantConstructionPlan = .init(context: context, interest: interest)
        }
        guard let plan = world.restaurantConstructionPlan else {
            world.simulationError = "Missing restaurant construction plan."
            return false
        }
        return plan.interest != .village
    }
}
