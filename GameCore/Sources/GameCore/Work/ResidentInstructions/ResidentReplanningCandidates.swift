import Foundation

extension GameEngine {
    /// School counterpart of the D-612 arrival check. May also be queried
    /// before the arrival movement to avoid crediting a fractional lesson to
    /// someone whose reserved place has already been taken.
    func schoolArrivalDisplaced(_ person: World.Person, school: World.Building) -> Bool {
        guard let job = person.job, job.divineSchool == nil,
              job.kind == .teacher || job.kind == .student else { return false }
        let ordered = world.people.contains {
            !$0.isDead && $0.id != person.id && $0.job?.buildingID == school.id &&
                $0.job?.finished == false && $0.job?.divineSchool != nil
        }
        // A pupil whose teacher was replaced may arrive after the divine
        // order itself has ended. The missing assignment still needs the
        // D-394 alternative rather than unattended study.
        if !ordered && job.kind != .student { return false }
        if job.kind == .teacher {
            let occupied = world.people.filter {
                guard !$0.isDead, $0.id != person.id, let other = $0.job,
                      other.kind == .teacher, !other.finished, other.buildingID == school.id else { return false }
                return other.divineSchool != nil || ($0.journey == nil && $0.position == school.position)
            }.count
            return occupied >= Balance.workerCapacity(level: school.level)
        }
        return !world.people.contains {
            !$0.isDead && $0.job?.kind == .teacher && $0.job?.finished == false &&
                $0.job?.buildingID == school.id && $0.job?.pupils.contains(person.id) == true
        }
    }

    /// Reserve a teacher's pupil place for a divine student. A home-based
    /// ordinary pupil can be replanned; a travelling pupil is never redirected.
    func reserveSchoolPlaceForOrderedStudent(residentID: ID, schoolID: ID) -> Bool {
        let teachers = world.people.indices.filter {
            let person = world.people[$0]
            return !person.isDead && person.id != residentID &&
                person.job?.kind == .teacher && person.job?.buildingID == schoolID &&
                person.job?.finished == false
        }.sorted { world.people[$0].id < world.people[$1].id }
        guard !teachers.isEmpty else { return true } // D-603 at arrival.
        if teachers.contains(where: { world.people[$0].job?.pupils.contains(residentID) == true }) {
            return true
        }
        if let teacher = teachers.first(where: {
            (world.people[$0].job?.pupils.count ?? 0) < Balance.studentsPerTeacher
        }) {
            world.people[teacher].job?.pupils.append(residentID)
            return true
        }
        let unstarted = Set(unstartedAutonomousAssignments(at: schoolID, excluding: residentID))
        let victims = teachers.flatMap { teacher in
            (world.people[teacher].job?.pupils ?? []).compactMap { pupilID -> (Int, Int)? in
                guard unstarted.contains(pupilID),
                      let pupil = world.people.firstIndex(where: { $0.id == pupilID }),
                      world.people[pupil].job?.kind == .student,
                      world.people[pupil].job?.divineSchool == nil else { return nil }
                return (teacher, pupil)
            }
        }.sorted {
            let a = world.people[$0.1], b = world.people[$1.1]
            if a.kind != b.kind { return a.kind == .adult }
            return a.id > b.id
        }
        let travelling = teachers.flatMap { teacher in
            (world.people[teacher].job?.pupils ?? []).compactMap { pupilID -> (Int, Int)? in
                guard let pupil = world.people.firstIndex(where: { $0.id == pupilID }),
                      world.people[pupil].job?.kind == .student,
                      world.people[pupil].job?.divineSchool == nil,
                      world.people[pupil].journey?.purpose == .workplace,
                      !unstarted.contains(pupilID) else { return nil }
                return (teacher, pupil)
            }
        }.sorted { world.people[$0.1].id > world.people[$1.1].id }
        guard let (teacher, pupil) = victims.first ?? travelling.first else { return false }
        let displacedID = world.people[pupil].id
        world.people[teacher].job?.pupils.removeAll { $0 == displacedID }
        world.people[teacher].job?.pupils.append(residentID)
        if !unstarted.contains(displacedID) { return true }
        world.people[pupil].job = nil
        world.people[pupil].journey = nil
        world.people[pupil].position = nil
        if world.people[pupil].kind != .child {
            var rescueDecisions: [ID: Bool] = [:]
            if replanResidentWithWageCheck(displacedID, previous: "student:\(schoolID):",
                                           rescueDecisions: &rescueDecisions) != nil {
                return false
            }
        }
        return world.failure == nil
    }

    /// D-592: displace only unstarted ordinary teachers when a school order
    /// takes their slot. The caller operates on an isolated engine. Travellers
    /// require the D-612 arrival path and are not redirected here.
    func replanUnstartedSchoolTeachers(orderedResidentID: ID, schoolID: ID) -> Bool {
        guard let school = world.buildings.first(where: { $0.id == schoolID && $0.type == .school })
        else { return false }
        let teachers = world.people.filter {
            !$0.isDead && $0.job?.kind == .teacher &&
                $0.job?.buildingID == schoolID && $0.job?.finished == false
        }
        let excess = teachers.count - Balance.workerCapacity(level: school.level)
        guard excess > 0 else { return true }
        let unstarted = Set(unstartedAutonomousAssignments(at: schoolID, excluding: orderedResidentID))
        let order = jobAssignmentOrder().map { world.people[$0].id }
        let candidates = order.reversed().filter { id in
            unstarted.contains(id) && teachers.contains(where: {
                $0.id == id && $0.job?.divineSchool == nil
            })
        }
        // Travellers keep their journey under D-612 and are resolved on
        // arrival. Only the home-based part can be replanned now.
        let displaced = Array(candidates.prefix(excess))
        var displacedPupils: [ID] = []
        for id in displaced {
            guard let index = world.people.firstIndex(where: { $0.id == id }),
                  let job = world.people[index].job else { return false }
            displacedPupils.append(contentsOf: job.pupils)
            world.people[index].job = nil
            world.people[index].journey = nil
            world.people[index].position = nil
        }
        let travellers = teachers.filter {
            $0.id != orderedResidentID && $0.job?.divineSchool == nil &&
                $0.journey?.purpose == .workplace && !unstarted.contains($0.id)
        }.sorted { $0.id > $1.id }
        let remaining = max(0, excess - displaced.count)
        guard travellers.count >= remaining else { return false }
        for traveller in travellers.prefix(remaining) {
            guard let index = world.people.firstIndex(where: { $0.id == traveller.id }) else { return false }
            displacedPupils.append(contentsOf: world.people[index].job?.pupils ?? [])
            world.people[index].job?.pupils = []
        }
        let teacherIndices = world.people.indices.filter {
            let person = world.people[$0]
            return !person.isDead && person.job?.kind == .teacher &&
                person.job?.buildingID == schoolID && person.job?.finished == false &&
                !travellers.prefix(remaining).contains(where: { $0.id == person.id })
        }.sorted { world.people[$0].id < world.people[$1].id }
        var displacedStudents: [ID] = []
        for pupilID in displacedPupils.sorted() {
            guard world.people.contains(where: {
                $0.id == pupilID && !$0.isDead && $0.job?.kind == .student &&
                    $0.job?.buildingID == schoolID && $0.job?.finished == false
            }), !teacherIndices.contains(where: {
                world.people[$0].job?.pupils.contains(pupilID) == true
            }) else { continue }
            if let teacher = teacherIndices.first(where: {
                (world.people[$0].job?.pupils.count ?? 0) < Balance.studentsPerTeacher
            }) {
                world.people[teacher].job?.pupils.append(pupilID)
            } else {
                guard let pupil = world.people.firstIndex(where: { $0.id == pupilID }) else { return false }
                // A traveller may not be redirected. They retain their
                // school job and choose again on arrival.
                if !unstarted.contains(pupilID) { continue }
                guard world.people[pupil].job?.divineSchool == nil else { return false }
                world.people[pupil].job = nil
                world.people[pupil].journey = nil
                world.people[pupil].position = nil
                displacedStudents.append(pupilID)
            }
        }
        var rescueDecisions: [ID: Bool] = [:]
        for id in (displaced + displacedStudents).sorted() {
            if world.people.first(where: { $0.id == id })?.kind == .child { continue }
            if replanResidentWithWageCheck(id, previous: "teacher:\(schoolID):",
                                           rescueDecisions: &rescueDecisions) != nil {
                return false
            }
        }
        return world.failure == nil
    }

    /// D-592 discovery only: assignments at this workplace whose resident is
    /// still home and has not started work or a journey. This does not release
    /// reservations or change a job. Callers must still resolve over-capacity
    /// and stage *all* affected changes atomically before committing.
    func unstartedAutonomousAssignments(at workplaceID: ID, excluding residentID: ID) -> [ID] {
        world.people.filter { person in
            guard person.id != residentID, !person.isDead,
                  let job = person.job, !job.finished, job.buildingID == workplaceID,
                  job.divineCraft == nil, job.divineGathering == nil, job.divineFarm == nil,
                  job.divineConstruction == nil, job.divineMarket == nil, job.divineSchool == nil,
                  job.visitorCraftOrder != true, job.visitorGatheringOrder != true,
                  person.divineSleeping != true, person.visitorReturningHome != true,
                  !person.workedToday, person.collectedToday == 0,
                  person.schoolAttendedToday != true,
                  (job.farmElapsedMinutes ?? Double(job.farmWorkMinutes ?? 0)) == 0,
                  (job.farmCreditedOutput ?? 0) == 0,
                  let home = world.houses.first(where: { $0.id == person.homeID }),
                  person.position == nil || person.position == home.position else { return false }
            guard let journey = person.journey else { return true }
            guard person.position == home.position, journey.purpose == .workplace,
                  journey.next == 1, journey.points.first == home.position,
                  journey.points.count > 1, journey.remainingOnEdge == 0 else { return false }
            return true
        }.map(\.id).sorted()
    }
}

/// D-592/D-593 same-day replanning after a divine order occupies a workplace
/// slot. Not wired into the public API: it returns a staged world for the
/// caller to commit atomically, or a failure for cases that the existing
/// policy cannot settle at this time (see `SameDayReplanningGap`).
enum SameDayReplanningGap: Error, Equatable {
    /// A craft reservation could not be returned (inconsistent or overflow).
    case invalidReservation
    /// The household's market-seller designation depends on which household
    /// builder is today's D-421 priority builder, which is not recorded.
    case sellerDesignationUnknown
    /// No route to the replanned workplace.
    case routeUnavailable
    /// A resident is missing from the stable assignment order.
    case notInAssignmentOrder
}

extension GameEngine {
    private static let replannableKinds: [World.WorkKind] =
        [.wood, .iron, .stone, .hunting, .farm, .craftWood, .craftIron, .craftStone]

    /// The slot a divine order occupies: a workplace (morning blocked-check
    /// rule) or a construction site (D-599: builders only, target-level
    /// capacity). An upgrade project shares its building's ID, so the
    /// ordered resident's job decides which slot is meant.
    private enum ReplanSlot {
        case workplace(ID, capacity: Int)
        case constructionSite(ID, capacity: Int)

        var id: ID {
            switch self {
            case .workplace(let id, _), .constructionSite(let id, _): id
            }
        }
        var capacity: Int {
            switch self {
            case .workplace(_, let capacity), .constructionSite(_, let capacity): capacity
            }
        }
    }

    private func replanSlot(orderedResidentID: ID, workplaceID: ID) -> ReplanSlot? {
        let ordered = world.people.first { $0.id == orderedResidentID }?.job
        if ordered?.kind == .builder || ordered?.divineConstruction != nil {
            // Same source as the divine construction options (D-599).
            return divineConstructionSites(excluding: orderedResidentID)
                .first { $0.projectID == workplaceID }
                .map { .constructionSite($0.projectID, capacity: $0.capacity) }
        }
        return world.buildings.first { $0.id == workplaceID }
            .map {
                .workplace($0.id, capacity: $0.type == .market
                    ? Balance.marketOfferSlots : Balance.workerCapacity(level: $0.level))
            }
    }

    private func replanOccupies(_ person: World.Person, _ slot: ReplanSlot) -> Bool {
        switch slot {
        case .workplace(let id, _): return replanOccupies(person, id)
        case .constructionSite(let id, _):
            return replanOccupies(person, id) && person.job?.kind == .builder
        }
    }

    /// Runs on a copy; `world` is not changed. Success with an unchanged
    /// world means nothing was displaced.
    func stagedSameDayReplanning(afterOrderBy residentID: ID, at workplaceID: ID) -> Result<World, SameDayReplanningGap> {
        let staged = GameEngine(world: world)
        staged.world = world
        if let gap = staged.replanDisplaced(orderedResidentID: residentID, workplaceID: workplaceID) {
            return .failure(gap)
        }
        return .success(staged.world)
    }

    /// Today's assignment counting against a workplace, as in the morning
    /// planner's blocked check, without finished jobs or residents going home.
    private func replanOccupies(_ person: World.Person, _ buildingID: ID) -> Bool {
        guard !person.isDead, person.divineSleeping != true, let job = person.job,
              job.buildingID == buildingID, job.kind != .student, !job.finished else { return false }
        return person.journey?.purpose != .home
    }

    private func replanDisplaced(orderedResidentID: ID, workplaceID: ID) -> SameDayReplanningGap? {
        // Before breakfast the morning planner itself counts the divine slot.
        guard world.workStateDay == world.day,
              world.minute >= Balance.breakfastMinute, world.minute < Balance.dinnerMinute,
              let slot = replanSlot(orderedResidentID: orderedResidentID, workplaceID: workplaceID) else { return nil }
        let capacity = slot.capacity
        let occupants = world.people.filter { replanOccupies($0, slot) }
        guard occupants.count > capacity else { return nil }
        let unstarted = Set(unstartedAutonomousAssignments(at: workplaceID, excluding: orderedResidentID))
        let replannable = Set(occupants.filter { person in
            guard unstarted.contains(person.id), person.visitorDeferredWork == nil,
                  let job = person.job,
                  Self.replannableKinds.contains(job.kind) ||
                        job.kind == .market ||
                        (job.kind == .builder && { if case .constructionSite = slot { true } else { false } }())
            else { return false }
            if job.kind == .market {
                    // Prepared stock can be released atomically on the staged
                    // world below; before preparation there is no reservation.
                    return true
            }
            return canInterruptUnstartedResidentWork(person, job: job)
        }.map(\.id))
        // D-612: residents already travelling (or working) are never
        // redirected here; a traveller displaced by this order chooses again
        // on arrival (`resolveWorkplaceArrival`), so only the places still
        // free after them can be kept by residents who have not left.
        let fixed = occupants.count - replannable.count
        // Stable morning order: residents later in jobAssignmentOrder would
        // have found the place taken, so they are the ones who choose again.
        let order = jobAssignmentOrder().map { world.people[$0].id }
        guard replannable.allSatisfy(order.contains) else { return .notInAssignmentOrder }
        let displaced = Array(order.filter(replannable.contains).dropFirst(max(0, capacity - fixed)))
        var previous: [ID: String] = [:]
        for id in displaced {
            guard let i = world.people.firstIndex(where: { $0.id == id }), let job = world.people[i].job,
                  let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
                  returnReplannedCraftReservation(job, houseIndex: h) else { return .invalidReservation }
            previous[id] = Self.replanDescription(job)
            if job.kind == .market,
               world.allMarketOffers.contains(where: { $0.sellerID == id }),
               !stageMarketWorkInterruption(residentID: id) {
                return .invalidReservation
            }
            world.people[i].job = nil
            world.people[i].journey = nil
            world.people[i].position = nil
        }
        var rescueDecisions: [ID: Bool] = [:]
        for id in displaced {
            if let gap = replanResidentWithWageCheck(id, previous: previous[id] ?? "", rescueDecisions: &rescueDecisions) {
                return gap
            }
        }
        return nil
    }

    private static func replanDescription(_ job: World.Job) -> String {
        "\(job.kind.rawValue):\(job.buildingID ?? 0):\(job.studySkill?.rawValue ?? "")"
    }

    /// Today's school roles, from the jobs the morning planner assigned.
    private func replanSchoolRoles() -> (teacherID: ID?, pupils: Set<ID>) {
        let teacher = world.people.first { !$0.isDead && $0.job?.kind == .teacher }
        var pupils = Set(teacher?.job?.pupils ?? [])
        for person in world.people where !person.isDead && person.job?.kind == .student { pupils.insert(person.id) }
        return (teacher?.id, pupils)
    }

    /// Same as the morning planner's private check in WorkDay.swift.
    private func replanHasDivineWork(_ person: World.Person) -> Bool {
        person.job?.divineCraft != nil || person.job?.divineGathering != nil || person.job?.divineFarm != nil ||
            person.job?.divineMarket != nil ||
            (person.job?.divineConstruction != nil && person.job?.finished != true)
    }

    private func replanReturningSeller(_ person: World.Person) -> Bool {
        person.job?.kind == .market && person.job?.finished == true && person.journey?.purpose == .home
    }

    /// The morning route rule for a day's designation (seller, helpers).
    private func replanMorningReachable(_ home: GridPoint, _ site: GridPoint, end: Int = Balance.workStartMinute) -> Bool {
        guard let out = residentTravelMinutes(from: home, to: site, departingAt: departureMinute),
              let back = residentTravelMinutes(from: site, to: home, departingAt: end) else { return false }
        return out <= Double(Balance.workStartMinute - departureMinute) &&
            end + Int(ceil(back)) <= Balance.dinnerMinute
    }

    /// D-593: the whole ordinary task fits only when the resident still
    /// arrives by the ordinary work start; before departure this equals the
    /// morning check exactly.
    private func replanFullTaskFeasible(_ site: GridPoint?, home: GridPoint, from: GridPoint? = nil, start: Int) -> Bool {
        guard start <= Balance.workStartMinute else { return false }
        guard let site else { return true }
        guard let outward = residentTravelMinutes(from: from ?? home, to: site, departingAt: start),
              Double(start) + outward <= Double(Balance.workStartMinute) else { return false }
        return residentLatestDeparture(from: site, to: home,
            earliest: Balance.workStartMinute, by: Balance.dinnerMinute) != nil
    }

    /// Reconstructs the morning D-387/D-405/D-434 seller designation for this
    /// household at the current time. The D-421 priority builder is excluded
    /// from selling but not recorded; it can only be a household builder on a
    /// house construction project. Try every possibility and fail only when
    /// they disagree.
    private func replanIsSeller(_ person: World.Person, houseIndex h: Int) -> Result<Bool, SameDayReplanningGap> {
        guard world.buildings.contains(where: { $0.type == .market }) else { return .success(false) }
        let house = world.houses[h]
        let members = world.people.filter { !$0.isDead && $0.homeID == house.id }
        if members.contains(where: { $0.job?.kind == .market && $0.job?.finished == false }) { return .success(false) }
        guard marketOfferResource(h) != nil, let market = closestMarket(to: house.position) else { return .success(false) }
        // D-421: the morning planner's recorded priority builder is exact.
        if let record = world.priorityBuilderRecord, record.day == world.day {
            return .success(replanSellerDesignation(
                person, houseIndex: h, members: members, market: market, priorityBuilderID: record.personID))
        }
        let possiblePriority: [ID?] = [nil] + members.filter { member in
            guard member.id != person.id, member.kind == .adult, let job = member.job, job.kind == .builder,
                  job.divineConstruction == nil else { return false }
            if world.firstMarketProject?.building.id == job.buildingID { return false }
            if let projectID = job.buildingID, let project = world.constructionProject(id: projectID),
               project.building.type != .house { return false }
            return true
        }.map { Optional($0.id) }
        let outcomes = possiblePriority.map {
            replanSellerDesignation(person, houseIndex: h, members: members, market: market, priorityBuilderID: $0)
        }
        guard let first = outcomes.first, outcomes.allSatisfy({ $0 == first }) else {
            return .failure(.sellerDesignationUnknown)
        }
        return .success(first)
    }

    private func replanSellerDesignation(
        _ person: World.Person, houseIndex h: Int, members: [World.Person], market: World.Building, priorityBuilderID: ID?
    ) -> Bool {
        let house = world.houses[h]
        let (teacherID, pupils) = replanSchoolRoles()
        let eligible = members.filter { candidate in
            candidate.id != priorityBuilderID &&
            !replanHasDivineWork(candidate) && candidate.divineSleeping != true &&
                !replanReturningSeller(candidate) && candidate.kind == .adult &&
                !(skill(candidate, .stoneWorking) >= Balance.brickCraftMinimumSkill &&
                  (upgradeShortfall(house)?.bricks ?? 0) > 0 &&
                  house.stone >= Balance.craftingInputPerWorker &&
                  world.buildings.contains(where: { $0.type == .stoneMasonry })) &&
                candidate.id != teacherID && !pupils.contains(candidate.id) &&
                replanMorningReachable(house.position, market.position)
        }.sorted {
            let a = max(skill($0, .hunting), skill($0, .farming))
            let b = max(skill($1, .hunting), skill($1, .farming))
            if a != b { return a < b }
            let ta = skill($0, .trading), tb = skill($1, .trading)
            return ta == tb ? $0.id < $1.id : ta > tb
        }
        guard let seller = eligible.first, seller.id == person.id else { return false }
        let foodNeed = members.reduce(0) { $0 + ($1.kind == .adult ? Balance.adultFoodPerDay : Balance.childFoodPerDay) }
        let foodForSale = world.houses.indices.contains { $0 != h && marketOfferResource($0)?.0 == .food }
        let plantsAvailable = world.gatherables.filter { $0.kind == .plant }.count >= Balance.objectsPerWorkday
        let animalsAvailable = world.gatherables.filter { $0.kind == .wildAnimal }.count >= Balance.objectsPerWorkday
        let canProduceFood = plantsAvailable ||
            (animalsAvailable && skill(seller, .hunting) >= Balance.minimumWorkSkill &&
             world.buildings.contains { $0.type == .huntingOffice })
        let neededSurvivalSale = (marketOfferResource(h)?.0 == .food &&
            world.houses.contains { $0.id != house.id && !householdHasLearningFood($0) }) ||
            householdNeedsFoodMoney(house)
        if !neededSurvivalSale, house.food < foodNeed || villageFoodShortage(),
           !foodForSale, canProduceFood { return false }
        let otherSeller = world.people.contains { other in
            guard !replanHasDivineWork(other), !replanReturningSeller(other), !other.isDead, other.kind == .adult,
                  other.homeID != house.id, other.id != teacherID, !pupils.contains(other.id),
                  let oh = world.houses.firstIndex(where: { $0.id == other.homeID }),
                  marketOfferResource(oh) != nil,
                  let otherMarket = closestMarket(to: world.houses[oh].position) else { return false }
            return replanMorningReachable(world.houses[oh].position, otherMarket.position)
        }
        if house.food >= foodNeed, otherSeller,
           !(world.houses.contains { !householdHasLearningFood($0) } && marketOfferResource(h)?.0 == .food),
           skill(seller, .woodGathering) >= Balance.minimumWorkSkill,
           (upgradeShortfall(house)?.wood ?? 0) > 0,
           world.gatherables.filter({ $0.kind == .tree }).count >= Balance.objectsPerWorkday { return false }
        return true
    }

    private func replanSite(_ buildingID: ID) -> GridPoint? {
        world.buildings.first(where: { $0.id == buildingID })?.position ??
            (world.firstMarketProject?.building.id == buildingID ? world.firstMarketProject?.building.position : nil) ??
            world.constructionProject(id: buildingID)?.building.position
    }

    private enum ReplanStep {
        case done
        case gap(SameDayReplanningGap)
        /// Extremely strict: the proposed builder's wage is projected unpaid;
        /// carries the generator after the projection.
        case builderWagePending(SplitMix64)
    }

    /// The extremely strict pre-choice wage check (`resolveKnownFoodWageShortages`)
    /// for the one resident being re-evaluated: the proposal is discarded and
    /// the choice repeated after the queen bans or declines, as in the morning.
    /// Other residents' morning choices are not re-evaluated (D-592).
    private func replanResidentWithWageCheck(
        _ id: ID, previous: String, rescueDecisions: inout [ID: Bool], origin: GridPoint? = nil,
        partialDay: Bool = false, excludingKind: World.WorkKind? = nil,
        excludingGathering: Bool = false
    ) -> SameDayReplanningGap? {
        var declined = false
        while true {
            let before = world, rescueBefore = rescueDecisions
            switch replanResident(id, previous: previous, rescueDecisions: &rescueDecisions,
                                  wageDeclined: declined, origin: origin,
                                  partialDay: partialDay, excludingKind: excludingKind,
                                  excludingGathering: excludingGathering) {
            case .done: return nil
            case .gap(let gap): return gap
            case .builderWagePending(let rng):
                world = before
                rescueDecisions = rescueBefore
                world.rng = rng
                var bans = world.foodWageProhibitions ?? []
                if queenDecisionStrictness() == .extremelyStrict {
                    bans.removeAll { $0.personID == id && $0.profession == .builder }
                    bans.append(.init(personID: id, profession: .builder, effectiveDay: world.day))
                    bans.sort {
                        $0.personID == $1.personID ? $0.profession.rawValue < $1.profession.rawValue : $0.personID < $1.personID
                    }
                    world.foodWageProhibitions = bans
                } else {
                    declined = true
                }
            }
        }
    }

    /// The morning planner's per-resident choice (builder steps, scored
    /// candidates, seeded tie-breaks), at the current time with D-593
    /// full-task feasibility. Village-level choices made in the morning
    /// (priority builder, school, sellers) stay as they are.
    private func replanResident(
        _ id: ID, previous: String, rescueDecisions: inout [ID: Bool], wageDeclined: Bool,
        origin: GridPoint? = nil, partialDay: Bool = false, excludingKind: World.WorkKind? = nil,
        excludingGathering: Bool = false
    ) -> ReplanStep {
        guard let i = world.people.firstIndex(where: { $0.id == id }),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }) else { return .gap(.notInAssignmentOrder) }
        let person = world.people[i], house = world.houses[h]
        let housesBefore = world.houses, creditsBefore = world.foodWageCredits, rngBefore = world.rng
        let prohibitions = world.foodWageProhibitions ?? []
        let (teacherID, pupils) = replanSchoolRoles()
        let dayStart = (world.day - 1) * Balance.minutesPerDay
        let start = max(world.minute, departureMinute, person.slipDelayUntil.map { $0 - dayStart } ?? 0)
        func feasible(_ site: GridPoint?) -> Bool {
            guard partialDay else {
                return replanFullTaskFeasible(site, home: house.position, from: origin, start: start)
            }
            let destination = site ?? origin ?? house.position
            guard let outward = residentTravelMinutes(from: origin ?? house.position, to: destination,
                                                       departingAt: start),
                  outward.isFinite, outward >= 0,
                  outward < Double(Balance.dinnerMinute - start) else { return false }
            let arrival = start + Int(ceil(outward))
            guard let latest = residentLatestDeparture(from: destination, to: house.position,
                                                       earliest: arrival, by: Balance.dinnerMinute) else { return false }
            return arrival < latest
        }
        func builderReturnMinute(_ site: GridPoint) -> Int? {
            if partialDay {
                return residentLatestDeparture(from: site, to: house.position,
                                               earliest: start, by: Balance.dinnerMinute)
            }
            guard let back = residentTravelMinutes(from: site, to: house.position,
                                                   departingAt: Balance.workStartMinute) else { return nil }
            return Balance.dinnerMinute - Int(ceil(back))
        }

        var preferenceRNG = world.rng
        let economicRescue: Bool
        if let prior = rescueDecisions[house.id] {
            economicRescue = prior
        } else {
            economicRescue = economicRescueDecision(for: house)
            rescueDecisions[house.id] = economicRescue
        }
        let conditions = autonomousHouseholdConditions(person: person, house: house, economicRescue: economicRescue)
        let anotherMarketBuilder = world.people.contains { other in
            guard other.id != person.id, !replanHasDivineWork(other), !other.isDead, other.kind == .adult,
                  !isFoodWageProfessionProhibited(prohibitions, personID: other.id, kind: .builder),
                  other.id != teacherID, !pupils.contains(other.id),
                  skill(other, .buildingEfficiency) >= Balance.minimumWorkSkill,
                  let otherHome = world.houses.first(where: { $0.id == other.homeID }),
                  householdHasLearningFood(otherHome), let site = world.firstMarketProject?.building.position else { return false }
            return replanMorningReachable(otherHome.position, site)
        }
        let protectFoodProducer = world.houses.contains { !householdHasLearningFood($0) } &&
            (skill(person, .hunting) >= Balance.minimumWorkSkill || skill(person, .farming) >= Balance.minimumWorkSkill) &&
            anotherMarketBuilder
        let isSeller: Bool
        // Away from home the household's stock cannot be collected for a
        // market offer (D-598), so no market task is offered on arrival.
        switch origin == nil ? replanIsSeller(person, houseIndex: h) : .success(false) {
        case .failure(let gap):
            // An indeterminate historical seller designation must not block
            // otherwise safe non-market work for a late replacement.
            if partialDay && gap == .sellerDesignationUnknown {
                isSeller = false
            } else {
                return .gap(gap)
            }
        case .success(let value): isSeller = value
        }
        let prioritizeFoodSale = isSeller &&
            ((marketOfferResource(h)?.0 == .food &&
              world.houses.contains { $0.id != house.id && !householdHasLearningFood($0) }) ||
             householdNeedsFoodMoney(house))
        let mayBuild = (!partialDay || excludingKind != .builder) &&
            !isFoodWageProfessionProhibited(prohibitions, personID: person.id, kind: .builder) &&
            !conditions.avoidBuilding && !conditions.canCraftBricks && !protectFoodProducer && !prioritizeFoodSale
        var earlyJob: World.Job?
        if mayBuild, let project = world.firstMarketProject,
           !world.people.contains(where: { $0.job?.kind == .builder && $0.job?.buildingID == project.building.id }),
           skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill,
           feasible(project.building.position),
           let returnMinute = builderReturnMinute(project.building.position) {
            if project.needsRestartPayment {
                world.queenSpent += Balance.firstMarketCost
                world.queenSpentToday += Balance.firstMarketCost
                world.firstMarketProject?.needsRestartPayment = false
                world.firstMarketProject?.idleDays = 0
                emit(.buildingWorkStarted, severity: .low, details: buildingFacts(project.building))
            }
            var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
            job.returnMinute = returnMinute
            earlyJob = job
            preferenceRNG = world.rng
        }
        if earlyJob == nil, mayBuild, (!conditions.needsUpgradeWood || !world.allConstructionProjects.isEmpty) {
            // prepareConstruction may pay for or create a project; keep its
            // effects only when the requested work and return are feasible.
            let scratch = GameEngine(world: world)
            scratch.world = world
            let prepared = partialDay
                ? scratch.prepareConstruction(for: person, reachability: { feasible($0) })
                : scratch.prepareConstruction(for: person)
            if let project = prepared,
               (partialDay
                ? feasible(project.building.position)
                : scratch.replanFullTaskFeasible(project.building.position, home: house.position, from: origin, start: start)),
               let returnMinute = partialDay
                ? builderReturnMinute(project.building.position)
                : scratch.residentTravelMinutes(from: project.building.position, to: house.position,
                                                departingAt: Balance.workStartMinute)
                    .map({ Balance.dinnerMinute - Int(ceil($0)) }) {
                world = scratch.world
                var job = World.Job(kind: .builder, buildingID: project.building.id, skill: skill(person, .buildingEfficiency))
                job.returnMinute = returnMinute
                earlyJob = job
                preferenceRNG = world.rng
            }
        }
        let (rawCandidates, preliminaryDecision) = autonomousWorkCandidates(
            person: person, houseIndex: h, isSeller: isSeller, hungry: conditions.hungry || prioritizeFoodSale,
            decisionStrictness: { earlyJob == nil ? .friendly : self.queenDecisionStrictness() },
            gatheringObjectsNeeded: partialDay
                ? max(0, Balance.objectsPerWorkday - (person.sameDayGatheringCount ?? 0)) : nil,
            fullTaskFeasible: { kind, building in
                guard !partialDay || (kind != excludingKind &&
                    (!excludingGathering || kind.objectKind == nil)),
                    feasible(building?.position) else { return false }
                guard partialDay, let objectKind = kind.objectKind else { return true }
                let reserved = self.world.people.reduce(0) { count, other in
                    guard other.id != person.id, !other.isDead, let job = other.job,
                          !job.finished, job.kind.objectKind == objectKind else { return count }
                    return count + max(0, Balance.objectsPerWorkday - other.collectedToday)
                }
                guard self.world.gatherables.filter({ $0.kind == objectKind }).count > reserved else { return false }
                let site = building?.position ?? origin ?? house.position
                guard let outward = self.residentTravelMinutes(from: origin ?? house.position, to: site,
                                                                departingAt: start) else { return false }
                let siteMinute = start + Int(ceil(outward))
                return self.world.gatherables.contains { object in
                    guard object.kind == objectKind,
                          let travel = self.residentTravelMinutes(from: site, to: object.position,
                                                                  departingAt: siteMinute),
                          travel.isFinite, travel >= 0,
                          travel <= Double(Balance.dinnerMinute - siteMinute) else { return false }
                    let afterGathering = siteMinute + Int(ceil(travel)) + Balance.gatheringMinutesPerObject
                    guard afterGathering <= Balance.dinnerMinute,
                          let back = self.residentTravelMinutes(from: object.position, to: house.position,
                                                                departingAt: afterGathering),
                          back.isFinite, back >= 0 else { return false }
                    return Double(afterGathering) + back <= Double(Balance.dinnerMinute)
                }
            },
            isBlocked: { kind, building in
                self.world.people.filter { self.replanOccupies($0, building.id) }.count >=
                    (kind == .market ? Balance.marketOfferSlots : Balance.workerCapacity(level: building.level))
            }
        )
        if sameDayReplanOpportunityProbe != nil {
            var options = rawCandidates.map {
                "\($0.kind.rawValue):\($0.building?.id ?? 0):\($0.blocked):\($0.score):\($0.level)"
            }.sorted()
            if let earlyJob { options.append("builder:\(earlyJob.buildingID ?? 0)") }
            sameDayReplanOpportunityProbe = options
        }
        var priorities = AutonomousWorkSelection.Priorities(
            materials: maximumHousingPriority() ? newHouseMaterialShortfall() : nil,
            protectFoodProducer: protectFoodProducer, hungry: conditions.hungry,
            needsUpgradeWood: conditions.needsUpgradeWood, canCraftBricks: conditions.canCraftBricks,
            prioritizeFoodSale: prioritizeFoodSale
        )
        let (candidates, workDecision) = earlyJob == nil
            ? applyOrdinaryWorkPlan(personIndex: i, houseIndex: h, candidates: rawCandidates,
                                    priorities: &priorities)
            : (rawCandidates, preliminaryDecision)
        let available = candidates.filter { !$0.blocked }
        let pool = AutonomousWorkSelection.preferredPool(candidates, available: available)
        let preferred = AutonomousWorkSelection.choose(pool, priorities: priorities, rng: &world.rng)
        if world.blockedWorkplaceChoicesDay == world.day, let preferred, preferred.blocked,
           let group = WorkplaceGroup.allCases.first(where: { $0.workKinds.contains(preferred.kind) }) {
            world.blockedWorkplaceChoices?.append(.init(personID: person.id, group: group))
        }
        if var earlyJob {
            if partialDay { earlyJob.newspaperLateWorkStartMinute = world.minute }
            world.rng = preferenceRNG
            world.people[i].ordinaryWorkPlan = nil
            if world.strictness == .extremelyStrict && !wageDeclined &&
                !isFoodWageProfessionProhibited(world.foodWageProhibitions ?? [], personID: person.id, kind: .builder) {
                // As in the morning proposal: reservations are not wage
                // withdrawals, and the projection starts from the generator
                // before this choice.
                let planner = GameEngine(world: world)
                planner.world = world
                planner.world.people[i].job = earlyJob
                planner.world.houses = housesBefore
                planner.world.foodWageCredits = creditsBefore
                planner.world.rng = rngBefore
                if planner.unpaidWagesForPlannedJobs().contains(person.id) {
                    return .builderWagePending(planner.world.rng)
                }
            }
            world.people[i].job = earlyJob
            if world.morningFoodWagePlan?.day == world.day,
               world.morningFoodWagePlan?.personIDs.contains(person.id) == false {
                world.morningFoodWagePlan?.personIDs.append(person.id)
                world.morningFoodWagePlan?.personIDs.sort()
            }
            return step(replanDepart(i, home: house.position, previous: previous, arrived: origin != nil))
        }
        guard let preferred else { return .done }
        let chosen: AutonomousWorkSelection.Candidate
        if preferred.blocked {
            guard let fallback = AutonomousWorkSelection.choose(available, priorities: priorities, rng: &world.rng) else { return .done }
            chosen = fallback
        } else {
            chosen = preferred
        }
        let ordinaryBest = available.map(\.ordinaryScore).max()!
        let ordinarySkill = available.filter { $0.ordinaryScore == ordinaryBest }.map(\.level).max()!
        guard var job = commitAutonomousCandidate(chosen, houseIndex: h, needsBricks: conditions.needsBricks) else { return .done }
        if partialDay {
            if [.craftWood, .craftIron, .craftStone].contains(job.kind) {
                job.newspaperLateWorkStartMinute = world.minute
            } else if job.kind == .farm {
                // Farm accrual uses this as the full-day denominator while
                // its elapsed/weighted minutes start on actual arrival.
                job.farmStartMinute = Double(Balance.workStartMinute)
            }
        }
        world.people[i].job = job
        if partialDay, job.kind.objectKind != nil {
            guard person.sameDayGatheringDay == world.day,
                  let count = person.sameDayGatheringCount,
                  count >= 0, count < Balance.objectsPerWorkday else { return .gap(.invalidReservation) }
            // The work-minute loop enforces the daily cap using this counter.
            // The previous task's kind and skill are already settled.
            world.people[i].collectedToday = count
            world.people[i].collectedKind = nil
        }
        if let workDecision, workDecision != .friendly &&
            (chosen.ordinaryScore != ordinaryBest || chosen.level != ordinarySkill) {
            emit(.queenIntervention, severity: .high, person: world.people[i],
                 details: [EventFact(key: "activity", text: chosen.kind.rawValue, number: nil, entityID: chosen.building?.id)])
        }
        selectIronCraftTool(i)
        if job.kind == .market, let gap = replanJoinPreparedMarketDay(i) { return .gap(gap) }
        return step(replanDepart(i, home: house.position, previous: previous, arrived: origin != nil))
    }

    private func step(_ gap: SameDayReplanningGap?) -> ReplanStep {
        gap.map { .gap($0) } ?? .done
    }

    /// Settle only completed ordinary work whose property has reached home.
    /// The caller stages both this and the replacement on a disposable world.
    private func stageCompletedSameDayWork(_ i: Int, job: World.Job) -> Bool {
        let person = world.people[i]
        let dailyCount = knownSameDayGatheringCount(person, job: job)
        guard job.divineGathering == nil, job.divineCraft == nil, job.divineFarm == nil,
              job.divineMarket == nil, job.divineConstruction == nil, job.divineSchool == nil,
              job.visitorGatheringOrder != true, job.visitorCraftOrder != true,
              job.reservedCraftInput == nil, job.reservedNails == nil,
              person.carriedAmount == 0, person.carriedResource == nil,
              (person.carriedFoodInventory?.total ?? 0) == 0,
              (person.carriedFruit?.total ?? 0) == 0,
              (person.carriedWool ?? 0) == 0, person.carriedTools.isEmpty,
              person.carriedBricks == 0, (person.carriedUpgradeWood ?? 0) == 0,
              (person.carriedUpgradeIron ?? 0) == 0, (person.carriedCraftStone ?? 0) == 0,
              (person.carriedFarmItems ?? []).isEmpty, (person.carriedProducts ?? []).isEmpty,
              (person.carriedCraftOutputs ?? []).isEmpty,
              (person.carriedVisitorGifts ?? []).isEmpty, person.marketPropertyBundles.isEmpty,
              (person.residentFarmSettlement?.carriedFood ?? 0) == 0,
              (person.residentFarmSettlement?.carriedMarketProceeds ?? 0) == 0,
              (person.residentFarmSettlement?.carriedResources ?? []).isEmpty else { return false }
        switch job.kind {
        case .wood, .iron, .stone, .hunting, .plant, .farm, .craftWood, .craftIron, .craftStone:
            if job.kind.objectKind != nil, !person.workedToday,
               person.collectedToday > 0, person.collectedKind == nil,
               dailyCount == person.collectedToday {
                // This was an unproductive second shift: its counter contains
                // only the previous shift's already-settled daily baseline.
                world.people[i].collectedToday = 0
            }
            guard stageCompletedHomeWorkInterruption(residentID: person.id) else { return false }
        case .builder:
            guard person.collectedToday == 0, world.minute >= job.returnMinute,
                  stageOrdinaryBuilderInterruption(residentID: person.id) else { return false }
        case .teacher, .student:
            guard person.collectedToday == 0, world.minute >= Balance.schoolEndMinute else { return false }
            if job.kind == .teacher && person.workedToday {
                recordEarnedFoodWageClaim(personID: person.id, deferredUntilNextDay: false)
                guard world.failure == nil else { return false }
            }
            world.people[i].workedToday = false
        case .market:
            guard person.collectedToday == 0, person.schoolAttendedToday != true else { return false }
            let offers = world.allMarketOffers.filter { $0.sellerID == person.id }
            guard offers.allSatisfy({ $0.remaining == 0 && $0.proceeds == 0 }) else { return false }
            if !offers.isEmpty {
                guard stageMarketWorkInterruption(residentID: person.id) else { return false }
            } else if person.workedToday {
                var settlement = person.residentFarmSettlement ??
                    ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
                settlement.recordWork(day: world.day, skill: .trading, qualifies: true,
                                      workplaceID: job.buildingID, kind: .market)
                world.people[i].residentFarmSettlement = settlement
            }
            world.people[i].workedToday = false
        case .errand, .restaurant:
            return false
        }
        world.people[i].job = nil
        world.people[i].position = nil
        if let dailyCount {
            world.people[i].sameDayGatheringDay = world.day
            world.people[i].sameDayGatheringCount = dailyCount
        }
        return world.failure == nil
    }

    /// Old mid-day saves can lack a reliable count after an earlier job was
    /// replaced. Never infer zero when that history cannot be reconstructed.
    private func knownSameDayGatheringCount(_ person: World.Person, job: World.Job) -> Int? {
        if person.sameDayGatheringDay == world.day {
            guard let count = person.sameDayGatheringCount, count >= 0 else { return nil }
            return job.kind.objectKind == nil ? count : max(count, person.collectedToday)
        }
        let skills: [Skill] = [.woodGathering, .ironGathering, .stoneGathering, .hunting, .farming]
        if person.residentFarmSettlement?.skillWorkDay == world.day,
           person.residentFarmSettlement?.skillWork.contains(where: {
               $0.qualifiesForRoll && skills.contains($0.skill)
           }) == true { return nil }
        if job.kind.objectKind != nil {
            return person.collectedToday >= 0 ? person.collectedToday : nil
        }
        return !person.workedToday && person.collectedToday == 0 ? 0 : nil
    }

    /// A cheap over-approximation: if no ordinary candidate exists and the
    /// resident cannot build, no full staged preview could produce a job.
    private func mayHaveSameDayReplacement(_ person: World.Person, job: World.Job,
                                           houseIndex: Int, gatheringCount: Int?) -> Bool {
        if job.kind != .builder, skill(person, .buildingEfficiency) >= Balance.minimumWorkSkill {
            return true
        }
        let remaining = gatheringCount.map { max(0, Balance.objectsPerWorkday - $0) }
        let (candidates, _) = autonomousWorkCandidates(
            person: person, houseIndex: houseIndex, isSeller: true, hungry: false,
            decisionStrictness: { .friendly },
            gatheringObjectsNeeded: remaining ?? Balance.objectsPerWorkday,
            fullTaskFeasible: { kind, _ in
                kind != job.kind && (kind.objectKind == nil || (remaining ?? 0) > 0)
            },
            isBlocked: { kind, building in
                self.world.people.filter { self.replanOccupies($0, building.id) }.count >=
                    (kind == .market ? Balance.marketOfferSlots : Balance.workerCapacity(level: building.level))
            }
        )
        return candidates.contains { !$0.blocked }
    }

    private func validSameDayReplacement(_ i: Int, home: World.House) -> Bool {
        guard let next = world.people[i].job else { return false }
        if next.kind == .market {
            guard world.allMarketOffers.contains(where: {
                $0.sellerID == world.people[i].id && $0.remaining > 0
            }) else { return false }
        }
        guard let buildingID = next.buildingID else { return true }
        guard let site = replanSite(buildingID),
              let travel = residentTravelMinutes(from: home.position, to: site,
                                                 departingAt: world.minute),
              travel.isFinite, travel >= 0 else { return false }
        return Double(world.minute) + travel < Double(next.returnMinute)
    }

    /// D-971/D-972: after delivery, or when no job was assigned, try ordinary
    /// work. Retry only when the deterministic feasible-option preview changes.
    func replanUnproductiveGatherersAtHome() {
        guard world.workStateDay == world.day, world.minute >= Balance.workStartMinute,
              world.minute < Balance.dinnerMinute,
              !WorldCalendar.isFeastDay(day: world.day) else { return }
        if world.minute == Balance.workStartMinute {
            for i in world.people.indices where world.people[i].sameDayGatheringDay != world.day &&
                !hasOngoingSpecialWork(world.people[i]) {
                world.people[i].sameDayGatheringDay = world.day
                world.people[i].sameDayGatheringCount = max(0, world.people[i].collectedToday)
            }
        }
        let ids = world.people.map(\.id).sorted()
        for id in ids {
            guard let i = world.people.firstIndex(where: { $0.id == id }) else { continue }
            let person = world.people[i]
            guard !person.isDead, person.kind == .adult, person.pregnancyDueDay == nil,
                  person.divineSleeping != true, person.visitorReturningHome != true,
                  person.visitorDeferredWork == nil, person.visitorDeferredDinnerDay == nil,
                  person.workErrand == nil,
                  !hasOngoingSpecialWork(person), !isFairResidentBusy(id), !delayedBySlip(person),
                  person.journey == nil, person.residentBusTrip == nil, person.position == nil,
                  person.plannedBusDeparture == nil,
                  let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else { continue }
            guard person.job?.finished != false else { continue }
            if person.job == nil {
                guard !person.workedToday, person.collectedToday == 0,
                      person.schoolAttendedToday != true,
                      person.carriedAmount == 0, person.carriedResource == nil,
                      (person.carriedFoodInventory?.total ?? 0) == 0,
                      (person.carriedFruit?.total ?? 0) == 0,
                      (person.carriedWool ?? 0) == 0, person.carriedTools.isEmpty,
                      person.carriedBricks == 0, (person.carriedUpgradeWood ?? 0) == 0,
                      (person.carriedUpgradeIron ?? 0) == 0, (person.carriedCraftStone ?? 0) == 0,
                      (person.carriedFarmItems ?? []).isEmpty, (person.carriedProducts ?? []).isEmpty,
                      (person.carriedCraftOutputs ?? []).isEmpty,
                      (person.carriedVisitorGifts ?? []).isEmpty, person.marketPropertyBundles.isEmpty,
                      (person.residentFarmSettlement?.carriedFood ?? 0) == 0,
                      (person.residentFarmSettlement?.carriedMarketProceeds ?? 0) == 0,
                      (person.residentFarmSettlement?.carriedResources ?? []).isEmpty else { continue }
            }
            let job = person.job ?? World.Job(kind: .errand, buildingID: nil, skill: 0)
            let home = world.houses[h]

            let gatheringCount = knownSameDayGatheringCount(person, job: job)
            if person.job == nil, gatheringCount == 0, person.sameDayGatheringDay != world.day {
                world.people[i].sameDayGatheringDay = world.day
                world.people[i].sameDayGatheringCount = 0
            }
            let excludingGathering = gatheringCount.map { $0 >= Balance.objectsPerWorkday } ?? true
            guard mayHaveSameDayReplacement(person, job: job, houseIndex: h,
                                            gatheringCount: gatheringCount) else { continue }
            let preview = GameEngine(projecting: world)
            preview.world.rng = SplitMix64.derived(seed: world.seed, world.day, Int(truncatingIfNeeded: id))
            if person.job != nil, !preview.stageCompletedSameDayWork(i, job: job) { continue }
            preview.sameDayReplanOpportunityProbe = []
            var previewRescue: [ID: Bool] = [:]
            let previewGap = preview.replanResidentWithWageCheck(
                id, previous: Self.replanDescription(job), rescueDecisions: &previewRescue,
                partialDay: true, excludingKind: job.kind, excludingGathering: excludingGathering
            )
            var options = preview.sameDayReplanOpportunityProbe ?? []
            if previewGap == nil, preview.world.failure == nil,
               preview.validSameDayReplacement(i, home: home),
               let next = preview.world.people[i].job {
                options.append("selected:\(next.kind.rawValue):\(next.buildingID ?? 0)")
            } else {
                options.append("unavailable")
            }
            guard person.sameDayWorkReplanDay != world.day ||
                    person.sameDayWorkReplanPreviousKind != job.kind ||
                    person.sameDayWorkReplanOptions != options else { continue }
            world.people[i].sameDayWorkReplanDay = world.day
            world.people[i].sameDayWorkReplanPreviousKind = job.kind
            world.people[i].sameDayWorkReplanOptions = options
            let staged = GameEngine(projecting: world)
            if person.job != nil, !staged.stageCompletedSameDayWork(i, job: job) { continue }
            var rescueDecisions: [ID: Bool] = [:]
            guard staged.replanResidentWithWageCheck(
                id, previous: Self.replanDescription(job), rescueDecisions: &rescueDecisions,
                partialDay: true, excludingKind: job.kind, excludingGathering: excludingGathering
            ) == nil, staged.world.failure == nil,
               staged.validSameDayReplacement(i, home: home) else { continue }
            world = staged.world
        }
    }

    /// A seller chosen before today's market days were prepared is handled by
    /// `prepareMarketDay` at departure. Afterwards, add the seller to the
    /// prepared day as that preparation would have: reserve the offer (no
    /// offer means no job), keep D-434 offer order, then recompute the day's
    /// closing with D-354's `recalculateMarketClosing` and let the queen's
    /// already chosen trip be reassessed by the existing market-travel code.
    private func replanJoinPreparedMarketDay(_ i: Int) -> SameDayReplanningGap? {
        guard world.queenMarketTrip?.day == world.day else { return nil }
        guard let marketID = world.people[i].job?.buildingID,
              let market = world.buildings.first(where: { $0.id == marketID && $0.type == .market }),
              let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else {
            return .routeUnavailable
        }
        func prepared(_ offer: World.MarketOffer) -> Bool {
            world.people.contains {
                $0.id == offer.sellerID && !$0.isDead && $0.job?.kind == .market &&
                    $0.job?.buildingID == marketID && $0.job?.finished == false && $0.job?.divineMarket == nil
            }
        }
        func minutes(_ sellerID: ID) -> Double {
            world.people.first { $0.id == sellerID }
                .flatMap { seller in world.houses.first { $0.id == seller.homeID } }
                .flatMap { residentTravelMinutes(from: $0.position, to: market.position, departingAt: departureMinute) } ?? .infinity
        }
        let priorOffers = (world.marketDays ?? []).first(where: { $0.buildingID == marketID })?.offers
            .filter { offer in
                offer.remaining > 0 && world.people.contains {
                    $0.id == offer.sellerID && !$0.isDead &&
                        $0.job?.kind == .market && $0.job?.finished == false
                }
            } ?? []
        let priorHomes = priorOffers.compactMap { offer in
            world.people.first(where: { $0.id == offer.sellerID }).flatMap { seller in
                world.houses.first(where: { $0.id == seller.homeID })?.position
            }
        }
        guard priorHomes.count == priorOffers.count,
              let ownClose = marketCommonReturnDeparture(from: market.position,
                  homes: priorHomes + [home.position], earliest: max(world.minute, Balance.workStartMinute))
        else { return .routeUnavailable }
        guard let offer = reserveMarketOffer(for: i) else {
            world.people[i].job = nil
            return nil
        }
        var days = world.marketDays ?? []
        let d: Int
        if let existing = days.firstIndex(where: { $0.buildingID == marketID }) {
            d = existing
            if !days[d].offers.contains(where: prepared) {
                // Only returning or divine sellers so far: as in startJourneys,
                // the day is (re)opened by this seller.
                days[d].queenShoppingDone = false
                days[d].opened = false
                days[d].dynamicStalls = true
                days[d].closeMinute = ownClose
                replanQueenWindow(&days[d], market: market, close: ownClose)
            }
        } else {
            var day = World.MarketDay(buildingID: marketID, closeMinute: ownClose, offers: [])
            day.dynamicStalls = true
            replanQueenWindow(&day, market: market, close: ownClose)
            d = days.firstIndex { $0.buildingID > marketID } ?? days.count
            days.insert(day, at: d)
            if let active = world.activeMarketDay, active >= d { world.activeMarketDay = active + 1 }
        }
        let sellerID = world.people[i].id, own = minutes(sellerID)
        let at = days[d].offers.firstIndex { other in
            guard prepared(other) else { return false }
            let m = minutes(other.sellerID)
            return m == own ? other.sellerID > sellerID : m > own
        } ?? days[d].offers.count
        days[d].offers.insert(offer, at: at)
        // D-354 closing for the remaining sellers; returnMinute follows it.
        world.marketDays = days
        var day = days[d]
        recalculateMarketClosing(&day, market: market)
        world.marketDays?[d] = day
        // As in preparation: the last prepared market (by ID) with food sets
        // the fallback food price.
        let laterFood = (world.marketDays ?? []).contains { other in
            other.buildingID > marketID && other.offers.contains { $0.resource == .food }
        }
        if offer.resource == .food, !laterFood {
            world.lastFoodPrice = (world.marketDays ?? [])[d].offers.filter { $0.resource == .food }.map(\.price).min()
        }
        reconsiderFirstQueenMarket()
        return nil
    }

    /// The queen's visit window for a freshly built day, as in `prepareMarketDay`.
    private func replanQueenWindow(_ day: inout World.MarketDay, market: World.Building, close: Int) {
        day.queenArrival = nil
        day.queenReturn = nil
        guard let outward = route(world.main.position, market.position),
              let back = route(market.position, world.main.position),
              queenCanReachFirstMarket(close: close, outwardMinutes: Int(ceil(outward.minutes)),
                                       returnMinutes: Int(ceil(back.minutes))) else { return }
        day.queenArrival = close - Balance.queenArrivalBeforeClose
        day.queenReturn = close - Balance.queenShoppingBeforeClose + Int(ceil(back.minutes)) + Balance.bridgeTransitionMinutes
    }

    /// Before departure the ordinary 06:30 start sends the resident; later,
    /// the resident leaves now, as `startJourneys` would. Then the morning
    /// assignment event for a changed job.
    private func replanDepart(_ i: Int, home: GridPoint, previous: String, arrived: Bool = false) -> SameDayReplanningGap? {
        guard let job = world.people[i].job else { return nil }
        if arrived {
            // D-612: the resident is already out; walk on from the actual
            // position, never from home.
            if let buildingID = job.buildingID, world.people[i].position != replanSite(buildingID) {
                guard let site = replanSite(buildingID) else { return .routeUnavailable }
                send(i, to: site, purpose: .workplace)
                guard world.people[i].journey != nil || world.people[i].residentBusTrip != nil else { return .routeUnavailable }
            }
        } else if world.minute >= departureMinute {
            world.people[i].position = home
            if let buildingID = job.buildingID {
                guard let site = replanSite(buildingID) else { return .routeUnavailable }
                send(i, to: site, purpose: .workplace)
                guard world.people[i].journey != nil || world.people[i].residentBusTrip != nil ||
                    site == home else { return .routeUnavailable }
            }
        }
        guard Self.replanDescription(job) != previous else { return nil }
        var facts = [EventFact(key: "activity", text: job.kind.rawValue, number: nil, entityID: nil)]
        if let id = job.buildingID, let building = world.buildings.first(where: { $0.id == id }) {
            facts.append(EventFact(key: "building", text: building.name, number: nil, entityID: id))
        }
        emit(.jobOrStudyAssignment, severity: .low, person: world.people[i], skill: job.studySkill, details: facts)
        return nil
    }

    /// D-612: called when an ordinary resident arrives at a workplace. If the
    /// places there are taken (by a divine order or by residents already
    /// working), the arriving resident must not work over capacity and
    /// chooses another normal task from the actual position, with the same
    /// policy and full-task feasibility as D-592/D-593. Returns true when the
    /// resident was displaced and their job and journey were reset.
    func resolveWorkplaceArrival(_ i: Int, marketTime: Double? = nil) -> Bool {
        guard world.people.indices.contains(i), !world.people[i].isDead,
              let job = world.people[i].job, !job.finished, world.people[i].journey == nil,
              let position = world.people[i].position, let buildingID = job.buildingID,
              job.divineCraft == nil, job.divineGathering == nil, job.divineFarm == nil,
              job.divineMarket == nil, job.divineConstruction == nil, job.divineSchool == nil,
              job.visitorCraftOrder != true, job.visitorGatheringOrder != true,
              Self.replannableKinds.contains(job.kind) || job.kind == .builder || job.kind == .market ||
                job.kind == .teacher || job.kind == .student
        else { return false }
        let id = world.people[i].id
        // Only a place taken by an order (divine or visitor-issued) displaces
        // anyone; ordinary assignments never reach this path.
        let orderedHere = world.people.contains { other in
            guard other.id != id, !other.isDead, let o = other.job, o.buildingID == buildingID, !o.finished
            else { return false }
            return o.divineCraft != nil || o.divineGathering != nil || o.divineFarm != nil ||
                o.divineMarket != nil || o.divineConstruction != nil || o.divineSchool != nil ||
                o.visitorCraftOrder == true || o.visitorGatheringOrder == true
        }
        guard orderedHere || job.kind == .student else { return false }
        if job.kind == .teacher || job.kind == .student {
            guard let school = world.buildings.first(where: {
                $0.id == buildingID && $0.type == .school && $0.position == position
            }) else { return false }
            guard schoolArrivalDisplaced(world.people[i], school: school) else { return false }
            let staged = stagedArrivalSettlementEngine()
            // Pupil links to the displaced teacher must not continue to
            // signal a valid assigned counterpart.
            if job.kind == .student {
                for teacher in staged.world.people.indices where staged.world.people[teacher].job?.kind == .teacher {
                    staged.world.people[teacher].job?.pupils.removeAll { $0 == id }
                }
            }
            if let gap = staged.replanAtArrival(i, job: job) {
                world.simulationError = "Cannot replan arriving school resident \(id): \(gap)"
            } else {
                commitArrivalSettlementState(from: staged)
            }
            return true
        }
        let capacity: Int, occupancy: Int
        if job.kind == .market {
            guard let market = world.buildings.first(where: { $0.id == buildingID && $0.type == .market }),
                  market.position == position else { return false }
            capacity = Balance.marketOfferSlots
            // Market arrivals are decided only after the chronological
            // market-event refresh, not while other journeys are being moved.
            guard marketTime != nil else { return false }
            guard let day = (world.marketDays ?? []).first(where: { $0.buildingID == buildingID }),
                  let offer = day.offers.first(where: { $0.sellerID == id }) else {
                world.simulationError = "Missing reservation for arriving market seller \(id)."
                return true
            }
            guard offer.stall == nil else { return false }
            occupancy = divineMarketOccupancy(buildingID, excluding: id)
        } else if job.kind == .builder {
            guard let site = divineConstructionSites(excluding: id).first(where: { $0.projectID == buildingID }),
                  position == replanSite(buildingID) else { return false }
            capacity = site.capacity; occupancy = site.occupants
        } else {
            guard let building = world.buildings.first(where: { $0.id == buildingID }),
                  building.position == position else { return false }
            capacity = Balance.workerCapacity(level: building.level)
            occupancy = residentInstructionWorkplaceOccupancy(buildingID, excluding: id)
        }
        guard occupancy >= capacity else { return false }
        // Release a market seller's offer first: the stock and proceeds become
        // carried property. Without that, no safe outcome exists, and the
        // resident must still not work over capacity.
        let base = stagedArrivalSettlementEngine()
        if job.kind == .market {
            guard base.stageMarketWorkInterruption(residentID: id, asOf: marketTime) else {
                // Do not partially mutate the offer, job, or inventory. Stop
                // the simulation with the unresolved reservation intact.
                world.simulationError = "Cannot release arriving market seller \(id) after a divine order."
                return true
            }
        }
        let attempt = base.stagedArrivalSettlementEngine()
        if let gap = attempt.replanAtArrival(i, job: base.world.people[i].job ?? job) {
            // No safe alternative: keep what the interruption preserved, go
            // home, and surface the failure. Never work over capacity.
            commitArrivalSettlementState(from: base)
            if job.kind != .market, let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
               returnReplannedCraftReservation(job, houseIndex: h) {
                world.people[i].job = nil
            } else if job.kind == .market {
                world.people[i].job = nil
            } else {
                world.people[i].job?.finished = true
            }
            if let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
                send(i, to: home.position, purpose: .home)
            }
            world.simulationError = "Cannot replan arriving resident \(id) after a divine order: \(gap)"
        } else {
            commitArrivalSettlementState(from: attempt)
        }
        return true
    }

    /// D-603/D-613 school fallback, staged. The caller (school settlement)
    /// first records what was earned at school and clears the school job;
    /// this chooses another normal task from the resident's actual position
    /// with the autonomous policy and D-593 whole-task feasibility. The
    /// receiver is updated only after the isolated replan succeeds, so its
    /// caller can commit the resulting world and arrival state together.
    func stagedNormalTaskFromCurrentPosition(residentID: ID) -> Result<World, SameDayReplanningGap> {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }), !world.people[i].isDead,
              world.people[i].journey == nil, world.people[i].position != nil else {
            return .failure(.notInAssignmentOrder)
        }
        let staged = stagedArrivalSettlementEngine()
        let job = staged.world.people[i].job ?? World.Job(kind: .wood, buildingID: nil, skill: 0)
        if let gap = staged.replanAtArrival(i, job: job) { return .failure(gap) }
        commitArrivalSettlementState(from: staged)
        return .success(world)
    }

    private func replanAtArrival(_ i: Int, job: World.Job) -> SameDayReplanningGap? {
        guard let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              let position = world.people[i].position,
              returnReplannedCraftReservation(job, houseIndex: h) else { return .invalidReservation }
        let id = world.people[i].id, previous = Self.replanDescription(job)
        if world.people[i].kind == .child, job.kind == .student {
            // D-394: a child without a school place stays home rather than
            // entering the adult autonomous work selector.
            guard let path = route(position, world.houses[h].position) else { return .routeUnavailable }
            world.people[i].job?.finished = true
            world.people[i].job?.divineSchool = nil
            world.people[i].visitorReturningHome = true
            if path.points.count == 1 {
                world.people[i].journey = nil
                arriveHome(i, allowErrand: false)
            } else {
                world.people[i].journey = World.Journey(purpose: .home, points: path.points)
            }
            return nil
        }
        world.people[i].job = nil
        world.people[i].journey = nil
        var rescueDecisions: [ID: Bool] = [:]
        if let gap = replanResidentWithWageCheck(id, previous: previous, rescueDecisions: &rescueDecisions, origin: position) {
            return gap
        }
        if world.people[i].job == nil, let home = world.houses.first(where: { $0.id == world.people[i].homeID }) {
            // No whole task is feasible any more (D-593): go home.
            guard let path = route(position, home.position) else { return .routeUnavailable }
            var returningJob = job
            returningJob.finished = true
            returningJob.divineSchool = nil
            world.people[i].job = returningJob
            world.people[i].visitorReturningHome = true
            if path.points.count == 1 {
                arriveHome(i, allowErrand: false)
                guard world.failure == nil else { return .invalidReservation }
            } else {
                world.people[i].journey = World.Journey(purpose: .home, points: path.points)
            }
        }
        return nil
    }

    /// Return an unstarted autonomous craft reservation in full.
    private func returnReplannedCraftReservation(_ job: World.Job, houseIndex h: Int) -> Bool {
        guard [.craftWood, .craftIron, .craftStone].contains(job.kind) else { return true }
        guard let raw = job.reservedCraftInput, raw > 0 else { return false }
        if job.kind == .craftWood && job.skill > Balance.woodworkingNailThreshold && job.reservedNails == nil {
            return false
        }
        let nails = job.reservedNails ?? 0
        guard nails >= 0 else { return false }
        let current: Int
        switch job.kind {
        case .craftWood: current = world.houses[h].wood
        case .craftIron: current = world.houses[h].iron
        default: current = world.houses[h].stone
        }
        let (stock, overflow) = current.addingReportingOverflow(raw)
        let (newNails, nailsOverflow) = world.houses[h].nails.addingReportingOverflow(nails)
        guard !overflow, !nailsOverflow else { return false }
        switch job.kind {
        case .craftWood: world.houses[h].wood = stock
        case .craftIron: world.houses[h].iron = stock
        default: world.houses[h].stone = stock
        }
        world.houses[h].nails = newNails
        return true
    }
}
