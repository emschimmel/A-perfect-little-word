extension GameEngine {
    /// Resolve adult moves at midnight before adoption and child deadlines (D-385/D-389).
    func resolveAdultMoves() {
        // TODO(design): choose the lowest-ID eligible adult and destination;
        // prioritize a child-only house, then a newly adult resident seeking a home.
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, world.people[i].kind == .adult,
                  let sourceID = world.people[i].homeID,
                  let source = world.houses.firstIndex(where: { $0.id == sourceID }) else { continue }
            let remaining = world.people.filter { !$0.isDead && $0.homeID == sourceID && $0.id != world.people[i].id }
            guard !remaining.contains(where: { $0.kind == .child }) || remaining.contains(where: { $0.kind == .adult }) else { continue }
            let destinations = world.houses.indices.filter { h in
                guard world.houses[h].id != sourceID else { return false }
                return world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.count < Balance.houseCapacity(level: world.houses[h].level)
            }.sorted { a, b in
                func atRisk(_ h: Int) -> Bool {
                    let residents = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }
                    return residents.contains { $0.kind == .child && $0.queenTransferred == true } && !residents.contains { $0.kind == .adult }
                }
                let aRisk = atRisk(a), bRisk = atRisk(b)
                return aRisk == bRisk ? world.houses[a].id < world.houses[b].id : aRisk
            }
            guard let destination = destinations.first else { continue }
            let destResidents = world.people.filter { !$0.isDead && $0.homeID == world.houses[destination].id }
            let rescue = destResidents.contains { $0.kind == .child && $0.queenTransferred == true } && !destResidents.contains { $0.kind == .adult }
            let capacity = Balance.houseCapacity(level: world.houses[source].level)
            let overCapacity = remaining.count + 1 > capacity
            // TODO(design): a full family seeks more space when one adult can
            // move without leaving a child alone; do not split childless couples.
            let familyNeedsSpace = remaining.count + 1 >= capacity && remaining.contains { $0.kind == .child } && remaining.contains { $0.kind == .adult }
            guard rescue || overCapacity || familyNeedsSpace || world.people[i].wantsOwnHome == true else { continue }
            if !rescue && !destResidents.isEmpty { continue }
            let reserve = remaining.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) }
            let available = world.houses[source].food - reserve
            guard available >= 0 else { continue }
            let food = min(available, Balance.movingFoodDays * Balance.adultFoodPerDay)
            let shortfall = Balance.movingFoodDays * Balance.adultFoodPerDay - food
            guard shortfall == 0 || world.lastFoodPrice != nil else { continue }
            // TODO(design): the moving-adult purchase versus transferable cash
            // wording differs between D-389(e) and D-127/D-131. Preserve the
            // allowance using the latest known market price; no debt is modelled.
            let cost = shortfall * (world.lastFoodPrice ?? 0)
            guard world.houses[source].budget >= cost else { continue }
            world.houses[source].food -= food; world.houses[source].budget -= cost
            world.houses[destination].food += food; world.houses[destination].budget += cost
            world.people[i].homeID = world.houses[destination].id
            world.people[i].wantsOwnHome = false
            emit(.move, severity: .normal, person: world.people[i])
        }
    }
}
