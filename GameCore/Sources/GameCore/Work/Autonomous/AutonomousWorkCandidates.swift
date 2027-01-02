import Foundation

struct AutonomousHouseholdConditions {
    let hungry: Bool
    let avoidBuilding: Bool
    let needsUpgradeWood: Bool
    let needsBricks: Bool
    let canCraftBricks: Bool
}

extension GameEngine {
    /// The morning planner's household conditions, without RNG or mutation.
    func autonomousHouseholdConditions(
        person: World.Person, house: World.House, economicRescue: Bool
    ) -> AutonomousHouseholdConditions {
        let occupants = world.people.filter { !$0.isDead && $0.homeID == house.id }
        let needed = occupants.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        } * Balance.foodDemandDays
        let risk = world.riskEffect(for: house)
        let buildFoodThreshold = Int(ceil(Double(needed) * max(0, 1 - risk * Balance.riskBuildFoodTolerancePerLevel)))
        let needsUpgradeWood = (upgradeShortfall(house)?.wood ?? 0) > 0 &&
            skill(person, .woodGathering) >= Balance.minimumWorkSkill &&
            world.gatherables.filter { $0.kind == .tree }.count >= Balance.objectsPerWorkday
        let needsBricks = (upgradeShortfall(house)?.bricks ?? 0) > 0 &&
            skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill
        return .init(
            hungry: economicRescue || house.food < Int(ceil(Double(needed) * max(0, 1 - risk * Balance.riskJobFoodTolerancePerLevel))),
            avoidBuilding: house.food < buildFoodThreshold,
            needsUpgradeWood: needsUpgradeWood,
            needsBricks: needsBricks,
            canCraftBricks: needsBricks && house.stone >= Balance.craftingInputPerWorker &&
                world.buildings.contains { $0.type == .stoneMasonry }
        )
    }

    /// Builds the ordinary scored candidates without reserving stock. The
    /// optional predicates let a staged same-day planner substitute current
    /// capacity and full-task travel checks for the morning checks. A caller
    /// must provide both for D-592/D-593; this function alone is not a replan.
    func autonomousWorkCandidates(
        person: World.Person,
        houseIndex: Int,
        isSeller: Bool,
        hungry: Bool,
        foodShortage: Bool = false,
        decisionStrictness: () -> QueenStrictness,
        earlyDepartureMinute: Int? = nil,
        gatheringObjectsNeeded: Int? = nil,
        fullTaskFeasible: ((World.WorkKind, World.Building?) -> Bool)? = nil,
        isBlocked: ((World.WorkKind, World.Building) -> Bool)? = nil
    ) -> ([AutonomousWorkSelection.Candidate], QueenStrictness?) {
        let house = world.houses[houseIndex]
        let kinds: [World.WorkKind] = [.wood, .iron, .stone, .hunting, .plant, .farm,
                                       .craftWood, .craftIron, .craftStone, .market]
        var candidates: [AutonomousWorkSelection.Candidate] = []
        var workDecision: QueenStrictness?
        for kind in kinds {
            if kind == .market && !isSeller { continue }
            let foodGatheringWork = [.hunting, .plant, .farm].contains(kind)
            let isBeginnerFoodWork = (foodShortage && foodGatheringWork || kind == .farm || kind == .plant) &&
                person.kind == .adult && skill(person, kind.skill) < Balance.minimumWorkSkill
            let level = kind == .market
                ? max(Balance.minimumWorkSkill, skill(person, kind.skill))
                : (isBeginnerFoodWork ? Balance.minimumWorkSkill : skill(person, kind.skill))
            guard level >= Balance.minimumWorkSkill else { continue }
            if let object = kind.objectKind,
               world.gatherables.filter({ $0.kind == object }).count <
                    (gatheringObjectsNeeded ?? Balance.objectsPerWorkday) { continue }
            let buildings = world.buildings.filter { building in
                workplaceType(kind).contains(building.type) &&
                (kind != .market || building.id == closestMarket(to: house.position)?.id)
            }
            let possible = kind == .plant ? [nil] : buildings.map { Optional($0) }
            for building in possible {
                let blocked = building.map { building in
                    if let isBlocked { return isBlocked(kind, building) }
                    return kind != .market && world.people.filter {
                        $0.job?.buildingID == building.id && $0.job?.kind != .student
                    }.count >= Balance.workerCapacity(level: building.level)
                } ?? false
                if let fullTaskFeasible {
                    guard fullTaskFeasible(kind, building) else { continue }
                } else if let building {
                    let candidateDepartureMinute = ([.market, .hunting, .farm].contains(kind))
                        ? (earlyDepartureMinute ?? departureMinute) : departureMinute
                    guard let outward = residentTravelMinutes(from: house.position, to: building.position,
                                                               departingAt: candidateDepartureMinute),
                          outward <= Double(Balance.workStartMinute - candidateDepartureMinute),
                          residentLatestDeparture(from: building.position, to: house.position,
                              earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil
                    else { continue }
                }
                if kind == .market && marketOfferResource(houseIndex) == nil { continue }
                if kind == .craftWood {
                    guard house.wood - (upgradeRequirements(house)?.wood ?? 0) >= Balance.craftingInputPerWorker,
                          let building,
                          let output = WorkRules.output(.craft, effectiveSkill: level, buildingLevel: building.level,
                              mainBuildingLevel: world.mainLevel),
                          level <= Balance.woodworkingNailThreshold || house.nails >= output else { continue }
                }
                if kind == .craftIron && house.iron < Balance.craftingInputPerWorker { continue }
                if kind == .craftStone && house.stone < Balance.craftingInputPerWorker { continue }
                let foodTask = kind == .hunting || kind == .plant || kind == .farm || kind == .market
                // TODO(implementation): account for other material needs
                // beyond level-one construction and active project restarts.
                if workDecision == nil { workDecision = decisionStrictness() }
                let intervenes = workDecision != .friendly
                let villageNeed = scarceProduct(for: kind, skill: level) != nil ||
                    queenRestartNeeds(kind, skill: level) ||
                    (kind == .wood && world.queenWood < Balance.constructionWoodPerLevel) ||
                    (kind == .iron && world.queenIron < Balance.constructionIronPerLevel) ||
                    (kind == .stone && world.queenStone < Balance.constructionMasonryPerLevel) ||
                    (kind == .craftWood && level >= Balance.fenceCraftMinimumSkill && farmItemDemand(.fence)) ||
                    (kind == .craftStone && level >= Balance.grindingStoneCraftMinimumSkill && farmItemDemand(.grindingStone))
                let survivalWork = foodShortage && foodGatheringWork || hungry && foodTask
                let need: WorkRules.Need = survivalWork
                    ? .survival
                    : (intervenes && villageNeed ? .village : .household)
                let ordinaryNeed: WorkRules.Need = survivalWork ? .survival : .household
                let expectedFood: Int
                switch kind {
                case .farm:
                    expectedFood = building.flatMap {
                        WorkRules.output(.farm, effectiveSkill: level, buildingLevel: $0.level,
                                         mainBuildingLevel: world.mainLevel)
                    } ?? 0
                case .hunting: expectedFood = WorkRules.ObjectKind.wildAnimal.fullDayYield
                case .plant: expectedFood = WorkRules.ObjectKind.plant.fullDayYield
                default: expectedFood = 0
                }
                let ignoresMood = workDecision == .strict || workDecision == .veryStrict ||
                    workDecision == .extremelyStrict
                let overstockMood = level >= Balance.adulthoodSkillLevel &&
                    (kind == .farm || kind.objectKind?.resource == .food) &&
                    world.isHouseholdOverstocked(houseID: house.id, resource: .food)
                candidates.append(.init(kind: kind, building: building,
                                        score: WorkRules.score(need, queenIntervenes: intervenes),
                                        ordinaryScore: WorkRules.score(ordinaryNeed, queenIntervenes: false),
                                        level: level, blocked: blocked, expectedFood: expectedFood,
                                        unhappyWork: !ignoresMood && (overstockMood || level >= Balance.outgrownWorkSkillLevel),
                                        survival: survivalWork, villageNeed: villageNeed))
            }
        }
        return (candidates, workDecision)
    }

    /// Material reservation and job construction, shared with the morning
    /// planner. Use only after eligibility and feasibility on a staged world.
    func commitAutonomousCandidate(
        _ chosen: AutonomousWorkSelection.Candidate,
        houseIndex: Int,
        needsBricks: Bool
    ) -> World.Job? {
        let house = world.houses[houseIndex]
        var job = World.Job(kind: chosen.kind, buildingID: chosen.building?.id, skill: chosen.level)
        selectCraftProduct(&job, needsBricks: needsBricks)
        if chosen.kind == .farm || [.craftWood, .craftIron, .craftStone].contains(chosen.kind) {
            guard let building = chosen.building,
                  let output = WorkRules.output(chosen.kind == .farm ? .farm : .craft,
                      effectiveSkill: chosen.level, buildingLevel: building.level, mainBuildingLevel: world.mainLevel),
                  let returnMinute = residentLatestDeparture(from: building.position, to: house.position,
                      earliest: Balance.workStartMinute, by: Balance.dinnerMinute) else { return nil }
            job.output = output
            job.returnMinute = returnMinute
            guard job.returnMinute >= Balance.workStartMinute else { return nil }
            switch chosen.kind {
            case .craftWood:
                let nails = chosen.level > Balance.woodworkingNailThreshold ? output : 0
                guard world.houses[houseIndex].wood >= Balance.craftingInputPerWorker,
                      world.houses[houseIndex].nails >= nails else { return nil }
                world.houses[houseIndex].wood -= Balance.craftingInputPerWorker
                world.houses[houseIndex].nails -= nails
                job.reservedCraftInput = Balance.craftingInputPerWorker
                job.reservedNails = nails
                job.reservedCraftHouseID = house.id
            case .craftIron:
                guard world.houses[houseIndex].iron >= Balance.craftingInputPerWorker else { return nil }
                world.houses[houseIndex].iron -= Balance.craftingInputPerWorker
                job.reservedCraftInput = Balance.craftingInputPerWorker
                job.reservedCraftHouseID = house.id
            case .craftStone:
                guard world.houses[houseIndex].stone >= Balance.craftingInputPerWorker else { return nil }
                world.houses[houseIndex].stone -= Balance.craftingInputPerWorker
                job.reservedCraftInput = Balance.craftingInputPerWorker
                job.reservedCraftHouseID = house.id
            default: break
            }
        }
        return job
    }
}
