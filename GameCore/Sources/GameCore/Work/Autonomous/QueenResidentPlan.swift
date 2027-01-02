import Foundation

extension GameEngine {
    func prepareQueenResidentPlans() {
        for index in world.houses.indices.sorted(by: { world.houses[$0].id < world.houses[$1].id }) {
            prepareQueenResidentPlan(at: index)
            updateQueenResidentHousingChoice(at: index)
        }
    }

    private func prepareQueenResidentPlan(at index: Int) {
        let house = world.houses[index]
        let inputs = world.birthInputs(for: house)
        let wantsFamily = inputs.adults.contains {
            $0.sex == .female && $0.pregnancyDueDay == nil && $0.wantsOwnHome != true
        }
        let needsRoom = inputs.freeSlots <= 0
        let needsFood = house.food < queenResidentRequiredFood(house)
        guard world.queenFocus == .moreResidents, wantsFamily, needsRoom || needsFood else {
            world.houses[index].queenResidentPlan = nil
            return
        }
        let context = World.QueenResidentPlan.Context(
            residents: world.people.filter { !$0.isDead && $0.homeID == house.id }.map(\.id).sorted(),
            level: house.level, occupiedSlots: world.occupiedHouseSlots(house.id),
            foodShort: needsFood, influence: world.riskInfluence(for: house),
            strictness: world.strictness, queenMood: world.resolvedQueenMood(),
            queenGoodMood: world.queenGoodMood)
        guard house.queenResidentPlan?.context != context else { return }
        let roll = world.rng.nextUnit()
        let interest: World.OrdinaryWorkPlan.Interest =
            roll < context.influence.village ? .village :
            (roll < context.influence.village + context.influence.household ? .household : .queen)
        let decision = interest == .queen ? queenDecisionStrictness() : nil
        world.houses[index].queenResidentPlan = .init(
            context: context, interest: interest, decision: decision)
    }

    private func activeQueenResidentPlan(_ house: World.House) -> World.QueenResidentPlan? {
        guard let index = world.houses.firstIndex(where: { $0.id == house.id }) else {
            return nil
        }
        // D-945: market and construction decisions can occur after the morning
        // draw, so reconsider the saved plan against the current household.
        prepareQueenResidentPlan(at: index)
        guard let plan = world.houses[index].queenResidentPlan, plan.interest == .queen else { return nil }
        return plan
    }

    func queenResidentNeedsRoom(_ house: World.House) -> Bool {
        guard activeQueenResidentPlan(house) != nil,
              let index = world.houses.firstIndex(where: { $0.id == house.id }) else { return false }
        updateQueenResidentHousingChoice(at: index)
        guard let plan = world.houses[index].queenResidentPlan, let decision = plan.decision,
              [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision) else {
            return false
        }
        let inputs = world.birthInputs(for: house)
        return inputs.freeSlots <= 0 && inputs.canCreateSlotByExtension &&
            (plan.housingChoice == nil || plan.housingChoice == .extend)
    }

    private func familyMoveCanCreateRoom(in house: World.House) -> Bool {
        guard world.riskEffect(for: house) > 0,
              world.people.contains(where: {
                  !$0.isDead && $0.homeID == house.id && $0.kind == .child
              }) else { return false }
        let projection = GameEngine(projecting: world)
        projection.resolveChildMoves()
        projection.resolveFamilyMoves()
        guard projection.world.failure == nil,
              let projectedHome = projection.world.houses.first(where: { $0.id == house.id }) else {
            return false
        }
        let familyTransfers = world.people.filter { child in
            guard !child.isDead, child.kind == .child, child.homeID == house.id,
                  !world.pendingChildMoves.contains(where: { $0.childID == child.id }),
                  let projected = projection.world.people.first(where: { $0.id == child.id }) else {
                return false
            }
            return projected.homeID != house.id
        }
        guard !familyTransfers.isEmpty else { return false }
        return projection.world.occupiedHouseSlots(house.id) <
            Balance.houseCapacity(level: projectedHome.level)
    }

    private func queenResidentStudySubject(_ child: World.Person) -> Skill? {
        let subjects = child.skills.isEmpty ? Skill.allCases : child.skills.map(\.skill)
        guard Balance.schoolProgressPerLevel > 0 else {
            world.simulationError = "Invalid school progress scale."
            return nil
        }
        for subject in subjects {
            if let xp = child.skillExperience?.first(where: { $0.skill == subject })?.xp {
                guard xp.isFinite, xp >= 0 else {
                    world.simulationError = "Invalid saved resident skill XP."
                    return nil
                }
            } else if let old = child.schoolProgress.first(where: { $0.skill == subject })?.progress,
                      !(0..<Balance.schoolProgressPerLevel).contains(old) {
                world.simulationError = "Invalid legacy school progress."
                return nil
            }
        }
        func progress(_ subject: Skill, level: Int) -> Double {
            if let xp = child.skillExperience?.first(where: { $0.skill == subject })?.xp {
                return xp
            }
            let old = child.schoolProgress.first(where: { $0.skill == subject })?.progress ?? 0
            return Double(old) * Double(Balance.residentXPThreshold(level: level)) /
                Double(Balance.schoolProgressPerLevel)
        }
        return subjects.sorted {
            let a = skill(child, $0), b = skill(child, $1)
            if a != b { return a > b }
            let aProgress = progress($0, level: a), bProgress = progress($1, level: b)
            return aProgress == bProgress ? $0.rawValue < $1.rawValue : aProgress > bProgress
        }.first
    }

    private func estimatedSchoolElapsedDays(_ schoolDays: Int, after delay: Int) -> Double {
        let season = Balance.daysPerSeason
        let (startDay, startOverflow) = world.day.addingReportingOverflow(delay)
        guard schoolDays > 0, delay >= 0, season > 1,
              !startOverflow, startDay > 0 else { return .infinity }
        let beforeFeast = season - WorldCalendar.dayInSeason(day: startDay)
        if schoolDays <= beforeFeast {
            let (elapsed, overflow) = delay.addingReportingOverflow(schoolDays)
            return overflow ? .infinity : Double(elapsed)
        }
        let remaining = schoolDays - beforeFeast
        let cycles = (remaining - 1) / (season - 1)
        let tail = (remaining - 1) % (season - 1) + 1
        let (cycleDays, cycleOverflow) = cycles.multipliedReportingOverflow(by: season)
        let (first, firstOverflow) = delay.addingReportingOverflow(beforeFeast)
        let (afterFeast, feastOverflow) = first.addingReportingOverflow(1)
        let (withCycles, cyclesOverflow) = afterFeast.addingReportingOverflow(cycleDays)
        let (elapsed, tailOverflow) = withCycles.addingReportingOverflow(tail)
        guard !cycleOverflow, !firstOverflow, !feastOverflow, !cyclesOverflow, !tailOverflow,
              !world.day.addingReportingOverflow(elapsed).overflow else { return .infinity }
        return Double(elapsed)
    }

    private func estimatedQueenResidentSchoolDays(
        child: World.Person, home: World.House
    ) -> Double {
        let subject = queenResidentStudySubject(child)
        guard let subject else { return .infinity }
        let level = skill(child, subject)
        guard level < Balance.adulthoodSkillLevel else { return 0 }
        let threshold = Balance.residentXPThreshold(level: level)
        let saved = child.skillExperience?.first(where: { $0.skill == subject })?.xp
        let oldProgress = child.schoolProgress.first(where: { $0.skill == subject })?.progress ?? 0
        let currentXP = saved ?? Double(oldProgress) * Double(threshold) /
            Double(Balance.schoolProgressPerLevel)
        guard currentXP.isFinite, currentXP >= 0,
              Balance.schoolProgressPerLevel > 0, Balance.studentsPerTeacher > 0 else { return .infinity }
        let required = (level..<Balance.adulthoodSkillLevel).reduce(0.0) {
            $0 + Double(Balance.residentXPThreshold(level: $1))
        } - currentXP
        let orderDelay: Int
        if let job = child.job, !job.finished, let order = job.divineSchool,
           job.studySkill != subject {
            orderDelay = max(0, order.firstSchoolDay - world.day) + 1
        } else {
            orderDelay = 0
        }

        var best = Double.infinity
        for school in world.buildings.filter({ $0.type == .school }).sorted(by: { $0.id < $1.id }) {
            guard canReachSchool(from: home.position, to: school.position,
                                 departingAt: Balance.earliestHouseholdDepartureMinute) else { continue }
            let ordered = world.people.filter {
                !$0.isDead && $0.pregnancyDueDay == nil && $0.job?.kind == .student &&
                    $0.job?.finished == false && $0.job?.buildingID == school.id &&
                    $0.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
            }.sorted {
                $0.kind == $1.kind ? $0.id < $1.id : $0.kind == .child
            }.map(\.id)
            let otherChildren = world.people.filter { pupil in
                let wakesAtBreakfast = world.minute == Balance.breakfastMinute &&
                    pupil.position == nil && pupil.journey == nil
                guard !pupil.isDead, pupil.kind == .child,
                      pupil.divineSleeping != true || wakesAtBreakfast,
                      !hasOngoingSpecialWork(pupil),
                      let pupilHome = world.houses.first(where: { $0.id == pupil.homeID }) else { return false }
                return canReachSchool(from: pupilHome.position, to: school.position,
                                      departingAt: Balance.earliestHouseholdDepartureMinute)
            }.map(\.id).sorted()
            var seen = Set<ID>()
            let queue = (ordered + otherChildren).filter { seen.insert($0).inserted }
            guard let place = queue.firstIndex(of: child.id) else {
                continue
            }
            let teachers = world.people.filter { teacher in
                let orderedHere = teacher.job?.kind == .teacher &&
                    teacher.job?.buildingID == school.id && teacher.job?.finished == false &&
                    teacher.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
                let wakesAtBreakfast = world.minute == Balance.breakfastMinute &&
                    teacher.position == nil && teacher.journey == nil
                guard !teacher.isDead, teacher.kind == .adult,
                      teacher.divineSleeping != true || wakesAtBreakfast,
                      !isFairResidentBusy(teacher.id),
                      !returningMarketSeller(teacher), !returningVisitorOrder(teacher),
                      orderedHere || (!hasOngoingSpecialWork(teacher) &&
                          !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                                          personID: teacher.id, kind: .teacher)),
                      let teacherHome = world.houses.first(where: { $0.id == teacher.homeID }) else {
                    return false
                }
                return canReachSchool(from: teacherHome.position, to: school.position,
                                      departingAt: Balance.earliestHouseholdDepartureMinute)
            }
            let classIndex = place / Balance.studentsPerTeacher
            let capacity = Balance.workerCapacity(level: school.level)
            guard classIndex < capacity else { continue }
            // Fixed orders occupy classes before ordinary teachers are assigned,
            // even if the ordered teacher cannot currently reach the school.
            let fixedIDs = world.people.filter {
                !$0.isDead && $0.pregnancyDueDay == nil && $0.job?.kind == .teacher &&
                    $0.job?.buildingID == school.id && $0.job?.finished == false &&
                    $0.job?.divineSchool.map { $0.firstSchoolDay <= world.day } == true
            }.map(\.id).sorted().prefix(capacity)
            let fixed = Array(fixedIDs)
            let candidates: [World.Person]
            let classDelay: Int
            if classIndex < fixed.count {
                let orderedTeacher = teachers.filter { $0.id == fixed[classIndex] }
                if !orderedTeacher.isEmpty {
                    candidates = orderedTeacher
                    classDelay = 0
                } else {
                    // A fixed school order normally ends after its school day.
                    // Count reachable earlier classes once, then fill the
                    // remaining places in the existing fixed-ID order.
                    // Reconsider later if an ordered journey is delayed.
                    let preceding = Set(fixed.prefix(classIndex))
                    let available = teachers.filter {
                        !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [],
                                                       personID: $0.id, kind: .teacher)
                    }
                    let occupied = available.filter { preceding.contains($0.id) }.count
                    let alternatives = available.filter { !preceding.contains($0.id) }
                    let delays = alternatives.map {
                        max(0, ($0.pregnancyDueDay ?? world.day) - world.day)
                    }.sorted()
                    let remainingIndex = classIndex - occupied
                    guard remainingIndex < delays.count else { continue }
                    candidates = alternatives
                    classDelay = max(1, delays[remainingIndex])
                }
            } else {
                candidates = teachers.filter { !fixed.contains($0.id) }
                let delays = candidates.map {
                    max(0, ($0.pregnancyDueDay ?? world.day) - world.day)
                }.sorted()
                let remainingIndex = classIndex - fixed.count
                guard remainingIndex < delays.count else { continue }
                classDelay = delays[remainingIndex]
            }
            for teacher in candidates.sorted(by: { $0.id < $1.id }) {
                let teacherLevel = skill(teacher, .teaching)
                let rate = Double(Balance.schoolProgressPerLevel + teacherLevel +
                    Balance.schoolProgressPerBuildingLevel * (school.level - Balance.starterLevel))
                let dailyXP = Balance.residentFullDayXP * rate / Double(Balance.schoolProgressPerLevel) *
                    world.moodTeacherBonusMultiplier(teacherID: teacher.id, studySkill: subject) *
                    world.moodLearningMultiplier(for: child.id)
                guard dailyXP.isFinite, dailyXP > 0 else { continue }
                let needed = ceil(max(0, required) / dailyXP)
                guard needed.isFinite, needed < Double(Int.max) else { continue }
                let daysNeeded = max(1, Int(needed))
                let startDelay = max(classDelay, orderDelay,
                                     (teacher.pregnancyDueDay ?? world.day) - world.day)
                var elapsed = startDelay
                if world.minute > Balance.workStartMinute { elapsed = max(1, elapsed) }
                best = min(best, estimatedSchoolElapsedDays(daysNeeded, after: elapsed))
            }
        }
        return best
    }

    private func queenResidentDestination(
        for person: World.Person, from home: World.House, after days: Double
    ) -> World.House? {
        var adult = person
        adult.kind = .adult
        return world.houses.sorted { $0.id < $1.id }.first { destination in
            let residents = world.people.filter { !$0.isDead && $0.homeID == destination.id }
            let rescue = residents.contains { $0.kind == .child && $0.queenTransferred == true } &&
                !residents.contains { $0.kind == .adult }
            guard destination.id != home.id,
                  freeSlots(homeID: destination.id) >= (adult.pregnancyDueDay == nil ? 1 : 2),
                  adultMayMove(adult, to: destination.id),
                  rescue || (!world.houseContainsKnownParent(destination.id) &&
                             !world.houseContainsKnownCouple(destination.id)),
                  rescue || !world.people.contains(where: {
                      !$0.isDead && $0.id != person.id &&
                          ($0.independenceMood?.plannedHouseID == destination.id ||
                           $0.queenResidentPlannedHouseID == destination.id)
                  }) else { return false }
            if residents.isEmpty {
                let vacantSince = destination.vacantSince ?? world.absoluteMinute
                let remaining = Double(vacantSince) + Double(Balance.houseVacancyMinutes) -
                    Double(world.absoluteMinute)
                guard remaining > days * Double(Balance.minutesPerDay) else { return false }
            }
            let personal = person.independenceMood?.plan.map {
                $0.isPersonalInterestLeading && $0.destinationIDs.contains(destination.id)
            } == true || person.independenceMood?.plannedHouseID == destination.id
            return residents.isEmpty || world.riskEffect(for: home) > 0 ||
                personal || rescue
        }
    }

    private func estimatedQueenResidentMovingFoodDays(
        home: World.House, person: World.Person, after days: Double
    ) -> Double {
        let target = Balance.newAdultMovingFood + Balance.newAdultMoveMinimumRemainingFood
        guard days.isFinite, days >= 0 else { return .infinity }
        if days == 0 && home.food >= target { return 0 }
        guard let index = world.houses.firstIndex(where: { $0.id == home.id }) else { return .infinity }
        let maximum = maximumHouseholdFoodProduction(index)
        let yesterday = home.foodProductionYesterday ?? maximum
        guard let income = estimatedHouseholdFoodIncome(
            yesterday: yesterday, maximum: maximum, risk: home.riskLevel ?? 0
        ) else { return .infinity }
        let currentNeed = Double(householdDailyFoodNeed(home))
        let projected = Double(home.food) + income * foodProductionDays(beforeFarmIn: days) -
            currentNeed * days
        let shortfall = max(0, Double(target) - projected)
        guard shortfall > 0 else { return days }
        let additionalNeed = person.kind == .child ? Balance.adultFoodPerDay - Balance.childFoodPerDay : 0
        let need = currentNeed + Double(additionalNeed)
        let season = Double(Balance.daysPerSeason)
        let net = income * (season - 1) / season - need
        guard net.isFinite, net > 0 else { return .infinity }
        return days + ceil(shortfall / net)
    }

    private func estimatedQueenResidentMoveDays(
        person: World.Person, home: World.House, after educationDays: Double
    ) -> Double {
        guard educationDays.isFinite else { return .infinity }
        let remaining = world.people.filter {
            !$0.isDead && $0.homeID == home.id && $0.id != person.id
        }
        guard !remaining.contains(where: { $0.kind == .child }) ||
                remaining.contains(where: { $0.kind == .adult }) else { return .infinity }
        let adults = remaining.filter { $0.kind == .adult }
        let motherDelay = adults.filter {
            $0.sex == .female && (!world.suitableFathers(for: $0, among: adults).isEmpty ||
                (world.strictness == .extremelyStrict && adults.count == 1))
        }.map { max(0, ($0.pregnancyDueDay ?? world.day) - world.day) }.min()
        guard let motherDelay else { return .infinity }
        let ready = estimatedQueenResidentMovingFoodDays(home: home, person: person, after: educationDays)
        guard ready.isFinite else { return .infinity }
        if queenResidentDestination(for: person, from: home, after: ready) != nil {
            return max(1, ready, Double(motherDelay))
        }
        let builders = world.people.filter {
            !$0.isDead && $0.kind == .adult &&
                skill($0, .buildingEfficiency) >= Balance.minimumWorkSkill
        }
        let targetID = person.independenceMood?.plannedHouseID ?? person.queenResidentPlannedHouseID
        let project = targetID.flatMap { world.constructionProject(id: $0) }
        let building = builders.map { builder -> Double in
            guard let project else { return housingCompletionEstimates(home: home, builder: builder).newHouse }
            guard project.isNew, project.building.type == .house,
                  let builderDelay = estimatedHousingBuilderDelay(builder),
                  let builderHome = world.houses.first(where: { $0.id == builder.homeID }),
                  let outward = residentTravelMinutes(from: builderHome.position, to: project.building.position,
                                                      departingAt: departureMinute),
                  outward <= Double(Balance.workStartMinute - departureMinute),
                  residentLatestDeparture(from: project.building.position, to: builderHome.position,
                                          earliest: Balance.workStartMinute,
                                          by: Balance.dinnerMinute) != nil else { return .infinity }
            let level = skill(builder, .buildingEfficiency)
            let rate = Double(Balance.builderBaseWorkUnits + max(0, level - 1))
            let required = Double(min(project.targetLevel, Balance.maximumConstructionWorkdays) *
                Balance.builderBaseWorkUnits)
            let remaining = max(0, required - Double(project.workUnits) - (project.workUnitRemainder ?? 0))
            let wait = project.needsRestartPayment
                ? max(estimatedQueenHousingSupplyDays(max(0, project.wood - world.queenWood), resource: .wood),
                      estimatedQueenHousingSupplyDays(max(0, project.iron - world.queenIron), resource: .iron),
                      estimatedQueenHousingSupplyDays(max(0, project.masonry - world.queenStone), resource: .stone))
                : 0
            return max(wait, builderDelay) + ceil(remaining / rate)
        }.min() ?? .infinity
        return max(ready + building, Double(motherDelay))
    }

    private func updateQueenResidentHousingChoice(at index: Int, allowRedraw: Bool = true) {
        guard world.houses.indices.contains(index),
              var plan = world.houses[index].queenResidentPlan else { return }
        let house = world.houses[index]
        let inputs = world.birthInputs(for: house)
        guard plan.interest == .queen, let decision = plan.decision,
              inputs.freeSlots <= 0 else {
            plan.housingChoice = nil
            world.houses[index].queenResidentPlan = plan
            return
        }
        if pendingChildMovesCreateRoom(in: house) || familyMoveCanCreateRoom(in: house) {
            saveQueenResidentHousingChoice(.familyTransfer, plan: plan, at: index, allowRedraw: allowRedraw)
            return
        }
        var options: [(choice: World.QueenResidentPlan.HousingChoice, days: Double, order: Int, id: ID)] = []
        if inputs.canCreateSlotByExtension,
           [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision) {
            let builders = world.people.filter {
                !$0.isDead && $0.kind == .adult &&
                    skill($0, .buildingEfficiency) >= Balance.minimumWorkSkill
            }
            let days = builders.map { housingCompletionEstimates(home: house, builder: $0).upgrade }
                .min() ?? .infinity
            if days.isFinite { options.append((.extend, days, 2, house.id)) }
        }
        if inputs.freeSlots <= 0 {
            for person in world.people.filter({ !$0.isDead && $0.homeID == house.id }).sorted(by: { $0.id < $1.id }) {
                // A pregnancy reserves an additional slot; other moves free
                // only the mover's own slot.
                let releasedSlots = person.pregnancyDueDay == nil ? 1 : 2
                guard inputs.freeSlots + releasedSlots > 0 else { continue }
                if person.kind == .child,
                   [.strict, .veryStrict, .extremelyStrict].contains(decision),
                   let subject = queenResidentStudySubject(person) {
                    let schoolDays = estimatedQueenResidentSchoolDays(child: person, home: house)
                    let days = estimatedQueenResidentMoveDays(person: person, home: house, after: schoolDays)
                    if days.isFinite { options.append((.educate(person.id, subject), days, 1, person.id)) }
                } else if [.medium, .moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision),
                          person.kind == .adult, person.wantsOwnHome == true,
                          person.queenIndependenceMoodPending == true {
                    let days = estimatedQueenResidentMoveDays(person: person, home: house, after: 0)
                    if days.isFinite { options.append((.moveAdult(person.id), days, 0, person.id)) }
                }
            }
        }
        let choice = options.sorted {
            if $0.days != $1.days { return $0.days < $1.days }
            if $0.order != $1.order { return $0.order < $1.order }
            return $0.id < $1.id
        }.first?.choice ?? (inputs.canCreateSlotByExtension ? .extend : nil)
        saveQueenResidentHousingChoice(choice, plan: plan, at: index, allowRedraw: allowRedraw)
    }

    private func saveQueenResidentHousingChoice(
        _ choice: World.QueenResidentPlan.HousingChoice?, plan: World.QueenResidentPlan,
        at index: Int, allowRedraw: Bool
    ) {
        let continuesEducation: Bool
        if case let .educate(childID, _)? = plan.housingChoice,
           case let .moveAdult(adultID)? = choice, childID == adultID {
            continuesEducation = true
        } else {
            continuesEducation = false
        }
        if allowRedraw, plan.housingChoice != nil, plan.housingChoice != choice, !continuesEducation {
            let context = plan.context
            let roll = world.rng.nextUnit()
            let interest: World.OrdinaryWorkPlan.Interest =
                roll < context.influence.village ? .village :
                (roll < context.influence.village + context.influence.household ? .household : .queen)
            let decision = interest == .queen ? queenDecisionStrictness() : nil
            world.houses[index].queenResidentPlan = .init(context: context, interest: interest, decision: decision)
            if interest == .queen { updateQueenResidentHousingChoice(at: index, allowRedraw: false) }
            return
        }
        var saved = plan
        saved.housingChoice = choice
        world.houses[index].queenResidentPlan = saved
    }

    private func pendingChildMovesCreateRoom(in house: World.House) -> Bool {
        guard !world.pendingChildMoves.isEmpty else { return false }
        var occupied = Dictionary(uniqueKeysWithValues: world.houses.map {
            ($0.id, world.occupiedHouseSlots($0.id))
        })
        var children = Dictionary(uniqueKeysWithValues: world.houses.map { home in
            (home.id, world.people.filter {
                !$0.isDead && $0.kind == .child && $0.homeID == home.id
            }.count)
        })
        var movers = Dictionary(uniqueKeysWithValues: world.people.compactMap { person -> (ID, World.Person)? in
            guard !person.isDead, person.kind == .child else { return nil }
            return (person.id, person)
        })
        for move in world.pendingChildMoves.sorted(by: { $0.childID < $1.childID }) {
            guard var child = movers[move.childID],
                  let destination = world.houses.first(where: { $0.id == move.destinationID }),
                  let slots = occupied[destination.id], let count = children[destination.id],
                  slots < Balance.houseCapacity(level: destination.level),
                  count < Balance.strictChildLimit else { continue }
            if let source = child.homeID {
                occupied[source, default: 0] -= 1
                children[source, default: 0] -= 1
            }
            occupied[destination.id, default: 0] += 1
            children[destination.id, default: 0] += 1
            child.homeID = destination.id
            movers[move.childID] = child
        }
        return (occupied[house.id] ?? world.occupiedHouseSlots(house.id)) <
            Balance.houseCapacity(level: house.level)
    }

    func queenResidentFoodTarget(_ house: World.House) -> Int {
        guard let plan = activeQueenResidentPlan(house), let decision = plan.decision,
              [.moreStrict, .strict, .veryStrict, .extremelyStrict].contains(decision) else {
            return 0
        }
        return queenResidentRequiredFood(house)
    }

    func queenResidentNeedsNewHouse() -> Bool {
        world.houses.contains { house in
            guard let plan = house.queenResidentPlan, plan.interest == .queen,
                  case let .moveAdult(personID)? = plan.housingChoice,
                  let person = world.people.first(where: {
                      !$0.isDead && $0.id == personID && $0.homeID == house.id &&
                          $0.kind == .adult && $0.wantsOwnHome == true
                  }) else { return false }
            return queenResidentDestination(for: person, from: house, after: 1) == nil
        }
    }

    private func queenResidentRequiredFood(_ house: World.House) -> Int {
        householdDailyFoodNeed(house) + Balance.childFoodPerDay
    }

    func queenResidentPriorityBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        if let builder = priorityHouseUpgradeBuilder(excluding: reserved, prohibitions: prohibitions,
                                                     needsUpgrade: queenResidentNeedsRoom) {
            return builder
        }
        return queenResidentNewHouseBuilder(excluding: reserved, prohibitions: prohibitions)
    }

    private func queenResidentNewHouseBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        for house in world.houses.sorted(by: { $0.id < $1.id }) {
            guard activeQueenResidentPlan(house) != nil,
                  let h = world.houses.firstIndex(where: { $0.id == house.id }) else { continue }
            updateQueenResidentHousingChoice(at: h)
            guard case let .moveAdult(personID)? = world.houses[h].queenResidentPlan?.housingChoice,
                  let personIndex = world.people.firstIndex(where: {
                      $0.id == personID && !$0.isDead && $0.kind == .adult && $0.homeID == house.id
                  }) else { continue }
            let person = world.people[personIndex]
            guard house.food - Balance.newAdultMoveMinimumRemainingFood >= Balance.newAdultMovingFood else {
                continue
            }
            if queenResidentDestination(for: person, from: house, after: 1) != nil { continue }
            let savedID = person.independenceMood?.plannedHouseID ?? person.queenResidentPlannedHouseID
            if let savedID, world.houses.contains(where: { $0.id == savedID }) {
                if person.independenceMood?.plannedHouseID == savedID { continue }
                world.people[personIndex].queenResidentPlannedHouseID = nil
            }
            let existing = savedID.flatMap { world.constructionProject(id: $0) }
            if savedID != nil && existing == nil {
                world.people[personIndex].queenResidentPlannedHouseID = nil
            }
            guard let position = existing?.building.position ?? world.newBuildingPosition() else { continue }
            if let existing, world.people.contains(where: {
                !$0.isDead && $0.job?.kind == .builder && $0.job?.finished == false &&
                    $0.job?.buildingID == existing.building.id && $0.job?.divineConstruction != nil
            }) { continue }
            let builders = world.people.sorted { $0.id < $1.id }.compactMap { builder -> (id: ID, level: Int)? in
                guard !reserved.contains(builder.id), !builder.isDead, builder.kind == .adult,
                      builder.pregnancyDueDay == nil, builder.divineSleeping != true,
                      !hasOngoingSpecialWork(builder), !returningMarketSeller(builder),
                      !returningVisitorOrder(builder),
                      !isFoodWageProfessionProhibited(prohibitions, personID: builder.id, kind: .builder),
                      let builderHome = world.houses.first(where: { $0.id == builder.homeID }) else { return nil }
                let level = skill(builder, .buildingEfficiency)
                guard level >= Balance.minimumWorkSkill else { return nil }
                let costs = existing.map { ($0.wood, $0.iron, $0.masonry) } ??
                    projectMaterials(level: Balance.starterLevel, skill: level)
                if existing == nil || existing?.needsRestartPayment == true {
                    guard world.queenWood >= costs.0, world.queenIron >= costs.1,
                          world.queenStone >= costs.2 else { return nil }
                }
                guard let outward = residentTravelMinutes(from: builderHome.position, to: position,
                                                         departingAt: departureMinute),
                      outward <= Double(Balance.workStartMinute - departureMinute),
                      residentLatestDeparture(from: position, to: builderHome.position,
                                              earliest: Balance.workStartMinute,
                                              by: Balance.dinnerMinute) != nil else { return nil }
                return (builder.id, level)
            }
            guard let builderID = skillWeightedPerson(builders),
                  let builder = world.people.first(where: { $0.id == builderID }) else { continue }
            if var project = existing {
                if project.needsRestartPayment {
                    guard payProject(project) else { continue }
                    project.needsRestartPayment = false
                    project.idleDays = 0
                    guard world.updateConstructionProject(project) else {
                        world.simulationError = "New house project disappeared during restart."
                        return nil
                    }
                    emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) +
                         [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
                }
                return (builderID, project.building.id)
            }
            let costs = projectMaterials(level: Balance.starterLevel, skill: skill(builder, .buildingEfficiency))
            guard let name = generateBuildingName(.house) else { continue }
            let building = World.Building(id: world.nextID, name: name, type: .house, position: position)
            let project = World.ConstructionProject(building: building, isNew: true,
                targetLevel: Balance.starterLevel, payerHouseID: nil,
                wood: costs.0, iron: costs.1, masonry: costs.2)
            guard startConstructionProject(project) else { continue }
            world.nextID += 1
            world.people[personIndex].queenResidentPlannedHouseID = building.id
            emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
                 [EventFact(key: "targetLevel", text: nil, number: project.targetLevel, entityID: nil)])
            return (builderID, building.id)
        }
        return nil
    }

    func childWishPriorityBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition]
    ) -> (personID: ID, projectID: ID)? {
        priorityHouseUpgradeBuilder(excluding: reserved, prohibitions: prohibitions,
                                    needsUpgrade: childWishNeedsUpgrade)
    }

    private func priorityHouseUpgradeBuilder(
        excluding reserved: Set<ID>, prohibitions: [FoodWageProfessionProhibition],
        needsUpgrade: (World.House) -> Bool
    ) -> (personID: ID, projectID: ID)? {
        for house in world.houses.sorted(by: { $0.id < $1.id }) where needsUpgrade(house) {
            let existing = world.constructionProject(id: house.id)
            if let existing, existing.isNew { continue }
            if world.people.contains(where: {
                !$0.isDead && $0.job?.kind == .builder && $0.job?.finished == false &&
                    $0.job?.buildingID == house.id && $0.job?.divineConstruction != nil
            }) { continue }
            let target = existing?.targetLevel ?? house.level + 1
            let builders = world.people.sorted { $0.id < $1.id }.compactMap { person -> (id: ID, level: Int)? in
                guard !reserved.contains(person.id), !person.isDead, person.kind == .adult,
                      person.pregnancyDueDay == nil, person.divineSleeping != true,
                      !hasOngoingSpecialWork(person), !returningMarketSeller(person),
                      !returningVisitorOrder(person),
                      !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder),
                      let home = world.houses.first(where: { $0.id == person.homeID }) else { return nil }
                let level = skill(person, .buildingEfficiency)
                guard level >= Balance.minimumWorkSkill else { return nil }
                let costs = existing.map { ($0.wood, $0.iron, $0.masonry) } ??
                    houseUpgradeMaterials(level: target, skill: level)
                if existing == nil || existing?.needsRestartPayment == true {
                    guard house.budget >= target * Balance.constructionCoinsPerLevel,
                          house.wood >= costs.0, house.iron >= costs.1, house.bricks >= costs.2 else { return nil }
                }
                guard let outward = residentTravelMinutes(from: home.position, to: house.position,
                                                         departingAt: departureMinute),
                      outward <= Double(Balance.workStartMinute - departureMinute),
                      residentLatestDeparture(from: house.position, to: home.position,
                                              earliest: Balance.workStartMinute,
                                              by: Balance.dinnerMinute) != nil else { return nil }
                return (person.id, level)
            }
            guard let builderID = skillWeightedPerson(builders),
                  let builder = world.people.first(where: { $0.id == builderID }) else { continue }
            if var project = existing {
                if project.needsRestartPayment {
                    guard payProject(project) else { continue }
                    project.needsRestartPayment = false
                    project.idleDays = 0
                    guard world.updateConstructionProject(project) else {
                        world.simulationError = "House project disappeared during restart."
                        return nil
                    }
                    emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building) +
                         [EventFact(key: "targetLevel", text: nil, number: target, entityID: nil)])
                }
                return (builderID, house.id)
            }
            let costs = houseUpgradeMaterials(level: target, skill: skill(builder, .buildingEfficiency))
            let building = World.Building(id: house.id, name: house.name, type: .house,
                                          position: house.position, level: house.level)
            let project = World.ConstructionProject(building: building, isNew: false,
                targetLevel: target, payerHouseID: house.id, wood: costs.0, iron: costs.1, masonry: costs.2)
            guard startConstructionProject(project) else { continue }
            emit(.buildingWorkStarted, severity: .low, details: buildingFacts(building) +
                 [EventFact(key: "targetLevel", text: nil, number: target, entityID: nil)])
            return (builderID, house.id)
        }
        return nil
    }
}
