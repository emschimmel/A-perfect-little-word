extension GameEngine {
    func queenLimitedSchoolSubjects(personIndex: Int, candidates: [Skill]) -> [Skill] {
        let person = world.people[personIndex]
        guard let plan = person.educationPlan, plan.interest == .queen,
              plan.context.focus == .learnMore, let decision = plan.queenDecision else {
            return candidates
        }
        let mayDirect = person.kind == .adult ? decision != .friendly :
            [.strict, .veryStrict, .extremelyStrict].contains(decision)
        guard mayDirect else { return candidates }
        let limit = min(6, max(1, Int((1 + 5 * plan.context.influence.queen).rounded())))
        let learned = person.schoolStudiedSkills ?? []
        guard learned.count >= limit else { return candidates }
        return candidates.filter { learned.contains($0) }
    }

    func educationPrefersBreadth(personIndex: Int, houseIndex: Int) -> Bool {
        let house = world.houses[houseIndex]
        let person = world.people[personIndex]
        let context = World.EducationPlan.Context(
            houseID: house.id, houseLevel: house.level,
            residents: world.people.filter { !$0.isDead && $0.homeID == house.id }.map(\.id).sorted(),
            occupiedSlots: world.occupiedHouseSlots(house.id),
            kind: person.kind, influence: world.riskInfluence(for: house),
            strictness: world.strictness, focus: world.queenFocus ?? .none,
            queenMood: world.resolvedQueenMood(), queenGoodMood: world.queenGoodMood,
            schools: world.buildings.filter { $0.type == .school }.map(\.id).sorted(),
            canAffordRestaurant: person.kind == .adult && householdCanAffordRestaurantMeal(house),
            availableSubjects: Skill.allCases.filter { skill(person, $0) < Balance.maximumWorkSkill },
            needsBricks: person.kind == .adult && (upgradeShortfall(house)?.bricks ?? 0) > 0,
            foodOverstocked: person.kind == .adult && world.isHouseholdOverstocked(houseID: house.id, resource: .food)
        )
        if person.educationPlan?.context != context {
            let roll = world.rng.nextUnit()
            let interest: World.OrdinaryWorkPlan.Interest
            if roll < context.influence.village {
                interest = .village
            } else if roll < context.influence.village + context.influence.household {
                interest = .household
            } else {
                interest = .queen
            }
            let decision = interest == .queen ? queenDecisionStrictness() : nil
            world.people[personIndex].educationPlan = .init(
                context: context, interest: interest, queenDecision: decision
            )
        }
        guard let plan = world.people[personIndex].educationPlan else { return false }
        guard plan.interest != .queen || plan.queenDecision != nil else {
            world.simulationError = "Invalid saved queen education-plan decision."
            return false
        }
        if plan.interest == .village { return true }
        guard plan.interest == .queen, context.focus == .learnMore,
              let decision = plan.queenDecision else { return false }
        switch person.kind {
        case .adult: return decision != .friendly
        case .child: return [.strict, .veryStrict, .extremelyStrict].contains(decision)
        }
    }

    /// Keep a leading interest until the available work or its priorities
    /// change. Forecasts and staged replanning operate on their world copies.
    func applyOrdinaryWorkPlan(
        personIndex: Int,
        houseIndex: Int,
        candidates: [AutonomousWorkSelection.Candidate],
        priorities: inout AutonomousWorkSelection.Priorities,
        reservedKind: World.WorkKind? = nil
    ) -> (candidates: [AutonomousWorkSelection.Candidate], decision: QueenStrictness?) {
        guard !candidates.isEmpty else { return (candidates, nil) }
        let house = world.houses[houseIndex]
        let options = candidates.map {
            World.OrdinaryWorkPlan.Option(
                kind: $0.kind, buildingID: $0.building?.id, level: $0.level,
                blocked: $0.blocked, survival: $0.survival,
                villageNeed: $0.villageNeed || $0.kind == .farm, unhappy: $0.unhappyWork,
                expectedFood: $0.expectedFood
            )
        }.sorted {
            if $0.kind != $1.kind { return $0.kind.rawValue < $1.kind.rawValue }
            return ($0.buildingID ?? 0) < ($1.buildingID ?? 0)
        }
        var materialsNeeded: [World.WorkKind] = []
        if (priorities.materials?.wood ?? 0) > 0 { materialsNeeded.append(.wood) }
        if (priorities.materials?.iron ?? 0) > 0 { materialsNeeded.append(.iron) }
        if (priorities.materials?.stone ?? 0) > 0 { materialsNeeded.append(.stone) }
        let context = World.OrdinaryWorkPlan.Context(
            houseID: house.id, influence: world.riskInfluence(for: house),
            strictness: world.strictness, queenMood: world.resolvedQueenMood(),
            queenGoodMood: world.queenGoodMood, options: options,
            hungry: priorities.hungry, protectFoodProducer: priorities.protectFoodProducer,
            needsUpgradeWood: priorities.needsUpgradeWood, canCraftBricks: priorities.canCraftBricks,
            prioritizeFoodSale: priorities.prioritizeFoodSale, materialsNeeded: materialsNeeded,
            reservedKind: reservedKind
        )
        if world.people[personIndex].ordinaryWorkPlan?.context != context {
            let roll = world.rng.nextUnit()
            let interest: World.OrdinaryWorkPlan.Interest
            if roll < context.influence.village {
                interest = .village
            } else if roll < context.influence.village + context.influence.household {
                interest = .household
            } else {
                interest = .queen
            }
            let decision = interest == .queen ? queenDecisionStrictness() : nil
            world.people[personIndex].ordinaryWorkPlan = .init(
                context: context, interest: interest, queenDecision: decision
            )
        }
        guard let plan = world.people[personIndex].ordinaryWorkPlan else {
            return (candidates, nil)
        }
        guard plan.interest != .queen || plan.queenDecision != nil else {
            world.simulationError = "Invalid saved queen work-plan decision."
            return ([], nil)
        }
        priorities.preferVillage = plan.interest == .village
        let intervenes = plan.interest == .queen && plan.queenDecision.map { $0 != .friendly } == true
        let ignoresMood = intervenes && plan.queenDecision.map {
            [.strict, .veryStrict, .extremelyStrict].contains($0)
        } == true
        let adjusted = candidates.map { candidate in
            var candidate = candidate
            candidate.villageNeed = candidate.villageNeed || candidate.kind == .farm
            if intervenes {
                let need: WorkRules.Need = candidate.survival ? .survival :
                    (candidate.villageNeed ? .village : .household)
                candidate.score = WorkRules.score(need, queenIntervenes: true)
            } else {
                candidate.score = candidate.ordinaryScore
            }
            if ignoresMood { candidate.unhappyWork = false }
            return candidate
        }
        return (adjusted, plan.queenDecision)
    }
}
