import Foundation

extension GameEngine {
    /// Daily birth checks (D-326/D-327/D-389). No stock is consumed.
    func checkBirths() {
        // D-427: when several households qualify, the one with the most free slots goes first.
        let motherIDs = world.people.filter { !$0.isDead && $0.kind == .adult && $0.sex == .female }
            .sorted { a, b in
                let slotsA = freeSlots(homeID: a.homeID), slotsB = freeSlots(homeID: b.homeID)
                return slotsA != slotsB ? slotsA > slotsB : a.id < b.id
            }.map(\.id)
        for motherID in motherIDs {
            guard let mother = world.people.first(where: { $0.id == motherID }),
                  let home = world.houses.first(where: { $0.id == mother.homeID }) else { continue }
            let residents = world.people.filter { !$0.isDead && $0.homeID == home.id }
            let adults = residents.filter { $0.kind == .adult }
            let children = residents.filter { $0.kind == .child }.count
            let hasPartner = adults.contains { $0.sex == .male }
            guard residents.count < Balance.houseCapacity(level: home.level),
                  hasPartner || (world.strictness == .extremelyStrict && adults.count == 1) else { continue }
            let required = residents.reduce(Balance.childFoodPerDay) {
                $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
            }
            let risk = world.riskEffect(for: home)
            let needed = risk >= Balance.riskEffectReference ? 0 : Int(ceil(Double(required) * max(0, 1 - risk * Balance.riskFoodTolerancePerLevel)))
            guard home.food >= needed else { continue }
            // One decision for this potential birth; risk weights remain the
            // persistent setting rather than the temporary mood outcome.
            let needsDecision = world.strictness == .extremelyStrict ||
                (children >= Balance.strictChildLimit &&
                 [QueenStrictness.moreStrict, .strict, .veryStrict].contains(world.strictness))
            let decision = needsDecision ? queenDecisionStrictness() : world.strictness
            let forced = decision == .extremelyStrict
            guard hasPartner || (forced && adults.count == 1),
                  forced || ![QueenStrictness.moreStrict, .strict, .veryStrict].contains(decision) || children < Balance.strictChildLimit,
                  !queenWouldEndangerInvestedChild(home: home, strictness: decision) else { continue }
            let chance = min(1, Balance.birthChance + risk * Balance.riskBirthChancePerLevel + (forced ? Balance.queenEconomicBirthBonus : 0))
            guard world.rng.nextUnit() < chance else { continue }
            let sex: Sex = Bool.random(using: &world.rng) ? .female : .male
            guard let name = generatePersonName(sex: sex) else {
                // D-223 explicitly requires a visible failure rather than a duplicate.
                world.simulationError = "No unique generated name available"
                return
            }
            if forced && (!adults.contains(where: { $0.sex == .male }) || children >= Balance.strictChildLimit) {
                emit(.queenIntervention, severity: .high, person: mother, details: [EventFact(key: "action", text: "forcedBirth", number: nil, entityID: home.id)])
            }
            let newborn = World.Person(id: world.nextID, name: name, sex: sex, kind: .child,
                homeID: home.id, skills: [], earnedYesterday: 0)
            world.nextID += 1
            world.people.append(newborn)
            emit(.birth, severity: .normal, person: newborn, details: [EventFact(key: "mother", text: mother.name, number: nil, entityID: mother.id), EventFact(key: "house", text: home.name, number: nil, entityID: home.id)])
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
                world.people[index].queenTransferred = false
                continue
            }
            if world.people[index].adultAbsentSince == nil {
                world.people[index].adultAbsentSince = now
                emit(.childAtRisk, severity: .high, person: world.people[index], cause: "parentless")
                if world.people[index].queenTransferred == true {
                    emit(.childAtRisk, severity: .high, person: world.people[index], cause: "no adult")
                }
            }
            if resolveAdoption, let destination = adoptionDestination(for: index) {
                world.houses[destination].budget -= Balance.adoptionFee
                world.queenEarned += Balance.adoptionFee
                world.people[index].homeID = world.houses[destination].id
                world.people[index].adultAbsentSince = nil
                world.people[index].queenTransferred = false
                emit(.adoption, severity: .normal, person: world.people[index], details: [EventFact(key: "house", text: world.houses[destination].name, number: nil, entityID: world.houses[destination].id), EventFact(key: "fee", text: nil, number: Balance.adoptionFee, entityID: nil)])
                continue
            }
            guard let since = world.people[index].adultAbsentSince,
                  now - since >= Balance.minutesPerDay else { continue }
            handleDeathInventory(index)
            world.people[index].isDead = true
            settleMarketReservationOnDeath(for: world.people[index].id)
            emit(.villagerDeath, severity: .critical, person: world.people[index], cause: "parentless")
            if world.people.allSatisfy(\.isDead) {
                world.gameOver = true
                emit(.gameOver, severity: .critical)
                return
            }
        }
    }

    func freeSlots(homeID: ID?) -> Int {
        guard let house = world.houses.first(where: { $0.id == homeID }) else { return 0 }
        return Balance.houseCapacity(level: house.level) - world.people.filter { !$0.isDead && $0.homeID == house.id }.count
    }

    private func adoptionDestination(for childIndex: Int) -> Int? {
        let child = world.people[childIndex]
        // D-427: the qualifying household with the most free slots wins; ties go to the lowest ID.
        return world.houses.indices.sorted {
            let a = freeSlots(homeID: world.houses[$0].id), b = freeSlots(homeID: world.houses[$1].id)
            return a != b ? a > b : world.houses[$0].id < world.houses[$1].id
        }.first { index in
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

    /// D-426: thematic building name in the world's language, unique across all named entities.
    func generateBuildingName(_ type: BuildingType) -> String? {
        let projectNames = [world.firstMarketProject?.building.name, world.constructionProject?.building.name,
                            world.deferredConstructionProject?.building.name].compactMap { $0 }
        let used = Set(([world.villageName, world.queenName, world.main.name] + world.people.map(\.name) +
            world.houses.map(\.name) + world.buildings.map(\.name) + projectNames + world.coops.flatMap { $0.animals.map(\.name) } + world.cats.map(\.name)).map { $0.lowercased() })
        return BuildingNames.pick(type: type, language: world.language ?? .english, used: used, rng: &world.rng)
    }

    /// Animal movement, timing and naming use their own stream derived from
    /// (seed, day, minute, entity id), so they never consume the shared world RNG.
    func animalRNG(_ id: ID, _ salt: UInt64) -> SplitMix64 {
        SplitMix64.derived(seed: world.seed ^ (salt &* 0xA24B_AED4_963E_E407),
                           (world.day - 1) * Balance.minutesPerDay + world.minute, Int(truncatingIfNeeded: id))
    }

    private func usedNames() -> Set<String> {
        let projectNames = [world.firstMarketProject?.building.name, world.constructionProject?.building.name,
                            world.deferredConstructionProject?.building.name].compactMap { $0 }
        return Set(([world.villageName, world.queenName, world.main.name] + world.people.map(\.name) +
            world.houses.map(\.name) + world.buildings.map(\.name) + projectNames + world.coops.flatMap { $0.animals.map(\.name) } + world.cats.map(\.name)).map { $0.lowercased() })
    }

    func generatePersonName(sex: Sex) -> String? {
        PersonNames.pick(sex: sex, used: usedNames(), rng: &world.rng)
    }

    func generateChickenName(sex: Sex, animalStream: ID) -> String? {
        var stream = animalRNG(animalStream, 11)
        return PersonNames.pick(sex: sex, used: usedNames(), rng: &stream)
    }

    func generateChildName(animalStream: ID? = nil) -> String? {
        let parts = ["Ada", "Bram", "Cora", "Daan", "Eira", "Freya", "Gijs", "Hugo", "Iris", "Juno", "Kato", "Luna", "Mira", "Nora", "Odin", "Puck", "Ravi", "Sofie", "Tara", "Vera", "Willem", "Yara", "Zora"]
        let used = usedNames()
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
        if let animalStream {
            var stream = animalRNG(animalStream, 11)
            return candidates[Int.random(in: candidates.indices, using: &stream)]
        }
        return candidates[Int.random(in: candidates.indices, using: &world.rng)]
    }
}
