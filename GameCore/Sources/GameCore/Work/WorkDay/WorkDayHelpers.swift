import Foundation

struct WorldRouteKey: Hashable {
    let start: GridPoint
    let end: GridPoint
}

extension GameEngine {
    func childStudySkill(personIndex: Int, houseIndex: Int, schoolID: ID, forecast: Bool) -> Skill {
        let person = world.people[personIndex]
        let house = world.houses[houseIndex]
        let accelerated = (world.acceleratedChildIDs ?? []).contains(person.id)
        let queenResidentSubject: Skill?
        if case let .educate(childID, subject)? = house.queenResidentPlan?.housingChoice,
           childID == person.id, house.queenResidentPlan?.interest == .queen {
            queenResidentSubject = subject
        } else {
            queenResidentSubject = nil
        }
        let broad = educationPrefersBreadth(personIndex: personIndex, houseIndex: houseIndex)
        let interest = world.people[personIndex].educationPlan?.interest
        let householdInterest = interest == .household
        let risk = min(Balance.riskMaximum, max(0, house.riskLevel ?? 0))
        let villageRisk = min(Balance.riskMaximum, max(0, world.generalRiskLevel ?? 0))
        let childChoice = (householdInterest && risk <= 1) ||
            (interest == .village && villageRisk <= 1)
        let mood = world.resolvedMood(for: person)
        var candidates = Skill.allCases.map { SkillLevel(skill: $0, level: skill(person, $0)) }
        let limit: Int?
        if householdInterest {
            limit = max(1, Balance.riskMaximum - risk)
        } else if interest == .village {
            if villageRisk <= 1 {
                limit = min(Skill.allCases.count, Balance.riskMaximum)
            } else {
                limit = min(Skill.allCases.count, 1 + villageRisk)
            }
        } else {
            limit = nil
        }
        if let limit, person.skills.count >= limit { candidates = person.skills }
        let allowed = queenLimitedSchoolSubjects(personIndex: personIndex, candidates: candidates.map(\.skill))
        candidates.removeAll { !allowed.contains($0.skill) }
        let ordered = candidates.sorted {
            $0.level == $1.level ? $0.skill.rawValue < $1.skill.rawValue : $0.level < $1.level
        }
        let hasChoice = ordered.first?.skill != ordered.last?.skill
        let queenAccelerating = accelerated || queenResidentSubject != nil ||
            (!broad && world.strictness == .extremelyStrict && hasChoice &&
             (forecast ? world.strictness : queenDecisionStrictness()) == .extremelyStrict)
        let householdAccelerating = householdInterest && risk == Balance.riskMaximum
        let focus = queenAccelerating || householdAccelerating ||
            mood == .angry || (childChoice && mood == .neutral)
        let sorted = candidates.sorted {
            if $0.level == $1.level { return $0.skill.rawValue < $1.skill.rawValue }
            return focus ? $0.level > $1.level : $0.level < $1.level
        }
        let tied = sorted.first.map { first in sorted.filter { $0.level == first.level } } ?? []
        let chosen: Skill
        if let queenResidentSubject, candidates.contains(where: { $0.skill == queenResidentSubject }) {
            chosen = queenResidentSubject
        } else if !childChoice && mood == .neutral && !queenAccelerating && !householdAccelerating && sorted.count > 1 {
            chosen = sorted[Int.random(in: sorted.indices, using: &world.rng)].skill
        } else if childChoice && tied.count > 1 {
            chosen = tied[Int.random(in: tied.indices, using: &world.rng)].skill
        } else {
            chosen = sorted.first?.skill ?? .woodGathering
        }
        if queenAccelerating, let ordinary = ordered.first?.skill, chosen != ordinary {
            emit(.queenIntervention, severity: .high, person: person, skill: chosen,
                 details: [EventFact(key: "action", text: "study", number: nil, entityID: schoolID)])
        }
        return chosen
    }

    var blockedCells: Set<GridPoint> {
        StarterLayout.waterCells.union([world.main.position] + world.houses.map(\.position) +
            world.buildings.map(\.position) + (world.hotel.map { [$0.position] } ?? []) +
            (world.trainStation.map { [$0.position] } ?? []))
    }

    func route(_ start: GridPoint, _ end: GridPoint) -> GridRoute.Route? {
        let baseBlocked = blockedCells
        let site: FairSite?
        if case let .reserved(available) = fairSiteAvailability() {
            site = available
        } else {
            site = nil
        }
        let siteChanged = site != cachedFairRouteSite
        if siteChanged {
            cachedFairRouteSite = site
            cachedFairRouteCells = site?.cells ?? []
        }
        let fairCells = cachedFairRouteCells
        let roads = Set(world.roads)
        if cachedRouteBlocked != baseBlocked || cachedRouteRoads != roads || siteChanged {
            cachedRouteBlocked = baseBlocked
            cachedRouteRoads = roads
            cachedRoutes.removeAll()
            cachedUnreachableRoutes.removeAll()
        }
        guard fairCells.contains(start) || !fairCells.contains(end) else { return nil }
        let key = WorldRouteKey(start: start, end: end)
        if let result = cachedRoutes[key] { return result }
        if cachedUnreachableRoutes.contains(key) { return nil }
        if cachedRoutes.count + cachedUnreachableRoutes.count >= 1_024 {
            cachedRoutes.removeAll()
            cachedUnreachableRoutes.removeAll()
        }
        guard let result = GridRoute.find(from: start, to: end, blocked: baseBlocked.union(fairCells), roads: roads,
                                          cornerBlockers: fairCells,
                                          escapeBlocked: fairCells.subtracting(baseBlocked)) else {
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

    func householdDailyFoodNeed(_ house: World.House) -> Int {
        world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
    }

    // D-414: food for one full day for all current residents.
    func householdHasLearningFood(_ house: World.House) -> Bool {
        house.food >= householdDailyFoodNeed(house)
    }

    func adultLearningFoodTarget(_ house: World.House) -> Int {
        let fraction = min(1, max(0, world.effectiveRisk(for: house) / Balance.riskEffectReference))
        let days = Double(Balance.adultLearningMaximumFoodDays) -
            fraction * Double(Balance.adultLearningMaximumFoodDays - Balance.foodDemandDays)
        return Int(ceil(Double(householdDailyFoodNeed(house)) * days))
    }

    func householdHasAdultLearningFood(_ house: World.House) -> Bool {
        house.food >= adultLearningFoodTarget(house)
    }

    func householdNeedsFoodMoney(_ house: World.House) -> Bool {
        let price = max(1, world.lastFoodPrice ?? Balance.basicMarketPrice)
        let missingFood = max(0, adultLearningFoodTarget(house) - house.food)
        return missingFood > 0 && house.budget / price < missingFood
    }

    func householdNeedsUpgradeMoney(_ house: World.House) -> Bool {
        guard let missing = upgradeShortfall(house) else { return false }
        let adults = world.people.filter {
            !$0.isDead && $0.kind == .adult && $0.homeID == house.id &&
                $0.pregnancyDueDay == nil && $0.divineSleeping != true
        }
        func canProduce(_ skillName: Skill, building: BuildingType, minimum: Int) -> Bool {
            world.buildings.contains { $0.type == building } &&
                adults.contains { skill($0, skillName) >= minimum }
        }
        let purchases: [(Int, Int)] = [
            (canProduce(.woodGathering, building: .woodGathererOffice, minimum: Balance.minimumWorkSkill) ? 0 : missing.wood,
             Balance.basicMarketPrice),
            (canProduce(.ironGathering, building: .ironGathererOffice, minimum: Balance.minimumWorkSkill) ? 0 : missing.iron,
             Balance.basicMarketPrice),
            (canProduce(.stoneWorking, building: .stoneMasonry, minimum: Balance.brickCraftMinimumSkill) ? 0 : missing.bricks,
             Balance.brickBasePrice)
        ]
        let constructionCost = (house.level + 1) * Balance.constructionCoinsPerLevel
        guard house.budget >= constructionCost else { return true }
        var remaining = house.budget - constructionCost
        for (quantity, price) in purchases where quantity > 0 {
            guard price > 0 else {
                world.simulationError = "Invalid market price when planning a household upgrade."
                return false
            }
            guard quantity <= remaining / price else { return true }
            remaining -= quantity * price
        }
        return false
    }

    private func eligibleMarketSellers(for houseID: ID) -> [World.Person] {
        world.people.filter { person in
            !person.isDead && person.kind == .adult && person.homeID == houseID &&
                person.pregnancyDueDay == nil && person.divineSleeping != true &&
                !hasOngoingSpecialWork(person) && !returningMarketSeller(person) &&
                !returningVisitorOrder(person)
        }.sorted {
            let a = max(skill($0, .hunting), skill($0, .farming))
            let b = max(skill($1, .hunting), skill($1, .farming))
            if a != b { return a < b }
            let ta = skill($0, .trading), tb = skill($1, .trading)
            return ta == tb ? $0.id < $1.id : ta > tb
        }
    }

    // D-405/D-431: reserve an actual seller before scheduling school or work
    // when food is needed or a household must earn money to buy it.
    func neededFoodSellerIDs(excluding reserved: Set<ID> = []) -> Set<ID> {
        let buyers = world.houses.indices.filter { index in
            let house = world.houses[index]
            return house.food < max(householdDailyFoodNeed(house), queenResidentFoodTarget(house)) &&
                (house.budget >= Balance.basicMarketPrice || marketOfferResource(index) != nil) &&
                world.people.contains {
                    !$0.isDead && $0.kind == .adult && $0.homeID == house.id &&
                        $0.divineSleeping != true && !hasOngoingSpecialWork($0) &&
                        !returningMarketSeller($0) && !returningVisitorOrder($0)
                }
        }.map { world.houses[$0] }
        var sellers = Set<ID>()
        for index in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            let house = world.houses[index]
            guard let (resource, _) = marketOfferResource(index),
                  let market = closestMarket(to: house.position) else { continue }
            let needsFoodSale = resource == .food && buyers.contains(where: { buyer in
                      buyer.id != house.id &&
                          route(buyer.position, market.position) != nil &&
                          route(market.position, buyer.position) != nil
                  })
            let needsFoodMoney = resource != .food && householdNeedsFoodMoney(house)
            guard needsFoodSale || needsFoodMoney else { continue }
            let departure = morningDepartureMinute(for: house.id)
            guard let outward = residentTravelMinutes(from: house.position, to: market.position,
                                                       departingAt: departure),
                  outward <= Double(Balance.workStartMinute - departure),
                  marketCommonReturnDeparture(from: market.position, homes: [house.position],
                                              earliest: Balance.workStartMinute) != nil else { continue }
            guard let seller = eligibleMarketSellers(for: house.id).first(where: {
                !reserved.contains($0.id)
            }) else { continue }
            if needsFoodMoney && house.food < householdDailyFoodNeed(house) {
                let foodAvailable = world.houses.indices.contains {
                    $0 != index && reachableMarketFoodOfferAmount($0) > 0
                }
                if !foodAvailable {
                    let (candidates, _) = autonomousWorkCandidates(
                        person: seller, houseIndex: index, isSeller: false, hungry: true,
                        foodShortage: true, decisionStrictness: { .friendly },
                        earlyDepartureMinute: departure,
                        isBlocked: { _, building in
                            self.world.people.filter {
                                !$0.isDead && self.hasOngoingSpecialWork($0) &&
                                    $0.job?.buildingID == building.id && $0.job?.finished == false
                            }.count >= Balance.workerCapacity(level: building.level)
                        }
                    )
                    if candidates.contains(where: {
                        [.hunting, .plant, .farm].contains($0.kind) && !$0.blocked
                    }) { continue }
                }
            }
            sellers.insert(seller.id)
        }
        return sellers
    }

    /// Reserve sellers for surplus inputs needed to build the first farm.
    /// Food sellers remain first and a household still supplies at most one.
    func neededFarmMaterialSellerIDs(excluding foodSellers: Set<ID>, reserved: Set<ID> = []) -> Set<ID> {
        guard let missing = firstFarmMaterialShortfall() else { return [] }
        var sellers = Set<ID>()
        var needed: [ResourceKind: Int] = [.wood: missing.wood, .iron: missing.iron, .stone: missing.stone]
        for index in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            let house = world.houses[index]
            guard !world.people.contains(where: { $0.homeID == house.id && foodSellers.contains($0.id) }),
                  let (resource, amount) = marketOfferResource(index), (needed[resource] ?? 0) > 0,
                  let market = closestMarket(to: house.position) else { continue }
            let departure = morningDepartureMinute(for: house.id)
            guard let outward = residentTravelMinutes(from: house.position, to: market.position,
                                                       departingAt: departure),
                  outward <= Double(Balance.workStartMinute - departure),
                  marketCommonReturnDeparture(from: market.position, homes: [house.position],
                                              earliest: Balance.workStartMinute) != nil else { continue }
            guard let seller = eligibleMarketSellers(for: house.id).first(where: {
                !reserved.contains($0.id)
            }) else { continue }
            sellers.insert(seller.id)
            needed[resource] = max(0, (needed[resource] ?? 0) - amount)
        }
        return sellers
    }

    func firstFarmPriorityBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition],
        urgent: Bool = false
    ) -> (personID: ID, projectID: ID)? {
        let projectExists = workplaceBuildings(.farm).isEmpty && world.allConstructionProjects.contains {
            $0.isNew && WorkplaceGroup.farm.buildingTypes.contains($0.building.type)
        }
        guard urgent || projectExists || firstFarmMaterialShortfall() != nil else { return nil }
        for i in jobAssignmentOrder() {
            let person = world.people[i]
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  !reserved.contains(person.id),
                  person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
                  skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill else { continue }
            let costs = projectMaterials(level: Balance.starterLevel, skill: skill(person, .buildingEfficiency))
            guard urgent || projectExists || (world.queenWood >= costs.0 &&
                  world.queenIron >= costs.1 && world.queenStone >= costs.2),
                  let project = prepareConstruction(for: person, farmOnly: true) else { continue }
            return (person.id, project.building.id)
        }
        return nil
    }

    func firstUnworkedFarmWorker(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition], foodShortage: Bool
    ) -> ID? {
        guard let farm = workplaceBuildings(.farm).first(where: { $0.farmWorkedDay == nil }) else { return nil }
        var candidates: [(id: ID, level: Int)] = []
        for person in world.people.sorted(by: { $0.id < $1.id }) {
            guard !reserved.contains(person.id),
                  !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .farm),
                  let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else { continue }
            let (work, _) = autonomousWorkCandidates(
                person: person, houseIndex: h, isSeller: false, hungry: false,
                foodShortage: foodShortage, decisionStrictness: { .friendly },
                earlyDepartureMinute: morningDepartureMinute(for: world.houses[h].id),
                isBlocked: { _, building in
                    self.world.people.filter {
                        !$0.isDead && self.hasOngoingSpecialWork($0) &&
                            $0.job?.buildingID == building.id && $0.job?.finished == false
                    }.count >= Balance.workerCapacity(level: building.level)
                })
            guard let candidate = work.first(where: {
                $0.kind == .farm && $0.building?.id == farm.id && !$0.blocked
            }) else { continue }
            candidates.append((person.id, candidate.level))
        }
        return skillWeightedPerson(candidates)
    }

    func skillWeightedPerson(_ candidates: [(id: ID, level: Int)]) -> ID? {
        if candidates.count == 1 { return candidates[0].id }
        guard !candidates.isEmpty else { return nil }
        let total = candidates.reduce(0) { $0 + $1.level }
        var roll = Int.random(in: 0..<total, using: &world.rng)
        for candidate in candidates {
            if roll < candidate.level { return candidate.id }
            roll -= candidate.level
        }
        world.simulationError = "Invalid skill-weighted worker selection."
        return nil
    }

    func neededFarmMaterialGatherers(excluding reserved: Set<ID>) -> [ID: World.WorkKind] {
        guard world.buildings.contains(where: { $0.type == .market }),
              let missing = firstFarmMaterialShortfall() else { return [:] }
        var result: [ID: World.WorkKind] = [:]
        for (resource, kind, amount) in [(ResourceKind.wood, World.WorkKind.wood, missing.wood),
                                         (.iron, .iron, missing.iron), (.stone, .stone, missing.stone)] {
            guard amount > 0 else { continue }
            var offered = 0
            for index in world.houses.indices {
                guard world.people.contains(where: {
                    reserved.contains($0.id) && $0.homeID == world.houses[index].id
                }), let offer = marketOfferResource(index), offer.0 == resource else { continue }
                offered += min(Int.max - offered, offer.1)
            }
            var availableToQueen = offered
            for house in world.houses.sorted(by: { $0.id < $1.id }) {
                guard house.food >= householdDailyFoodNeed(house),
                      house.budget >= Balance.basicMarketPrice,
                      world.people.contains(where: {
                          !$0.isDead && $0.kind == .adult && $0.homeID == house.id
                      }) else { continue }
                let shortfall = upgradeShortfall(house)
                let demand: Int
                switch resource {
                case .wood: demand = shortfall?.wood ?? 0
                case .iron: demand = shortfall?.iron ?? 0
                case .stone: demand = craftStoneShortfall(house)
                default: demand = 0
                }
                availableToQueen -= min(availableToQueen, demand)
            }
            guard availableToQueen < amount else { continue }
            var eligible: [(id: ID, level: Int)] = []
            for person in world.people.sorted(by: { $0.id < $1.id }) {
                guard !reserved.contains(person.id), result[person.id] == nil,
                      !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                      person.divineSleeping != true, !hasOngoingSpecialWork(person),
                      !returningMarketSeller(person), !returningVisitorOrder(person),
                      let h = world.houses.firstIndex(where: { $0.id == person.homeID }),
                      world.houses[h].food >= householdDailyFoodNeed(world.houses[h]) else { continue }
                let (candidates, _) = autonomousWorkCandidates(
                    person: person, houseIndex: h, isSeller: false, hungry: false,
                    decisionStrictness: { .friendly },
                    earlyDepartureMinute: morningDepartureMinute(for: world.houses[h].id),
                    isBlocked: { _, building in
                        self.world.people.filter {
                            !$0.isDead && self.hasOngoingSpecialWork($0) &&
                                $0.job?.buildingID == building.id && $0.job?.finished == false
                        }.count >= Balance.workerCapacity(level: building.level)
                    })
                guard let candidate = candidates.first(where: { $0.kind == kind && !$0.blocked }) else { continue }
                eligible.append((person.id, candidate.level))
            }
            if eligible.count == 1, let person = eligible.first {
                result[person.id] = kind
                return result
            }
            if !eligible.isEmpty {
                let total = eligible.reduce(0) { $0 + $1.level }
                var roll = Int.random(in: 0..<total, using: &world.rng)
                for person in eligible {
                    if roll < person.level {
                        result[person.id] = kind
                        return result
                    }
                    roll -= person.level
                }
            }
        }
        return result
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
                person.pregnancyDueDay == nil &&
                person.divineSleeping != true && !hasOngoingSpecialWork(person) &&
                !returningMarketSeller(person) && !returningVisitorOrder(person)
              }) else { return 0 }
        return amount
    }

    // D-431: available market food must cover the current village food deficit.
    func villageFoodShortage(
        allowingEarlyDeparturePlanning: Bool = false, plannedFoodSellers: Set<ID>? = nil
    ) -> Bool {
        let deficit = world.houses.reduce(0) { total, house in
            let need = world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            return total + max(0, need - house.food)
        }
        guard deficit > 0 else { return false }
        let availableFood = world.houses.indices.reduce(0) { total, index in
            if let plannedFoodSellers, !world.people.contains(where: {
                $0.homeID == world.houses[index].id && plannedFoodSellers.contains($0.id)
            }) { return total }
            return total + reachableMarketFoodOfferAmount(index,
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
        hasConstrainedFairTrip(person.id) ||
            person.residentBusTrip != nil || person.newspaperFoodTrip != nil ||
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
        for project in world.allConstructionProjects where project.payerHouseID == nil && project.needsRestartPayment {
            switch kind {
            case .wood where world.queenWood < project.wood: return true
            case .iron where world.queenIron < project.iron: return true
            case .stone where project.isNew && world.queenStone < project.masonry: return true
            case .craftStone where !project.isNew && level >= Balance.brickCraftMinimumSkill &&
                world.queenBricks < project.masonry: return true
            default: continue
            }
        }
        return false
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
