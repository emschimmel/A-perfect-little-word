import Foundation

/// Shared, read-only inputs for the actual check and its current projection.
struct BirthInputs {
    let adults: [World.Person]
    let children: Int
    let hasPartner: Bool
    let freeSlots: Int
    let canCreateSlotByExtension: Bool
    let foodRequired: Int
    let risk: Double
}

extension World {
    func occupiedHouseSlots(_ houseID: ID) -> Int {
        let residents = people.filter { !$0.isDead && $0.homeID == houseID }
        return residents.count + residents.filter { $0.pregnancyDueDay != nil }.count
    }

    func birthInputs(for home: House) -> BirthInputs {
        // D-848: room trigger includes a slot that can still be created by extension.
        let residents = people.filter { !$0.isDead && $0.homeID == home.id }
        let adults = residents.filter { $0.kind == .adult }
        let required = residents.reduce(Balance.childFoodPerDay) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
        let risk = riskEffect(for: home)
        let needed = risk >= Balance.riskEffectReference ? 0 : Int(ceil(Double(required) * max(0, 1 - risk * Balance.riskFoodTolerancePerLevel)))
        let freeSlots = Balance.houseCapacity(level: home.level) - occupiedHouseSlots(home.id)
        let canCreateSlotByExtension = home.level < Balance.maximumHouseLevel
        return BirthInputs(adults: adults,
            children: residents.filter { $0.kind == .child }.count,
            hasPartner: adults.contains { $0.sex == .male },
            freeSlots: freeSlots,
            canCreateSlotByExtension: canCreateSlotByExtension,
            foodRequired: needed, risk: risk)
    }

    func birthNeedsQueenDecision(_ inputs: BirthInputs) -> Bool {
        strictness == .extremelyStrict ||
            (inputs.children >= Balance.strictChildLimit &&
             [QueenStrictness.moreStrict, .strict, .veryStrict].contains(strictness))
    }

    func birthScenario(home: House, inputs: BirthInputs, decision: QueenStrictness) -> BirthConsiderationScenario {
        var blockers: [BirthBlocker] = []
        let women = inputs.adults.filter { $0.sex == .female }
        if women.isEmpty { blockers.append(.noAdultWoman) }
        else if women.allSatisfy({ $0.pregnancyDueDay != nil }) { blockers.append(.allWomenPregnant) }
        // D-848: no-space only when there is no free slot now and no extension possible.
        if inputs.freeSlots <= 0 && !inputs.canCreateSlotByExtension { blockers.append(.noSpace) }
        let forced = decision == .extremelyStrict
        // The preliminary partner check uses the persistent setting, before a mood decision.
        if !inputs.hasPartner && !(strictness == .extremelyStrict && forced && inputs.adults.count == 1) {
            blockers.append(.noPartner)
        }
        if home.food < inputs.foodRequired { blockers.append(.insufficientFood) }
        if !forced && [QueenStrictness.moreStrict, .strict, .veryStrict].contains(decision) &&
            inputs.children >= Balance.strictChildLimit { blockers.append(.queenChildLimit) }
        if GameEngine.queenWouldEndangerInvestedChild(world: self, home: home, strictness: decision) {
            blockers.append(.queenChildSafety)
        }
        let fraction = min(1, max(0, effectiveRisk(for: home) / Balance.riskEffectReference))
        let chance = min(1, Balance.birthChance + fraction * Balance.riskBirthChanceRange + (forced ? Balance.queenEconomicBirthBonus : 0))
        return BirthConsiderationScenario(strictness: decision, blockers: blockers,
                                          chance: blockers.isEmpty ? chance : nil)
    }

    func birthConsideration(for home: House) -> BirthConsideration {
        let inputs = birthInputs(for: home)
        let hasWoman = inputs.adults.contains { $0.sex == .female }
        let preliminaryPartner = inputs.hasPartner || (strictness == .extremelyStrict && inputs.adults.count == 1)
        let hasRoomForWish = inputs.freeSlots > 0 || inputs.canCreateSlotByExtension // D-848
        let reachesDecision = hasWoman && inputs.adults.contains { $0.sex == .female && $0.pregnancyDueDay == nil } && hasRoomForWish && preliminaryPartner &&
            home.food >= inputs.foodRequired && birthNeedsQueenDecision(inputs)
        var decisions = [strictness]
        if reachesDecision && queenGoodMood,
           let index = QueenStrictness.allCases.firstIndex(of: strictness), index > 0 {
            decisions.append(QueenStrictness.allCases[index - 1])
        }
        return BirthConsideration(freeSlots: max(0, inputs.freeSlots),
            adultWomen: inputs.adults.filter { $0.sex == .female }.count,
            hasAdultMale: inputs.hasPartner, children: inputs.children,
            foodAvailable: home.food, foodRequired: inputs.foodRequired, riskEffect: inputs.risk,
            scenarios: decisions.map { birthScenario(home: home, inputs: inputs, decision: $0) },
            reservedSlots: inputs.adults.filter { $0.pregnancyDueDay != nil }.count,
            // D-680: this counts before other household eligibility checks.
            eligibleWomen: inputs.adults.filter { $0.sex == .female && $0.pregnancyDueDay == nil }.count)
    }
}

extension GameEngine {
    /// Resolve due births before the same midnight's new pregnancy checks (D-522).
    func checkBirths() {
        let dueIDs = world.people.filter {
            !$0.isDead && ($0.pregnancyDueDay ?? Int.max) <= world.day
        }.map(\.id).sorted()
        for id in dueIDs {
            guard let index = world.people.firstIndex(where: { $0.id == id }),
                  let sex = world.people[index].pregnancyBabySex,
                  let home = world.houses.first(where: { $0.id == world.people[index].homeID }) else {
                world.simulationError = "Cannot resolve pregnancy with missing saved sex or home."
                return
            }
            guard let name = generatePersonName(sex: sex) else {
                world.simulationError = "No unique generated name available"
                return
            }
            let mother = world.people[index]
            world.people[index].pregnancyDueDay = nil
            world.people[index].pregnancyBabySex = nil
            let newborn = World.Person(id: world.nextID, name: name, sex: sex, kind: .child,
                homeID: home.id, skills: [], earnedYesterday: 0)
            world.nextID += 1
            world.people.append(newborn)
            // D-823: child born gives whole household a positive mood boost for 24h.
            for person in world.people where !person.isDead && person.homeID == home.id {
                world.registerMoodBoost(personID: person.id, durationMinutes: Balance.minutesPerDay)
            }
            // D-822: child born gives queen a small positive mood boost.
            world.registerQueenMoodBoost(durationMinutes: 360)
            emit(.birth, severity: .normal, person: newborn, details: [
                EventFact(key: "mother", text: mother.name, number: nil, entityID: mother.id),
                EventFact(key: "house", text: home.name, number: nil, entityID: home.id)])
        }
        // D-427: when several households qualify, the one with the most free slots goes first.
        let motherIDs = world.people.filter { !$0.isDead && $0.kind == .adult && $0.sex == .female && $0.pregnancyDueDay == nil }
            .sorted { a, b in
                let slotsA = freeSlots(homeID: a.homeID), slotsB = freeSlots(homeID: b.homeID)
                return slotsA != slotsB ? slotsA > slotsB : a.id < b.id
            }.map(\.id)
        for motherID in motherIDs {
            guard let motherIndex = world.people.firstIndex(where: { $0.id == motherID }),
                  world.people[motherIndex].pregnancyDueDay == nil,
                  let mother = world.people.first(where: { $0.id == motherID }),
                  let home = world.houses.first(where: { $0.id == mother.homeID }) else { continue }
            let inputs = world.birthInputs(for: home)
            let adults = inputs.adults, children = inputs.children, hasPartner = inputs.hasPartner
            guard inputs.freeSlots > 0,
                  hasPartner || (world.strictness == .extremelyStrict && adults.count == 1),
                  home.food >= inputs.foodRequired else { continue }
            // One decision for this potential birth; risk weights remain the
            // persistent setting rather than the temporary mood outcome.
            let needsDecision = world.birthNeedsQueenDecision(inputs)
            let decision = needsDecision ? queenDecisionStrictness() : world.strictness
            let forced = decision == .extremelyStrict
            guard var chance = world.birthScenario(home: home, inputs: inputs, decision: decision).chance else { continue }
            // D-823: potential mother not happy (angry/neutral) for >24h lowers chance.
            world.refreshMoodTracking()
            if world.isNotHappyForAtLeast(minutes: Balance.minutesPerDay, personID: world.people[motherIndex].id) {
                chance *= Balance.birthMoodPenaltyMultiplier
            }
            guard world.rng.nextUnit() < chance else { continue }
            let sex: Sex = Bool.random(using: &world.rng) ? .female : .male
            if forced && (!adults.contains(where: { $0.sex == .male }) || children >= Balance.strictChildLimit) {
                emit(.queenIntervention, severity: .high, person: mother, details: [EventFact(key: "action", text: "forcedBirth", number: nil, entityID: home.id)])
            }
            world.people[motherIndex].pregnancyDueDay = world.day + Balance.pregnancyDays
            world.people[motherIndex].pregnancyBabySex = sex
            emit(.pregnancyStarted, severity: .normal, person: mother, details: [
                EventFact(key: "mother", text: mother.name, number: nil, entityID: mother.id),
                EventFact(key: "house", text: home.name, number: nil, entityID: home.id)
            ])
            guard cancelPregnantResidentOrder(mother.id) else { return }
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
            guard handleDeathInventory(index) else { return }
            world.people[index].isDead = true
            world.people[index].pregnancyDueDay = nil
            world.people[index].pregnancyBabySex = nil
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
        return Balance.houseCapacity(level: house.level) - world.occupiedHouseSlots(house.id)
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
                freeSlots(homeID: house.id) > 0 &&
                house.budget >= Balance.adoptionFee && house.food >= food
        }
    }

    /// D-426: thematic building name in the world's language, unique across all named entities.
    func generateBuildingName(_ type: BuildingType) -> String? {
        let projectNames = [world.firstMarketProject?.building.name].compactMap { $0 } +
            world.allConstructionProjects.map(\.building.name)
        let used = Set(([world.villageName, world.queenName, world.main.name] + world.people.map(\.name) +
            world.houses.map(\.name) + world.buildings.map(\.name) + projectNames + world.coops.flatMap { $0.animals.map(\.name) } + world.cats.map(\.name)).map { $0.lowercased() })
        return BuildingNames.pick(type: type, language: world.language ?? .english, used: used, rng: &world.rng)
    }

    /// Animal movement, timing and naming use their own stream derived from
    /// (seed, day, minute, entity id), so they never consume the shared world RNG.
    func animalRNG(_ id: ID, _ salt: UInt64) -> SplitMix64 {
        animalRNG(id, salt, day: world.day, minute: world.minute)
    }

    func animalRNG(_ id: ID, _ salt: UInt64, day: Int, minute: Int) -> SplitMix64 {
        SplitMix64.derived(seed: world.seed ^ (salt &* 0xA24B_AED4_963E_E407),
                           (day - 1) * Balance.minutesPerDay + minute, Int(truncatingIfNeeded: id))
    }

    func usedNames() -> Set<String> {
        let projectNames = [world.firstMarketProject?.building.name].compactMap { $0 } +
            world.allConstructionProjects.map(\.building.name)
        return Set(([world.villageName, world.queenName, world.main.name] + world.people.map(\.name) +
            world.houses.map(\.name) + world.buildings.map(\.name) + projectNames + world.coops.flatMap { $0.animals.map(\.name) } + world.cats.map(\.name)).map { $0.lowercased() })
    }

    func generatePersonName(sex: Sex) -> String? {
        PersonNames.pick(sex: sex, used: usedNames(), rng: &world.rng)
    }

    func generateChickenName(sex: Sex, animalStream: ID) -> String? {
        var stream = animalRNG(animalStream, 11)
        return ChickenNames.pick(sex: sex, used: usedNames(), rng: &stream)
    }

    func generateChickName(animalStream: ID) -> String? {
        var stream = animalRNG(animalStream, 11)
        return ChickenNames.pickChick(used: usedNames(), rng: &stream)
            ?? generateChildName(animalStream: animalStream)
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
