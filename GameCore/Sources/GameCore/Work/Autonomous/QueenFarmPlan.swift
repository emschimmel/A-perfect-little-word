extension World {
    struct QueenFarmPlan: Codable, Sendable {
        struct Participant: Codable, Equatable, Sendable {
            var id: ID
            var skill: Int
            var influence: RiskInfluenceView
        }

        struct Option: Codable, Equatable, Sendable {
            var buildingID: ID?
            var level: Int
            var position: GridPoint
            var builderIDs: [ID]
        }

        struct Context: Codable, Equatable, Sendable {
            var participants: [Participant]
            var options: [Option]
            var strictness: QueenStrictness
            var queenMood: MoodView?
            var queenGoodMood: Bool
        }

        // World is copied in planning; keep this optional plan off the stack.
        indirect enum Storage: Codable, Sendable {
            case value(Context, OrdinaryWorkPlan.Interest, QueenStrictness?, Option?, ID?)
        }
        private var storage: Storage

        init(context: Context, interest: OrdinaryWorkPlan.Interest, decision: QueenStrictness?,
             option: Option?, projectID: ID?) {
            storage = .value(context, interest, decision, option, projectID)
        }
        var context: Context {
            switch storage { case let .value(context, _, _, _, _): return context }
        }
        var option: Option? {
            switch storage { case let .value(_, _, _, option, _): return option }
        }
        var interest: OrdinaryWorkPlan.Interest {
            switch storage { case let .value(_, interest, _, _, _): return interest }
        }
        var decision: QueenStrictness? {
            switch storage { case let .value(_, _, decision, _, _): return decision }
        }
        var projectID: ID? {
            get {
                switch storage { case let .value(_, _, _, _, projectID): return projectID }
            }
            set {
                switch storage {
                case let .value(context, interest, decision, option, _):
                    storage = .value(context, interest, decision, option, newValue)
                }
            }
        }
    }
}

extension GameEngine {
    private func farmPlanBuilders(
        at position: GridPoint, targetLevel: Int, isNew: Bool,
        prohibitions: [FoodWageProfessionProhibition], requiresPayment: Bool = true
    ) -> [World.QueenFarmPlan.Participant] {
        world.people.sorted { $0.id < $1.id }.compactMap { person in
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.divineSleeping != true, !hasOngoingSpecialWork(person),
                  !returningMarketSeller(person), !returningVisitorOrder(person),
                  !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
                  let home = world.houses.first(where: { $0.id == person.homeID }) else { return nil }
            let level = skill(person, .buildingEfficiency)
            guard level >= Balance.minimumWorkSkill else { return nil }
            let costs = projectMaterials(level: targetLevel, skill: level)
            let fences = !isNew && targetLevel >= Balance.farmFenceUpgradeLevel
                ? Balance.farmSpecialItemsPerUpgrade : 0
            let stones = !isNew && targetLevel >= Balance.farmGrindingStoneUpgradeLevel
                ? Balance.farmSpecialItemsPerUpgrade : 0
            guard !requiresPayment || (world.queenWood >= costs.0 && world.queenIron >= costs.1 &&
                  (isNew ? world.queenStone : world.queenBricks) >= costs.2 &&
                  world.queenFences >= fences && world.queenGrindingStones >= stones),
                  let outward = residentTravelMinutes(from: home.position, to: position,
                                                      departingAt: departureMinute),
                  outward <= Double(Balance.workStartMinute - departureMinute),
                  residentLatestDeparture(from: position, to: home.position,
                                          earliest: Balance.workStartMinute,
                                          by: Balance.dinnerMinute) != nil else { return nil }
            return .init(id: person.id, skill: level, influence: world.riskInfluence(for: home))
        }
    }

    func queenFarmPriorityBuilder(
        prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        guard world.queenFocus == .buildFarms else {
            world.queenFarmPlan = nil
            return nil
        }
        if let plan = world.queenFarmPlan, let projectID = plan.projectID,
           let project = world.constructionProject(id: projectID) {
            guard !world.people.contains(where: {
                !$0.isDead && $0.job?.kind == .builder && $0.job?.finished == false &&
                    $0.job?.buildingID == projectID && $0.job?.divineConstruction != nil
            }) else { return nil }
            let builders = farmPlanBuilders(at: project.building.position,
                targetLevel: project.targetLevel, isNew: project.isNew, prohibitions: prohibitions,
                requiresPayment: project.needsRestartPayment)
            // D-945: reconsider this project's leading interest when its
            // eligible builders or their household influences change. The
            // already paid project remains available to ordinary planning.
            let previousBuilders = plan.context.participants.filter {
                plan.option?.builderIDs.contains($0.id) == true
            }
            let changed = previousBuilders != builders ||
                plan.context.strictness != world.strictness ||
                plan.context.queenMood != world.resolvedQueenMood() ||
                plan.context.queenGoodMood != world.queenGoodMood
            if changed {
                var context = plan.context
                context.participants = builders
                context.strictness = world.strictness
                context.queenMood = world.resolvedQueenMood()
                context.queenGoodMood = world.queenGoodMood
                var option = plan.option
                option?.builderIDs = builders.map(\.id)
                if builders.isEmpty {
                    world.queenFarmPlan = .init(context: context, interest: plan.interest,
                                                decision: plan.decision, option: option, projectID: projectID)
                    return nil
                }
                let total = builders.reduce(0.0) { $0 + Double($1.skill) }
                let village = builders.reduce(0.0) { $0 + Double($1.skill) * $1.influence.village } / total
                let household = builders.reduce(0.0) { $0 + Double($1.skill) * $1.influence.household } / total
                let roll = world.rng.nextUnit()
                let interest: World.OrdinaryWorkPlan.Interest =
                    roll < village ? .village : (roll < village + household ? .household : .queen)
                let decision = interest == .queen ? queenDecisionStrictness() : nil
                world.queenFarmPlan = .init(context: context, interest: interest,
                                            decision: decision, option: option, projectID: projectID)
            }
            guard let current = world.queenFarmPlan, current.interest == .queen,
                  let decision = current.decision,
                  [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision)
            else { return nil }
            guard let builderID = skillWeightedPerson(builders.map { ($0.id, $0.skill) }) else { return nil }
            if project.needsRestartPayment {
                var restarted = project
                guard payProject(restarted) else { return nil }
                restarted.needsRestartPayment = false
                restarted.idleDays = 0
                guard world.updateConstructionProject(restarted) else {
                    world.simulationError = "Farm project disappeared during restart."
                    return nil
                }
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(restarted.building) +
                     [EventFact(key: "targetLevel", text: nil, number: restarted.targetLevel, entityID: nil)])
            }
            return (builderID, projectID)
        }
        if world.queenFarmPlan?.projectID != nil { world.queenFarmPlan = nil }

        var options: [World.QueenFarmPlan.Option] = []
        var participants: [ID: World.QueenFarmPlan.Participant] = [:]
        if !world.allConstructionProjects.contains(where: {
            $0.isNew && WorkplaceGroup.farm.buildingTypes.contains($0.building.type)
        }), let position = world.newBuildingPosition() {
            let builders = farmPlanBuilders(at: position, targetLevel: Balance.starterLevel,
                                            isNew: true, prohibitions: prohibitions)
            if !builders.isEmpty {
                options.append(.init(buildingID: nil, level: Balance.starterLevel,
                                     position: position, builderIDs: builders.map(\.id)))
                for builder in builders { participants[builder.id] = builder }
            }
        }
        for building in workplaceBuildings(.farm) where
            building.level < Balance.maximumProductionBuildingLevel &&
            world.constructionProject(id: building.id) == nil {
            let builders = farmPlanBuilders(at: building.position, targetLevel: building.level + 1,
                                            isNew: false, prohibitions: prohibitions)
            if !builders.isEmpty {
                options.append(.init(buildingID: building.id, level: building.level + 1,
                                     position: building.position, builderIDs: builders.map(\.id)))
                for builder in builders { participants[builder.id] = builder }
            }
        }
        let people = participants.values.sorted { $0.id < $1.id }
        guard !people.isEmpty, !options.isEmpty else {
            world.queenFarmPlan = nil
            return nil
        }
        let context = World.QueenFarmPlan.Context(
            participants: people, options: options, strictness: world.strictness,
            queenMood: world.resolvedQueenMood(), queenGoodMood: world.queenGoodMood)
        if world.queenFarmPlan?.context != context {
            let total = people.reduce(0.0) { $0 + Double($1.skill) }
            let village = people.reduce(0.0) { $0 + Double($1.skill) * $1.influence.village } / total
            let household = people.reduce(0.0) { $0 + Double($1.skill) * $1.influence.household } / total
            let roll = world.rng.nextUnit()
            let interest: World.OrdinaryWorkPlan.Interest =
                roll < village ? .village : (roll < village + household ? .household : .queen)
            let decision = interest == .queen ? queenDecisionStrictness() : nil
            let canDirect = decision.map {
                [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains($0)
            } == true
            let option = canDirect ? options[Int.random(in: options.indices, using: &world.rng)] : nil
            world.queenFarmPlan = .init(context: context, interest: interest,
                                        decision: decision, option: option, projectID: nil)
        }
        guard let option = world.queenFarmPlan?.option else { return nil }
        let available = people.filter { option.builderIDs.contains($0.id) }
        guard let builderID = skillWeightedPerson(available.map { ($0.id, $0.skill) }),
              let builder = world.people.first(where: { $0.id == builderID }) else { return nil }
        let costs = projectMaterials(level: option.level, skill: skill(builder, .buildingEfficiency))
        var building: World.Building
        let isNew = option.buildingID == nil
        if let id = option.buildingID {
            guard let existing = world.buildings.first(where: { $0.id == id }) else { return nil }
            building = existing
        } else {
            let types = FarmType.allCases
            let type = types[Int.random(in: types.indices, using: &world.rng)]
            guard let name = generateBuildingName(type.buildingType) else { return nil }
            building = .init(id: world.nextID, name: name, type: type.buildingType, position: option.position)
            building.farmType = type
            building.farmStock = 0
        }
        var project = World.ConstructionProject(building: building, isNew: isNew,
            targetLevel: option.level, payerHouseID: nil, wood: costs.0, iron: costs.1, masonry: costs.2)
        if !isNew { project.skillGains = building.craftSkillGains }
        guard startConstructionProject(project) else { return nil }
        if isNew { world.nextID += 1 }
        world.queenFarmPlan?.projectID = building.id
        emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
             [EventFact(key: "targetLevel", text: nil, number: option.level, entityID: nil)])
        return (builderID, building.id)
    }
}
