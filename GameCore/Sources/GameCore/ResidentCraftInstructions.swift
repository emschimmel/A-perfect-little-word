import Foundation

public enum ResidentCraftInstruction: String, CaseIterable, Sendable {
    case wood, iron, stone

    fileprivate var kind: World.WorkKind {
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

    var kind: World.WorkKind { task.kind }

    init(residentID: ID, task: ResidentCraftInstruction, workplaceID: ID?,
         returnedRawInput: Int, returnedNails: Int, deferredUntilTomorrow: Bool) {
        self.residentID = residentID
        self.task = task
        self.workplaceID = workplaceID
        self.returnedRawInput = returnedRawInput
        self.returnedNails = returnedNails
        self.deferredUntilTomorrow = deferredUntilTomorrow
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
    }

    func residentCraftWorkPreview(
        residentID: ID, kind: World.WorkKind
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        if world.minute > Balance.dinnerMinute {
            return deferredCraftPlan(residentID: residentID, kind: kind)
        }
        return craftOrder(residentID: residentID, kind: kind).map(\.plan)
    }

    @discardableResult
    func residentCraftWork(
        residentID: ID, kind: World.WorkKind
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        if world.minute > Balance.dinnerMinute {
            switch deferredCraftPlan(residentID: residentID, kind: kind) {
            case .failure(let error): return .failure(error)
            case .success(let plan):
                guard let i = world.people.firstIndex(where: { $0.id == residentID }) else {
                    return .failure(.residentNotFound)
                }
                world.people[i].visitorDeferredWork = kind
                return .success(plan)
            }
        }
        return executeCraftOrder(residentID: residentID, kind: kind)
    }

    private func deferredCraftPlan(
        residentID: ID, kind: World.WorkKind
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        guard let task = ResidentCraftInstruction(kind: kind) else { return .failure(.ineligible) }
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let person = world.people.first(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !person.isDead else { return .failure(.residentDead) }
        guard person.kind == .adult else { return .failure(.notAdult) }
        guard person.pregnancyDueDay == nil else { return .failure(.ineligible) }
        guard world.houses.contains(where: { $0.id == person.homeID }) else { return .failure(.householdNotFound) }
        guard skill(person, kind.skill) >= Balance.minimumWorkSkill else { return .failure(.insufficientSkill) }
        return .success(.init(residentID: residentID, task: task, workplaceID: nil,
                              returnedRawInput: 0, returnedNails: 0, deferredUntilTomorrow: true))
    }

    @discardableResult
    func executeCraftOrder(
        residentID: ID, kind: World.WorkKind
    ) -> Result<ResidentCraftInstructionPlan, ResidentGatheringInstructionError> {
        switch craftOrder(residentID: residentID, kind: kind) {
        case .failure(let error): return .failure(error)
        case .success(let order):
            world.houses[order.houseIndex] = order.house
            world.people[order.personIndex].job = order.job
            world.people[order.personIndex].position = order.start
            world.people[order.personIndex].journey = order.journey
            return .success(order.plan)
        }
    }

    private func craftOrder(
        residentID: ID, kind: World.WorkKind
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
        guard person.kind == .adult else { return .failure(.notAdult) }
        guard person.pregnancyDueDay == nil else { return .failure(.ineligible) }
        guard let h = world.houses.firstIndex(where: { $0.id == person.homeID }) else { return .failure(.householdNotFound) }
        guard world.minute >= Balance.workStartMinute, world.minute < Balance.dinnerMinute else {
            return .failure(.outsideSupportedTime)
        }
        let level = skill(person, kind.skill)
        guard level >= Balance.minimumWorkSkill else { return .failure(.insufficientSkill) }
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
                reverseMinutes = duration - journey.remainingOnEdge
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
        let buildings = world.buildings.filter { $0.type == buildingType }.sorted { $0.id < $1.id }
        guard !buildings.isEmpty else { return .failure(.noWorkplace) }
        let available = buildings.filter { building in
            world.people.filter {
                $0.id != person.id && !$0.isDead && $0.job?.finished == false &&
                    $0.job?.buildingID == building.id && $0.job?.kind != .student
            }.count < Balance.workerCapacity(level: building.level)
        }
        guard !available.isEmpty else { return .failure(.workplaceFull) }
        var failure: ResidentGatheringInstructionError = .routeUnavailable
        for building in available {
            guard let outward = route(start, building.position), let back = route(building.position, house.position)
            else { continue }
            let outwardTicks = Int(ceil(reverseMinutes + outward.minutes))
            let backTicks = Int(ceil(back.minutes))
            let now = (world.day - 1) * Balance.minutesPerDay + world.minute
            let delay = outwardTicks > 0 ? max(0, (person.slipDelayUntil ?? now) - now) : 0
            guard world.minute + delay + outwardTicks + Balance.residentCraftTaskMinutes + backTicks <= Balance.dinnerMinute
            else { failure = .alternativeNotImplemented; continue }
            guard let output = WorkRules.output(.craft, effectiveSkill: level, buildingLevel: building.level,
                                                mainBuildingLevel: world.mainLevel) else { continue }
            let requiredNails = kind == .craftWood && level > Balance.woodworkingNailThreshold ? output : 0
            switch kind {
            case .craftWood:
                guard house.wood - (upgradeRequirements(house)?.wood ?? 0) >= Balance.craftingInputPerWorker,
                      house.nails >= requiredNails else { failure = .ineligible; continue }
                house.wood -= Balance.craftingInputPerWorker
                house.nails -= requiredNails
            case .craftIron:
                guard house.iron >= Balance.craftingInputPerWorker else { failure = .ineligible; continue }
                house.iron -= Balance.craftingInputPerWorker
            default:
                guard house.stone >= Balance.craftingInputPerWorker else { failure = .ineligible; continue }
                house.stone -= Balance.craftingInputPerWorker
            }
            var job = World.Job(kind: kind, buildingID: building.id, skill: level)
            job.output = output
            job.returnMinute = world.minute + delay + outwardTicks + Balance.residentCraftTaskMinutes
            job.reservedCraftInput = Balance.craftingInputPerWorker
            job.visitorCraftOrder = true
            if kind == .craftWood { job.reservedNails = requiredNails }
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
            var journey = outward.points.count > 1 ? World.Journey(purpose: .workplace, points: outward.points) : nil
            if let reversePrefix {
                var reverse = World.Journey(purpose: .workplace, points: [reversePrefix] + outward.points)
                reverse.remainingOnEdge = reverseMinutes
                journey = reverse
            }
            let plan = ResidentCraftInstructionPlan(residentID: residentID, task: task, workplaceID: building.id,
                                                     returnedRawInput: raw, returnedNails: nails,
                                                     deferredUntilTomorrow: false)
            return .success(.init(plan: plan, personIndex: i, houseIndex: h, house: house,
                                  job: job, start: start, journey: journey))
        }
        return .failure(failure)
    }
}
