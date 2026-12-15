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
    public func visitorCraftInstructionPreview(
        residentID: ID, task: ResidentCraftInstruction
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        residentCraftWorkPreview(residentID: residentID, kind: task.kind)
    }

    @discardableResult
    public func visitorCraftInstruction(
        residentID: ID, task: ResidentCraftInstruction
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        residentCraftWork(residentID: residentID, kind: task.kind)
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
        if world.people.first(where: { $0.id == residentID })?.job?.divineFarm != nil {
            let staged = GameEngine(world: world)
            staged.world = world
            guard staged.stageFarmInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingFarmInterruption = true
            let result = staged.executeCraftOrder(residentID: residentID, kind: kind)
            guard staged.world.failure == nil else { return .failure(.simulationFailed) }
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
        if world.people.first(where: { $0.id == residentID })?.job?.divineFarm != nil {
            let staged = GameEngine(world: world)
            staged.world = world
            guard staged.stageFarmInterruption(residentID: residentID) else {
                return .failure(.unsupportedInterruption)
            }
            staged.stagingFarmInterruption = true
            let result = staged.executeCraftOrder(residentID: residentID, kind: kind, forcedWorkplaceID: forcedWorkplaceID)
            guard case .success = result else { return result }
            guard staged.world.failure == nil else { return .failure(.simulationFailed) }
            world = staged.world
            return result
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
            if order.inputUnavailable && order.journey == nil &&
                world.people[order.personIndex].residentFarmSettlement != nil {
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
        guard let i = world.people.firstIndex(where: { $0.id == residentID }) else { return .failure(.residentNotFound) }
        let person = world.people[i]
        guard !person.isDead else { return .failure(.residentDead) }
        guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else { return .failure(.householdNotFound) }
        let level = skill(person, kind.skill)
        guard level >= 0 else { return .failure(.insufficientSkill) }
        guard !person.workedToday, person.collectedToday == 0,
              person.schoolAttendedToday != true, person.carriedAmount == 0, person.carriedResource == nil,
              person.carriedTools.isEmpty, person.carriedBricks == 0,
              (person.carriedUpgradeWood ?? 0) == 0, (person.carriedUpgradeIron ?? 0) == 0,
              (person.carriedCraftStone ?? 0) == 0, (person.carriedFarmItems ?? []).isEmpty,
              (person.carriedProducts ?? []).isEmpty, (person.carriedVisitorGifts ?? []).isEmpty,
              person.visitorReturningHome != true, person.visitorDeferredDinnerDay == nil,
              !world.allMarketOffers.contains(where: { $0.sellerID == person.id }) else {
            return .failure(.unsupportedInterruption)
        }
        let old = person.job
        if old?.divineGathering != nil { return .failure(.unsupportedInterruption) }
        // A running divine craft has accumulated fractional production, which
        // the older interruption/refund path cannot settle.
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
            guard let reserved = old.reservedCraftInput, reserved > 0,
                  old.kind != .craftWood || old.skill <= Balance.woodworkingNailThreshold || old.reservedNails != nil
            else { return .failure(.invalidReservation) }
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
