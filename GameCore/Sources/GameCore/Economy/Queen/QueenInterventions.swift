extension GameEngine {
    // Call once for an actual decision, not for forecasts or ongoing settings.
    func queenDecisionStrictness() -> QueenStrictness {
        let levels = QueenStrictness.allCases
        let baseIndex = levels.firstIndex(of: world.strictness)!
        // D-822: mood affects strictness/decisions (separate from D-446).
        var index = baseIndex
        switch world.resolvedQueenMood() {
        case .angry:
            index = min(levels.count - 1, index + 1)
        case .happy:
            index = max(0, index - 1)
        case .neutral, .none:
            break
        }
        // D-446: jester good mood gives 5% milder decision bonus (separate).
        guard index > 0, world.queenGoodMood else {
            return levels[index]
        }
        return world.rng.nextUnit() < 0.05 ? levels[index - 1] : levels[index]
    }

}

extension World {
    // D-446–D-448: the mood remains active until the next performance.
    var queenGoodMood: Bool {
        guard let jester = jesterState, jester.goodMood else { return false }
        let cycleLength = Balance.jesterPerformanceMinutes + Balance.jesterRestMinutes
        let nextStart = Balance.queenBreakfastMinute + (jester.cycle + 1) * cycleLength
        let expired = jester.day == day
            ? nextStart < Balance.queenBedtimeMinute && minute >= nextStart
            : jester.day < day - 1 || minute >= Balance.queenBreakfastMinute
        return !expired && jester.day <= day
    }
}

extension GameEngine {
    // D-419: chronological adult ages are unavailable; equal adult lifetimes
    // are a deterministic proxy, not invented persisted ages.
    func economicPotential(_ person: World.Person) -> Int {
        guard !person.isDead else { return 0 }
        let weight = person.kind == .adult ? Balance.queenEconomicAdultWorkProxy : Balance.queenEconomicChildWorkProxy
        return person.skills.reduce(0) { $0 + $1.level } * weight
    }

    func householdEconomicValue(_ house: World.House) -> Int {
        world.people.filter { !$0.isDead && $0.homeID == house.id }.reduce(0) { $0 + economicPotential($1) }
    }

    func queenMayRescue(_ house: World.House, strictness: QueenStrictness? = nil) -> Bool {
        guard (strictness ?? world.strictness) == .extremelyStrict,
              max(world.generalRiskLevel ?? 0, house.riskLevel ?? 0) >= Balance.queenEconomicHighRiskStep,
              !householdHasLearningFood(house) else { return true }
        let values = world.houses.map { householdEconomicValue($0) }
        return householdEconomicValue(house) * values.count > values.reduce(0, +)
    }

    // D-427 Q5: approximate old saves' missing attendance from skill levels;
    // explicit zero attendance is preserved.
    func childPotential(_ child: World.Person) -> Int {
        Self.childPotential(child)
    }

    static func childPotential(_ child: World.Person) -> Int {
        let invested = child.schoolDaysAttended ?? child.skills.reduce(0) { $0 + $1.level }
        let highest = child.skills.map(\.level).max() ?? 0
        let remaining = max(0, Balance.adulthoodSkillLevel - highest)
        return invested * Balance.queenEconomicInvestedDayWeight + remaining * Balance.queenEconomicRemainingSchoolDayWeight
    }

    func queenProtectsFamilyTransfer(_ child: World.Person, strictness: QueenStrictness? = nil) -> Bool {
        let level = strictness ?? world.strictness
        guard level == .veryStrict || level == .extremelyStrict else { return false }
        let children = world.people.filter { !$0.isDead && $0.kind == .child }
        return childPotential(child) * children.count > children.reduce(0) { $0 + childPotential($1) }
    }

    // D-419/D-420: a newborn enters the existing D-92 selection pool at
    // skill zero; do not pretend it necessarily displaces an older child.
    func queenWouldEndangerInvestedChild(home: World.House, strictness: QueenStrictness? = nil) -> Bool {
        Self.queenWouldEndangerInvestedChild(world: world, home: home, strictness: strictness ?? world.strictness)
    }

    static func queenWouldEndangerInvestedChild(world: World, home: World.House, strictness: QueenStrictness) -> Bool {
        guard strictness == .extremelyStrict else { return false }
        let homeChildren = world.people.filter { !$0.isDead && $0.homeID == home.id && $0.kind == .child }
        guard homeChildren.count >= Balance.strictChildLimit else { return false }
        let zeroSkill = homeChildren.filter { $0.skills.reduce(0) { $0 + $1.level } == 0 }
        guard !zeroSkill.isEmpty else { return false }
        let children = world.people.filter { !$0.isDead && $0.kind == .child }
        let newbornPotential = Balance.adulthoodSkillLevel * Balance.queenEconomicRemainingSchoolDayWeight
        let total = children.reduce(newbornPotential) { $0 + childPotential($1) }
        guard zeroSkill.contains(where: { childPotential($0) * (children.count + 1) > total }) else { return false }
        let eligible = world.houses.filter { house in
            guard house.id != home.id else { return false }
            let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
            let incoming = world.pendingChildMoves.filter { $0.destinationID == house.id }.count
            return world.occupiedHouseSlots(house.id) + incoming < Balance.houseCapacity(level: house.level) &&
                residents.filter { $0.kind == .child }.count + incoming < Balance.strictChildLimit
        }.sorted { a, b in
            if a.food != b.food { return a.food > b.food }
            if a.budget != b.budget { return a.budget > b.budget }
            let ac = world.people.filter { !$0.isDead && $0.homeID == a.id }.count + world.pendingChildMoves.filter { $0.destinationID == a.id }.count
            let bc = world.people.filter { !$0.isDead && $0.homeID == b.id }.count + world.pendingChildMoves.filter { $0.destinationID == b.id }.count
            return ac == bc ? a.id < b.id : ac < bc
        }
        guard let best = eligible.first else { return false }
        let bestCount = world.people.filter { !$0.isDead && $0.homeID == best.id }.count + world.pendingChildMoves.filter { $0.destinationID == best.id }.count
        return eligible.contains { candidate in
            candidate.food == best.food && candidate.budget == best.budget &&
                world.people.filter { !$0.isDead && $0.homeID == candidate.id }.count + world.pendingChildMoves.filter { $0.destinationID == candidate.id }.count == bestCount &&
                !world.people.contains { !$0.isDead && $0.kind == .adult && $0.homeID == candidate.id }
        }
    }

    func resolveChildMoves() {
        let moves = world.pendingChildMoves.sorted { $0.childID < $1.childID }
        world.pendingChildMoves = []
        for move in moves {
            guard let i = world.people.firstIndex(where: { $0.id == move.childID && !$0.isDead && $0.kind == .child }),
                  let house = world.houses.first(where: { $0.id == move.destinationID }),
                  world.occupiedHouseSlots(house.id) < Balance.houseCapacity(level: house.level),
                  world.people.filter({ !$0.isDead && $0.homeID == house.id && $0.kind == .child }).count < Balance.strictChildLimit else { continue }
            world.people[i].homeID = house.id
            world.people[i].adultAbsentSince = nil
            world.people[i].queenTransferred = true
            emit(.move, severity: .normal, person: world.people[i], details: [EventFact(key: "to", text: house.name, number: nil, entityID: house.id)])
        }
    }

    func evaluateChildInterventions() {
        world.acceleratedChildIDs = []
        guard world.strictness == .veryStrict || world.strictness == .extremelyStrict else { return }
        for h in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            while true {
                let homeID = world.houses[h].id
                let children = world.people.indices.filter { index in
                    !world.people[index].isDead && world.people[index].kind == .child && world.people[index].homeID == homeID &&
                    !world.pendingChildMoves.contains(where: { $0.childID == world.people[index].id })
                }
                guard children.count > Balance.strictChildLimit else { break }
                let decision = queenDecisionStrictness()
                guard decision == .veryStrict || decision == .extremelyStrict else { break }
                let lowest = children.map { world.people[$0].skills.reduce(0) { $0 + $1.level } }.min()!
                let tied = children.filter { world.people[$0].skills.reduce(0) { $0 + $1.level } == lowest }.sorted { world.people[$0].id < world.people[$1].id }
                let i = tied[Int.random(in: tied.indices, using: &world.rng)]
                let eligible = world.houses.indices.filter { index in
                    let id = world.houses[index].id
                    let occupants = world.occupiedHouseSlots(id)
                    let kids = world.people.filter { !$0.isDead && $0.homeID == id && $0.kind == .child }.count
                    let incoming = world.pendingChildMoves.filter { $0.destinationID == id }.count
                    return id != homeID && occupants + incoming < Balance.houseCapacity(level: world.houses[index].level) && kids + incoming < Balance.strictChildLimit
                }
                let ordered = eligible.sorted { a, b in
                    let x = world.houses[a], y = world.houses[b]
                    if x.food != y.food { return x.food > y.food }
                    if x.budget != y.budget { return x.budget > y.budget }
                    let xc = world.people.filter { !$0.isDead && $0.homeID == x.id }.count + world.pendingChildMoves.filter { $0.destinationID == x.id }.count
                    let yc = world.people.filter { !$0.isDead && $0.homeID == y.id }.count + world.pendingChildMoves.filter { $0.destinationID == y.id }.count
                    return xc == yc ? x.id < y.id : xc < yc
                }
                if let best = ordered.first {
                    let house = world.houses[best]
                    let count = world.people.filter { !$0.isDead && $0.homeID == house.id }.count + world.pendingChildMoves.filter { $0.destinationID == house.id }.count
                    let ties = ordered.filter { index in
                        let h = world.houses[index]
                        return h.food == house.food && h.budget == house.budget && world.people.filter { !$0.isDead && $0.homeID == h.id }.count + world.pendingChildMoves.filter { $0.destinationID == h.id }.count == count
                    }
                    let chosen = ties[Int.random(in: ties.indices, using: &world.rng)]
                    world.pendingChildMoves.append(.init(childID: world.people[i].id, destinationID: world.houses[chosen].id))
                    emit(.queenIntervention, severity: .high, person: world.people[i], details: [EventFact(key: "action", text: "relocation", number: nil, entityID: world.houses[chosen].id)])
                } else if decision == .extremelyStrict {
                    let penalty = min(world.houses[h].budget, Balance.extremeChildPenalty)
                    let staged = GameEngine(world: world)
                    staged.world = world
                    staged.world.houses[h].budget -= penalty
                    staged.world.queenEarned += penalty
                    guard staged.handleDeathInventory(i) else {
                        world.simulationError = staged.world.failure ?? "Cannot settle inventory for queen intervention."
                        return
                    }
                    world = staged.world
                    world.people[i].isDead = true
                    world.people[i].pregnancyDueDay = nil
                    world.people[i].pregnancyBabySex = nil
                    world.people[i].pregnancyFatherID = nil
                    settleMarketReservationOnDeath(for: world.people[i].id)
                    emit(.queenIntervention, severity: .high, person: world.people[i], details: [EventFact(key: "action", text: "death", number: penalty, entityID: nil)])
                    emit(.villagerDeath, severity: .critical, person: world.people[i], cause: "queen intervention")
                    if world.people.allSatisfy(\.isDead) { world.gameOver = true; emit(.gameOver, severity: .critical); return }
                } else {
                    // D-427 Q3: accelerating a child is distinct from selecting
                    // the least-skilled child for a transfer under D-94.
                    let fastest = children.min { a, b in
                        let aHighest = world.people[a].skills.map(\.level).max() ?? 0
                        let bHighest = world.people[b].skills.map(\.level).max() ?? 0
                        return aHighest == bHighest ? world.people[a].id < world.people[b].id : aHighest > bHighest
                    }!
                    let childID = world.people[fastest].id
                    world.acceleratedChildIDs?.append(childID)
                    break
                }
            }
        }
    }
}
