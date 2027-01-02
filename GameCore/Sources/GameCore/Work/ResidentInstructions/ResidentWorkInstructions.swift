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

/// A started divine (or compatible autonomous gathering) activity that a new
/// resident work order replaces. Settlement happens on a disposable engine and
/// is committed only after the replacement order succeeded.
struct StagedOrderInterruption {
    let engine: GameEngine
    let returnedRawInput: Int
    let returnedNails: Int
}

extension GameEngine {
    /// Once today's settlement exists, actual work records its skill and
    /// workplace at the time it happens. `workedToday` can instead reflect an
    /// earlier job, so replaying the completed job here could overwrite the
    /// last actual workplace or invent a roll for an unworked assignment.
    private func preserveCompletedWorkSkill(_ i: Int, job: World.Job) {
        let person = world.people[i]
        guard person.workedToday,
              person.residentFarmSettlement?.skillWorkDay != world.day else { return }
        if let kind = job.kind.objectKind {
            // Gathering qualifies only after collecting an object (D-68),
            // not merely after spending time on an interrupted work unit.
            guard person.collectedToday > 0, person.collectedKind == kind else { return }
        }
        guard job.kind != .student, job.kind != .errand else { return }
        var settlement = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        let workedSkill = person.collectedKind?.skill ?? job.kind.skill
        settlement.recordWork(day: world.day, skill: workedSkill, qualifies: true,
                              workplaceID: job.buildingID, kind: job.kind)
        world.people[i].residentFarmSettlement = settlement
    }

    /// A completed ordinary job remains on a resident after arrival home.
    /// Preserve its pending day-end skill roll before a new order replaces it.
    /// Output has already been physically delivered by arriveHome.
    func stageCompletedHomeWorkInterruption(residentID: ID) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job, job.finished,
              !world.people[i].isDead, world.people[i].journey == nil,
              let home = world.houses.first(where: { $0.id == world.people[i].homeID }),
              world.people[i].position == nil || world.people[i].position == home.position,
              job.divineGathering == nil, job.divineFarm == nil, job.divineCraft == nil,
              job.divineConstruction == nil, job.divineSchool == nil,
              job.reservedCraftInput == nil, job.reservedNails == nil,
              world.workStateDay == world.day else { return false }
        let person = world.people[i]
        guard person.collectedToday >= 0,
              person.collectedToday == 0 || (person.workedToday && person.collectedKind != nil),
              job.kind.objectKind != nil || job.kind == .farm ||
                [.craftWood, .craftIron, .craftStone].contains(job.kind),
              !world.allMarketOffers.contains(where: { $0.sellerID == residentID })
        else { return false }

        preserveCompletedWorkSkill(i, job: job)
        world.people[i].workedToday = false
        world.people[i].collectedToday = 0
        world.people[i].collectedKind = nil
        world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
        return true
    }

    /// Cancel an outbound shopping or egg-collection trip before arrival.
    /// No purchase or collection has occurred; carried property stays with
    /// the resident. The caller stages the replacement on an isolated engine.
    func stageOutboundErrandInterruption(residentID: ID) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else { return false }
        // A seller may have returned, settled the offer, and then left for
        // the coop. Remove only an already-empty offer on a disposable copy;
        // restore the actual errand edge before planning the replacement.
        if world.people[i].job?.kind == .market, world.people[i].job?.finished == true {
            let offers = world.allMarketOffers.filter { $0.sellerID == residentID }
            if !offers.isEmpty {
                guard offers.count == 1, offers.allSatisfy({
                    $0.remaining == 0 && $0.proceeds == 0
                }) else { return false }
                let staged = GameEngine(world: world)
                staged.world = world
                let journey = staged.world.people[i].journey
                let position = staged.world.people[i].position
                let gifts = staged.world.people[i].carriedVisitorGifts
                let attended = staged.world.people[i].schoolAttendedToday
                staged.world.people[i].journey = nil
                staged.world.people[i].position = nil
                staged.world.people[i].carriedVisitorGifts = nil
                staged.world.people[i].schoolAttendedToday = false
                guard staged.stageMarketWorkInterruption(residentID: residentID),
                      staged.world.failure == nil else { return false }
                staged.world.people[i].journey = journey
                staged.world.people[i].position = position
                staged.world.people[i].carriedVisitorGifts = gifts
                staged.world.people[i].schoolAttendedToday = attended
                world = staged.world
            }
        }
        let person = world.people[i]
        guard let journey = person.journey, [.shopping, .eggs].contains(journey.purpose),
              person.visitorReturningHome != true, person.position != nil,
              journey.next >= 1, journey.next < journey.points.count,
              journey.points[journey.next - 1] == person.position,
              journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
              let duration = world.routeTimes(journey).steps.first, duration.isFinite,
              duration > 0, journey.remainingOnEdge <= duration,
              person.collectedToday >= 0,
              person.collectedToday == 0 || (person.workedToday && person.collectedKind != nil),
              !world.allMarketOffers.contains(where: { $0.sellerID == residentID }),
              person.job?.reservedCraftInput == nil, person.job?.reservedNails == nil
        else { return false }
        if let job = person.job {
            if let trip = person.workErrandState {
                // D-956/D-965: only an ordinary builder's outbound egg trip
                // can be normalized here; other active work keeps its guards.
                guard trip.day == world.day, trip.phase == .toCoop,
                      trip.jobKind == .builder, job.kind == .builder,
                      trip.workplaceID == job.buildingID, !job.finished,
                      job.divineConstruction == nil,
                      stageOrdinaryBuilderInterruption(residentID: residentID) else { return false }
                world.people[i].workErrand = nil
            } else {
                // Both errand routes normally leave a completed job in place; a
                // bare errand has no production or reservation of its own.
                guard job.finished || (job.kind == .errand && !person.workedToday &&
                                       person.collectedToday == 0) else { return false }
                if person.workedToday {
                    guard world.workStateDay == world.day, job.kind != .errand else { return false }
                    if job.kind == .builder {
                        guard job.divineConstruction == nil,
                              stageOrdinaryBuilderInterruption(residentID: residentID) else { return false }
                    } else {
                        if job.kind == .teacher {
                            recordEarnedFoodWageClaim(personID: residentID, deferredUntilNextDay: false)
                            guard world.failure == nil else { return false }
                        }
                        preserveCompletedWorkSkill(i, job: job)
                        world.people[i].workedToday = false
                    }
                }
            }
        } else if person.workedToday || person.collectedToday != 0 {
            return false
        }
        world.people[i].collectedToday = 0
        world.people[i].collectedKind = nil
        world.people[i].job = World.Job(kind: .wood, buildingID: nil, skill: 0)
        world.people[i].journey?.purpose = .workplace
        return true
    }

    /// Completed craft output remains owned by the carrier until home arrival,
    /// including when the return crosses midnight and workedToday was reset.
    func retainReturningCompletedCraft(_ i: Int) -> Bool {
        let person = world.people[i]
        guard let job = person.job, job.divineCraft == nil,
              [.craftWood, .craftIron, .craftStone].contains(job.kind),
              person.journey?.purpose == .home,
              job.reservedCraftInput == nil, job.reservedNails == nil,
              person.carriedResource == .luxury, person.carriedAmount > 0,
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false
        else { return false }
        let amount = person.carriedAmount
        let output: World.CarriedCraftOutput
        if let item = job.productFarmItem {
            output = .farmItem(item, amount)
        } else if let tool = job.productTool {
            output = .tool(tool, amount)
        } else if let product = job.product {
            output = product == .bricks ? .bricks(amount) : .product(product, amount)
        } else if job.kind == .craftIron && job.skill >= Balance.nailsMinimumSkill {
            output = .product(.nails, amount)
        } else if job.kind == .craftStone && job.skill >= Balance.brickCraftMinimumSkill {
            output = .bricks(amount)
        } else {
            output = .goods(amount)
        }
        if person.workedToday {
            guard world.workStateDay == world.day else { return false }
            var settlement = person.residentFarmSettlement ??
                ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
            settlement.recordWork(day: world.day, skill: job.kind.skill, qualifies: true,
                                  workplaceID: job.buildingID, kind: job.kind)
            world.people[i].residentFarmSettlement = settlement
        }
        world.people[i].carriedCraftOutputs = (person.carriedCraftOutputs ?? []) + [output]
        world.people[i].carriedResource = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedFoodInventory = nil
        world.people[i].workedToday = false
        world.people[i].job = World.Job(kind: job.kind, buildingID: job.buildingID, skill: job.skill)
        return true
    }

    /// nil: the resident has no started activity needing settlement. `.failure`:
    /// such an activity exists but cannot be settled safely (nothing changed).
    func stageOrderInterruption(residentID: ID, allowIndependentCargo: Bool = false) -> Result<StagedOrderInterruption, ResidentWorkInstructionError>? {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job else { return nil }
        let person = world.people[i]
        let startedGathering = job.kind.objectKind != nil && !job.finished &&
            person.workedToday && person.collectedToday > 0
        let ordinary = ordinaryStartedWorkNeedsSettlement(person, job: job)
        guard job.divineFarm != nil || job.divineGathering != nil ||
                job.divineCraft != nil || startedGathering || ordinary else { return nil }
        let staged = GameEngine(world: world)
        staged.world = world
        var raw = 0, nails = 0
        if ordinary {
            // D-569: earned output is kept; D-579: unfinished craft input is
            // returned by the replacement order's existing reservation path.
            guard staged.stageOrdinaryWorkInterruption(residentID: residentID, allowIndependentCargo: allowIndependentCargo) else {
                return .failure(.unsupportedInterruption)
            }
            if job.kind == .farm { staged.stagingFarmInterruption = true }
            else { staged.stagingDivineCraftInterruption = true }
        } else if job.divineFarm != nil {
            guard staged.stageFarmInterruption(residentID: residentID, allowIndependentCargo: allowIndependentCargo) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingFarmInterruption = true
        } else if job.divineGathering != nil || startedGathering {
            guard staged.stageGatheringInterruption(residentID: residentID, allowIndependentCargo: allowIndependentCargo) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingGatheringInterruption = true
        } else {
            guard let settlement = staged.interruptDivineCraft(residentIndex: i, allowIndependentCargo: allowIndependentCargo) else {
                return .failure(.unsupportedInterruption)
            }
            raw = settlement.returnedRawInput
            nails = settlement.returnedNails
            staged.stagingDivineCraftInterruption = true
        }
        return .success(.init(engine: staged, returnedRawInput: raw, returnedNails: nails))
    }
}

extension GameEngine {
    /// A started ordinary farm task (credited minutes or output being carried
    /// home) or an ordinary craft whose finished output is being carried home.
    /// An in-progress ordinary craft is not included: D-579 returns its whole
    /// reservation through the replacement order itself.
    func ordinaryStartedWorkNeedsSettlement(_ person: World.Person, job: World.Job) -> Bool {
        // `job.finished` is set only once the resident has arrived home and
        // delivered (arriveHome); a resident still walking home carrying output
        // has finished == false, so this guard excludes only delivered work.
        guard !job.finished, job.divineFarm == nil, job.divineCraft == nil,
              job.divineGathering == nil, job.divineMarket == nil, job.divineConstruction == nil,
              job.divineSchool == nil, job.visitorCraftOrder != true, job.visitorGatheringOrder != true,
              !person.isDead else { return false }
        if job.kind == .farm {
            let elapsed = job.farmElapsedMinutes ?? Double(job.farmWorkMinutes ?? 0)
            return elapsed > 0 || (job.farmCreditedOutput ?? 0) > 0 ||
                (person.journey?.purpose == .home && person.workedToday)
        }
        if [.craftWood, .craftIron, .craftStone].contains(job.kind) {
            return person.journey?.purpose == .home && person.workedToday &&
                person.carriedResource == .luxury && person.carriedAmount > 0
        }
        return false
    }

    /// Settles an ordinary farm/craft activity on a disposable engine without
    /// losing earned output, carried property or skill-work history (D-569,
    /// D-594). The caller commits only together with the replacement order.
    func stageOrdinaryWorkInterruption(residentID: ID, allowIndependentCargo: Bool = false) -> Bool {
        guard let i = world.people.firstIndex(where: { $0.id == residentID }),
              let job = world.people[i].job,
              ordinaryStartedWorkNeedsSettlement(world.people[i], job: job),
              let home = world.houses.first(where: { $0.id == world.people[i].homeID }) else { return false }
        let person = world.people[i]
        let isFarm = job.kind == .farm
        guard person.collectedToday == 0, person.schoolAttendedToday != true,
              person.carriedAmount >= 0,
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              allowIndependentCargo || (person.carriedTools.isEmpty && person.carriedBricks == 0 &&
                (person.carriedUpgradeWood ?? 0) == 0 && (person.carriedUpgradeIron ?? 0) == 0 &&
                (person.carriedCraftStone ?? 0) == 0 && (person.carriedFarmItems ?? []).isEmpty &&
                (person.carriedProducts ?? []).isEmpty && (person.carriedVisitorGifts ?? []).isEmpty),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              person.position != nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == residentID }) else { return false }
        if isFarm {
            guard (person.carriedAmount == 0 && person.carriedResource == nil) ||
                    person.carriedResource == .food else { return false }
        } else {
            guard person.carriedResource == .luxury, person.carriedAmount > 0 else { return false }
        }
        var settlement = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        guard settlement.carriedFood >= 0 else { return false }
        var outputs = person.carriedCraftOutputs ?? []
        if isFarm {
            let previousFood = settlement.carriedFood
            let (food, overflow) = settlement.carriedFood.addingReportingOverflow(person.carriedAmount)
            guard !overflow else { return false }
            var foods = (settlement.carriedFoodInventory ?? .distributed(previousFood))
                .reconciled(to: previousFood)
            guard let carried = carriedFoodInventory(for: i),
                  foods?.add(carried) == true,
                  let reconciledFoods = foods?.reconciled(to: food) else { return false }
            settlement.carriedFood = food
            settlement.carriedFoodInventory = reconciledFoods
        } else {
            let amount = person.carriedAmount
            if let item = job.productFarmItem {
                outputs.append(.farmItem(item, amount))
            } else if let tool = job.productTool {
                outputs.append(.tool(tool, amount))
            } else if let product = job.product {
                outputs.append(product == .bricks ? .bricks(amount) : .product(product, amount))
            } else if job.kind == .craftIron && job.skill >= Balance.nailsMinimumSkill {
                outputs.append(.product(.nails, amount))
            } else if job.kind == .craftStone && job.skill >= Balance.brickCraftMinimumSkill {
                outputs.append(.bricks(amount))
            } else {
                outputs.append(.goods(amount))
            }
        }
        // The work was actually done; keep its D-594 skill-roll attribution.
        settlement.recordWork(day: world.day, skill: job.kind.skill, qualifies: true,
                              workplaceID: job.buildingID, kind: job.kind)
        if let journey = person.journey {
            guard person.position != nil, journey.purpose == .home || journey.purpose == .workplace,
                  journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == person.position,
                  journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                  let duration = world.routeTimes(journey).steps.first, duration.isFinite,
                  duration > 0, journey.remainingOnEdge <= duration else { return false }
            world.people[i].journey?.purpose = .workplace
        }
        world.people[i].residentFarmSettlement = settlement
        world.people[i].carriedCraftOutputs = outputs.isEmpty ? person.carriedCraftOutputs : outputs
        world.people[i].carriedResource = nil
        world.people[i].carriedAmount = 0
        world.people[i].carriedFoodInventory = nil
        world.people[i].workedToday = false
        world.people[i].visitorReturningHome = nil
        world.people[i].divineSleeping = nil
        world.people[i].position = person.position ?? home.position
        if isFarm {
            // Farm output already credited stays in the farm's stock.
            world.people[i].job = World.Job(kind: .farm, buildingID: job.buildingID, skill: job.skill)
        } else {
            // Output is now carried property and the reservation was consumed
            // by the finished work: a clean, unreserved craft job remains so
            // the replacement order neither returns materials a second time
            // nor re-stages this activity (its condition no longer holds).
            world.people[i].job = World.Job(kind: job.kind, buildingID: job.buildingID, skill: job.skill)
        }
        return true
    }

    func executeDivineGatheringOrder(
        residentID: ID,
        task: ResidentGatheringInstruction,
        workplaceID: ID?
    ) -> Result<ResidentGatheringInstructionPlan, ResidentGatheringInstructionError> {
        // Replace a started divine/gathering/farm/craft activity atomically on a
        // disposable engine (D-569/D-596); commit only with the new order.
        if let interruption = stageOrderInterruption(residentID: residentID) {
            guard case .success(let stage) = interruption else { return .failure(.unsupportedInterruption) }
            let result = stage.engine.executeDivineGatheringOrder(
                residentID: residentID, task: task, workplaceID: workplaceID)
            guard case .success(let plan) = result else { return result }
            guard stage.engine.world.failure == nil else { return .failure(.simulationFailed) }
            let (raw, rawOverflow) = plan.returnedRawInput.addingReportingOverflow(stage.returnedRawInput)
            let (nails, nailsOverflow) = plan.returnedNails.addingReportingOverflow(stage.returnedNails)
            guard !rawOverflow, !nailsOverflow else { return .failure(.simulationFailed) }
            world = stage.engine.world
            return .success(.init(residentID: plan.residentID, task: plan.task, workplaceID: plan.workplaceID,
                                  returnedRawInput: raw, returnedNails: nails,
                                  deferredUntilTomorrow: plan.deferredUntilTomorrow))
        }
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
            world.people[i].divineSleeping = nil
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
                  job.kind != .student, !job.finished,
                  person.journey?.purpose != .home else { return false }
            if job.divineGathering != nil || job.divineCraft != nil || job.divineFarm != nil {
                return true
            }
            if job.visitorGatheringOrder == true || job.visitorCraftOrder == true {
                return true
            }
            if person.workedToday { return true }
            guard person.journey == nil, let position = person.position else { return false }
            return world.buildings.contains { $0.id == buildingID && $0.position == position }
        }.count
    }

    func canInterruptUnstartedResidentWork(_ person: World.Person, job: World.Job) -> Bool {
        guard !person.workedToday, person.collectedToday == 0,
              person.schoolAttendedToday != true, person.carriedAmount == 0,
              person.carriedResource == nil,
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              stagingSchoolInterruption || (person.carriedTools.isEmpty &&
                person.carriedBricks == 0 && (person.carriedUpgradeWood ?? 0) == 0 &&
                (person.carriedUpgradeIron ?? 0) == 0 && (person.carriedCraftStone ?? 0) == 0 &&
                (person.carriedFarmItems ?? []).isEmpty && (person.carriedProducts ?? []).isEmpty &&
                (person.carriedVisitorGifts ?? []).isEmpty),
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == person.id }) else {
            return false
        }
        switch job.kind {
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
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedInterruption)
        }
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
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedInterruption)
        }
        switch residentGatheringPlan(residentID: residentID, task: task) {
        case .failure(let error): return .failure(error)
        case .success(let plan):
            applyGatheringPlan(plan)
            world.registerMoodPenalty(personID: residentID)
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
        let context: (index: Int, person: World.Person, houseIndex: Int)
        switch residentInstructionContext(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let value): context = value
        }
        let i = context.index, person = context.person, h = context.houseIndex
        guard divineOrder || (world.minute >= Balance.workStartMinute &&
                              world.minute < Balance.dinnerMinute) else {
            return .failure(.outsideSupportedTime)
        }
        let house = world.houses[h]
        let kind = task.kind
        let old = replacingAutonomousAssignment ? nil : person.job
        if old?.divineGathering != nil { return .failure(.unsupportedInterruption) }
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
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              stagingSchoolInterruption || (person.carriedTools.isEmpty && person.carriedBricks == 0 &&
                (person.carriedUpgradeWood ?? 0) == 0 && (person.carriedUpgradeIron ?? 0) == 0 &&
                (person.carriedCraftStone ?? 0) == 0 && (person.carriedFarmItems ?? []).isEmpty &&
                (person.carriedProducts ?? []).isEmpty && (person.carriedVisitorGifts ?? []).isEmpty),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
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
            if !(stagingDivineCraftInterruption && old.reservedCraftInput == nil && old.reservedNails == nil) {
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
            let outwardTravel = residentTravelMinutes(from: start, to: target, departingAt: world.minute) ?? outward.minutes
            // WorkDay advances whole minutes and begins each subsequent leg on
            // another tick. Count each leg the same way for one or two objects.
            func ticks(_ minutes: Double) -> Double {
                max(1, minutes.rounded(.up))
            }
            let workplaceTicks = outward.points.count > 1 || reversePrefix != nil
                ? ticks(reverseMinutes + outwardTravel) : 0
            let enoughTime = divineOrder || objects.contains { first in
                let firstMinutes = residentTravelMinutes(from: target, to: first.position, departingAt: world.minute) ?? route(target, first.position)?.minutes
                guard let firstMinutes else { return false }
                if remainingObjects == 1 {
                    let homeMinutes = residentTravelMinutes(from: first.position, to: house.position, departingAt: world.minute) ?? route(first.position, house.position)?.minutes
                    guard let homeMinutes else { return false }
                    let required = workplaceTicks + ticks(firstMinutes) + ticks(homeMinutes)
                    return Double(world.minute + delay + Balance.gatheringMinutesPerObject) +
                        required <= Double(Balance.dinnerMinute)
                }
                return objects.contains { second in
                    guard first.id != second.id else { return false }
                    let betweenMinutes = residentTravelMinutes(from: first.position, to: second.position, departingAt: world.minute) ?? route(first.position, second.position)?.minutes
                    let homeMinutes = residentTravelMinutes(from: second.position, to: house.position, departingAt: world.minute) ?? route(second.position, house.position)?.minutes
                    guard let betweenMinutes, let homeMinutes else { return false }
                    let required = workplaceTicks + ticks(firstMinutes) +
                        ticks(betweenMinutes) + ticks(homeMinutes)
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
