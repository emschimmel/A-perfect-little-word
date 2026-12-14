/// Saved accounting for an interrupted divine farm order.
struct ResidentFarmSettlement: Codable, Sendable {
    /// Food already collected from a farm and still travelling with the
    /// resident. Food remaining in farm stock is not included.
    var carriedFood: Int

    /// Calendar day to which `skillWork` applies, independent of food transit.
    var skillWorkDay: Int

    /// First-work order within this resident's day. A skill can have begun
    /// work without yet qualifying for a day-end roll (for example, before
    /// a gatherer collects an object).
    var skillWork: [SkillWork]

    struct SkillWork: Codable, Sendable {
        var skill: Skill
        var qualifiesForRoll: Bool
        /// Most recent workplace at which this skill was worked. Nil denotes
        /// that the skill has not been worked at a workplace.
        var lastWorkplaceID: ID?
        /// Identifies the kind of work at that workplace for the existing
        /// crafting-building gain counter.
        var lastWorkplaceKind: World.WorkKind?
    }
}

    extension ResidentFarmSettlement {
        /// D-594: retain first-work ordering and replace only the last workplace.
        mutating func recordWork(
            day: Int, skill: Skill, qualifies: Bool,
            workplaceID: ID?, kind: World.WorkKind
        ) {
            if skillWorkDay != day {
                skillWorkDay = day
                skillWork = []
            }
            if let index = skillWork.firstIndex(where: { $0.skill == skill }) {
                skillWork[index].qualifiesForRoll = skillWork[index].qualifiesForRoll || qualifies
                if let workplaceID {
                    skillWork[index].lastWorkplaceID = workplaceID
                    skillWork[index].lastWorkplaceKind = kind
                }
            } else {
                skillWork.append(.init(
                    skill: skill, qualifiesForRoll: qualifies,
                    lastWorkplaceID: workplaceID,
                    lastWorkplaceKind: workplaceID == nil ? nil : kind
                ))
            }
        }
    }

    extension GameEngine {
        /// Normalize a divine farm job on an isolated engine. The caller must
        /// commit this world only after the replacement order succeeds.
        func stageFarmInterruption(residentID: ID) -> Bool {
            guard let i = world.people.firstIndex(where: { $0.id == residentID }),
                  let job = world.people[i].job, let order = job.divineFarm, job.kind == .farm,
                  let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return false }
            let person = world.people[i]
            guard !person.isDead, person.collectedToday == 0, person.schoolAttendedToday != true,
                  person.carriedAmount >= 0,
                  (person.carriedAmount == 0 && person.carriedResource == nil) ||
                    (person.carriedAmount > 0 && person.carriedResource == .food),
                  person.carriedTools.isEmpty, person.carriedBricks == 0,
                  (person.carriedUpgradeWood ?? 0) == 0, (person.carriedUpgradeIron ?? 0) == 0,
                  (person.carriedCraftStone ?? 0) == 0, (person.carriedFarmItems ?? []).isEmpty,
                  (person.carriedProducts ?? []).isEmpty, (person.carriedVisitorGifts ?? []).isEmpty,
                  person.visitorDeferredDinnerDay == nil,
                  !world.allMarketOffers.contains(where: { $0.sellerID == residentID }) else { return false }
            if order.lastWorkDay == nil && person.workedToday && world.workStateDay != world.day { return false }
            var settlement = person.residentFarmSettlement ??
                ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            guard settlement.carriedFood >= 0 else { return false }
            let (food, overflow) = settlement.carriedFood.addingReportingOverflow(person.carriedAmount)
            guard !overflow else { return false }
            settlement.carriedFood = food
            if order.lastWorkDay == world.day ||
                (order.lastWorkDay == nil && world.workStateDay == world.day && person.workedToday) {
                settlement.recordWork(day: world.day, skill: .farming, qualifies: true,
                                      workplaceID: job.buildingID, kind: .farm)
            } else if settlement.skillWorkDay != world.day {
                settlement.skillWorkDay = world.day
                settlement.skillWork = []
            }
            if let journey = person.journey {
                guard person.position != nil, journey.stepMinutes == nil,
                      journey.purpose == (job.finished ? .home : .workplace),
                      journey.next >= 1, journey.next < journey.points.count,
                      journey.points[journey.next - 1] == person.position,
                      journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                      let duration = world.routeTimes(journey).steps.first, duration.isFinite,
                      duration > 0, journey.remainingOnEdge <= duration else { return false }
                world.people[i].journey?.purpose = .workplace
            } else if job.finished {
                return false
            }
            world.people[i].residentFarmSettlement = settlement
            world.people[i].carriedResource = nil
            world.people[i].carriedAmount = 0
            world.people[i].workedToday = false
            world.people[i].visitorReturningHome = nil
            world.people[i].divineSleeping = nil
            world.people[i].position = person.position ?? home.position
            world.people[i].job = World.Job(kind: .farm, buildingID: job.buildingID, skill: job.skill)
            return true
        }

        /// No-op for residents outside farm-interruption accounting.
        func recordFarmSettlementWork(_ i: Int, job: World.Job, qualifies: Bool) {
            guard var settlement = world.people[i].residentFarmSettlement else { return }
            settlement.recordWork(day: world.day, skill: job.kind.skill,
                                  qualifies: qualifies, workplaceID: job.buildingID, kind: job.kind)
            world.people[i].residentFarmSettlement = settlement
        }

        /// Stage a food delivery without partially changing the household.
        func canDeliverFarmSettlement(_ i: Int, houseIndex h: Int) -> Bool {
            let person = world.people[i]
            let food = person.residentFarmSettlement?.carriedFood ?? 0
            guard food >= 0 else { return false }
            guard food > 0 else { return true }
            guard let house = houseByAddingVisitorGifts(person.carriedVisitorGifts ?? [], to: world.houses[h]),
                  house.food >= 0 else { return false }
            let (afterFarm, overflow) = house.food.addingReportingOverflow(food)
            guard !overflow else { return false }
            if person.carriedResource == .food {
                guard person.carriedAmount >= 0,
                      !afterFarm.addingReportingOverflow(person.carriedAmount).overflow else { return false }
            }
            return true
        }

        func deliverFarmSettlement(_ i: Int, houseIndex h: Int) {
            world.houses[h].food += world.people[i].residentFarmSettlement?.carriedFood ?? 0
            world.people[i].residentFarmSettlement?.carriedFood = 0
        }
    }
