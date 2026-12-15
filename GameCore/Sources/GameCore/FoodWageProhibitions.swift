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
        let credits = world.foodWageCredits ?? []
        var stocks = Dictionary(uniqueKeysWithValues: world.houses.map { house in
            let credit = credits.first(where: { $0.houseID == house.id })?.amount ?? 0
            return (house.id, max(0, house.food - credit))
        })
        var queenStock = max(0, world.queenFood)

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
            let estimate = GameEngine(world: world)
            estimate.world = world
            estimate.world.minute = Balance.dinnerMinute
            let plan = world.morningFoodWagePlan.flatMap { $0.day == world.day ? $0 : nil }
            for i in estimate.world.people.indices {
                let person = estimate.world.people[i]
                estimate.world.people[i].workedToday = (plan?.personIDs.contains(person.id) ?? false) &&
                    (person.job?.kind == .teacher || person.job?.kind == .builder)
            }
            estimate.payWagesWithDivineBuilderClaims(projecting: true)
            let projectedCredits = estimate.world.foodWageCredits ?? []
            stocks = Dictionary(uniqueKeysWithValues: estimate.world.houses.map { house in
                let credit = projectedCredits.first(where: { $0.houseID == house.id })?.amount ?? 0
                return (house.id, max(0, house.food - credit))
            })
            queenStock = max(0, estimate.world.queenFood)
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
            let savedRNG = world.rng
            let ordered = wagePriorityOrder(candidates)
            for index in ordered {
                let person = world.people[index]
                guard let home = person.homeID, stocks[home] != nil else { continue }
                if world.strictness != .extremelyStrict {
                    guard queenStock >= Balance.foodWage else { continue }
                    queenStock -= Balance.foodWage
                } else {
                    let eligible = stocks.keys.filter { $0 != home }.sorted()
                    guard eligible.reduce(0, { $0 + (stocks[$1] ?? 0) }) >= Balance.foodWage else { continue }
                    let ranks = Set(eligible.map { stocks[$0] ?? 0 }).sorted(by: >)
                    let donors = ranks.flatMap { rank -> [ID] in
                        var tied = eligible.filter { stocks[$0] == rank }
                        tied.shuffle(using: &world.rng)
                        return tied
                    }
                    var remaining = Balance.foodWage
                    for id in donors where remaining > 0 {
                        let amount = min(remaining, stocks[id] ?? 0)
                        stocks[id, default: 0] -= amount
                        remaining -= amount
                    }
                }
                reservedPeople.insert(person.id)
            }
            world.rng = savedRNG
        }
        for ban in prohibitions where ban.liftedAllocation != nil {
            guard reservedPeople.insert(ban.personID).inserted,
                  let personIndex = peopleByID[ban.personID],
                  !world.people[personIndex].isDead,
                  let home = world.people[personIndex].homeID else { continue }
            if world.strictness != .extremelyStrict {
                queenStock = max(0, queenStock - Balance.foodWage)
                continue
            }
            var remaining = Balance.foodWage
            for donor in ban.liftedAllocation ?? [] where donor.houseID != home {
                let amount = min(remaining, donor.amount, stocks[donor.houseID] ?? 0)
                stocks[donor.houseID, default: 0] -= amount
                remaining -= amount
            }
            // If stocks have moved, continue the hypothetical allocation from
            // other current donors rather than freeing the same wage twice.
            let others = stocks.keys.filter { $0 != home }.sorted {
                let a = stocks[$0] ?? 0, b = stocks[$1] ?? 0
                return a == b ? $0 < $1 : a > b
            }
            for id in others where remaining > 0 {
                let amount = min(remaining, stocks[id] ?? 0)
                stocks[id, default: 0] -= amount
                remaining -= amount
            }
        }

        let candidates = Set(prohibitions.filter { $0.liftedAllocation == nil }.map(\.personID))
            .compactMap { peopleByID[$0] }
            .filter { index in
                let person = world.people[index]
                guard !person.isDead, let home = person.homeID, stocks[home] != nil else { return false }
                if reservedPeople.contains(person.id) { return true }
                if world.strictness != .extremelyStrict { return queenStock >= Balance.foodWage }
                return stocks.filter { $0.key != home }.reduce(0) { $0 + $1.value } >= Balance.foodWage
            }
        let ordered = wagePriorityOrder(candidates)
        for index in ordered {
            let person = world.people[index]
            guard let home = person.homeID else { continue }
            var allocation: [FoodWageProfessionProhibition.DonorAllocation] = []
            if !reservedPeople.contains(person.id) {
                if world.strictness != .extremelyStrict {
                    guard queenStock >= Balance.foodWage else { continue }
                    queenStock -= Balance.foodWage
                } else {
                    let eligible = stocks.keys.filter { $0 != home }.sorted()
                    guard eligible.reduce(0, { $0 + (stocks[$1] ?? 0) }) >= Balance.foodWage else { continue }
                    let ranks = Set(eligible.map { stocks[$0] ?? 0 }).sorted(by: >)
                    let donors = ranks.flatMap { rank -> [ID] in
                        var tied = eligible.filter { stocks[$0] == rank }
                        tied.shuffle(using: &world.rng)
                        return tied
                    }
                    var remaining = Balance.foodWage
                    for id in donors where remaining > 0 {
                        let amount = min(remaining, stocks[id] ?? 0)
                        guard amount > 0 else { continue }
                        stocks[id, default: 0] -= amount
                        remaining -= amount
                        allocation.append(.init(houseID: id, amount: amount))
                    }
                }
                reservedPeople.insert(person.id)
            }
            for i in prohibitions.indices where prohibitions[i].personID == person.id && prohibitions[i].liftedAllocation == nil {
                prohibitions[i].liftedAllocation = allocation
            }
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
