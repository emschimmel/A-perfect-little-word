extension GameEngine {
    /// Credit actual ordinary construction time, including a fractional
    /// workplace arrival. Divine construction has its own minute loop.
    func advanceOrdinaryBuilderExperience() {
        guard world.minute > Balance.workStartMinute,
              world.minute <= Balance.dinnerMinute else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, let job = person.job, job.kind == .builder,
                  job.divineConstruction == nil, !job.finished,
                  world.minute <= job.returnMinute,
                  let id = job.buildingID else { continue }
            let project = world.constructionProject.flatMap { $0.building.id == id ? $0 : nil }
            let market = world.firstMarketProject.flatMap { $0.building.id == id ? $0 : nil }
            guard let building = project?.building ?? market?.building,
                  project?.needsRestartPayment != true, market?.needsRestartPayment != true else { continue }
            let required = project.map {
                min($0.targetLevel, Balance.maximumConstructionWorkdays) * Balance.builderBaseWorkUnits
            } ?? Balance.firstMarketWorkUnits
            guard (project?.workUnits ?? market!.workUnits) < required else { continue }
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
                amount: Balance.residentFullDayXP * minutes / Double(Balance.residentWorkdayMinutes),
                workplaceID: id)
            if world.failure != nil { return }
        }
    }

    /// D-632: actual activity grants XP; legacy D-259 school remainder is
    /// converted once, preserving its fraction of the current threshold.
    func awardResidentXP(_ index: Int, skill: Skill, amount: Double, workplaceID: ID? = nil) {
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
        if level < Balance.maximumWorkSkill {
            xp += amount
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
        if world.people[index].kind == .child &&
            world.people[index].skills[levelIndex].level >= Balance.adulthoodSkillLevel {
            world.people[index].kind = .adult
            world.people[index].wantsOwnHome = true
            emit(.adulthood, severity: .normal, person: world.people[index])
        }
    }
}
