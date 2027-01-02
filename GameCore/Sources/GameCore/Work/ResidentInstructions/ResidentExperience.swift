extension GameEngine {
    func migrateSkillProgress() {
        guard world.skillProgressVersion == nil else {
            if world.skillProgressVersion != 1 {
                world.simulationError = "Unsupported skill progress version."
            }
            return
        }
        var migrated = world
        for i in migrated.people.indices {
            guard var experiences = migrated.people[i].skillExperience else { continue }
            let skills = migrated.people[i].skills
            guard Set(experiences.map(\.skill)).count == experiences.count else {
                world.simulationError = "Duplicate saved resident skill experience."
                return
            }
            for j in experiences.indices {
                guard let level = skills.first(where: { $0.skill == experiences[j].skill })?.level,
                      (0...Balance.maximumWorkSkill).contains(level),
                      experiences[j].xp.isFinite, experiences[j].xp >= 0,
                      (level == Balance.maximumWorkSkill
                          ? experiences[j].xp == 0
                          : experiences[j].xp < Double(10 * max(1, level))) else {
                    world.simulationError = "Invalid saved resident skill experience."
                    return
                }
                if level < Balance.maximumWorkSkill {
                    experiences[j].xp *= Double(Balance.residentXPThreshold(level: level)) /
                        Double(10 * max(1, level))
                }
            }
            migrated.people[i].skillExperience = experiences
        }
        if var visitor = migrated.visitorSkillProgress, var experiences = visitor.experience {
            guard Set(experiences.map(\.skill)).count == experiences.count else {
                world.simulationError = "Duplicate saved visitor skill experience."
                return
            }
            for i in experiences.indices {
                guard let level = visitor.levels.first(where: { $0.skill == experiences[i].skill })?.level,
                      (Balance.minimumWorkSkill...Balance.maximumWorkSkill).contains(level),
                      experiences[i].amount.isFinite, experiences[i].amount >= 0,
                      (level == Balance.maximumWorkSkill
                          ? experiences[i].amount == 0
                          : experiences[i].amount < Double(10 * level)) else {
                    world.simulationError = "Invalid saved visitor skill experience."
                    return
                }
                if level < Balance.maximumWorkSkill {
                    experiences[i].amount *= Double(Balance.visitorXPThreshold(level: level)) / Double(10 * level)
                }
            }
            visitor.experience = experiences
            migrated.visitorSkillProgress = visitor
        }
        migrated.skillProgressVersion = 1
        world = migrated
    }

    func advanceOrdinaryWorkExperience() {
        guard world.minute > Balance.workStartMinute, world.minute <= Balance.dinnerMinute,
              !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, let job = person.job, !job.finished,
                  job.divineGathering == nil, job.divineCraft == nil, job.divineMarket == nil,
                  person.residentBusTrip == nil, !delayedBySlip(person) else { continue }
            var minutes = 0.0
            if job.kind.objectKind != nil, let journey = person.journey,
               journey.purpose == .target || journey.purpose == .exploration,
               journey.next > 0, journey.next <= journey.points.count {
                for step in journey.next..<journey.points.count {
                    minutes += step == journey.next && journey.remainingOnEdge > 0
                        ? journey.remainingOnEdge : world.journeyStepMinutes(journey, at: step - 1)
                }
                minutes = min(1, minutes)
            } else if [.craftWood, .craftIron, .craftStone].contains(job.kind),
                      world.minute <= job.returnMinute,
                      person.journey == nil,
                      world.buildings.contains(where: {
                          $0.id == job.buildingID && $0.position == person.position
                      }) {
                minutes = 1
            } else if job.kind == .market, person.journey == nil,
                      world.allMarketOffers.contains(where: {
                          $0.sellerID == person.id && $0.remaining > 0 && $0.stall != nil
                      }),
                      world.buildings.contains(where: {
                          $0.id == job.buildingID && $0.position == person.position
                      }) {
                minutes = 1
            }
            guard minutes.isFinite, minutes >= 0 else {
                world.simulationError = "Invalid ordinary work duration."
                return
            }
            guard minutes > 0 else { continue }
            awardResidentXP(i, skill: job.kind.skill,
                amount: Balance.residentWorkdayXP * minutes / Double(Balance.residentWorkdayMinutes),
                workplaceID: [.craftWood, .craftIron, .craftStone].contains(job.kind) ? job.buildingID : nil,
                actualWork: true)
            if world.failure != nil { return }
        }
    }

    func ordinaryBuilderWorkplace(_ person: World.Person) -> World.Building? {
        guard world.minute > Balance.workStartMinute, world.minute <= Balance.dinnerMinute,
              !person.isDead, let job = person.job, job.kind == .builder,
              job.divineConstruction == nil, !job.finished,
              world.minute <= job.returnMinute,
              let id = job.buildingID else { return nil }
        let project = world.constructionProject(id: id)
        let market = world.firstMarketProject.flatMap { $0.building.id == id ? $0 : nil }
        guard let building = project?.building ?? market?.building,
              project?.needsRestartPayment != true, market?.needsRestartPayment != true else { return nil }
        let required = project.map {
            min($0.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits
        } ?? Balance.firstMarketWorkUnits
        guard (project?.workUnits ?? market!.workUnits) < required else { return nil }
        return building
    }

    /// Credit actual ordinary construction time, including a fractional
    /// workplace arrival. Divine construction has its own minute loop.
    func advanceOrdinaryBuilderExperience() {
        guard world.minute > Balance.workStartMinute,
              world.minute <= Balance.dinnerMinute else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard person.workErrand == nil,
                  let building = ordinaryBuilderWorkplace(person) else { continue }
            let arrival: Double
            if let journey = person.journey {
                guard journey.purpose == .workplace, journey.points.last == building.position,
                      !delayedBySlip(person), journey.next > 0,
                      journey.next <= journey.points.count else { continue }
                var travel = 0.0
                if journey.next < journey.points.count {
                    for step in journey.next..<journey.points.count {
                        travel += step == journey.next && journey.remainingOnEdge > 0
                            ? journey.remainingOnEdge : world.journeyStepMinutes(journey, at: step - 1)
                    }
                }
                guard travel.isFinite, travel >= 0, travel < 1 else { continue }
                arrival = travel
            } else {
                guard person.position == building.position else { continue }
                arrival = 0
            }
            let minutes = 1 - arrival
            awardResidentXP(i, skill: .buildingEfficiency,
                amount: Balance.residentWorkdayXP * minutes / Double(Balance.residentWorkdayMinutes),
                workplaceID: building.id, actualWork: true)
            if world.failure != nil { return }
        }
    }

    func refreshResidentWorkConditionMood(_ index: Int, skill: Skill, workplaceID: ID? = nil) {
        guard let buildingID = workplaceID ?? world.people[index].job?.buildingID,
              let buildingLevel = world.buildings.first(where: { $0.id == buildingID })?.level ??
                world.houses.first(where: { $0.id == buildingID })?.level ??
                world.constructionProject(id: buildingID)?.building.level ??
                world.firstMarketProject.flatMap({ $0.building.id == buildingID ? $0.building.level : nil }) else {
            return
        }
        let level = world.people[index].skills.first(where: { $0.skill == skill })?.level ?? 0
        world.refreshWorkConditionMood(personIndex: index,
                                       relevantSkillLevel: level, buildingLevel: buildingLevel)
    }

    /// D-632: actual activity grants XP; legacy D-259 school remainder is
    /// converted once, preserving its fraction of the current threshold.
    func awardResidentXP(_ index: Int, skill: Skill, amount: Double, workplaceID: ID? = nil,
                         schoolLearning: Bool = false, actualWork: Bool = false,
                         moodAlreadyApplied: Bool = false) {
        guard amount.isFinite, amount >= 0 else {
            world.simulationError = "Invalid resident skill XP."
            return
        }
        guard amount > 0 else { return }
        if !world.people[index].skills.contains(where: { $0.skill == skill }) {
            world.people[index].skills.append(.init(skill: skill, level: 0))
        }
        guard let levelIndex = world.people[index].skills.firstIndex(where: { $0.skill == skill }) else { return }
        let level = world.people[index].skills[levelIndex].level
        guard (0...Balance.maximumWorkSkill).contains(level) else {
            world.simulationError = "Invalid resident skill level."
            return
        }
        if schoolLearning, level < Balance.maximumWorkSkill {
            var learned = world.people[index].schoolStudiedSkills ?? []
            if !learned.contains(skill) {
                learned.append(skill)
                learned.sort { $0.rawValue < $1.rawValue }
                world.people[index].schoolStudiedSkills = learned
            }
        }
        var experiences = world.people[index].skillExperience ?? []
        guard Set(experiences.map(\.skill)).count == experiences.count else {
            world.simulationError = "Duplicate resident skill XP."
            return
        }
        if !experiences.contains(where: { $0.skill == skill }) {
            let old = world.people[index].schoolProgress.first(where: { $0.skill == skill })?.progress ?? 0
            guard (0..<Balance.schoolProgressPerLevel).contains(old) else {
                world.simulationError = "Invalid legacy school progress."
                return
            }
            let threshold = Balance.residentXPThreshold(level: level)
            let migrated = level == Balance.maximumWorkSkill ? 0
                : Double(old) * Double(threshold) / Double(Balance.schoolProgressPerLevel)
            experiences.append(.init(skill: skill, xp: migrated))
            world.people[index].schoolProgress.removeAll { $0.skill == skill }
        }
        guard let xpIndex = experiences.firstIndex(where: { $0.skill == skill }) else { return }
        var xp = experiences[xpIndex].xp
        guard xp.isFinite, xp >= 0 else {
            world.simulationError = "Invalid saved resident skill XP."
            return
        }
        if actualWork {
            refreshResidentWorkConditionMood(index, skill: skill, workplaceID: workplaceID)
        }
        if level < Balance.maximumWorkSkill {
            let fairMultiplier = schoolLearning &&
                (world.people[index].fairLearningBonusDays ?? []).contains(world.day)
                ? 1 + Balance.fairChildLearningBonus : 1
            let moodMultiplier = moodAlreadyApplied ? 1 : world.moodLearningMultiplier(for: world.people[index].id)
            let adjustedAmount = amount * moodMultiplier * fairMultiplier
            xp += adjustedAmount
            guard xp.isFinite else {
                world.simulationError = "Resident skill XP overflow."
                return
            }
            while world.people[index].skills[levelIndex].level < Balance.maximumWorkSkill {
                let current = world.people[index].skills[levelIndex].level
                let threshold = Double(Balance.residentXPThreshold(level: current))
                guard xp >= threshold - Balance.residentXPRoundingTolerance else { break }
                xp = max(0, xp - threshold)
                world.people[index].skills[levelIndex].level += 1
                if let workplaceID { recordBuildingSkillGain(buildingID: workplaceID) }
                emit(.skillLevelUp, severity: .normal, person: world.people[index],
                     count: world.people[index].skills[levelIndex].level, skill: skill)
            }

        }

        if world.people[index].skills[levelIndex].level >= Balance.maximumWorkSkill { xp = 0 }
        experiences[xpIndex].xp = xp
        world.people[index].skillExperience = experiences
        if actualWork {
            world.refreshOutgrownWorkMood(personID: world.people[index].id, skill: skill)
        }
        if world.people[index].kind == .child &&
            world.people[index].skills[levelIndex].level >= Balance.adulthoodSkillLevel {
            world.people[index].kind = .adult
            world.people[index].wantsOwnHome = true
            world.people[index].queenIndependenceMoodPending = true
            world.beginIndependenceMood(personID: world.people[index].id)
            emit(.adulthood, severity: .normal, person: world.people[index])
        }
    }
}
