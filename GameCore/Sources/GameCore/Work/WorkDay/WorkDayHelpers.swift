import Foundation

struct WorldRouteKey: Hashable {
    let start: GridPoint
    let end: GridPoint
}

extension GameEngine {
    var blockedCells: Set<GridPoint> {
        StarterLayout.waterCells.union([world.main.position] + world.houses.map(\.position) +
            world.buildings.map(\.position) + (world.hotel.map { [$0.position] } ?? []))
    }

    func route(_ start: GridPoint, _ end: GridPoint) -> GridRoute.Route? {
        let blocked = blockedCells
        let roads = Set(world.roads)
        if cachedRouteBlocked != blocked || cachedRouteRoads != roads {
            cachedRouteBlocked = blocked
            cachedRouteRoads = roads
            cachedRoutes.removeAll()
            cachedUnreachableRoutes.removeAll()
        }
        let key = WorldRouteKey(start: start, end: end)
        if let result = cachedRoutes[key] { return result }
        if cachedUnreachableRoutes.contains(key) { return nil }
        if cachedRoutes.count + cachedUnreachableRoutes.count >= 1_024 {
            cachedRoutes.removeAll()
            cachedUnreachableRoutes.removeAll()
        }
        guard let result = GridRoute.find(from: start, to: end, blocked: blocked, roads: roads) else {
            cachedUnreachableRoutes.insert(key)
            return nil
        }
        cachedRoutes[key] = result
        return result
    }

    func skill(_ person: World.Person, _ skill: Skill) -> Int {
        person.skills.first { $0.skill == skill }?.level ?? 0
    }

    func workplaceType(_ kind: World.WorkKind) -> [BuildingType] {
        switch kind {
        case .wood: return [.woodGathererOffice]
        case .iron: return [.ironGathererOffice]
        case .stone: return [.stoneGathererOffice]
        case .hunting: return [.huntingOffice]
        case .farm: return [.farmPlants, .farmAnimals]
        case .craftWood: return [.woodWorker]
        case .craftIron: return [.forge]
        case .craftStone: return [.stoneMasonry]
        case .teacher, .student: return [.school]
        case .market: return [.market]
        case .restaurant: return [.restaurant]
        case .plant, .builder, .errand: return []
        }
    }

    // D-414: food for one full day for all current residents.
    func householdHasLearningFood(_ house: World.House) -> Bool {
        let need = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        return house.food >= need
    }

    func reachableMarketFoodOfferAmount(
        _ houseIndex: Int, allowingEarlyDeparturePlanning: Bool = false
    ) -> Int {
        let house = world.houses[houseIndex]
        guard let (resource, amount) = marketOfferResource(houseIndex),
              resource == .food, let market = closestMarket(to: house.position) else { return 0 }
        let plannedDeparture = morningDepartureMinute(for: house.id)
        let departure = plannedDeparture != departureMinute
            ? plannedDeparture
            : (allowingEarlyDeparturePlanning &&
               workplaceNeedsEarlyDeparture(from: house.position, to: market.position)
                ? Balance.earliestHouseholdDepartureMinute : departureMinute)
        guard let outward = residentTravelMinutes(
                  from: house.position, to: market.position, departingAt: departure
              ),
              outward <= Double(Balance.workStartMinute - departure),
              marketCommonReturnDeparture(from: market.position, homes: [house.position],
                  earliest: Balance.workStartMinute) != nil,
              world.people.contains(where: { person in
            !person.isDead && person.kind == .adult && person.homeID == house.id &&
                person.divineSleeping != true && !hasOngoingSpecialWork(person) &&
                !returningMarketSeller(person) && !returningVisitorOrder(person)
              }) else { return 0 }
        return amount
    }

    // D-431: available market food must cover the current village food deficit.
    func villageFoodShortage(allowingEarlyDeparturePlanning: Bool = false) -> Bool {
        let deficit = world.houses.reduce(0) { total, house in
            let need = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            return total + max(0, need - house.food)
        }
        guard deficit > 0 else { return false }
        let availableFood = world.houses.indices.reduce(0) {
            $0 + reachableMarketFoodOfferAmount($1,
                allowingEarlyDeparturePlanning: allowingEarlyDeparturePlanning)
        }
        return availableFood < deficit
    }

    func canWorkAsFoodBeginner(_ person: World.Person) -> Bool {
        guard !person.isDead, person.kind == .adult else { return false }
        let canHunt = skill(person, .hunting) < Balance.minimumWorkSkill &&
            world.gatherables.filter { $0.kind == .wildAnimal }.count >= Balance.objectsPerWorkday &&
            world.buildings.contains { $0.type == .huntingOffice }
        let canGatherPlants = skill(person, .farming) < Balance.minimumWorkSkill &&
            world.gatherables.filter { $0.kind == .plant }.count >= Balance.objectsPerWorkday
        let canFarm = skill(person, .farming) < Balance.minimumWorkSkill &&
            world.buildings.contains { [.farmPlants, .farmAnimals].contains($0.type) }
        return canHunt || canGatherPlants || canFarm
    }

    func returningMarketSeller(_ person: World.Person) -> Bool {
        person.job?.kind == .market && person.job?.finished == true &&
            person.journey?.purpose == .home
    }

    func returningVisitorOrder(_ person: World.Person) -> Bool {
        person.visitorReturningHome == true && person.journey?.purpose == .home
    }

    func hasOngoingSpecialWork(_ person: World.Person) -> Bool {
        person.residentBusTrip != nil ||
            person.job?.divineCraft != nil || person.job?.divineGathering != nil ||
            person.job?.divineFarm != nil || person.job?.divineMarket != nil ||
            (person.job?.divineSchool != nil && person.job?.finished != true) ||
            (person.job?.divineConstruction != nil && person.job?.finished != true)
    }

    func jobAssignmentOrder() -> [Int] {
        // D-417: with risk, prefer an eligible lower-skill builder within the
        // calibrated margin of the best available builder. At zero, retain ID order.
        // D-427 Q10: the margin is one skill level per effective risk step.
        let bestBuildSkill = world.people.filter {
            !$0.isDead && $0.pregnancyDueDay == nil && $0.kind == .adult && !returningMarketSeller($0) && !returningVisitorOrder($0) && !hasOngoingSpecialWork($0)
        }
            .map { skill($0, .buildingEfficiency) }.max() ?? 0
        func riskyBuilderRank(_ person: World.Person) -> Int {
            guard let home = world.houses.first(where: { $0.id == person.homeID }) else { return 1 }
            let risk = world.riskEffect(for: home)
            let level = skill(person, .buildingEfficiency)
            guard risk > 0, !person.isDead, person.pregnancyDueDay == nil, person.kind == .adult,
                  level >= Balance.minimumWorkSkill,
                  Double(bestBuildSkill - level) <= risk * Balance.riskBuildSkillMarginPerLevel else { return 1 }
            return 0
        }
        // D-678: pregnancy excludes both work and study.
        return world.people.indices.filter {
            world.people[$0].pregnancyDueDay == nil && !returningMarketSeller(world.people[$0]) && !returningVisitorOrder(world.people[$0]) &&
                !hasOngoingSpecialWork(world.people[$0]) &&
                world.people[$0].divineSleeping != true
        }.sorted { lhs, rhs in
            let a = world.people[lhs], b = world.people[rhs]
            let ar = riskyBuilderRank(a), br = riskyBuilderRank(b)
            if ar != br { return ar < br }
            if ar == 0 {
                let aSkill = skill(a, .buildingEfficiency), bSkill = skill(b, .buildingEfficiency)
                if aSkill != bSkill { return aSkill < bSkill }
            }
            return a.id < b.id
        }
    }

    func economicRescueDecision(for house: World.House, forecast: Bool = false) -> Bool {
        guard world.strictness == .extremelyStrict, !householdHasLearningFood(house),
              max(world.generalRiskLevel ?? 0, house.riskLevel ?? 0) >= Balance.queenEconomicHighRiskStep else { return false }
        if queenMayRescue(house) { return true }
        guard !forecast else { return false }
        return queenMayRescue(house, strictness: queenDecisionStrictness())
    }

    func queenRestartNeeds(_ kind: World.WorkKind, skill level: Int) -> Bool {
        guard let project = world.constructionProject, project.payerHouseID == nil,
              project.needsRestartPayment else { return false }
        switch kind {
        case .wood: return world.queenWood < project.wood
        case .iron: return world.queenIron < project.iron
        case .stone: return project.isNew && world.queenStone < project.masonry
        case .craftStone:
            return !project.isNew && level >= Balance.brickCraftMinimumSkill && world.queenBricks < project.masonry
        default: return false
        }
    }

    /// Select the same product for a craft job as the autonomous work planner.
    /// Iron-tool demand is resolved separately after all jobs have been assigned.
    func selectCraftProduct(_ job: inout World.Job, needsBricks: Bool) {
        let kind = job.kind, level = job.skill
        if kind == .craftWood && level >= Balance.fenceCraftMinimumSkill && farmItemDemand(.fence) {
            job.productFarmItem = .fence
        }
        if kind == .craftStone && !needsBricks &&
            level >= Balance.grindingStoneCraftMinimumSkill && farmItemDemand(.grindingStone) {
            job.productFarmItem = .grindingStone
        }
        guard job.productFarmItem == nil else { return }
        let scarce = scarceProduct(for: kind, skill: level)
        switch kind {
        case .craftWood:
            if scarce == .fence { job.productFarmItem = .fence }
            else { job.product = scarce ?? .woodDecoration }
        case .craftStone:
            if needsBricks || queenRestartNeeds(.craftStone, skill: level) { job.product = .bricks }
            else if scarce == .grindingStone { job.productFarmItem = .grindingStone }
            else { job.product = scarce ?? (level >= Balance.brickCraftMinimumSkill ? .bricks : .stoneDecoration) }
        case .craftIron:
            job.product = scarce ?? (level >= Balance.nailsMinimumSkill ? .nails : .ironDecoration)
        default: break
        }
    }

    func selectIronCraftTool(_ index: Int) {
        guard let job = world.people[index].job, job.kind == .craftIron else { return }
        let tool = preferredToolDemand(for: world.people[index], craftSkill: job.skill)
        if let tool {
            world.people[index].job?.productTool = tool
            world.people[index].job?.product = nil
        } else if let product = job.product {
            let tool: World.ToolKind?
            switch product {
            case .shovel: tool = .shovel
            case .pencil: tool = .pencil
            case .pickaxe: tool = .pickaxe
            case .gun: tool = .gun
            default: tool = nil
            }
            if let tool {
                world.people[index].job?.productTool = tool
                world.people[index].job?.product = nil
            }
        }
    }

}
