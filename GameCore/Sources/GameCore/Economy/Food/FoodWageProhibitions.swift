/// A prohibition is tied to one person and profession, not to their current job.
/// Store these records with the world so pending and active bans survive saves.
struct FoodWageProfessionProhibition: Codable, Equatable, Sendable {
    var personID: ID
    var profession: Profession
    var effectiveDay: Int
    // Keep a hypothetical allocation while other prohibitions remain, so
    // repeated checks cannot promise the same food twice.
    var liftedAllocation: [DonorAllocation]? = nil

    struct DonorAllocation: Codable, Equatable, Sendable {
        var houseID: ID
        var amount: Int
    }

    enum Profession: String, Codable, Sendable {
        case teacher, builder

        init?(_ kind: World.WorkKind) {
            switch kind {
            case .teacher: self = .teacher
            case .builder: self = .builder
            default: return nil
            }
        }
    }
}

extension GameEngine {
    /// Evaluate the proposed morning jobs against food available now, before
    /// committing assignments or any of their resource reservations.
    func resolveKnownFoodWageShortages() {
        var bans = world.foodWageProhibitions ?? []
        liftFundableFoodWageProhibitions(&bans)
        world.foodWageProhibitions = bans
        var declined = Set<String>()

        while true {
            var proposal = world
            let minute = proposal.minute
            proposal.minute = 1 // Avoid an initial tax assessment on the copy.
            let planner = GameEngine(world: proposal)
            planner.world.minute = minute
            planner.assignJobs(preChoiceChecked: true)
            // Market and construction reservations in the proposal are not
            // withdrawals for the separate wage-availability decision.
            planner.world.houses = world.houses
            planner.world.queenFood = world.queenFood
            planner.world.queenFoodInventory = world.queenFoodInventory
            planner.world.foodWageCredits = world.foodWageCredits
            planner.world.rng = world.rng
            let unpaid = planner.unpaidWagesForPlannedJobs()
            guard !unpaid.isEmpty else { break }
            let affected = planner.world.people.filter {
                unpaid.contains($0.id) && FoodWageProfessionProhibition.Profession($0.job!.kind) != nil
            }.sorted { $0.id < $1.id }
            let pending = affected.filter { person in
                let key = "\(person.id):\(person.job!.kind.rawValue)"
                return !declined.contains(key) && !bans.contains {
                    $0.personID == person.id &&
                    $0.profession == FoodWageProfessionProhibition.Profession(person.job!.kind) &&
                    $0.liftedAllocation == nil && $0.effectiveDay <= world.day
                }
            }
            guard !pending.isEmpty else { break }
            world.rng = planner.world.rng
            for person in pending {
                let profession = FoodWageProfessionProhibition.Profession(person.job!.kind)!
                let key = "\(person.id):\(person.job!.kind.rawValue)"
                if queenDecisionStrictness() == .extremelyStrict {
                    bans.removeAll { $0.personID == person.id && $0.profession == profession }
                    bans.append(.init(personID: person.id, profession: profession, effectiveDay: world.day))
                } else {
                    declined.insert(key)
                }
            }
            bans.sort {
                $0.personID == $1.personID ? $0.profession.rawValue < $1.profession.rawValue : $0.personID < $1.personID
            }
            world.foodWageProhibitions = bans
        }
    }

    /// Call after the actual D-244 wage allocation, including later retries.
    /// The unpaid set must come from that allocation, not the tax forecast.
    func recordFoodWageProhibitions(
        _ prohibitions: inout [FoodWageProfessionProhibition],
        choicesFinalized: Bool
    ) {
        let paid = Set(world.foodWagePaidIDs ?? [])
        for person in world.people.sorted(by: { $0.id < $1.id }) where !person.isDead && person.workedToday {
            // D-604: a late construction wage is not unpaid before its due
            // day and must not trigger a premature profession prohibition.
            if (world.divineBuilderWageClaims ?? []).contains(where: {
                $0.personID == person.id && $0.workDay == world.day && $0.dueDay > world.day
            }) { continue }
            guard let kind = person.job?.kind,
                  let profession = FoodWageProfessionProhibition.Profession(kind) else { continue }
            if paid.contains(person.id) {
                prohibitions.removeAll { $0.personID == person.id && $0.profession == profession }
            } else if world.strictness == .extremelyStrict {
                if let index = prohibitions.firstIndex(where: { $0.personID == person.id && $0.profession == profession }) {
                    if prohibitions[index].liftedAllocation != nil && queenDecisionStrictness() == .extremelyStrict {
                        prohibitions[index].liftedAllocation = nil
                        prohibitions[index].effectiveDay = world.day + (choicesFinalized ? 1 : 0)
                    }
                } else if queenDecisionStrictness() == .extremelyStrict {
                    prohibitions.append(.init(
                        personID: person.id, profession: profession,
                        effectiveDay: world.day + (choicesFinalized ? 1 : 0)
                    ))
                }
            }
        }
        prohibitions.sort {
            if $0.personID != $1.personID { return $0.personID < $1.personID }
            return $0.profession.rawValue < $1.profession.rawValue
        }
    }

    /// Simulate whole-wage allocations; actual food is never reserved or moved.
    func liftFundableFoodWageProhibitions(_ prohibitions: inout [FoodWageProfessionProhibition]) {
        // A lifted worker whose daily choice is already another profession no
        // longer competes for this wage. Before the choice, retain the claim.
        if world.workStateDay == world.day && world.minute > Balance.breakfastMinute {
            prohibitions.removeAll { ban in
                guard ban.liftedAllocation != nil else { return false }
                guard let person = world.people.first(where: { $0.id == ban.personID && !$0.isDead }),
                      let kind = person.job?.kind else { return true }
                return FoodWageProfessionProhibition.Profession(kind) != ban.profession
            }
        }

        let peopleByID = Dictionary(uniqueKeysWithValues: world.people.indices.map { (world.people[$0].id, $0) })
        var reservedPeople = Set<ID>()
        let estimate = GameEngine(projecting: world)
        // Existing choices already claim their wage. Test later releases
        // against the remainder rather than promising the same food twice.
        // This is a projection; D-309's actual withdrawal still rolls its
        // own ties at payment and no projection advances the saved RNG.
        let dueClaims = (world.divineBuilderWageClaims ?? []).contains {
            !$0.paid && $0.dueDay <= world.day
        }
        if dueClaims {
            // Project due old wages and current choices together, rather
            // than promising the same donor food again when lifting a ban.
            estimate.world.minute = Balance.dinnerMinute
            let plan = world.morningFoodWagePlan.flatMap { $0.day == world.day ? $0 : nil }
            for i in estimate.world.people.indices {
                let person = estimate.world.people[i]
                estimate.world.people[i].workedToday = (plan?.personIDs.contains(person.id) ?? false) &&
                    (person.job?.kind == .teacher || person.job?.kind == .builder)
            }
            estimate.payWagesWithDivineBuilderClaims(projecting: true)
            let previouslyPaid = Set(world.foodWagePaidIDs ?? [])
            reservedPeople = Set(estimate.world.foodWagePaidIDs ?? []).subtracting(previouslyPaid)
        } else if let plan = world.morningFoodWagePlan, plan.day == world.day,
           world.minute < Balance.dinnerMinute {
            let paid = Set(world.foodWagePaidIDs ?? [])
            let candidates = world.people.indices.filter {
                let person = world.people[$0]
                return plan.personIDs.contains(person.id) && !paid.contains(person.id) && !person.isDead &&
                    (person.job?.kind == .teacher || person.job?.kind == .builder)
            }
            let ordered = estimate.wagePriorityOrder(candidates)
            for index in ordered {
                let person = world.people[index]
                guard let home = estimate.world.houses.firstIndex(where: { $0.id == person.homeID }),
                      estimate.transferFoodWage(toHouse: home) != nil else { continue }
                reservedPeople.insert(person.id)
            }
        }
        for ban in prohibitions where ban.liftedAllocation != nil {
            guard !reservedPeople.contains(ban.personID),
                  let personIndex = peopleByID[ban.personID],
                  !world.people[personIndex].isDead,
                  let home = estimate.world.houses.firstIndex(where: { $0.id == world.people[personIndex].homeID })
            else { continue }
            guard estimate.transferFoodWage(toHouse: home) != nil else {
                if let failure = estimate.world.failure { world.simulationError = failure }
                return
            }
            reservedPeople.insert(ban.personID)
        }

        let candidates = Set(prohibitions.filter { $0.liftedAllocation == nil }.map(\.personID))
            .compactMap { peopleByID[$0] }
            .filter { index in
                let person = world.people[index]
                guard !person.isDead,
                      let home = estimate.world.houses.firstIndex(where: { $0.id == person.homeID }) else {
                    return false
                }
                if reservedPeople.contains(person.id) { return true }
                let probe = GameEngine(projecting: estimate.world)
                let transfer = probe.transferFoodWage(toHouse: home)
                if let failure = probe.world.failure { world.simulationError = failure }
                return transfer != nil
            }
        guard world.failure == nil else { return }
        let ordered = wagePriorityOrder(candidates)
        estimate.world.rng = world.rng
        for index in ordered {
            let person = world.people[index]
            var allocation: [FoodWageProfessionProhibition.DonorAllocation] = []
            if !reservedPeople.contains(person.id) {
                guard let home = estimate.world.houses.firstIndex(where: { $0.id == person.homeID }) else { continue }
                guard let transfer = estimate.transferFoodWage(toHouse: home) else { continue }
                allocation = transfer.donors
                reservedPeople.insert(person.id)
            }
            for i in prohibitions.indices where prohibitions[i].personID == person.id && prohibitions[i].liftedAllocation == nil {
                prohibitions[i].liftedAllocation = allocation
            }
            world.rng = estimate.world.rng
            if let failure = estimate.world.failure { world.simulationError = failure }
        }
        if prohibitions.allSatisfy({ $0.liftedAllocation != nil }) {
            prohibitions.removeAll()
        }
    }

    func isFoodWageProfessionProhibited(
        _ prohibitions: [FoodWageProfessionProhibition], personID: ID, kind: World.WorkKind
    ) -> Bool {
        guard let profession = FoodWageProfessionProhibition.Profession(kind) else { return false }
        return prohibitions.contains {
            $0.personID == personID && $0.profession == profession &&
                $0.liftedAllocation == nil && $0.effectiveDay <= world.day
        }
    }
}
