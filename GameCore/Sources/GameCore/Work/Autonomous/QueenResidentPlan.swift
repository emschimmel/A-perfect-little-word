extension GameEngine {
    func prepareQueenResidentPlans() {
        for index in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            let house = world.houses[index]
            let inputs = world.birthInputs(for: house)
            let wantsFamily = inputs.adults.contains {
                $0.sex == .female && $0.pregnancyDueDay == nil && $0.wantsOwnHome != true
            }
            let needsRoom = inputs.freeSlots <= 0
            let needsFood = house.food < queenResidentRequiredFood(house)
            guard world.queenFocus == .moreResidents, wantsFamily, needsRoom || needsFood else {
                world.houses[index].queenResidentPlan = nil
                continue
            }
            let context = World.QueenResidentPlan.Context(
                residents: world.people.filter { !$0.isDead && $0.homeID == house.id }.map(\.id).sorted(),
                level: house.level, occupiedSlots: world.occupiedHouseSlots(house.id),
                foodShort: needsFood, influence: world.riskInfluence(for: house),
                strictness: world.strictness, queenMood: world.resolvedQueenMood(),
                queenGoodMood: world.queenGoodMood)
            if house.queenResidentPlan?.context != context {
                let roll = world.rng.nextUnit()
                let interest: World.OrdinaryWorkPlan.Interest =
                    roll < context.influence.village ? .village :
                    (roll < context.influence.village + context.influence.household ? .household : .queen)
                let decision = interest == .queen ? queenDecisionStrictness() : nil
                world.houses[index].queenResidentPlan = .init(
                    context: context, interest: interest, decision: decision)
            }
        }
    }

    private func activeQueenResidentPlan(_ house: World.House) -> World.QueenResidentPlan? {
        guard world.queenFocus == .moreResidents, let plan = house.queenResidentPlan,
              plan.interest == .queen, plan.context.strictness == world.strictness,
              plan.context.queenMood == world.resolvedQueenMood(),
              plan.context.queenGoodMood == world.queenGoodMood,
              plan.context.residents == world.people.filter({
                  !$0.isDead && $0.homeID == house.id
              }).map(\.id).sorted(),
              world.birthInputs(for: house).adults.contains(where: {
                  $0.sex == .female && $0.pregnancyDueDay == nil && $0.wantsOwnHome != true
              }) else {
            return nil
        }
        return plan
    }

    func queenResidentNeedsRoom(_ house: World.House) -> Bool {
        guard let plan = activeQueenResidentPlan(house), let decision = plan.decision,
              [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision) else {
            return false
        }
        return world.occupiedHouseSlots(house.id) >= Balance.houseCapacity(level: house.level) &&
            house.level < Balance.maximumHouseLevel && !pendingChildMovesCreateRoom(in: house)
    }

    private func pendingChildMovesCreateRoom(in house: World.House) -> Bool {
        guard !world.pendingChildMoves.isEmpty else { return false }
        var occupied = Dictionary(uniqueKeysWithValues: world.houses.map {
            ($0.id, world.occupiedHouseSlots($0.id))
        })
        var children = Dictionary(uniqueKeysWithValues: world.houses.map { home in
            (home.id, world.people.filter {
                !$0.isDead && $0.kind == .child && $0.homeID == home.id
            }.count)
        })
        var movers = Dictionary(uniqueKeysWithValues: world.people.compactMap { person -> (ID, World.Person)? in
            guard !person.isDead, person.kind == .child else { return nil }
            return (person.id, person)
        })
        for move in world.pendingChildMoves.sorted(by: { $0.childID < $1.childID }) {
            guard var child = movers[move.childID],
                  let destination = world.houses.first(where: { $0.id == move.destinationID }),
                  let slots = occupied[destination.id], let count = children[destination.id],
                  slots < Balance.houseCapacity(level: destination.level),
                  count < Balance.strictChildLimit else { continue }
            if let source = child.homeID {
                occupied[source, default: 0] -= 1
                children[source, default: 0] -= 1
            }
            occupied[destination.id, default: 0] += 1
            children[destination.id, default: 0] += 1
            child.homeID = destination.id
            movers[move.childID] = child
        }
        return (occupied[house.id] ?? world.occupiedHouseSlots(house.id)) <
            Balance.houseCapacity(level: house.level)
    }

    func queenResidentFoodTarget(_ house: World.House) -> Int {
        guard let plan = activeQueenResidentPlan(house), let decision = plan.decision,
              [.moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision) else {
            return 0
        }
        return queenResidentRequiredFood(house)
    }

    private func queenResidentRequiredFood(_ house: World.House) -> Int {
        householdDailyFoodNeed(house) + Balance.childFoodPerDay
    }

    func queenResidentPriorityBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        priorityHouseUpgradeBuilder(excluding: reserved, prohibitions: prohibitions,
                                    needsUpgrade: queenResidentNeedsRoom)
    }

    func childWishPriorityBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        priorityHouseUpgradeBuilder(excluding: reserved, prohibitions: prohibitions,
                                    needsUpgrade: childWishNeedsUpgrade)
    }

    private func priorityHouseUpgradeBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition],
        needsUpgrade: (World.House) -> Bool
    ) -> (personID: ID, projectID: ID)? {
        for house in world.houses.sorted(by: { $0.id < $1.id }) where needsUpgrade(house) {
            let existing = world.constructionProject(id: house.id)
            if let existing, existing.isNew { continue }
            if world.people.contains(where: {
                !$0.isDead && $0.job?.kind == .builder && $0.job?.finished == false &&
                    $0.job?.buildingID == house.id && $0.job?.divineConstruction != nil
            }) { continue }
            let target = existing?.targetLevel ?? house.level + 1
            let builders = world.people.sorted { $0.id < $1.id }.compactMap { person -> (id: ID, level: Int)? in
                guard !reserved.contains(person.id), !person.isDead, person.kind == .adult,
                      person.pregnancyDueDay == nil, person.divineSleeping != true,
                      !hasOngoingSpecialWork(person), !returningMarketSeller(person),
                      !returningVisitorOrder(person),
                      !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
                      let home = world.houses.first(where: { $0.id == person.homeID }) else { return nil }
                let level = skill(person, .buildingEfficiency)
                guard level >= Balance.minimumWorkSkill else { return nil }
                let costs = existing.map { ($0.wood, $0.iron, $0.masonry) } ??
                    houseUpgradeMaterials(level: target, skill: level)
                if existing == nil || existing?.needsRestartPayment == true {
                    guard house.budget >= target * Balance.constructionCoinsPerLevel,
                          house.wood >= costs.0, house.iron >= costs.1, house.bricks >= costs.2 else { return nil }
                }
                guard let outward = residentTravelMinutes(from: home.position, to: house.position,
                                                         departingAt: departureMinute),
                      outward <= Double(Balance.workStartMinute - departureMinute),
                      residentLatestDeparture(from: house.position, to: home.position,
                                              earliest: Balance.workStartMinute,
                                              by: Balance.dinnerMinute) != nil else { return nil }
                return (person.id, level)
            }
            guard let builderID = skillWeightedPerson(builders),
                  let builder = world.people.first(where: { $0.id == builderID }) else { continue }
            if var project = existing {
                if project.needsRestartPayment {
                    guard payProject(project) else { continue }
                    project.needsRestartPayment = false
                    project.idleDays = 0
                    guard world.updateConstructionProject(project) else {
                        world.simulationError = "House project disappeared during restart."
                        return nil
                    }
                    emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) +
                         [EventFact(key: "targetLevel", text: nil, number: target, entityID: nil)])
                }
                return (builderID, house.id)
            }
            let costs = houseUpgradeMaterials(level: target, skill: skill(builder, .buildingEfficiency))
            let building = World.Building(id: house.id, name: house.name, type: .house,
                                          position: house.position, level: house.level)
            let project = World.ConstructionProject(building: building, isNew: false,
                targetLevel: target, payerHouseID: house.id, wood: costs.0, iron: costs.1, masonry: costs.2)
            guard startConstructionProject(project) else { continue }
            emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
                 [EventFact(key: "targetLevel", text: nil, number: target, entityID: nil)])
            return (builderID, house.id)
        }
        return nil
    }
}
