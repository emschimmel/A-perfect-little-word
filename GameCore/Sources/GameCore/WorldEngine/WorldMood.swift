import Foundation

extension World {
    var absoluteMinute: Int { (day - 1) * Balance.minutesPerDay + minute }

    func houseContainsKnownParent(_ houseID: ID, excluding personID: ID? = nil) -> Bool {
        let residents = Set(people.filter {
            !$0.isDead && $0.homeID == houseID && $0.id != personID
        }.map(\.id))
        return people.contains { !knownParentIDs(of: $0).isDisjoint(with: residents) }
    }

    func houseContainsKnownCouple(_ houseID: ID, excluding personID: ID? = nil) -> Bool {
        let residents = people.filter {
            !$0.isDead && $0.kind == .adult && $0.homeID == houseID && $0.id != personID
        }
        let men = Set(residents.filter { $0.sex == .male }.map(\.id))
        let women = Set(residents.filter { $0.sex == .female }.map(\.id))
        if residents.contains(where: { resident in
            let opposite = resident.sex == .male ? women : men
            return !(Set(resident.knownPartnerIDs ?? [])).isDisjoint(with: opposite)
        }) { return true }
        return people.contains { person in
            let parents = knownParentIDs(of: person)
            return !parents.isDisjoint(with: men) && !parents.isDisjoint(with: women)
        }
    }

    mutating func beginIndependenceMood(personID: ID) {
        guard let i = people.firstIndex(where: { $0.id == personID }),
              let home = people[i].homeID else { return }
        let adoptiveHousehold = people[i].adoptiveHomeID == home && people.contains {
            !$0.isDead && $0.kind == .adult && $0.id != personID && $0.homeID == home
        }
        guard houseContainsKnownParent(home) ||
                houseContainsKnownCouple(home, excluding: personID) || adoptiveHousehold else { return }
        people[i].independenceMood = .init(existingHouseIDs: houses.map(\.id).sorted(),
                                           firstMoveCompleted: false)
    }

    mutating func refreshIndependenceMoods() {
        for i in people.indices {
            guard !people[i].isDead, let mood = people[i].independenceMood,
                  let home = people[i].homeID,
                  !houseContainsKnownParent(home, excluding: people[i].id),
                  !houseContainsKnownCouple(home, excluding: people[i].id) else { continue }
            let opposite = people.contains {
                !$0.isDead && $0.kind == .adult && $0.id != people[i].id &&
                    $0.homeID == home && $0.sex != people[i].sex
            }
            if opposite || mood.plannedHouseID == home {
                people[i].independenceMood = nil
                people[i].wantsOwnHome = false
            }
        }
    }

    // D-824: register a small positive mood boost (+1 step, capped at happy).
    // Duration is 6 in-game hours; repeated boosts refresh the expiry.
    mutating func registerMoodBoost(personID: ID, durationMinutes: Int = Balance.moodBoostDurationMinutes) {
        let until = absoluteMinute + max(1, durationMinutes)
        guard let index = people.firstIndex(where: { $0.id == personID && !$0.isDead }) else { return }
        people[index].moodBoostUntilMinute = max(people[index].moodBoostUntilMinute ?? until, until)
    }

    // D-825: register a temporary negative mood reaction.
    mutating func registerMoodPenalty(personID: ID, durationMinutes: Int = Balance.moodPenaltyDurationMinutes) {
        let until = absoluteMinute + max(1, durationMinutes)
        guard let index = people.firstIndex(where: { $0.id == personID && !$0.isDead }) else { return }
        people[index].moodPenaltyUntilMinute = max(people[index].moodPenaltyUntilMinute ?? until, until)
    }

    mutating func clearMoodPenalty(personID: ID) {
        guard let index = people.firstIndex(where: { $0.id == personID }) else { return }
        people[index].moodPenaltyUntilMinute = nil
        people[index].outgrownWorkMoods = nil
    }

    // D-828: restaurant meal gives a whole-day household mood boost.
    mutating func registerRestaurantMoodBoost(personID: ID, durationMinutes: Int = Balance.minutesPerDay) {
        let until = absoluteMinute + max(1, durationMinutes)
        guard let index = people.firstIndex(where: { $0.id == personID && !$0.isDead }) else { return }
        people[index].moodBoostUntilMinute = max(people[index].moodBoostUntilMinute ?? until, until)
        people[index].restaurantMoodBoostUntilMinute = max(people[index].restaurantMoodBoostUntilMinute ?? until, until)
    }

    func hasActiveRestaurantMoodBoost(houseID: ID) -> Bool {
        people.contains {
            !$0.isDead && $0.homeID == houseID &&
                ($0.restaurantMoodBoostUntilMinute ?? Int.min) > absoluteMinute
        }
    }

    func moodProductionMultiplier(for personID: ID) -> Double {
        guard let person = people.first(where: { $0.id == personID && !$0.isDead }) else { return 1.0 }
        return moodProductionMultiplier(for: person)
    }

    func moodProductionMultiplier(for person: Person) -> Double {
        switch resolvedMood(for: person) {
        case .happy: return Balance.moodHappyProductionMultiplier
        case .angry: return Balance.moodAngryProductionMultiplier
        case .neutral, .none: return 1.0
        }
    }

    func fairWorkMultiplier(for person: Person, recordedWork: Bool = false) -> Double {
        guard (!person.isDead || recordedWork),
              (person.fairWorkBonusDays ?? []).contains(day) else { return 1 }
        return 1 + Balance.fairAdultWorkBonus
    }

    // D-823: track consecutive not-happy (angry/neutral) duration for birth chance.
    mutating func refreshMoodTracking() {
        let now = absoluteMinute
        for i in people.indices {
            guard !people[i].isDead else {
                people[i].notHappySinceMinute = nil
                people[i].notHappyWithoutChildWishSinceMinute = nil
                continue
            }
            let ordinaryMood = resolvedMood(for: people[i], includeChildWish: false)
            if ordinaryMood == .happy || ordinaryMood == nil {
                people[i].notHappyWithoutChildWishSinceMinute = nil
            } else if people[i].notHappyWithoutChildWishSinceMinute == nil {
                let old = people[i].notHappySinceMinute
                let wishStart = people[i].childWishSinceMinute
                people[i].notHappyWithoutChildWishSinceMinute =
                    old.flatMap { value in
                        guard let wishStart else { return value }
                        return value < wishStart ? value : nil
                    } ?? now
            }
            let mood = resolvedMood(for: people[i])
            switch mood {
            case .happy:
                people[i].notHappySinceMinute = nil
            case .angry, .neutral:
                if people[i].notHappySinceMinute == nil { people[i].notHappySinceMinute = now }
            case .none:
                // Unknown/no explicit mood indicator: do not count as "not happy".
                people[i].notHappySinceMinute = nil
            }
        }
    }

    mutating func refreshChildWishTracking() {
        let eligibleHouses = Set(houses.filter { house in
            let inputs = birthInputs(for: house)
            return (inputs.freeSlots > 0 || inputs.canCreateSlotByExtension) &&
                house.food >= inputs.foodRequired
        }.map(\.id))
        for i in people.indices {
            guard !people[i].isDead, people[i].kind == .adult, people[i].sex == .female,
                  people[i].pregnancyDueDay == nil,
                  let home = people[i].homeID, eligibleHouses.contains(home) else {
                people[i].childWishSinceMinute = nil
                continue
            }
            if people[i].childWishSinceMinute == nil {
                people[i].childWishSinceMinute = absoluteMinute
            }
        }
    }

    func childWishInfluence(for person: Person, house: House) -> Double {
        guard let since = person.childWishSinceMinute else { return 0 }
        let days = max(0, absoluteMinute - since) / Balance.minutesPerDay
        let index = Balance.childWishWaitingDays.filter { days > $0 }.count
        let fraction = Double(min(max(0, house.riskLevel ?? 0), Balance.riskMaximum)) /
            Double(Balance.riskMaximum)
        let minimum = Balance.childWishMinimumInfluences[index]
        let maximum = Balance.childWishMaximumInfluences[index]
        return minimum + (maximum - minimum) * fraction
    }

    func isNotHappyForAtLeast(minutes: Int, personID: ID) -> Bool {
        guard let person = people.first(where: { $0.id == personID && !$0.isDead }),
              let since = person.notHappySinceMinute else { return false }
        return absoluteMinute - since >= minutes
    }

    func isHouseholdOverstocked(houseID: ID, resource: ResourceKind) -> Bool {
        guard let house = houses.first(where: { $0.id == houseID }) else { return false }
        switch resource {
        case .food:
            return house.food > riskScaledFoodReserveTarget(for: house) // D-789
        case .wood, .iron, .stone, .luxury:
            // D-789 principle applies; no explicit per-resource reserve quantity in specs/code.
            return false
        }
    }

    mutating func refreshOutgrownWorkMood(personID: ID, skill: Skill) {
        guard let index = people.firstIndex(where: { $0.id == personID && !$0.isDead && $0.kind == .adult }),
              (people[index].skills.first(where: { $0.skill == skill })?.level ?? 0) >= Balance.outgrownWorkSkillLevel else { return }
        let until = absoluteMinute + max(1, Balance.moodPenaltyDurationMinutes)
        var moods = (people[index].outgrownWorkMoods ?? []).filter {
            $0.untilMinute > absoluteMinute && $0.skill != skill
        }
        moods.append(.init(skill: skill, untilMinute: until))
        moods.sort { $0.skill.rawValue < $1.skill.rawValue }
        people[index].outgrownWorkMoods = moods
        registerMoodPenalty(personID: personID)
    }

    func hasOutgrownWorkMood(houseID: ID) -> Bool {
        people.contains {
            !$0.isDead && $0.kind == .adult && $0.homeID == houseID &&
                ($0.outgrownWorkMoods ?? []).contains { $0.untilMinute > absoluteMinute }
        }
    }

    // D-823: high skill + household overstock => less satisfying (mood penalty). Soft preference only.
    mutating func refreshOverstockMood(personID: ID, homeID: ID?, resource: ResourceKind, relevantSkillLevel: Int) {
        guard let homeID, relevantSkillLevel >= Balance.adulthoodSkillLevel else { return }
        if isHouseholdOverstocked(houseID: homeID, resource: resource) {
            registerMoodPenalty(personID: personID)
        }
    }

    func moodLearningMultiplier(for personID: ID) -> Double {
        guard let person = people.first(where: { $0.id == personID && !$0.isDead }) else { return 1.0 }
        switch resolvedMood(for: person) {
        case .happy: return Balance.moodHappyLearningMultiplier
        case .angry: return Balance.moodAngryLearningMultiplier
        case .neutral, .none: return 1.0
        }
    }

    func moodTeacherBonusMultiplier(teacherID: ID, studySkill: Skill) -> Double {
        guard let teacher = people.first(where: { $0.id == teacherID && !$0.isDead }) else { return 1.0 }
        guard resolvedMood(for: teacher) == .happy else { return 1.0 }
        let relevant = teacher.skills.first(where: { $0.skill == studySkill })?.level ?? 0
        return 1.0 + Balance.moodHappyTeacherBonus + (relevant >= 10 ? Balance.moodHappyTeacherSkill10Bonus : 0)
    }

    // D-823: low skill / low building level gives negative mood during work (tentative).
    mutating func refreshWorkConditionMood(personID: ID, relevantSkillLevel: Int, buildingLevel: Int) {
        guard relevantSkillLevel >= 0, buildingLevel >= 0 else { return }
        if relevantSkillLevel < buildingLevel || buildingLevel <= relevantSkillLevel - 3 {
            registerMoodPenalty(personID: personID)
        }
    }

    func householdDailyFoodNeed(houseID: ID) -> Int {
        people.filter { !$0.isDead && $0.homeID == houseID }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
    }

    func riskScaledFoodReserveTarget(for house: House) -> Int {
        let dailyNeed = householdDailyFoodNeed(houseID: house.id)
        let fraction = min(1, max(0, effectiveRisk(for: house) / Balance.riskEffectReference))
        let days = Double(Balance.adultLearningMaximumFoodDays) -
            fraction * Double(Balance.adultLearningMaximumFoodDays - Balance.foodDemandDays)
        return Int(ceil(Double(dailyNeed) * days)) // D-789
    }

    // D-823: low household food gives negative mood (< risk-scaled reserve).
    mutating func refreshHouseholdFoodMood() {
        for house in houses {
            let residentIDs = people.filter { !$0.isDead && $0.homeID == house.id }.map(\.id)
            guard !residentIDs.isEmpty else { continue }
            let needed = riskScaledFoodReserveTarget(for: house)
            if house.food < needed {
                for id in residentIDs { registerMoodPenalty(personID: id, durationMinutes: 360) }
            }
        }
    }

    mutating func registerQueenMoodBoost(durationMinutes: Int = 360) {
        let until = absoluteMinute + max(1, durationMinutes)
        queenMoodBoostUntilMinute = max(queenMoodBoostUntilMinute ?? until, until)
        // A real positive boost cancels a current negative step.
        queenMoodPenaltyUntilMinute = nil
    }

    // D-822: one mood step down (happy->neutral, neutral->angry).
    mutating func registerQueenMoodPenaltyStep(durationMinutes: Int = Balance.moodPenaltyDurationMinutes) {
        let now = absoluteMinute
        if let until = queenMoodBoostUntilMinute, until > now {
            queenMoodBoostUntilMinute = nil // happy -> neutral
            return
        }
        let until = now + max(1, durationMinutes)
        queenMoodPenaltyUntilMinute = max(queenMoodPenaltyUntilMinute ?? until, until)
    }

    func resolvedMood(for person: Person, includeChildWish: Bool = true) -> MoodView? {
        guard !person.isDead else { return nil }
        if person.independenceMood != nil { return .angry }
        let now = absoluteMinute
        let base: MoodView
        if let until = person.moodBoostUntilMinute, until > now { base = .happy }
        else if let until = person.moodPenaltyUntilMinute, until > now { base = .angry }
        else { base = .neutral }
        guard includeChildWish, let since = person.childWishSinceMinute else { return base }
        let days = max(0, now - since) / Balance.minutesPerDay
        let steps = min(2, days / Balance.childWishMoodStepDays)
        switch (base, steps) {
        case (_, 0), (.angry, _): return base
        case (.happy, 1): return .neutral
        default: return .angry
        }
    }

    func resolvedQueenMood() -> MoodView? {
        let now = absoluteMinute
        if let until = queenMoodBoostUntilMinute, until > now {
            return .happy
        }
        let hasPenalty = (queenMoodPenaltyUntilMinute ?? Int.min) > now
        if hasPenalty {
            // D-822: jester may lift angry->neutral but not neutral->happy.
            return queenGoodMood ? .neutral : .angry
        }
        // D-822: jester gives boost but not automatically fully happy on its own.
        return .neutral
    }

    // D-825/D-827: chest/fridge transfer mood reaction (post-mutation state).
    // Returns the reaction for residents currently present at home, if any.
    mutating func registerHouseStorageMoodReaction(houseID: ID, kind: VisitorItemKind, quantity: Int, take: Bool) -> MoodView? {
        guard let house = houses.first(where: { $0.id == houseID }) else { return nil }
        let residents = people.filter { !$0.isDead && $0.homeID == houseID }
        guard !residents.isEmpty else { return nil }
        let reaction: MoodView?
        if take {
            let endangered: Bool
            if kind == .food {
                let needed = riskScaledFoodReserveTarget(for: house) // D-789
                endangered = house.food < needed
            } else {
                let stock: Int
                switch kind {
                case .wood: stock = house.wood
                case .iron: stock = house.iron
                case .stone: stock = house.stone
                case .bricks: stock = house.bricks
                case .nails: stock = house.nails
                case .fence: stock = house.farmItems?.filter { $0 == .fence }.count ?? 0
                case .grindingStone: stock = house.farmItems?.filter { $0 == .grindingStone }.count ?? 0
                case .food: stock = house.food
                case .shovel, .pickaxe, .pencil, .gun:
                    if let tool = World.ToolKind(rawValue: kind.rawValue) { stock = house.tools.filter { $0 == tool }.count } else { stock = 0 }
                case .furniture, .woodDecoration, .ironDecoration, .stoneDecoration:
                    stock = house.goods
                case .wool:
                    stock = house.wool ?? 0
                }
                // D-789 principle: same risk-scaled reserve logic; no explicit non-food reserve value in specs.
                // Conservative fallback: only when stock becomes empty.
                endangered = stock == 0
            }
            guard endangered else { return nil } // D-825: within safe surplus => no effect
            let duration = kind == .food ? min(Balance.minutesPerDay, max(360, (riskScaledFoodReserveTarget(for: house) - house.food) * 30)) : 360
            for person in residents {
                registerMoodPenalty(personID: person.id, durationMinutes: duration)
            }
            reaction = .angry
        } else {
            // D-825: any meaningful addition gives gratitude boost; more = longer, capped 24h.
            let duration = min(max(360, quantity * 30), Balance.minutesPerDay) // TODO(design/balance)
            for person in residents {
                registerMoodBoost(personID: person.id, durationMinutes: duration)
            }
            reaction = .happy
        }
        // D-827/D-829: reaction applies when residents are already/still home.
        let someoneHome = residents.contains { $0.position == nil || $0.position == house.position }
        return someoneHome ? reaction : nil
    }
}

public extension GameEngine {
    func registerMoodBoost(personID: ID) {
        world.registerMoodBoost(personID: personID)
    }

    func registerMoodPenalty(personID: ID, durationMinutes: Int = 360) {
        world.registerMoodPenalty(personID: personID, durationMinutes: durationMinutes)
    }

    @discardableResult
    func registerHouseStorageMoodReaction(houseID: ID, kind: VisitorItemKind, quantity: Int, take: Bool) -> MoodView? {
        world.registerHouseStorageMoodReaction(houseID: houseID, kind: kind, quantity: quantity, take: take)
    }
}

extension GameEngine {
    func fairBonusForWorkMinute(
        rate: Int, duration: Int, person: World.Person, remainder: Double?,
        outputMultiplier: Double = 1
    ) -> (units: Int, remainder: Double)? {
        let prior = remainder ?? 0
        guard rate >= 0, duration > 0, prior.isFinite, prior >= 0, prior < 1,
              outputMultiplier.isFinite, outputMultiplier >= 0,
              Balance.fairAdultWorkBonus.isFinite, Balance.fairAdultWorkBonus >= 0 else {
            world.simulationError = "Invalid fair work credit for resident \(person.id)."
            return nil
        }
        guard !person.isDead, (person.fairWorkBonusDays ?? []).contains(world.day),
              Balance.fairAdultWorkBonus > 0 else { return (0, prior) }
        let accrued = prior + Double(rate) * outputMultiplier * Balance.fairAdultWorkBonus / Double(duration)
        guard accrued.isFinite, accrued >= 0, accrued < Double(Int.max) else {
            world.simulationError = "Fair work credit overflow for resident \(person.id)."
            return nil
        }
        // Avoid losing a whole unit to accumulated floating-point rounding.
        let units = Int((accrued + 1e-10).rounded(.down))
        return (units, max(0, accrued - Double(units)))
    }

    func residentWorkOutput(_ base: Int, person: World.Person, applyFairBonus: Bool = true) -> Int? {
        let output = (Double(base) * world.moodProductionMultiplier(for: person.id) *
            (applyFairBonus ? world.fairWorkMultiplier(for: person) : 1)).rounded()
        guard output.isFinite, output >= 0, output < Double(Int.max) else {
            world.simulationError = "Invalid work output for resident \(person.id)."
            return nil
        }
        return Int(output)
    }

    func residentCraftWorkOutput(_ job: World.Job, personIndex: Int) -> Int? {
        let person = world.people[personIndex]
        guard let output = residentWorkOutput(job.output, person: person) else { return nil }
        guard job.kind == .craftWood, job.skill > Balance.woodworkingNailThreshold,
              world.fairWorkMultiplier(for: person) > 1 else { return output }
        guard let base = residentWorkOutput(job.output, person: person, applyFairBonus: false) else {
            return nil
        }
        let extra = max(0, output - base)
        guard extra > 0 else { return output }
        let houseID = job.reservedCraftHouseID ?? person.homeID
        guard let house = world.houses.firstIndex(where: { $0.id == houseID }),
              world.houses[house].nails >= 0 else {
            world.simulationError = "Invalid craft nail stock for resident \(person.id)."
            return nil
        }
        let available = min(extra, world.houses[house].nails)
        world.houses[house].nails -= available
        return base + available
    }
}
