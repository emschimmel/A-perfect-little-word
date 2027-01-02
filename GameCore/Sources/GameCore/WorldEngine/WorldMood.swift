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
        var foodNeeds: [ID: Int] = [:]
        for person in people where !person.isDead {
            guard let homeID = person.homeID else { continue }
            foodNeeds[homeID, default: 0] += person.kind == .adult
                ? Balance.adultFoodPerDay : Balance.childFoodPerDay
        }
        let shortFoodHouses = Set(houses.compactMap { house -> ID? in
            let need = foodNeeds[house.id] ?? 0
            return house.food < riskScaledFoodReserveTarget(for: house, dailyNeed: need) ? house.id : nil
        })
        for i in people.indices {
            guard !people[i].isDead else {
                people[i].notHappySinceMinute = nil
                people[i].notHappyWithoutChildWishSinceMinute = nil
                continue
            }
            let shortFood = people[i].homeID.map { shortFoodHouses.contains($0) } ?? false
            let ordinaryMood = resolvedMood(for: people[i], includeChildWish: false,
                                            householdFoodShort: shortFood)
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
            let mood = resolvedMood(for: people[i], householdFoodShort: shortFood)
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
    mutating func refreshWorkConditionMood(personIndex index: Int, relevantSkillLevel: Int, buildingLevel: Int) {
        guard relevantSkillLevel >= 0, buildingLevel >= 0,
              people.indices.contains(index), !people[index].isDead else { return }
        if relevantSkillLevel < buildingLevel || buildingLevel <= relevantSkillLevel - 3 {
            people[index].workConditionMoodUntilMinute = absoluteMinute + 1
        }
    }

    func householdDailyFoodNeed(houseID: ID) -> Int {
        people.filter { !$0.isDead && $0.homeID == houseID }.reduce(0) {
            $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay)
        }
    }

    func riskScaledFoodReserveTarget(for house: House, dailyNeed: Int? = nil) -> Int {
        let dailyNeed = dailyNeed ?? householdDailyFoodNeed(houseID: house.id)
        let fraction = min(1, max(0, effectiveRisk(for: house) / Balance.riskEffectReference))
        let days = Double(Balance.adultLearningMaximumFoodDays) -
            fraction * Double(Balance.adultLearningMaximumFoodDays - Balance.foodDemandDays)
        return Int(ceil(Double(dailyNeed) * days)) // D-789
    }

    mutating func registerQueenMoodBoost(durationMinutes: Int = 360, replaceDuration: Bool = false) {
        let until = absoluteMinute + max(1, durationMinutes)
        if resolvedQueenMood() == .angry {
            queenMoodBoostUntilMinute = nil
            queenMoodNeutralBoostUntilMinute = until
            return
        }
        queenMoodBoostUntilMinute = replaceDuration ? until : max(queenMoodBoostUntilMinute ?? until, until)
        queenMoodNeutralBoostUntilMinute = nil
        queenMoodPenaltyUntilMinute = nil
    }

    mutating func registerQueenFeastMood() {
        let until = absoluteMinute + Balance.minutesPerDay
        queenMoodBoostUntilMinute = max(queenMoodBoostUntilMinute ?? until, until)
        queenMoodNeutralBoostUntilMinute = nil
        queenMoodPenaltyUntilMinute = nil
    }

    // D-822: one mood step down (happy->neutral, neutral->angry).
    mutating func registerQueenMoodPenaltyStep(durationMinutes: Int = Balance.moodPenaltyDurationMinutes) {
        let now = absoluteMinute
        if let until = queenMoodBoostUntilMinute, until > now {
            queenMoodBoostUntilMinute = nil // happy -> neutral
            queenMoodNeutralBoostUntilMinute = nil
            queenMoodPenaltyUntilMinute = nil
            return
        }
        queenMoodNeutralBoostUntilMinute = nil
        let until = now + max(1, durationMinutes)
        queenMoodPenaltyUntilMinute = max(queenMoodPenaltyUntilMinute ?? until, until)
    }

    mutating func beginQueenMarketMoodDay() {
        guard queenMarketMoodDay?.day != day else { return }
        let legacy = (marketDays ?? []).contains { $0.queenShoppingDone }
        queenMarketMoodDay = .init(day: day, hadOpportunity: false, bought: false, legacy: legacy)
    }

    mutating func recordQueenMarketOpportunity(bought: Bool) {
        guard queenMarketMoodDay?.day == day else {
            simulationError = "Missing queen market mood day."
            return
        }
        queenMarketMoodDay?.hadOpportunity = true
        if bought {
            queenMarketMoodDay?.bought = true
            queenMarketOpportunityStreakNoBuy = 0
        } else if queenMarketMoodDay?.legacy == true {
            recordQueenMarketNoBuyDay()
        }
    }

    private mutating func recordQueenMarketNoBuyDay() {
        let streak = queenMarketOpportunityStreakNoBuy ?? 0
        guard streak >= 0, streak < 2 else {
            simulationError = "Invalid queen market mood streak."
            return
        }
        queenMarketOpportunityStreakNoBuy = streak + 1
        if streak + 1 == 2 {
            registerQueenMoodPenaltyStep()
            queenMarketOpportunityStreakNoBuy = 0
        }
    }

    mutating func finishQueenMarketMoodDay() {
        guard let moodDay = queenMarketMoodDay, moodDay.day == day else { return }
        if !moodDay.legacy && moodDay.hadOpportunity && !moodDay.bought {
            recordQueenMarketNoBuyDay()
        }
        queenMarketMoodDay = nil
    }

    func resolvedMood(for person: Person, includeChildWish: Bool = true,
                      householdFoodShort: Bool? = nil) -> MoodView? {
        guard !person.isDead else { return nil }
        if person.independenceMood != nil { return .angry }
        let now = absoluteMinute
        let base: MoodView
        if let until = person.moodBoostUntilMinute, until > now { base = .happy }
        else if person.missedMeals > 0 { base = .angry }
        else if let until = person.moodPenaltyUntilMinute, until > now { base = .angry }
        else if let until = person.workConditionMoodUntilMinute, until > now { base = .angry }
        else if householdFoodShort ?? (houses.first(where: { $0.id == person.homeID }).map {
            $0.food < riskScaledFoodReserveTarget(for: $0)
        } ?? false) { base = .angry }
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
        if let until = queenMoodNeutralBoostUntilMinute, until > now {
            return .neutral
        }
        let hasPenalty = (queenMoodPenaltyUntilMinute ?? Int.min) > now
        if hasPenalty {
            // D-822: jester may lift angry->neutral but not neutral->happy.
            return queenGoodMood ? .neutral : .angry
        }
        // D-822: jester gives boost but not automatically fully happy on its own.
        return .neutral
    }

    mutating func applyPendingHouseStorageMoods(personID: ID) {
        guard let index = people.firstIndex(where: { $0.id == personID && !$0.isDead }),
              let pending = people[index].pendingHouseStorageMoods else { return }
        guard pending.allSatisfy({ $0.durationMinutes > 0 }) else {
            simulationError = "Invalid pending household storage mood for resident \(personID)."
            return
        }
        people[index].pendingHouseStorageMoods = nil
        for reaction in pending {
            if reaction.positive {
                registerMoodBoost(personID: personID, durationMinutes: reaction.durationMinutes)
            } else {
                registerMoodPenalty(personID: personID, durationMinutes: reaction.durationMinutes)
            }
        }
        refreshMoodTracking()
    }

    mutating func applyPendingHouseStorageMoodsAtHome() {
        guard people.contains(where: { !$0.isDead && $0.pendingHouseStorageMoods?.isEmpty == false }) else {
            return
        }
        let residents = people.filter { person in
            guard !person.isDead, person.pendingHouseStorageMoods?.isEmpty == false,
                  let home = houses.first(where: { $0.id == person.homeID })?.position,
                  person.journey == nil, person.residentBusTrip == nil else { return false }
            return person.position == nil || person.position == home
        }.map(\.id).sorted()
        for id in residents {
            applyPendingHouseStorageMoods(personID: id)
            if failure != nil { return }
        }
    }

    // D-825/D-827: chest/fridge transfer mood reaction (post-mutation state).
    // Returns the reaction for residents currently present at home, if any.
    mutating func registerHouseStorageMoodReaction(houseID: ID, kind: VisitorItemKind, quantity: Int, take: Bool) -> MoodView? {
        guard let house = houses.first(where: { $0.id == houseID }) else { return nil }
        let residents = people.filter { !$0.isDead && $0.homeID == houseID }
        guard !residents.isEmpty else { return nil }
        let reaction: MoodView
        let duration: Int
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
            duration = kind == .food ? min(Balance.minutesPerDay, max(360, (riskScaledFoodReserveTarget(for: house) - house.food) * 30)) : 360
            reaction = .angry
        } else {
            // D-825: any meaningful addition gives gratitude boost; more = longer, capped 24h.
            duration = min(max(360, quantity * 30), Balance.minutesPerDay) // TODO(design/balance)
            reaction = .happy
        }
        var someoneHome = false
        for person in residents {
            let atHome = person.journey == nil && person.residentBusTrip == nil &&
                (person.position == nil || person.position == house.position)
            if atHome {
                someoneHome = true
                if reaction == .happy {
                    registerMoodBoost(personID: person.id, durationMinutes: duration)
                } else {
                    registerMoodPenalty(personID: person.id, durationMinutes: duration)
                }
            } else if let index = people.firstIndex(where: { $0.id == person.id }) {
                var pending = people[index].pendingHouseStorageMoods ?? []
                pending.append(.init(positive: reaction == .happy, durationMinutes: duration))
                people[index].pendingHouseStorageMoods = pending
            }
        }
        if someoneHome { refreshMoodTracking() }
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
