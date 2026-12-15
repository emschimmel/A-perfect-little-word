/// The gathering tasks currently supported by the resident instruction engine.
/// Other work types are deliberately not represented as successful orders.
public enum ResidentGatheringInstruction: String, Codable, CaseIterable, Sendable {
    case wood, iron, stone, hunting, plants
}

public enum ResidentGatheringInstructionError: Error, Equatable, Sendable {
    case gameOver, simulationFailed, residentNotFound, residentDead, notAdult
    case householdNotFound, outsideSupportedTime, insufficientSkill, ineligible
    case noWorkplace, workplaceFull, insufficientObjects, routeUnavailable
    case unsupportedInterruption, invalidReservation, alternativeNotImplemented
}

public struct ResidentGatheringInstructionPlan: Equatable, Sendable {
    public let residentID: ID
    public let task: ResidentGatheringInstruction
    public let workplaceID: ID?
    public let returnedRawInput: Int
    public let returnedNails: Int
    public let deferredUntilTomorrow: Bool
}

extension ResidentGatheringInstruction {
    fileprivate init?(kind: World.WorkKind) {
        switch kind {
        case .wood: self = .wood
        case .iron: self = .iron
        case .stone: self = .stone
        case .hunting: self = .hunting
        case .plant: self = .plants
        default: return nil
        }
    }

    fileprivate var kind: World.WorkKind {
        switch self {
        case .wood: return .wood
        case .iron: return .iron
        case .stone: return .stone
        case .hunting: return .hunting
        case .plants: return .plant
        }
    }

    fileprivate var workplaceType: BuildingType? {
        switch self {
        case .wood: return .woodGathererOffice
        case .iron: return .ironGathererOffice
        case .stone: return .stoneGathererOffice
        case .hunting: return .huntingOffice
        case .plants: return nil
        }
    }
}

extension GameEngine {
    func executeDivineGatheringOrder(
        residentID: ID,
        task: ResidentGatheringInstruction,
        workplaceID: ID?
    ) -> Result<ResidentGatheringInstructionPlan, ResidentGatheringInstructionError> {
        switch residentGatheringPlan(
            residentID: residentID,
            task: task,
            divineOrder: true,
            forcedWorkplaceID: workplaceID
        ) {
        case .failure(let error):
            return .failure(error)
        case .success(let plan):
            applyGatheringPlan(plan)
            let i = plan.personIndex
            let now = (world.day - 1) * Balance.minutesPerDay + world.minute
            let cutoff = (world.day - 1) * Balance.minutesPerDay + Balance.dinnerMinute +
                (world.minute >= Balance.dinnerMinute ? Balance.minutesPerDay : 0)
            world.people[i].job?.divineGathering = .init(
                cutoff: cutoff,
                lateArrivalUnitAvailable: true
            )
            if world.gatherables.filter({ $0.kind == task.kind.objectKind }).isEmpty {
                finishDivineGathering(i, shortage: true)
            } else if world.people[i].journey == nil {
                // Work starts immediately only when there is no workplace or
                // the resident already occupies the selected workplace.
                let atWorkplace = plan.publicPlan.workplaceID.flatMap { id in
                    world.buildings.first { $0.id == id }?.position
                }.map { world.people[i].position == $0 } ?? (plan.publicPlan.workplaceID == nil)
                if atWorkplace { world.people[i].job?.divineGathering?.workStarted = true }
                startDivineGatheringUnit(i, now: now)
            }
            return .success(plan.publicPlan)
        }
    }

    /// D-587: an autonomous assignment does not reserve a place until work has
    /// actually begun. A divine order reserves its selected place immediately,
    /// including while its resident is travelling there.
    func residentInstructionWorkplaceOccupancy(_ buildingID: ID, excluding residentID: ID) -> Int {
        world.people.filter { person in
            guard person.id != residentID, !person.isDead,
                  let job = person.job, job.buildingID == buildingID,
                  job.kind != .student else { return false }
            return person.workedToday || job.visitorGatheringOrder == true ||
                job.visitorCraftOrder == true || job.divineCraft != nil ||
                (job.divineFarm != nil && !job.finished)
        }.count
    }

    func canInterruptUnstartedResidentWork(_ person: World.Person, job: World.Job) -> Bool {
        guard !person.workedToday, person.collectedToday == 0,
              person.schoolAttendedToday != true, person.carriedAmount == 0,
              person.carriedResource == nil, person.carriedTools.isEmpty,
              person.carriedBricks == 0, (person.carriedUpgradeWood ?? 0) == 0,
              (person.carriedUpgradeIron ?? 0) == 0, (person.carriedCraftStone ?? 0) == 0,
              (person.carriedFarmItems ?? []).isEmpty, (person.carriedProducts ?? []).isEmpty,
              (person.carriedVisitorGifts ?? []).isEmpty,
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == person.id }) else {
            return false
        }
        switch job.kind {
        case .teacher:
            return job.pupils.isEmpty
        case .student:
            return false
        case .farm:
            return (job.farmElapsedMinutes ?? Double(job.farmWorkMinutes ?? 0)) == 0 &&
                (job.farmCreditedOutput ?? 0) == 0
        case .errand:
            return person.journey == nil
        default:
            return true
        }
    }

    private struct ResidentGatheringPlan {
        let publicPlan: ResidentGatheringInstructionPlan
        let personIndex: Int
        let houseIndex: Int
        let job: World.Job
        let journey: World.Journey?
        let start: GridPoint
    }

    /// Validates without mutating state or consuming the saved random stream.
    /// This partial API does not yet implement autonomous alternatives.
    public func visitorGatheringWorkPreview(
        residentID: ID, task: ResidentGatheringInstruction
    ) -> Result<ResidentGatheringInstructionPlan, ResidentGatheringInstructionError> {
        return residentGatheringPlan(residentID: residentID, task: task).map(\.publicPlan)
    }

    /// Apply after the conversation closes (D-531). Supported orders replace
    /// an idle resident's task, an unfinished craft (D-579), or gathering
    /// while preserving already-earned output when its carried resource is
    /// compatible with the new gathering task (D-569).
    /// Unsupported interruptions and impossible orders fail atomically: this
    /// is not yet a complete implementation of D-527–D-530.
    @discardableResult
    public func visitorGatheringWork(
        residentID: ID, task: ResidentGatheringInstruction
    ) -> Result<ResidentGatheringInstructionPlan, ResidentGatheringInstructionError> {
        switch residentGatheringPlan(residentID: residentID, task: task) {
        case .failure(let error): return .failure(error)
        case .success(let plan):
            let i = plan.personIndex, h = plan.houseIndex
            if let old = world.people[i].job, !old.finished {
                switch old.kind {
                case .craftWood: world.houses[h].wood += plan.publicPlan.returnedRawInput
                case .craftIron: world.houses[h].iron += plan.publicPlan.returnedRawInput
                case .craftStone: world.houses[h].stone += plan.publicPlan.returnedRawInput
                default: break
                }
                world.houses[h].nails += plan.publicPlan.returnedNails
            }
            world.people[i].job = plan.job
            world.people[i].position = plan.start
            world.people[i].journey = plan.journey
            return .success(plan.publicPlan)
        }
    }

    /// Apply orders already present in older saved worlds. New orders must not
    /// defer: D-586 requires them to interrupt immediately.
    func applyDeferredResidentWorkOrders() {
        let craftOrders = world.people.compactMap { person -> (ID, World.WorkKind)? in
            guard let kind = person.visitorDeferredWork,
                  [.craftWood, .craftIron, .craftStone].contains(kind) else { return nil }
            return (person.id, kind)
        }
        for (residentID, kind) in craftOrders.sorted(by: { $0.0 < $1.0 }) {
            guard let index = world.people.firstIndex(where: { $0.id == residentID }) else { continue }
            world.people[index].visitorDeferredWork = nil
            // A failed request retains the already-selected autonomous job.
            _ = executeCraftOrder(residentID: residentID, kind: kind)
        }
        let residentOrders = world.people.compactMap { person -> (ID, ResidentGatheringInstruction)? in
            guard let kind = person.visitorDeferredWork,
                  let task = ResidentGatheringInstruction(kind: kind) else { return nil }
            return (person.id, task)
        }
        for (residentID, task) in residentOrders {
            guard let index = world.people.firstIndex(where: { $0.id == residentID }) else { continue }
            world.people[index].visitorDeferredWork = nil
            let autonomousJob = world.people[index].job
            switch residentGatheringPlan(
                residentID: residentID, task: task, replacingAutonomousAssignment: true
            ) {
            case .success(let plan):
                if let autonomousJob = autonomousJob, !autonomousJob.finished,
                   !returnAutonomousCraftReservation(autonomousJob, houseIndex: plan.houseIndex) {
                    world.simulationError =
                        "Cannot safely return craft materials for resident \(residentID)'s deferred work order."
                    continue
                }
                applyGatheringPlan(plan)
            case .failure:
                continue
            }
        }

    }

    private func returnAutonomousCraftReservation(_ job: World.Job, houseIndex: Int) -> Bool {
        guard houseIndex < world.houses.count else { return false }
        let current: Int
        switch job.kind {
        case .craftWood: current = world.houses[houseIndex].wood
        case .craftIron: current = world.houses[houseIndex].iron
        case .craftStone: current = world.houses[houseIndex].stone
        default: return true
        }
        guard let raw = job.reservedCraftInput, raw > 0 else { return false }
        let nails: Int
        if job.kind == .craftWood && job.skill > Balance.woodworkingNailThreshold {
            guard let reservedNails = job.reservedNails else { return false }
            nails = reservedNails
        } else {
            nails = job.reservedNails ?? 0
        }
        guard nails >= 0 else { return false }
        let (updated, overflow) = current.addingReportingOverflow(raw)
        let (updatedNails, nailsOverflow) = world.houses[houseIndex].nails.addingReportingOverflow(nails)
        guard !overflow, !nailsOverflow else { return false }
        switch job.kind {
        case .craftWood: world.houses[houseIndex].wood = updated
        case .craftIron: world.houses[houseIndex].iron = updated
        case .craftStone: world.houses[houseIndex].stone = updated
        default: break
        }
        world.houses[houseIndex].nails = updatedNails
        return true
    }

    private func applyGatheringPlan(_ plan: ResidentGatheringPlan) {
        let i = plan.personIndex, h = plan.houseIndex
        if let old = world.people[i].job, !old.finished {
            switch old.kind {
            case .craftWood: world.houses[h].wood += plan.publicPlan.returnedRawInput
            case .craftIron: world.houses[h].iron += plan.publicPlan.returnedRawInput
            case .craftStone: world.houses[h].stone += plan.publicPlan.returnedRawInput
            default: break
            }
            world.houses[h].nails += plan.publicPlan.returnedNails
        }
        world.people[i].job = plan.job
        world.people[i].position = plan.start
        world.people[i].journey = plan.journey
    }

    private func residentGatheringPlan(
        residentID: ID, task: ResidentGatheringInstruction,
        replacingAutonomousAssignment: Bool = false,
        divineOrder: Bool = false,
        forcedWorkplaceID: ID? = nil
    ) -> Result<ResidentGatheringPlan, ResidentGatheringInstructionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else { return .failure(.residentNotFound) }
        let person = world.people[i]
        guard !person.isDead else { return .failure(.residentDead) }
        guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else { return .failure(.householdNotFound) }
        guard divineOrder || (world.minute >= Balance.workStartMinute &&
                              world.minute < Balance.dinnerMinute) else {
            return .failure(.outsideSupportedTime)
        }
        let house = world.houses[h]
        let kind = task.kind
        let old = replacingAutonomousAssignment ? nil : person.job
        if old?.divineGathering != nil { return .failure(.unsupportedInterruption) }
        // The legacy refund path cannot settle a partially completed divine
        // craft order. Reject rather than discard its earned output.
        if old?.divineCraft != nil { return .failure(.unsupportedInterruption) }
        let compatibleGatheringOutput: Bool = {
            guard person.workedToday, person.collectedToday > 0,
                  person.collectedToday < Balance.objectsPerWorkday,
                  let collectedKind = person.collectedKind,
                  collectedKind.resource == kind.objectKind?.resource,
                  person.carriedResource == collectedKind.resource,
                  person.carriedAmount > 0,
                  person.productionToday?.allSatisfy({ $0.resource == collectedKind.resource }) != false,
                  old?.kind.objectKind?.resource == collectedKind.resource else { return false }
            return true
        }()
        // The current model ties carried goods, market proceeds, work rolls
        // and wages to the previous job. Do not lose or misattribute them.
        guard (!person.workedToday && person.collectedToday == 0) || compatibleGatheringOutput,
              person.schoolAttendedToday != true,
              compatibleGatheringOutput || (person.carriedAmount == 0 && person.carriedResource == nil),
              person.carriedTools.isEmpty, person.carriedBricks == 0,
              (person.carriedUpgradeWood ?? 0) == 0, (person.carriedUpgradeIron ?? 0) == 0,
              (person.carriedCraftStone ?? 0) == 0, (person.carriedFarmItems ?? []).isEmpty,
              (person.carriedProducts ?? []).isEmpty, (person.carriedVisitorGifts ?? []).isEmpty,
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == person.id }) else {
            return .failure(.unsupportedInterruption)
        }
        let isCraft = old.map { [.craftWood, .craftIron, .craftStone].contains($0.kind) } ?? false
        let isGathering = old?.kind.objectKind != nil
        if let old, !old.finished, !isCraft && !isGathering,
           !canInterruptUnstartedResidentWork(person, job: old) {
            return .failure(.unsupportedInterruption)
        }
        if let journey = person.journey {
            let autonomousWorkJourney = replacingAutonomousAssignment && journey.purpose == .workplace
            guard journey.purpose == .workplace || (isGathering &&
                    (journey.purpose == .target || journey.purpose == .exploration)),
                  autonomousWorkJourney || (old != nil && old?.finished == false) else {
                return .failure(.unsupportedInterruption)
            }
        }
        var raw = 0, nails = 0
        if let old, !old.finished, isCraft {
            // Legacy jobs may not describe their reservation. Do not invent it.
            guard let reserved = old.reservedCraftInput, reserved > 0 else {
                return .failure(.invalidReservation)
            }
            if old.kind == .craftWood && old.skill > Balance.woodworkingNailThreshold && old.reservedNails == nil {
                return .failure(.invalidReservation)
            }
            raw = reserved
            nails = old.reservedNails ?? 0
            guard raw >= 0, nails >= 0 else { return .failure(.invalidReservation) }
            let stock: Int
            switch old.kind {
            case .craftWood: stock = house.wood
            case .craftIron: stock = house.iron
            case .craftStone: stock = house.stone
            default: return .failure(.unsupportedInterruption)
            }
            guard !stock.addingReportingOverflow(raw).overflow,
                  !house.nails.addingReportingOverflow(nails).overflow else { return .failure(.invalidReservation) }
        }
        let level = skill(person, kind.skill)
        guard level >= 0 else { return .failure(.insufficientSkill) }
        guard let objectKind = kind.objectKind else { return .failure(.alternativeNotImplemented) }
        let objects = world.gatherables.filter {
            $0.kind == objectKind && (divineOrder || person.knownObjects.contains($0.id))
        }
            .sorted { $0.id < $1.id }
        let remainingObjects = Balance.objectsPerWorkday - person.collectedToday
        if !divineOrder {
            guard remainingObjects > 0, objects.count >= remainingObjects else {
                return .failure(.insufficientObjects)
            }
        }
        let start = person.position ?? house.position
        var reversePrefix: GridPoint?
        var reverseMinutes = 0.0
        if let journey = person.journey {
            guard person.position != nil, journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == start, journey.remainingOnEdge >= 0 else {
                return .failure(.unsupportedInterruption)
            }
            if journey.remainingOnEdge > 0 {
                guard let duration = world.routeTimes(journey).steps.first,
                      journey.remainingOnEdge <= duration else { return .failure(.unsupportedInterruption) }
                // D-595: turning back is a new route at the current pace.
                guard let reverse = world.currentPaceEdgeMinutes(duration - journey.remainingOnEdge,
                                                                 onCurrentEdgeOf: journey) else {
                    return .failure(.unsupportedInterruption)
                }
                reverseMinutes = reverse
                if reverseMinutes > 0 { reversePrefix = journey.points[journey.next] }
            }
        }
        let buildings: [World.Building?]
        if let type = task.workplaceType {
            let choices = world.buildings.filter {
                $0.type == type && (forcedWorkplaceID == nil || $0.id == forcedWorkplaceID)
            }.sorted { $0.id < $1.id }
            guard !choices.isEmpty else { return .failure(.noWorkplace) }
            let available = choices.filter { building in
                residentInstructionWorkplaceOccupancy(building.id, excluding: person.id) <
                    Balance.workerCapacity(level: building.level)
            }
            guard !available.isEmpty else { return .failure(.workplaceFull) }
            buildings = available.map { Optional($0) }
        } else {
            buildings = [nil]
        }
        let now = (world.day - 1) * Balance.minutesPerDay + world.minute
        let delay = max(0, (person.slipDelayUntil ?? now) - now)
        for building in buildings {
            let target = building?.position ?? start
            guard let outward = route(start, target) else { continue }
            // WorkDay advances whole minutes and begins each subsequent leg on
            // another tick. Count each leg the same way for one or two objects.
            func ticks(_ minutes: Double) -> Double {
                max(1, minutes.rounded(.up))
            }
            let workplaceTicks = outward.points.count > 1 || reversePrefix != nil
                ? ticks(reverseMinutes + outward.minutes) : 0
            let enoughTime = divineOrder || objects.contains { first in
                guard let firstRoute = route(target, first.position) else { return false }
                if remainingObjects == 1 {
                    guard let home = route(first.position, house.position) else { return false }
                    let required = workplaceTicks + ticks(firstRoute.minutes) + ticks(home.minutes)
                    return Double(world.minute + delay + Balance.gatheringMinutesPerObject) +
                        required <= Double(Balance.dinnerMinute)
                }
                return objects.contains { second in
                    guard first.id != second.id, let between = route(first.position, second.position),
                          let home = route(second.position, house.position) else { return false }
                    let required = workplaceTicks + ticks(firstRoute.minutes) +
                        ticks(between.minutes) + ticks(home.minutes)
                    return Double(world.minute + delay + Balance.gatheringMinutesPerObject * Balance.objectsPerWorkday)
                        + required <= Double(Balance.dinnerMinute)
                }
            }
            guard enoughTime else { continue }
            let plan = ResidentGatheringInstructionPlan(residentID: residentID, task: task,
                                                        workplaceID: building?.id, returnedRawInput: raw,
                                                        returnedNails: nails,
                                                        deferredUntilTomorrow: false)
            var journey = outward.points.count > 1 ? World.Journey(purpose: .workplace, points: outward.points) : nil
            if let reversePrefix {
                var reverse = World.Journey(purpose: .workplace, points: [reversePrefix] + outward.points)
                reverse.remainingOnEdge = reverseMinutes
                journey = reverse
            }
            // The daily tool allocator runs once per person and normally at
            // workplace arrival. It cannot safely reallocate after a prior job,
            // or before immediate gathering at the destination.
            if !divineOrder, let tool = toolKind(for: kind),
               person.toolAllocationDay == world.day || journey == nil,
               isGathering || person.tools.contains(where: { $0.kind == tool }) || house.tools.contains(tool) {
                return .failure(.unsupportedInterruption)
            }
            var job = World.Job(kind: kind, buildingID: building?.id, skill: level)
            job.visitorGatheringOrder = true
            return .success(ResidentGatheringPlan(publicPlan: plan, personIndex: i, houseIndex: h,
                                                   job: job, journey: journey, start: start))
        }
        return .failure(.routeUnavailable)
    }
}
