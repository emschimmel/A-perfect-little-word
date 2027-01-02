extension GameEngine {
    /// D-506: legacy farms derive their type independently of the gameplay RNG.
    func migrateFarmTypes() {
        let seed = world.seed
        func migrate(_ building: inout World.Building) {
            guard building.type == .farmPlants || building.type == .farmAnimals else { return }
            if building.farmType == nil {
                let choices = FarmType.allCases.filter { $0.buildingType == building.type }
                var random = SplitMix64.derived(seed: seed, Int(truncatingIfNeeded: building.id))
                building.farmType = choices[Int(random.next() % UInt64(choices.count))]
                building.unusedDays = max(building.unusedDays, building.consecutiveIdleDays ?? 0)
            }
            if building.farmStock == nil,
               building.farmFoodInventory?.isValid != false,
               (building.farmFoodInventory?.total ?? 0) == 0,
               (building.farmFoodClaims ?? []).isEmpty {
                building.farmStock = 0
            }
        }
        for i in world.buildings.indices { migrate(&world.buildings[i]) }
        for var project in world.allConstructionProjects {
            migrate(&project.building)
            _ = world.updateConstructionProject(project)
        }
    }

    @discardableResult
    public func setFarmType(buildingID: ID, type: FarmType) -> Bool {
        guard !world.gameOver, world.failure == nil else { return false }
        let index = world.buildings.firstIndex { $0.id == buildingID && ($0.type == .farmPlants || $0.type == .farmAnimals) }
        var project = world.constructionProject(id: buildingID)
        let isFarmProject = project.map { [.farmPlants, .farmAnimals].contains($0.building.type) } ?? false
        guard index != nil || isFarmProject else { return false }
        if let index {
            world.buildings[index].farmType = type
            world.buildings[index].type = type.buildingType
            world.buildings[index].farmStock = world.buildings[index].farmStock ?? 0
        }
        if isFarmProject {
            project?.building.farmType = type
            project?.building.type = type.buildingType
            if let project, !world.updateConstructionProject(project) { return false }
        }
        return true
    }

    /// Resolve farmer arrivals first, so their fractional work is credited before
    /// any farmer leaving at this minute collects the shared stock (D-507).
    func prepareFarmArrivals() -> [ID: Double] {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return [:] }
        var arrivals: [ID: Double] = [:]
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard !person.isDead, let job = person.job, job.kind == .farm,
                  job.divineFarm == nil, !job.finished,
                  person.workErrand == nil,
                  let journey = person.journey, journey.purpose == .workplace,
                  !delayedBySlip(person), journey.next > 0, journey.next <= journey.points.count,
                  let building = world.buildings.first(where: { $0.id == job.buildingID }),
                  journey.points.last == building.position else { continue }
            var travel = 0.0
            if journey.next < journey.points.count {
                for step in journey.next..<journey.points.count {
                    travel += step == journey.next && journey.remainingOnEdge > 0
                        ? journey.remainingOnEdge : world.journeyStepMinutes(journey, at: step - 1)
                }
            }
            guard travel <= 1 else { continue }
            world.people[i].position = building.position
            world.people[i].journey = nil
            arrivals[person.id] = Double(world.minute - 1) + travel
        }
        return arrivals
    }

    /// Credit everyone before any same-minute departure collects stock.
    func advanceFarmWorkMinute(arrivals: [ID: Double] = [:], onlyResidentID: ID? = nil,
                               workMultiplier: Double? = nil) {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for i in world.people.indices.sorted(by: { world.people[$0].id < world.people[$1].id }) {
            let person = world.people[i]
            guard (onlyResidentID == nil || onlyResidentID == person.id),
                  !person.isDead, let job = person.job, job.kind == .farm,
                  job.divineFarm == nil, !job.finished,
                  world.minute > Balance.workStartMinute, world.minute <= job.returnMinute,
                  person.journey == nil, let id = job.buildingID,
                  let b = world.buildings.firstIndex(where: { $0.id == id && $0.position == person.position &&
                      ($0.type == .farmPlants || $0.type == .farmAnimals) }) else { continue }
            let intervalStart = max(Double(Balance.workStartMinute), arrivals[person.id] ?? Double(world.minute - 1))
            let end = min(Double(world.minute), Double(job.returnMinute))
            guard end > intervalStart else { continue }
            // Legacy jobs did not persist their arrival time. Retain the already
            // credited food; infer the old integer work interval where possible.
            let oldElapsed = Double(job.farmWorkMinutes ?? 0)
            let start = job.farmStartMinute ?? max(Double(Balance.workStartMinute), intervalStart - oldElapsed)
            let duration = Double(job.returnMinute) - start
            guard duration > 0 else { continue }
            let previousElapsed = job.farmElapsedMinutes ?? oldElapsed
            let elapsed = min(duration, previousElapsed + end - intervalStart)
            let fairMultiplier = world.fairWorkMultiplier(for: person)
            let previousWeighted = job.farmWeightedMinutes ?? previousElapsed * fairMultiplier
            let multiplier = workMultiplier ??
                fairMultiplier * world.moodProductionMultiplier(for: person)
            let weighted = previousWeighted + (elapsed - previousElapsed) * multiplier
            let output = Double(job.output) * weighted / duration
            guard previousElapsed.isFinite, previousElapsed >= 0, previousElapsed <= duration,
                  weighted.isFinite, weighted >= 0,
                  output.isFinite, output >= 0, output < Double(Int.max) else {
                world.simulationError = "Invalid farm output for resident \(person.id)."
                return
            }
            let moodAffected = abs(weighted - elapsed * fairMultiplier) > 1e-8
            // Match other production's rounding at the end of a full day;
            // retain the existing fair-only rounding for neutral workers.
            let produced = Int(elapsed >= duration - 1e-9 && moodAffected
                ? output.rounded() : (output + 1e-9).rounded(.down))
            let delta = max(0, produced - (job.farmCreditedOutput ?? 0))
            world.people[i].job?.farmStartMinute = start
            world.people[i].job?.farmElapsedMinutes = elapsed
            world.people[i].job?.farmWeightedMinutes = weighted
            world.people[i].job?.farmCreditedOutput = max(job.farmCreditedOutput ?? 0, produced)
            world.people[i].workedToday = true
            recordFarmSettlementWork(i, job: job, qualifies: true)
            world.buildings[b].farmWorkedDay = world.day
            guard addFarmFood(delta, building: b, person: i) else {
                world.simulationError = "Farm food inventory overflow at building \(world.buildings[b].id)."
                return
            }
            let relevantSkill = person.skills.first(where: { $0.skill == .farming })?.level ?? job.skill
            world.refreshWorkConditionMood(personID: person.id, relevantSkillLevel: relevantSkill,
                                           buildingLevel: world.buildings[b].level)
            world.refreshOverstockMood(personID: person.id, homeID: person.homeID,
                                       resource: .food, relevantSkillLevel: relevantSkill)
            if world.buildings[b].farmProductionDay != world.day {
                world.buildings[b].farmProductionDay = world.day
                world.buildings[b].farmProductionAmount = 0
            }
            world.buildings[b].farmProductionAmount = (world.buildings[b].farmProductionAmount ?? 0) + delta
            recordDailyProduction(for: i, resource: .food, amount: delta)
            awardResidentXP(i, skill: .farming,
                amount: Balance.residentWorkdayXP * (end - intervalStart) / Double(Balance.residentWorkdayMinutes),
                actualWork: true)
        }
    }

    /// D-341: only actual farm work counts. New construction opens tomorrow,
    /// so this runs before today's completed projects are added.
    func finishFarmCareDay() {
        guard !WorldCalendar.ordinaryBusinessesClosedForFeast(day: world.day) else { return }
        for i in world.buildings.indices.reversed() {
            let farm = world.buildings[i]
            guard farm.type == .farmPlants || farm.type == .farmAnimals else { continue }
            world.buildings[i].unusedDays = farm.farmWorkedDay == world.day ? 0 : farm.unusedDays + 1
            if world.buildings[i].unusedDays >= Balance.farmUnusedDaysBeforeCollapse {
                world.buildings.remove(at: i)
                // D-508: an unfinished upgrade is lost with its farm; already
                // paid materials remain spent. Do not disturb another project.
                if let project = world.constructionProject(id: farm.id), !project.isNew {
                    world.removeConstructionProject(id: farm.id)
                }
                emit(.buildingCollapse, severity: .high, details: buildingFacts(farm))
            }
        }
    }
}
