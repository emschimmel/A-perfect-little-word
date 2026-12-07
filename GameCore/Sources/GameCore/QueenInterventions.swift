extension GameEngine {
    func resolveChildMoves() {
        let moves = world.pendingChildMoves.sorted { $0.childID < $1.childID }
        world.pendingChildMoves = []
        for move in moves {
            guard let i = world.people.firstIndex(where: { $0.id == move.childID && !$0.isDead && $0.kind == .child }),
                  let house = world.houses.first(where: { $0.id == move.destinationID }),
                  world.people.filter({ !$0.isDead && $0.homeID == house.id }).count < Balance.houseCapacity(level: house.level),
                  world.people.filter({ !$0.isDead && $0.homeID == house.id && $0.kind == .child }).count < Balance.strictChildLimit else { continue }
            world.people[i].homeID = house.id
            world.people[i].adultAbsentSince = nil
            world.people[i].queenTransferred = true
            emit(.move, severity: .normal, person: world.people[i])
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
                let lowest = children.map { world.people[$0].skills.reduce(0) { $0 + $1.level } }.min()!
                let tied = children.filter { world.people[$0].skills.reduce(0) { $0 + $1.level } == lowest }.sorted { world.people[$0].id < world.people[$1].id }
                let i = tied[Int.random(in: tied.indices, using: &world.rng)]
                let eligible = world.houses.indices.filter { index in
                    let id = world.houses[index].id
                    let occupants = world.people.filter { !$0.isDead && $0.homeID == id }.count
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
                    emit(.queenIntervention, severity: .high, person: world.people[i])
                } else if world.strictness == .extremelyStrict {
                    let penalty = min(world.houses[h].budget, Balance.extremeChildPenalty)
                    world.houses[h].budget -= penalty; world.queenEarned += penalty
                    world.people[i].isDead = true
                    emit(.queenIntervention, severity: .critical, person: world.people[i])
                    emit(.villagerDeath, severity: .critical, person: world.people[i], cause: "queen intervention")
                    if world.people.allSatisfy(\.isDead) { world.gameOver = true; emit(.gameOver, severity: .critical); return }
                } else {
                    // TODO(design): where several children need acceleration,
                    // focus the selected child on their highest skill.
                    let childID = world.people[i].id
                    world.acceleratedChildIDs?.append(childID)
                    break
                }
            }
        }
    }
}
