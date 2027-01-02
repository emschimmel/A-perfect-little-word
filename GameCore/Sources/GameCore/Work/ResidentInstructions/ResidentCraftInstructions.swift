import Foundation

public enum ResidentCraftInstruction: String, CaseIterable, Sendable {
    case wood, iron, stone

    var kind: World.WorkKind {
        switch self {
        case .wood: .craftWood
        case .iron: .craftIron
        case .stone: .craftStone
        }
    }

    fileprivate init?(kind: World.WorkKind) {
        switch kind {
        case .craftWood: self = .wood
        case .craftIron: self = .iron
        case .craftStone: self = .stone
        default: return nil
        }
    }
}

public struct ResidentCraftInstructionPlan: Sendable {
    public let residentID: ID
    public let task: ResidentCraftInstruction
    public let workplaceID: ID?
    public let returnedRawInput: Int
    public let returnedNails: Int
    public let deferredUntilTomorrow: Bool
    public let sentHomeForMaterialShortage: Bool

    var kind: World.WorkKind { task.kind }

    init(residentID: ID, task: ResidentCraftInstruction, workplaceID: ID?,
         returnedRawInput: Int, returnedNails: Int, deferredUntilTomorrow: Bool,
         sentHomeForMaterialShortage: Bool = false) {
        self.residentID = residentID
        self.task = task
        self.workplaceID = workplaceID
        self.returnedRawInput = returnedRawInput
        self.returnedNails = returnedNails
        self.deferredUntilTomorrow = deferredUntilTomorrow
        self.sentHomeForMaterialShortage = sentHomeForMaterialShortage
    }
}

extension GameEngine {
    struct DivineCraftInterruptionSettlement {
        let returnedRawInput: Int
        let returnedNails: Int
    }

    /// D-596. Stage on a disposable engine copy; the caller commits only after
    /// the replacement order or home route has also been validated.
    func interruptDivineCraft(
        residentIndex i: Int,
        allowIndependentCargo: Bool = false,
        allowHomewardJourney: Bool = false,
        allowAtHome: Bool = false
    ) -> DivineCraftInterruptionSettlement? {
        guard world.people.indices.contains(i),
              let job = world.people[i].job,
              let order = job.divineCraft,
              [.craftWood, .craftIron, .craftStone].contains(job.kind),
              !job.finished,
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID })
        else { return nil }
        let person = world.people[i]
        guard person.carriedAmount >= 0,
              (person.carriedAmount == 0 && person.carriedResource == nil) ||
                (person.carriedAmount > 0 && person.carriedResource == .luxury),
              person.carriedBricks >= 0, (person.carriedUpgradeWood ?? 0) >= 0,
              (person.carriedUpgradeIron ?? 0) >= 0, (person.carriedCraftStone ?? 0) >= 0,
              (person.carriedProducts ?? []).allSatisfy({ $0.quantity > 0 }),
              allowIndependentCargo || (person.carriedTools.isEmpty && person.carriedBricks == 0 &&
                (person.carriedUpgradeWood ?? 0) == 0 && (person.carriedUpgradeIron ?? 0) == 0 &&
                (person.carriedCraftStone ?? 0) == 0 && (person.carriedFarmItems ?? []).isEmpty &&
                (person.carriedProducts ?? []).isEmpty && person.carriedVisitorGifts?.isEmpty != false),
              person.carriedCraftOutputs?.allSatisfy({ Self.validCarriedCraftOutput($0) }) != false,
              person.collectedToday == 0, person.schoolAttendedToday != true,
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == person.id }),
              order.completedUnits >= 0,
              order.minutesRemaining >= 0,
              order.minutesRemaining <= Balance.residentCraftTaskMinutes,
              order.workedMinutes.map({ $0 >= 0 }) != false,
              order.creditedOutput.map({ $0 >= 0 }) != false,
              order.unavailableOutput.map({ $0 >= 0 }) != false,
              order.fairBonusOutput.map({ $0 >= 0 }) != false,
              job.output >= 0,
              let reservedRaw = job.reservedCraftInput, reservedRaw >= 0,
              job.kind != .craftWood || job.skill <= Balance.woodworkingNailThreshold ||
                job.reservedNails != nil
        else { return nil }

        let duration = Balance.residentCraftTaskMinutes
        let (completedMinutes, completedOverflow) =
            order.completedUnits.multipliedReportingOverflow(by: duration)
        guard !completedOverflow else { return nil }
        if let journey = person.journey {
            guard journey.purpose == .workplace ||
                    (allowHomewardJourney && journey.purpose == .home),
                  journey.next >= 1, journey.next < journey.points.count,
                  journey.points[journey.next - 1] == person.position,
                  journey.remainingOnEdge.isFinite, journey.remainingOnEdge >= 0,
                  let duration = world.routeTimes(journey).steps.first, duration.isFinite,
                  duration > 0, journey.remainingOnEdge <= duration else { return nil }
        } else {
            if allowAtHome {
                guard person.position == nil else { return nil }
            } else {
                guard let buildingID = job.buildingID,
                      let building = world.buildings.first(where: { $0.id == buildingID }),
                      person.position == building.position else { return nil }
            }
        }
        let partialMinutes = order.minutesRemaining > 0
            ? duration - order.minutesRemaining
            : 0
        let (workedMinutes, workedOverflow) = completedMinutes.addingReportingOverflow(partialMinutes)
        guard !workedOverflow,
              !Balance.craftingInputPerWorker.multipliedReportingOverflow(by: workedMinutes).overflow,
              !job.output.multipliedReportingOverflow(by: workedMinutes).overflow else { return nil }

        // The saved unit counter and remaining-unit clock describe actual
        // elapsed work. `workedMinutes` is retained for old-save decoding but
        // is not used to infer elapsed time.
        let rawNumerator = Balance.craftingInputPerWorker * workedMinutes
        let batchMinutes = Balance.visitorCraftingBatchMinutes
        let usedRaw = rawNumerator / batchMinutes +
            (rawNumerator % batchMinutes == 0 ? 0 : 1)
        let formulaOutput = job.output * workedMinutes / batchMinutes
        let creditedBase = order.moodWeightedMinutes == nil
            ? max(formulaOutput, order.creditedOutput ?? 0) : (order.creditedOutput ?? 0)
        let unavailable = order.unavailableOutput ?? 0
        guard unavailable <= creditedBase else { return nil }
        let (bonusAdjustedOutput, outputOverflow) =
            (creditedBase - unavailable).addingReportingOverflow(order.fairBonusOutput ?? 0)
        guard !outputOverflow else { return nil }
        let carriedOutput = person.carriedResource == .luxury ? person.carriedAmount : 0
        let earnedOutput = max(bonusAdjustedOutput, carriedOutput)
        let reservedNails = job.reservedNails ?? 0
        guard reservedNails >= 0,
              usedRaw <= reservedRaw else { return nil }
        let usedNails = job.kind == .craftWood &&
            job.skill > Balance.woodworkingNailThreshold ? earnedOutput : 0
        guard usedNails <= reservedNails else { return nil }
        let returnedRaw = reservedRaw - usedRaw
        let returnedNails = reservedNails - usedNails

        var house = world.houses[h]
        let (newNails, nailOverflow) = house.nails.addingReportingOverflow(returnedNails)
        guard !nailOverflow else { return nil }
        switch job.kind {
        case .craftWood:
            let (newStock, overflow) = house.wood.addingReportingOverflow(returnedRaw)
            guard !overflow else { return nil }
            house.wood = newStock
        case .craftIron:
            let (newStock, overflow) = house.iron.addingReportingOverflow(returnedRaw)
            guard !overflow else { return nil }
            house.iron = newStock
        case .craftStone:
            let (newStock, overflow) = house.stone.addingReportingOverflow(returnedRaw)
            guard !overflow else { return nil }
            house.stone = newStock
        default:
            return nil
        }
        house.nails = newNails

        var outputs = person.carriedCraftOutputs ?? []
        if earnedOutput > 0 {
            let output: World.CarriedCraftOutput
            if let item = job.productFarmItem {
                output = .farmItem(item, earnedOutput)
            } else if let tool = job.productTool {
                output = .tool(tool, earnedOutput)
            } else if let product = job.product {
                output = product == .bricks ? .bricks(earnedOutput) : .product(product, earnedOutput)
            } else if job.kind == .craftIron && job.skill >= Balance.nailsMinimumSkill {
                output = .product(.nails, earnedOutput)
            } else if job.kind == .craftStone && job.skill >= Balance.brickCraftMinimumSkill {
                output = .bricks(earnedOutput)
            } else {
                output = .goods(earnedOutput)
            }
            outputs.append(output)
        }

        var settlement = person.residentFarmSettlement ??
            ResidentFarmSettlement(carriedFood: 0, skillWorkDay: world.day, skillWork: [])
        guard settlement.carriedFood >= 0 else { return nil }
        if person.workedToday {
            settlement.recordWork(
                day: world.day, skill: job.kind.skill, qualifies: true,
                workplaceID: job.buildingID, kind: job.kind
            )
        } else if settlement.skillWorkDay != world.day {
            settlement.skillWorkDay = world.day
            settlement.skillWork = []
        }

        world.houses[h] = house
        world.people[i].carriedCraftOutputs = outputs
        world.people[i].carriedAmount = 0
        world.people[i].carriedResource = nil
        world.people[i].residentFarmSettlement = settlement
        world.people[i].workedToday = false
        world.people[i].job?.divineCraft = nil
        world.people[i].job?.reservedCraftInput = nil
        world.people[i].job?.reservedNails = nil
        return .init(returnedRawInput: returnedRaw, returnedNails: returnedNails)
    }

    static func validCarriedCraftOutput(_ output: World.CarriedCraftOutput) -> Bool {
        switch output {
        case .goods(let amount), .bricks(let amount): amount > 0
        case .farmItem(_, let amount), .tool(_, let amount), .product(_, let amount): amount > 0
        }
    }

    public func visitorCraftInstructionPreview(
        residentID: ID, task: ResidentCraftInstruction
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedInterruption)
        }
        return residentCraftWorkPreview(residentID: residentID, kind: task.kind)
    }

    @discardableResult
    public func visitorCraftInstruction(
        residentID: ID, task: ResidentCraftInstruction
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        if !world.gameOver, world.failure == nil, isFairResidentBusy(residentID) {
            return .failure(.unsupportedInterruption)
        }
        let result = residentCraftWork(residentID: residentID, kind: task.kind)
        if case .success = result {
            world.registerMoodPenalty(personID: residentID)
        }
        return result
    }

    private struct CraftOrder {
        let plan: ResidentCraftInstructionPlan
        let personIndex: Int
        let houseIndex: Int
        let house: World.House
        let job: World.Job
        let start: GridPoint
        let journey: World.Journey?
        let inputUnavailable: Bool
    }

    func residentCraftWorkPreview(
        residentID: ID, kind: World.WorkKind
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        if stageOrderInterruption(residentID: residentID) != nil {
            // Dry run on a disposable engine; the real world is untouched.
            let dry = residentInstructionPreviewCopy()
            let result = dry.executeCraftOrder(residentID: residentID, kind: kind)
            guard dry.world.failure == nil else { return .failure(.simulationFailed) }
            return result
        }
        return craftOrder(residentID: residentID, kind: kind).map(\.plan)
    }

    @discardableResult
    func residentCraftWork(
        residentID: ID, kind: World.WorkKind
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        return executeCraftOrder(residentID: residentID, kind: kind)
    }

    @discardableResult
    func executeCraftOrder(
        residentID: ID, kind: World.WorkKind, forcedWorkplaceID: ID? = nil
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        if let interruption = stageOrderInterruption(residentID: residentID) {
            guard case .success(let stage) = interruption else { return .failure(.unsupportedInterruption) }
            let result = stage.engine.executeCraftOrder(
                residentID: residentID, kind: kind, forcedWorkplaceID: forcedWorkplaceID)
            guard case .success(let plan) = result else { return result }
            guard stage.engine.world.failure == nil else { return .failure(.simulationFailed) }
            let (raw, rawOverflow) = plan.returnedRawInput.addingReportingOverflow(stage.returnedRawInput)
            let (nails, nailsOverflow) = plan.returnedNails.addingReportingOverflow(stage.returnedNails)
            guard !rawOverflow, !nailsOverflow else { return .failure(.simulationFailed) }
            world = stage.engine.world
            return .success(.init(residentID: plan.residentID, task: plan.task, workplaceID: plan.workplaceID,
                                  returnedRawInput: raw, returnedNails: nails,
                                  deferredUntilTomorrow: plan.deferredUntilTomorrow,
                                  sentHomeForMaterialShortage: plan.sentHomeForMaterialShortage))
        }
        switch craftOrder(residentID: residentID, kind: kind, forcedWorkplaceID: forcedWorkplaceID) {
        case .failure(let error): return .failure(error)
        case .success(let order):
            world.houses[order.houseIndex] = order.house
            world.people[order.personIndex].job = order.job
            world.people[order.personIndex].position =
                order.inputUnavailable && order.journey == nil ? nil : order.start
            world.people[order.personIndex].journey = order.journey
            world.people[order.personIndex].divineSleeping = order.inputUnavailable ? true : nil
            world.people[order.personIndex].visitorReturningHome =
                order.inputUnavailable && order.journey != nil ? true : nil
            world.people[order.personIndex].visitorDeferredDinnerDay = nil
            if order.inputUnavailable && order.journey == nil {
                world.people[order.personIndex].position = order.start
                world.people[order.personIndex].visitorReturningHome = true
                arriveHome(order.personIndex, allowErrand: false)
            }
            return .success(order.plan)
        }
    }

    private func craftOrder(
        residentID: ID, kind: World.WorkKind, forcedWorkplaceID: ID? = nil
    ) -> Result<CraftOrder, ResidentGatheringInstructionError> {
        let buildingType: BuildingType
        switch kind {
        case .craftWood: buildingType = .woodWorker
        case .craftIron: buildingType = .forge
        case .craftStone: buildingType = .stoneMasonry
        default: return .failure(.ineligible)
        }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let task = ResidentCraftInstruction(kind: kind) else { return .failure(.ineligible) }
        let context: (index: Int, person: World.Person, houseIndex: Int)
        switch residentInstructionContext(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let value): context = value
        }
        let i = context.index, person = context.person, h = context.houseIndex
        let level = skill(person, kind.skill)
        guard level >= 0 else { return .failure(.insufficientSkill) }
        let old = person.job
        guard !person.workedToday, person.collectedToday == 0,
              person.schoolAttendedToday != true, person.carriedAmount == 0, person.carriedResource == nil,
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
        if old?.divineGathering != nil { return .failure(.unsupportedInterruption) }
        if old?.divineCraft != nil { return .failure(.unsupportedInterruption) }
        if let old, !old.finished,
           ![.craftWood, .craftIron, .craftStone].contains(old.kind), old.kind.objectKind == nil,
           !canInterruptUnstartedResidentWork(person, job: old) {
            return .failure(.unsupportedInterruption)
        }
        let start = person.position ?? world.houses[h].position
        var reversePrefix: GridPoint?
        var reverseMinutes = 0.0
        if let journey = person.journey {
            guard old?.finished == false,
                  journey.purpose == .workplace ||
                    (old?.kind.objectKind != nil && (journey.purpose == .target || journey.purpose == .exploration)),
                  person.position != nil, journey.next >= 1, journey.next < journey.points.count,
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
        var house = world.houses[h]
        var raw = 0, nails = 0
        if let old, !old.finished, [.craftWood, .craftIron, .craftStone].contains(old.kind) {
            if stagingDivineCraftInterruption, old.divineCraft == nil,
               old.reservedCraftInput == nil, old.reservedNails == nil {
                // D-596 settlement already returned only the unused amount.
            } else {
                guard let reserved = old.reservedCraftInput, reserved > 0,
                      old.kind != .craftWood || old.skill <= Balance.woodworkingNailThreshold ||
                        old.reservedNails != nil else { return .failure(.invalidReservation) }
                raw = reserved
                nails = old.reservedNails ?? 0
                guard nails >= 0 else { return .failure(.invalidReservation) }
                let stock: Int
                switch old.kind {
                case .craftWood: stock = house.wood
                case .craftIron: stock = house.iron
                default: stock = house.stone
                }
                let (newStock, overflow) = stock.addingReportingOverflow(raw)
                let (newNails, nailsOverflow) = house.nails.addingReportingOverflow(nails)
                guard !overflow, !nailsOverflow else { return .failure(.invalidReservation) }
                switch old.kind {
                case .craftWood: house.wood = newStock
                case .craftIron: house.iron = newStock
                default: house.stone = newStock
                }
                house.nails = newNails
            }
        }
        let buildings = world.buildings.filter {
            $0.type == buildingType && (forcedWorkplaceID == nil || $0.id == forcedWorkplaceID)
        }.sorted { $0.id < $1.id }
        guard !buildings.isEmpty else { return .failure(.noWorkplace) }
        let available = buildings.filter { building in
            residentInstructionWorkplaceOccupancy(building.id, excluding: person.id) <
                Balance.workerCapacity(level: building.level)
        }
        guard !available.isEmpty else { return .failure(.workplaceFull) }
        for building in available {
            guard let outward = route(start, building.position),
                  let homeward = route(start, house.position),
                  route(building.position, house.position) != nil
            else { continue }
            let now = (world.day - 1) * Balance.minutesPerDay + world.minute
            // A level-zero divine crafter uses the level-one production rate;
            // product eligibility and the resident's actual skill remain unchanged.
            guard let output = WorkRules.output(.craft, effectiveSkill: max(level, Balance.minimumWorkSkill), buildingLevel: building.level,
                                                mainBuildingLevel: world.mainLevel) else { continue }
            let unitMinutes = Balance.residentCraftTaskMinutes
            let fullDay = Balance.visitorCraftingBatchMinutes
            let rawNeeded = (Balance.craftingInputPerWorker * unitMinutes + fullDay - 1) / fullDay
            let requiredNails = kind == .craftWood && level > Balance.woodworkingNailThreshold
                ? output * unitMinutes / fullDay : 0
            let stock: Int
            switch kind {
            case .craftWood: stock = house.wood
            case .craftIron: stock = house.iron
            default: stock = house.stone
            }
            let inputUnavailable = stock < rawNeeded || house.nails < requiredNails
            if !inputUnavailable {
                switch kind {
                case .craftWood:
                    house.wood -= rawNeeded
                    house.nails -= requiredNails
                case .craftIron:
                    house.iron -= rawNeeded
                default:
                    house.stone -= rawNeeded
                }
            }
            var job = World.Job(kind: kind, buildingID: building.id, skill: level)
            job.output = output
            job.reservedCraftInput = inputUnavailable ? nil : rawNeeded
            job.visitorCraftOrder = true
            if inputUnavailable {
                job.finished = true
            } else {
                job.divineCraft = .init(cutoff: now - world.minute + Balance.dinnerMinute +
                    (world.minute >= Balance.dinnerMinute ? Balance.minutesPerDay : 0))
                if kind == .craftWood { job.reservedNails = requiredNails }
            }
            let needsBricks = (upgradeShortfall(world.houses[h])?.bricks ?? 0) > 0 &&
                skill(person, .stoneWorking) >= Balance.brickCraftMinimumSkill
            // Product demand must not count the job being replaced as a
            // separate future producer. Keep preview and validation pure.
            let planner = GameEngine(world: world)
            planner.world.people[i].job = nil
            planner.world.houses[h] = house
            planner.selectCraftProduct(&job, needsBricks: needsBricks)
            if kind == .craftIron {
                planner.world.people[i].job = job
                planner.selectIronCraftTool(i)
                guard let selected = planner.world.people[i].job else { return .failure(.ineligible) }
                job = selected
            }
            let path = inputUnavailable ? homeward : outward
            let purpose: World.Journey.Purpose = inputUnavailable ? .home : .workplace
            var journey = path.points.count > 1 ? World.Journey(purpose: purpose, points: path.points) : nil
            if let reversePrefix {
                var reverse = World.Journey(purpose: purpose, points: [reversePrefix] + path.points)
                reverse.remainingOnEdge = reverseMinutes
                journey = reverse
            }
            let plan = ResidentCraftInstructionPlan(residentID: residentID, task: task, workplaceID: building.id,
                                                     returnedRawInput: raw, returnedNails: nails,
                                                     deferredUntilTomorrow: false,
                                                     sentHomeForMaterialShortage: inputUnavailable)
            return .success(.init(plan: plan, personIndex: i, houseIndex: h, house: house,
                                  job: job, start: start, journey: journey, inputUnavailable: inputUnavailable))
        }
        return .failure(.routeUnavailable)
    }
}
