import Foundation

extension GameEngine {
    /// Daily birth checks (D-326/D-327/D-389). No stock is consumed.
    func checkBirths() {
        let motherIDs = world.people.filter { !$0.isDead && $0.kind == .adult && $0.sex == .female }
            .map(\.id).sorted()
        for motherID in motherIDs {
            guard let mother = world.people.first(where: { $0.id == motherID }),
                  let home = world.houses.first(where: { $0.id == mother.homeID }) else { continue }
            let residents = world.people.filter { !$0.isDead && $0.homeID == home.id }
            let adults = residents.filter { $0.kind == .adult }
            let children = residents.filter { $0.kind == .child }.count
            let forced = world.strictness == .extremelyStrict
            guard residents.count < Balance.houseCapacity(level: home.level),
                  adults.contains(where: { $0.sex == .male }) || (forced && adults.count == 1),
                  forced || ![QueenStrictness.moreStrict, .strict, .veryStrict].contains(world.strictness) || children < Balance.strictChildLimit else { continue }
            let required = residents.reduce(Balance.childFoodPerDay) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            guard home.food >= required, world.rng.nextUnit() < Balance.birthChance else { continue }
            guard let name = generateChildName() else {
                // D-223 explicitly requires a visible failure rather than a duplicate.
                world.simulationError = "No unique generated name available"
                return
            }
            let sex: Sex = Bool.random(using: &world.rng) ? .female : .male
            let newborn = World.Person(id: world.nextID, name: name, sex: sex, kind: .child, homeID: home.id, skills: [])
            world.nextID += 1
            world.people.append(newborn)
            emit(.birth, severity: .normal, person: newborn)
        }
    }

    /// One day without an assigned adult triggers the D-334 parentless rule.
    /// Adoption is checked at midnight before a coincident deadline (D-389).
    func updateChildSafety(resolveAdoption: Bool) {
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let indices = world.people.indices.sorted { world.people[$0].id < world.people[$1].id }
        for index in indices {
            guard !world.people[index].isDead, world.people[index].kind == .child else { continue }
            let homeID = world.people[index].homeID
            let hasAdult = world.people.contains { !$0.isDead && $0.kind == .adult && $0.homeID == homeID && homeID != nil }
            if hasAdult {
                world.people[index].adultAbsentSince = nil
                continue
            }
            if world.people[index].adultAbsentSince == nil {
                world.people[index].adultAbsentSince = now
                emit(.childAtRisk, severity: .high, person: world.people[index], cause: "parentless")
            }
            if resolveAdoption, let destination = adoptionDestination(for: index) {
                world.houses[destination].budget -= Balance.adoptionFee
                world.queenEarned += Balance.adoptionFee
                world.people[index].homeID = world.houses[destination].id
                world.people[index].adultAbsentSince = nil
                emit(.adoption, severity: .normal, person: world.people[index])
                continue
            }
            guard let since = world.people[index].adultAbsentSince,
                  now - since >= Balance.minutesPerDay else { continue }
            world.people[index].isDead = true
            emit(.villagerDeath, severity: .critical, person: world.people[index], cause: "parentless")
            if world.people.allSatisfy(\.isDead) {
                world.gameOver = true
                emit(.gameOver, severity: .critical)
                return
            }
        }
    }

    private func adoptionDestination(for childIndex: Int) -> Int? {
        let child = world.people[childIndex]
        // TODO(design): when several households qualify, select the lowest ID.
        return world.houses.indices.sorted { world.houses[$0].id < world.houses[$1].id }.first { index in
            let house = world.houses[index]
            let residents = world.people.filter { !$0.isDead && $0.homeID == house.id }
            let food = residents.reduce(Balance.childFoodPerDay) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            return house.id != child.homeID && residents.contains { $0.kind == .adult } &&
                residents.count < Balance.houseCapacity(level: house.level) &&
                house.budget >= Balance.adoptionFee && house.food >= food
        }
    }

    func generateChildName() -> String? {
        let parts = ["Ada", "Bram", "Cora", "Daan", "Eira", "Freya", "Gijs", "Hugo", "Iris", "Juno", "Kato", "Luna", "Mira", "Nora", "Odin", "Puck", "Ravi", "Sofie", "Tara", "Vera", "Willem", "Yara", "Zora"]
        let used = Set(([world.villageName, world.queenName, world.main.name] + world.people.map(\.name) +
            world.houses.map(\.name) + world.buildings.map(\.name) + world.coops.flatMap { $0.animals.map(\.name) } + world.cats.map(\.name)).map { $0.lowercased() })
        var candidates = parts.filter { !used.contains($0.lowercased()) }
        if candidates.isEmpty {
            for first in parts {
                for second in parts {
                    let candidate = first + second
                    if candidate.count <= Balance.nameMaximumLength && !used.contains(candidate.lowercased()) {
                        candidates.append(candidate)
                    }
                }
            }
        }
        guard !candidates.isEmpty else { return nil }
        return candidates[Int.random(in: candidates.indices, using: &world.rng)]
    }
}
