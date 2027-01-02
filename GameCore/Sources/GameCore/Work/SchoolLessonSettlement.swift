extension GameEngine {
    /// Keep a school resident's generic resource cargo independently typed
    /// before a replacement job can reuse carriedAmount for its own output.
    func retainSchoolResidentResources(_ i: Int) -> Bool {
        let person = world.people[i]
        guard person.carriedAmount >= 0,
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
        else { return false }
        if person.carriedAmount == 0 { return person.carriedResource == nil }
        guard let kind = person.carriedResource, kind != .luxury else { return false }
        var saved = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        var resources = saved.carriedResources ?? []
        guard saved.carriedFood >= 0,
              resources.allSatisfy({ $0.amount > 0 && [.wood, .iron, .stone].contains($0.resource) }),
              Set(resources.map(\.resource)).count == resources.count else { return false }
        if kind == .food {
            let previousFood = saved.carriedFood
            let (amount, overflow) = saved.carriedFood.addingReportingOverflow(person.carriedAmount)
            guard !overflow else { return false }
            var foods = (saved.carriedFoodInventory ?? .distributed(previousFood))
                .reconciled(to: previousFood)
            guard let carried = carriedFoodInventory(for: i),
                  foods?.add(carried) == true,
                  let reconciledFoods = foods?.reconciled(to: amount) else { return false }
            saved.carriedFood = amount
            saved.carriedFoodInventory = reconciledFoods
        } else if let index = resources.firstIndex(where: { $0.resource == kind }) {
            let (amount, overflow) = resources[index].amount.addingReportingOverflow(person.carriedAmount)
            guard !overflow else { return false }
            resources[index].amount = amount
        } else {
            resources.append(.init(resource: kind, amount: person.carriedAmount))
        }
        saved.carriedResources = resources
        world.people[i].residentFarmSettlement = saved
        world.people[i].carriedAmount = 0
        world.people[i].carriedResource = nil
        world.people[i].carriedFoodInventory = nil
        return true
    }

    /// D-609: school-bound journeys continue outside the ordinary work loop.
    /// During school hours an assigned counterpart who is still travelling is
    /// retained; without one, D-603 uses the ordinary staged fallback.
    func advanceDivineSchoolOrders() {
        let indices = sortedDivineWorkResidentIndices(world)
        for i in indices {
            guard !world.people[i].isDead, world.people[i].pregnancyDueDay == nil,
                  let job = world.people[i].job,
                  let order = job.divineSchool, !job.finished else { continue }
            if world.people[i].workErrand != nil { continue }
            guard let school = world.buildings.first(where: {
                $0.id == job.buildingID && $0.type == .school
            }) else {
                world.simulationError = "School missing for divine resident order \(world.people[i].id)."
                return
            }
            if var journey = world.people[i].journey {
                guard journey.purpose == .workplace, !delayedBySlip(world.people[i]) else { continue }
                advanceDivineWorkJourney(i, journey: &journey)
                world.people[i].journey = journey.next >= journey.points.count ? nil : journey
            }
            guard world.day >= order.firstSchoolDay,
                  world.minute >= Balance.workStartMinute,
                  world.minute < Balance.schoolEndMinute,
                  world.people[i].journey == nil,
                  world.people[i].position == school.position else { continue }
            func available(_ person: World.Person) -> Bool {
                guard !person.isDead, person.pregnancyDueDay == nil,
                      let other = person.job, !other.finished,
                      other.buildingID == school.id else { return false }
                if other.kind == .teacher, person.workErrandState?.workplaceID == school.id { return true }
                return (person.journey == nil && person.position == school.position) ||
                    (person.journey?.purpose == .workplace && person.journey?.points.last == school.position)
            }
            let hasCounterpart: Bool
            if job.kind == .teacher {
                hasCounterpart = world.people.contains {
                    job.pupils.contains($0.id) && $0.job?.kind == .student && available($0)
                }
            } else {
                hasCounterpart = world.people.contains {
                    $0.job?.kind == .teacher &&
                    $0.job?.pupils.contains(world.people[i].id) == true && available($0)
                }
            }
            if !hasCounterpart {
                let staged = stagedArrivalSettlementEngine()
                let id = world.people[i].id
                // A counterpart can disappear after actual teaching. Preserve
                // those recorded segments before replacing either school job.
                guard staged.stageSchoolInterruption(residentID: id),
                      staged.world.failure == nil else {
                    world.simulationError = "Cannot preserve school participation for resident \(id)."
                    return
                }
                if job.kind == .teacher && staged.world.people[i].workedToday {
                    guard staged.world.people[i].residentFarmSettlement?.skillWork.contains(where: {
                        $0.skill == .teaching && $0.qualifiesForRoll
                    }) == true else {
                        world.simulationError = "Cannot preserve teaching work for resident \(id)."
                        return
                    }
                    staged.world.people[i].workedToday = false
                }
                switch staged.stagedNormalTaskFromCurrentPosition(residentID: id) {
                case .success:
                    commitArrivalSettlementState(from: staged)
                case .failure(let gap):
                    world.simulationError = "Cannot replan divine school resident \(id): \(gap)"
                    return
                }
            }
        }

    }

    /// Once the teaching window has settled, the ordered school day is over.
    func finishDivineSchoolOrders() {
        guard world.minute == Balance.schoolEndMinute else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[i].isDead, let job = world.people[i].job,
                  let order = job.divineSchool, !job.finished,
                  world.day >= order.firstSchoolDay else { continue }
            if world.people[i].journey != nil {
                // D-609: a school-bound resident who misses this window keeps
                // travelling and waits for the next school day.
                let (nextDay, overflow) = world.day.addingReportingOverflow(1)
                guard !overflow else {
                    world.simulationError = "Cannot schedule the next divine school day."
                    return
                }
                world.people[i].job?.divineSchool?.firstSchoolDay = nextDay
                continue
            }
            guard let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
                  let position = world.people[i].position,
                  let path = route(position, home.position) else {
                world.simulationError = "Cannot route divine school resident \(world.people[i].id) home."
                return
            }
            if job.kind == .student, world.people[i].kind == .child,
               world.people[i].schoolAttendedToday == true,
               world.buildings.contains(where: {
                   $0.id == job.buildingID && $0.type == .school && $0.position == position
               }) {
                // D-481: use the ordinary playground and departure handling.
                world.people[i].job?.divineSchool = nil
                continue
            }
            world.people[i].job?.finished = true
            world.people[i].visitorReturningHome = true
            if path.points.count == 1 {
                arriveHome(i, allowErrand: false)
            } else {
                world.people[i].journey = World.Journey(purpose: .home, points: path.points)
            }
        }
    }

    /// Record the preceding minute only when an assigned teacher and pupil
    /// were both physically present. D-259/D-276 use that teacher's actual
    /// level and the school's level. The saved records survive job changes;
    /// settlement remains separate and takes place at 14:15 (D-397).
    func recordSchoolLessonMinute() {
        guard world.minute > Balance.workStartMinute,
              world.minute <= Balance.schoolEndMinute else { return }
        func arrivalOffset(_ person: World.Person, at school: World.Building) -> Double? {
            if person.journey != nil && schoolArrivalDisplaced(person, school: school) { return nil }
            if person.journey == nil {
                return person.position == school.position ? 0 : nil
            }
            guard let journey = person.journey, journey.purpose == .workplace,
                  journey.points.last == school.position, !delayedBySlip(person),
                  journey.next > 0, journey.next <= journey.points.count else { return nil }
            var travel = 0.0
            if journey.next < journey.points.count {
                for step in journey.next..<journey.points.count {
                    travel += step == journey.next && journey.remainingOnEdge > 0
                        ? journey.remainingOnEdge : world.journeyStepMinutes(journey, at: step - 1)
                }
            }
            return travel.isFinite && travel >= 0 && travel < 1 ? travel : nil
        }
        let teachers = world.people.indices.filter { index in
            let person = world.people[index]
            guard !person.isDead, person.pregnancyDueDay == nil,
                  let job = person.job, job.kind == .teacher,
                  !job.finished,
                  let school = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .school })
            else { return false }
            return arrivalOffset(person, at: school) != nil
        }.sorted { world.people[$0].id < world.people[$1].id }

        var recordedPupils = Set<ID>()
        for teacherIndex in teachers {
            guard let job = world.people[teacherIndex].job,
                  let school = world.buildings.first(where: { $0.id == job.buildingID && $0.type == .school })
            else { continue }
            let teacherID = world.people[teacherIndex].id
            let teacherSkill = skill(world.people[teacherIndex], .teaching)
            guard let teacherArrival = arrivalOffset(world.people[teacherIndex], at: school) else { continue }
            var taughtMinutes = 0.0
            for pupilID in job.pupils.sorted().prefix(Balance.studentsPerTeacher) {
                guard pupilID != teacherID, !recordedPupils.contains(pupilID),
                      let pupilIndex = world.people.firstIndex(where: { $0.id == pupilID }),
                      !world.people[pupilIndex].isDead,
                      world.people[pupilIndex].pregnancyDueDay == nil,
                      let pupilJob = world.people[pupilIndex].job,
                      pupilJob.kind == .student, !pupilJob.finished,
                      pupilJob.buildingID == school.id,
                      let study = pupilJob.studySkill,
                      let pupilArrival = arrivalOffset(world.people[pupilIndex], at: school) else { continue }
                world.refreshWorkConditionMood(personIndex: teacherIndex, relevantSkillLevel: teacherSkill,
                                               buildingLevel: school.level)
                let minutes = 1 - max(teacherArrival, pupilArrival)
                let moodMinutes = minutes * world.moodTeacherBonusMultiplier(
                    teacherID: teacherID, studySkill: study)
                let pupilMoodMinutes = moodMinutes * world.moodLearningMultiplier(for: pupilID)
                guard moodMinutes.isFinite, moodMinutes >= 0,
                      pupilMoodMinutes.isFinite, pupilMoodMinutes >= 0 else {
                    world.simulationError = "Invalid teacher mood credit for resident \(teacherID)."
                    return
                }
                taughtMinutes = max(taughtMinutes, minutes)
                let divine = job.divineSchool != nil || pupilJob.divineSchool != nil
                recordedPupils.insert(pupilID)
                if divine {
                    registerSchoolAttendanceDay(pupilIndex)
                    if world.failure != nil { return }
                }
                for index in [teacherIndex, pupilIndex] {
                    var entries = (world.people[index].schoolLessonAttendance ?? [])
                        .filter { $0.day == world.day }
                    if let existing = entries.firstIndex(where: {
                        $0.schoolID == school.id && $0.teacherID == teacherID &&
                        $0.pupilID == pupilID && $0.studySkill == study &&
                        $0.teacherSkill == teacherSkill && $0.schoolLevel == school.level &&
                        $0.teacherMoodMinutes != nil && $0.pupilMoodMinutes != nil &&
                        ($0.divineLesson == true) == divine
                    }), let previousMoodMinutes = entries[existing].teacherMoodMinutes,
                       let previousPupilMoodMinutes = entries[existing].pupilMoodMinutes {
                        guard entries[existing].minutes.isFinite, entries[existing].minutes > 0,
                              previousMoodMinutes.isFinite, previousMoodMinutes >= 0,
                              previousPupilMoodMinutes.isFinite, previousPupilMoodMinutes >= 0 else {
                            world.simulationError = "Invalid saved school lesson credit for resident \(pupilID)."
                            return
                        }
                        entries[existing].minutes += minutes
                        entries[existing].teacherMoodMinutes = previousMoodMinutes + moodMinutes
                        entries[existing].pupilMoodMinutes = previousPupilMoodMinutes + pupilMoodMinutes
                        guard entries[existing].minutes.isFinite,
                              entries[existing].teacherMoodMinutes?.isFinite == true,
                              entries[existing].pupilMoodMinutes?.isFinite == true else {
                            world.simulationError = "School lesson credit overflow for resident \(pupilID)."
                            return
                        }
                        entries[existing].lastLessonMinute = world.minute
                    } else {
                        entries.append(.init(day: world.day, schoolID: school.id,
                                             teacherID: teacherID, pupilID: pupilID,
                                             studySkill: study, teacherSkill: teacherSkill,
                                             schoolLevel: school.level, minutes: minutes,
                                             lastLessonMinute: world.minute, divineLesson: divine,
                                             teacherMoodMinutes: moodMinutes, pupilMoodMinutes: pupilMoodMinutes))
                    }
                    world.people[index].schoolLessonAttendance = entries
                    world.people[index].schoolPencilTarget = .init(
                        day: world.day, skill: index == teacherIndex ? .teaching : study,
                        lastLessonMinute: world.minute
                    )
                }
                if divine {
                    recordEarnedFoodWageClaim(personID: teacherID, deferredUntilNextDay: false)
                    if world.failure != nil { return }
                    // This is actual teaching, not just an assignment or
                    // waiting for an assigned pupil (D-270/D-613).
                    if !world.people[teacherIndex].skills.contains(where: { $0.skill == .teaching }) {
                        world.people[teacherIndex].skills.append(.init(skill: .teaching, level: 0))
                    }
                    if world.people[teacherIndex].residentFarmSettlement == nil {
                        world.people[teacherIndex].residentFarmSettlement =
                            .init(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
                    }
                    world.people[teacherIndex].workedToday = true
                    recordFarmSettlementWork(teacherIndex, job: job, qualifies: true)
                }
            }
            if taughtMinutes > 0 {
                let fullDay = Double(Balance.schoolEndMinute - Balance.workStartMinute)
                awardResidentXP(teacherIndex, skill: .teaching,
                    amount: Balance.residentWorkdayXP * taughtMinutes / fullDay, actualWork: true)
                if world.failure != nil { return }
            }
        }
    }

    /// D-632: settle recorded actual learning, including interrupted lessons,
    /// before the pencil roll. Records retain teacher level and school level.
    func settleDivineSchoolLearning() {
        guard world.minute == Balance.schoolEndMinute else { return }
        for index in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[index]
            guard !person.isDead else { continue }
            let entries = (person.schoolLessonAttendance ?? []).filter {
                $0.day == world.day && $0.pupilID == person.id && $0.minutes > 0
            }
            guard !entries.isEmpty else { continue }
            var totals: [(skill: Skill, legacy: Double, recorded: Double)] = []
            for entry in entries {
                guard entry.minutes.isFinite, entry.minutes > 0,
                      entry.teacherSkill >= 0, entry.teacherSkill <= Balance.maximumWorkSkill,
                      entry.schoolLevel >= Balance.starterLevel,
                      entry.pupilMoodMinutes == nil || entry.teacherMoodMinutes != nil else {
                    world.simulationError = "Invalid saved divine school participation."
                    return
                }
                let duration = Double(Balance.schoolEndMinute - Balance.workStartMinute)
                let bonus = Double(Balance.schoolProgressPerBuildingLevel) *
                    (Double(entry.schoolLevel) - Double(Balance.starterLevel))
                let rate = Double(Balance.schoolProgressPerLevel) + Double(entry.teacherSkill) + bonus
                let moodMinutes = entry.teacherMoodMinutes ?? entry.minutes *
                    world.moodTeacherBonusMultiplier(teacherID: entry.teacherID, studySkill: entry.studySkill)
                guard moodMinutes.isFinite, moodMinutes >= 0 else {
                    world.simulationError = "Invalid saved teacher mood credit."
                    return
                }
                let weightedMinutes = entry.pupilMoodMinutes ?? moodMinutes
                guard weightedMinutes.isFinite, weightedMinutes >= 0 else {
                    world.simulationError = "Invalid saved pupil mood credit."
                    return
                }
                var amount = Balance.residentFullDayXP * rate /
                    Double(Balance.schoolProgressPerLevel) * weightedMinutes / duration
                if let teacher = world.people.first(where: { $0.id == entry.teacherID }) {
                    amount *= world.fairWorkMultiplier(for: teacher, recordedWork: true) // D-894
                }
                guard amount.isFinite, amount >= 0 else {
                    world.simulationError = "Invalid saved divine school participation."
                    return
                }
                if let target = totals.firstIndex(where: { $0.skill == entry.studySkill }) {
                    if entry.pupilMoodMinutes == nil {
                        totals[target].legacy += amount
                    } else {
                        totals[target].recorded += amount
                    }
                } else {
                    totals.append((skill: entry.studySkill,
                                   legacy: entry.pupilMoodMinutes == nil ? amount : 0,
                                   recorded: entry.pupilMoodMinutes == nil ? 0 : amount))
                }
            }
            for total in totals {
                guard total.legacy.isFinite, total.legacy >= 0,
                      total.recorded.isFinite, total.recorded >= 0 else {
                    world.simulationError = "Divine school progress overflow."
                    return
                }
                awardResidentXP(index, skill: total.skill, amount: total.legacy, schoolLearning: true)
                if world.failure != nil { return }
                awardResidentXP(index, skill: total.skill, amount: total.recorded,
                                schoolLearning: true, moodAlreadyApplied: true)
                if world.failure != nil { return }
            }
        }
    }

    /// D-397/D-608/D-614: after ordinary learning, roll at most once in
    /// resident-ID order, even when the lesson or job ended earlier today.
    func settleSchoolPencils() {
        guard world.minute == Balance.schoolEndMinute else { return }
        for index in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            guard !world.people[index].isDead,
                  let target = world.people[index].schoolPencilTarget,
                  target.day == world.day else { continue }
            pencilRoll(index, skill: target.skill)
            world.people[index].schoolPencilTarget = nil
        }
    }

    /// D-259/D-606: full-day progress, proportionally reduced to complete
    /// progress units for the actual minutes taught within the school window.
    /// The caller is responsible for measuring and persisting that time.
    func schoolProgressUnits(teacherSkill: Int, schoolLevel: Int, lessonMinutes: Double) -> Int? {
        let dayMinutes = Balance.schoolEndMinute - Balance.workStartMinute
        guard (0...Balance.maximumWorkSkill).contains(teacherSkill),
              schoolLevel >= Balance.starterLevel,
              lessonMinutes.isFinite, lessonMinutes >= 0,
              lessonMinutes <= Double(dayMinutes) else { return nil }
        let (buildingBonus, bonusOverflow) = Balance.schoolProgressPerBuildingLevel
            .multipliedReportingOverflow(by: schoolLevel - Balance.starterLevel)
        let (base, baseOverflow) = Balance.schoolProgressPerLevel.addingReportingOverflow(teacherSkill)
        let (rate, rateOverflow) = base.addingReportingOverflow(buildingBonus)
        guard !bonusOverflow, !baseOverflow, !rateOverflow else { return nil }
        let progress = (Double(rate) * lessonMinutes / Double(dayMinutes)).rounded(.down)
        guard progress.isFinite, progress >= 0, progress < Double(Int.max) else { return nil }
        return Int(progress)
    }

    /// Apply already-determined D-259 progress units to one skill. This does
    /// not determine lesson eligibility, partial-day rounding, attendance or
    /// pencil rolls. Those remain the responsibility of the caller.
    func creditSchoolProgress(personIndex index: Int, skill study: Skill, units: Int) {
        if units > 0 {
            var learned = world.people[index].schoolStudiedSkills ?? []
            if !learned.contains(study) {
                learned.append(study)
                learned.sort { $0.rawValue < $1.rawValue }
                world.people[index].schoolStudiedSkills = learned
            }
        }
        if !world.people[index].skills.contains(where: { $0.skill == study }) {
            world.people[index].skills.append(SkillLevel(skill: study, level: 0))
        }
        let skillIndex = world.people[index].skills.firstIndex { $0.skill == study }!
        if !world.people[index].schoolProgress.contains(where: { $0.skill == study }) {
            world.people[index].schoolProgress.append(World.SkillProgress(skill: study, progress: 0))
        }
        let progressIndex = world.people[index].schoolProgress.firstIndex { $0.skill == study }!
        world.people[index].schoolProgress[progressIndex].progress += units
        while world.people[index].schoolProgress[progressIndex].progress >= Balance.schoolProgressPerLevel &&
                world.people[index].skills[skillIndex].level < Balance.maximumWorkSkill {
            world.people[index].schoolProgress[progressIndex].progress -= Balance.schoolProgressPerLevel
            world.people[index].skills[skillIndex].level += 1
            emit(.skillLevelUp, severity: .normal, person: world.people[index],
                 count: world.people[index].skills[skillIndex].level, skill: study)
        }
        if world.people[index].skills[skillIndex].level >= Balance.maximumWorkSkill {
            world.people[index].schoolProgress[progressIndex].progress = 0
        }
        let newLevel = world.people[index].skills[skillIndex].level
        if world.people[index].kind == .child && newLevel >= Balance.adulthoodSkillLevel {
            world.people[index].kind = .adult
            world.people[index].wantsOwnHome = true // D-416; moves resolve at midnight (D-397).
            world.people[index].queenIndependenceMoodPending = true
            world.beginIndependenceMood(personID: world.people[index].id)
            emit(.adulthood, severity: .normal, person: world.people[index])
        }
    }

    /// A pupil's first actual divine lesson counts once for this calendar day.
    /// `schoolAttendedToday` and the D-420 counter both persist in saves.
    func registerSchoolAttendanceDay(_ index: Int) {
        guard world.people[index].schoolAttendedToday != true else { return }
        let previous = world.people[index].schoolDaysAttended ??
            world.people[index].skills.reduce(0) { $0 + $1.level }
        let (days, overflow) = previous.addingReportingOverflow(1)
        guard !overflow, days >= 0 else {
            world.simulationError = "School attendance day counter overflow."
            return
        }
        world.people[index].schoolDaysAttended = days
        world.people[index].schoolAttendedToday = true
    }

    /// Preserve actual school work on a disposable engine before an order
    /// replaces either an ordinary or a divine school assignment.
    func stageSchoolInterruption(residentID: ID) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job,
              job.kind == .teacher || job.kind == .student else { return false }
        // A legacy save loaded during school hours has no reliable history of
        // arrivals or lessons before loading. Later records cover only time
        // since loading; their presence must not make the earlier gap safe.
        if (world.schoolLessonTrackingStartedDay ?? Int.max) > world.day {
            return false
        }
        let involved = (world.people[i].schoolLessonAttendance ?? []).filter {
            $0.day == world.day && $0.minutes > 0 &&
                (job.kind == .teacher ? $0.teacherID == residentID : $0.pupilID == residentID)
        }.enumerated().sorted {
            let left = $0.element.lastLessonMinute ?? Balance.workStartMinute
            let right = $1.element.lastLessonMinute ?? Balance.workStartMinute
            return left == right ? $0.offset < $1.offset : left < right
        }.map(\.element)
        // The pupil's saved segments must be settled even when the ordinary
        // teacher or pupil has a different job by the end of the school day.
        for entry in involved {
            guard let pupil = world.people.firstIndex(where: { $0.id == entry.pupilID }),
                  let teacher = world.people.firstIndex(where: { $0.id == entry.teacherID }) else {
                return false
            }
            for index in [pupil, teacher] {
                if var records = world.people[index].schoolLessonAttendance {
                    for j in records.indices where records[j].day == world.day &&
                        records[j].teacherID == entry.teacherID &&
                        records[j].pupilID == entry.pupilID {
                        records[j].divineLesson = true
                    }
                    world.people[index].schoolLessonAttendance = records
                }
            }
            registerSchoolAttendanceDay(pupil)
            if world.failure != nil { return false }
            recordEarnedFoodWageClaim(personID: entry.teacherID, deferredUntilNextDay: false)
            if world.failure != nil { return false }
            if !world.people[teacher].skills.contains(where: { $0.skill == .teaching }) {
                world.people[teacher].skills.append(.init(skill: .teaching, level: 0))
            }
            if world.people[teacher].residentFarmSettlement == nil {
                world.people[teacher].residentFarmSettlement =
                    .init(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            }
            let currentTeacher = world.people[teacher].job?.kind == .teacher &&
                world.people[teacher].job?.buildingID == entry.schoolID
            let alreadyRecorded = world.people[teacher].residentFarmSettlement?.skillWorkDay == world.day &&
                world.people[teacher].residentFarmSettlement?.skillWork.contains(where: {
                    $0.skill == .teaching && $0.qualifiesForRoll
                }) == true
            if currentTeacher || !alreadyRecorded {
                var teaching = World.Job(kind: .teacher, buildingID: entry.schoolID,
                                         skill: entry.teacherSkill)
                teaching.pupils = [entry.pupilID]
                recordFarmSettlementWork(teacher, job: teaching, qualifies: true)
            }
        }
        // Pupil lists are links, not ownership of the attendance records.
        for t in world.people.indices where world.people[t].job?.kind == .teacher {
            world.people[t].job?.pupils.removeAll { $0 == residentID }
        }
        return true
    }
}
