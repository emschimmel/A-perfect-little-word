/// An earned food wage belongs to the workday, not to the resident's
/// current job. Optional storage on World preserves older saves.
struct DivineBuilderWageClaim: Codable, Sendable {
    var personID: ID
    var workDay: Int
    var dueDay: Int
    var taxHouseID: ID?
    var taxExempt: Bool
    var paid: Bool
}

extension GameEngine {
    /// Called only after actual construction work, never on assignment or
    /// travel. Preserve the tax assessment from the workday (D-248).
    func recordDivineBuilderWage(personID: ID) {
        recordEarnedFoodWageClaim(
            personID: personID, deferredUntilNextDay: world.minute > Balance.dinnerMinute
        )
    }

    /// Also usable for a teacher who has actually taught (D-607). Callers
    /// must establish actual work before creating this claim.
    func recordEarnedFoodWageClaim(personID: ID, deferredUntilNextDay: Bool) {
        var claims = world.divineBuilderWageClaims ?? []
        // D-139: a wage already paid for this workday is not paid twice,
        // including when construction starts after 18:00.
        guard !claims.contains(where: { $0.personID == personID && $0.workDay == world.day }),
              !(world.foodWagePaidIDs ?? []).contains(personID) else { return }
        let assessment = world.housingTaxAssessedDay == world.day
            ? world.housingTaxAssessments?.first(where: { $0.personID == personID }) : nil
        let (dueDay, overflow) = world.day.addingReportingOverflow(
            deferredUntilNextDay ? 1 : 0
        )
        guard !overflow else {
            world.simulationError = "Divine builder wage day overflow."
            return
        }
        claims.append(.init(
            personID: personID, workDay: world.day, dueDay: dueDay,
            taxHouseID: assessment?.houseID, taxExempt: assessment?.wageExempt == true,
            paid: false
        ))
        world.divineBuilderWageClaims = claims
    }

    func dueDivineBuilderWages(personID: ID) -> [DivineBuilderWageClaim] {
        (world.divineBuilderWageClaims ?? []).filter {
            $0.personID == personID && !$0.paid && $0.dueDay <= world.day
        }.sorted { $0.workDay < $1.workDay }
    }

    /// Include current ordinary wages and earned, due construction claims,
    /// without counting the same workday twice.
    func hasPayableFoodWage(_ person: World.Person) -> Bool {
        guard !person.isDead else { return false }
        if !dueDivineBuilderWages(personID: person.id).isEmpty { return true }
        guard person.workedToday,
              person.job?.kind == .teacher || person.job?.kind == .builder,
              !(world.foodWagePaidIDs ?? []).contains(person.id) else { return false }
        return !(world.divineBuilderWageClaims ?? []).contains {
            $0.personID == person.id && $0.workDay == world.day
        }
    }

    /// Called only when saved divine-builder claims exist. Keep the legacy
    /// path unchanged for ordinary worlds. D-244 orders residents once;
    /// D-611 orders the claims of each resident by their workday.
    func payWagesWithDivineBuilderClaims(projecting: Bool = false) {
        // Once claims overlap, retain an unpaid current wage too; otherwise
        // it would disappear at midnight when the old paid-ID list resets.
        let currentWageIDs = world.people.filter {
            !$0.isDead && $0.workedToday &&
                ($0.job?.kind == .teacher || $0.job?.kind == .builder)
        }.map(\.id).sorted()
        for id in currentWageIDs {
            recordEarnedFoodWageClaim(personID: id, deferredUntilNextDay: false)
        }
        let queenFirst = world.strictness == .veryStrict || world.strictness == .extremelyStrict
        if world.queenDinnerPaidDay != world.day && queenFirst {
            withdrawQueenFood(Balance.queenFoodPerDay / Balance.mealsPerDay, for: .dinner)
        }
        let people = wagePriorityOrder(world.people.indices.filter {
            hasPayableFoodWage(world.people[$0])
        })
        for i in people {
            guard let home = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { continue }
            let personID = world.people[i].id
            while hasPayableFoodWage(world.people[i]) {
                let claim = dueDivineBuilderWages(personID: personID).first
                let houseID = world.houses[home].id
                let credits = world.foodWageCredits ?? []
                let oldCredit = credits.first(where: { $0.houseID == houseID })?.amount ?? 0
                guard world.houses[home].food >= 0, oldCredit >= 0,
                      !world.houses[home].food.addingReportingOverflow(Balance.foodWage).overflow,
                      !oldCredit.addingReportingOverflow(Balance.foodWage).overflow else {
                    world.simulationError = "Food wage overflow for resident \(personID)."
                    return
                }
                if let claim, claim.taxExempt, let taxHouseID = claim.taxHouseID,
                   let taxIndex = world.houses.firstIndex(where: { $0.id == taxHouseID }) {
                    let tax = Balance.housingTaxPerAdult
                    let payment = min(tax, max(0, world.houses[taxIndex].budget))
                    let debt = max(0, world.houses[taxIndex].housingTaxDebt ?? 0)
                    guard !world.queenEarned.addingReportingOverflow(payment).overflow,
                          !debt.addingReportingOverflow(tax - payment).overflow else {
                        world.simulationError = "Food wage tax overflow for resident \(personID)."
                        return
                    }
                }
                if world.strictness != .extremelyStrict {
                    guard world.queenFood >= Balance.foodWage else { break }
                    withdrawQueenFood(Balance.foodWage, for: .wage)
                } else {
                    let eligible = world.houses.indices.filter { world.houses[$0].id != houseID }
                        .sorted { world.houses[$0].id < world.houses[$1].id }
                    var stock = Dictionary(uniqueKeysWithValues: eligible.map { index in
                        let house = world.houses[index]
                        let credited = credits.first(where: { $0.houseID == house.id })?.amount ?? 0
                        return (house.id, max(0, house.food - credited))
                    })
                    let available = eligible.reduce(0) { total, index in
                        total + min(Balance.foodWage - total, stock[world.houses[index].id] ?? 0)
                    }
                    guard available >= Balance.foodWage else { break }
                    let ranks = Set(eligible.map { stock[world.houses[$0].id] ?? 0 }).sorted(by: >)
                    let donors = ranks.flatMap { rank -> [Int] in
                        var tied = eligible.filter { stock[world.houses[$0].id] == rank }
                        tied.shuffle(using: &world.rng)
                        return tied
                    }
                    var left = Balance.foodWage
                    for donor in donors where left > 0 {
                        let id = world.houses[donor].id
                        let amount = min(left, stock[id] ?? 0)
                        guard consumeFood(amount, fromHouse: donor) != nil else {
                            world.simulationError = "Cannot consume household food for a strict builder wage."
                            return
                        }
                        stock[id, default: 0] -= amount
                        left -= amount
                    }
                }
                guard addFood(Balance.foodWage, of: .bread, toHouse: home) else {
                    world.simulationError = "Cannot add a builder food wage to house \(houseID)."
                    return
                }
                var updatedCredits = world.foodWageCredits ?? []
                if let c = updatedCredits.firstIndex(where: { $0.houseID == houseID }) {
                    updatedCredits[c].amount += Balance.foodWage
                } else {
                    updatedCredits.append(.init(houseID: houseID, amount: Balance.foodWage))
                }
                world.foodWageCredits = updatedCredits
                if let claim {
                    if let index = world.divineBuilderWageClaims?.firstIndex(where: {
                        $0.personID == personID && $0.workDay == claim.workDay && !$0.paid
                    }) {
                        world.divineBuilderWageClaims?[index].paid = true
                    }
                    if claim.taxExempt, let taxHouseID = claim.taxHouseID,
                       world.houses.contains(where: { $0.id == taxHouseID }) {
                        collectHousingTax(houseID: taxHouseID, amount: Balance.housingTaxPerAdult)
                    }
                } else {
                    collectDeferredWageTax(for: personID)
                }
                if claim == nil || claim?.workDay == world.day {
                    var paid = world.foodWagePaidIDs ?? []
                    if !paid.contains(personID) { paid.append(personID) }
                    world.foodWagePaidIDs = paid
                }
            }
        }
        if world.queenDinnerPaidDay != world.day {
            if !queenFirst {
                withdrawQueenFood(Balance.queenFoodPerDay / Balance.mealsPerDay, for: .dinner)
            }
            world.queenDinnerPaidDay = world.day
        }
        if !projecting {
            var prohibitions = world.foodWageProhibitions ?? []
            recordFoodWageProhibitions(&prohibitions, choicesFinalized: true)
            world.foodWageProhibitions = prohibitions
        }
    }
}
