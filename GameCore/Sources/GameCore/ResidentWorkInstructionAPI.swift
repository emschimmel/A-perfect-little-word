import Foundation

/// Work requested by the visitor through a resident conversation.
/// These cases are intentionally limited to work types with an existing
/// resident-order execution path.
public enum ResidentWorkInstructionTask: String, Codable, CaseIterable, Sendable {
    case wood, iron, stone, hunting, plants, farm
    case craftWood, craftIron, craftStone

    fileprivate var gatheringTask: ResidentGatheringInstruction? {
        switch self {
        case .wood: .wood
        case .iron: .iron
        case .stone: .stone
        case .hunting: .hunting
        case .plants: .plants
        case .farm, .craftWood, .craftIron, .craftStone: nil
        }
    }

    fileprivate var craftTask: ResidentCraftInstruction? {
        switch self {
        case .craftWood: .wood
        case .craftIron: .iron
        case .craftStone: .stone
        case .wood, .iron, .stone, .hunting, .plants, .farm: nil
        }
    }

    fileprivate var workplaceTypes: [BuildingType]? {
        switch self {
        case .wood: [.woodGathererOffice]
        case .iron: [.ironGathererOffice]
        case .stone: [.stoneGathererOffice]
        case .hunting: [.huntingOffice]
        case .farm: [.farmPlants, .farmAnimals]
        case .craftWood: [.woodWorker]
        case .craftIron: [.forge]
        case .craftStone: [.stoneMasonry]
        case .plants: nil
        }
    }

    fileprivate var skill: Skill {
        switch self {
        case .wood: .woodGathering
        case .iron: .ironGathering
        case .stone: .stoneGathering
        case .hunting: .hunting
        case .plants: .farming
        case .farm: .farming
        case .craftWood: .woodWorking
        case .craftIron: .ironWorking
        case .craftStone: .stoneWorking
        }
    }
}

/// One selectable task/workplace pair. A nil workplace is used only for plant
/// gathering, which has no building in the existing simulation model.
public struct ResidentWorkInstructionOption: Equatable, Codable, Sendable {
    public let task: ResidentWorkInstructionTask
    public let skillLevel: Int
    public let workplaceID: ID?

    public init(task: ResidentWorkInstructionTask, skillLevel: Int, workplaceID: ID?) {
        self.task = task
        self.skillLevel = skillLevel
        self.workplaceID = workplaceID
    }
}

public enum ResidentWorkInstructionError: Error, Equatable, Sendable {
    case gameOver
    case simulationFailed
    case residentNotFound
    case residentDead
    case householdNotFound
    case noWorkplace
    case workplaceFull
    case routeUnavailable
    case unsupportedTask
    case unsupportedInterruption
    case invalidReservation
    case staleOption
    case invalidOption
}

public enum ResidentWorkInstructionOutcome: String, Codable, Sendable {
    case ordered
    case sentHomeForMaterialShortage
}

public enum ResidentWorkInstructionHomeState: String, Codable, Sendable {
    case notReturning
    case travellingHome
    case sleepingAtHome
}

public struct ResidentWorkInstructionResult: Equatable, Sendable {
    public let residentID: ID
    public let task: ResidentWorkInstructionTask
    public let workplaceID: ID?
    public let outcome: ResidentWorkInstructionOutcome
    public let homeState: ResidentWorkInstructionHomeState
    public let returnedRawInput: Int
    public let returnedNails: Int

    public var materialShortage: Bool {
        outcome == .sentHomeForMaterialShortage
    }

    public init(
        residentID: ID,
        task: ResidentWorkInstructionTask,
        workplaceID: ID?,
        outcome: ResidentWorkInstructionOutcome,
        homeState: ResidentWorkInstructionHomeState,
        returnedRawInput: Int,
        returnedNails: Int
    ) {
        self.residentID = residentID
        self.task = task
        self.workplaceID = workplaceID
        self.outcome = outcome
        self.homeState = homeState
        self.returnedRawInput = returnedRawInput
        self.returnedNails = returnedNails
    }
}

extension GameEngine {
    /// Returns only work types with a free matching place. Unstarted
    /// autonomous assignments do not occupy a place (D-587). Options display
    /// current skill even when ordinary work eligibility would reject it
    /// (D-586).
    public func residentWorkInstructionOptions(
        residentID: ID
    ) -> Result<[ResidentWorkInstructionOption], ResidentWorkInstructionError> {
        guard !world.gameOver else { return .failure(.gameOver) }
        guard world.failure == nil else { return .failure(.simulationFailed) }
        guard let person = world.people.first(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !person.isDead else { return .failure(.residentDead) }
        guard world.houses.contains(where: { $0.id == person.homeID }) else {
            return .failure(.householdNotFound)
        }

        var options: [ResidentWorkInstructionOption] = []
        for task in ResidentWorkInstructionTask.allCases {
            let level = skill(person, task.skill)
            guard let buildingTypes = task.workplaceTypes else {
                options.append(.init(task: task, skillLevel: level, workplaceID: nil))
                continue
            }
            let buildings = world.buildings.filter { buildingTypes.contains($0.type) }.sorted { $0.id < $1.id }
            for building in buildings where
                residentInstructionWorkplaceOccupancy(building.id, excluding: residentID) <
                    Balance.workerCapacity(level: building.level) {
                options.append(.init(task: task, skillLevel: level, workplaceID: building.id))
            }
        }
        return .success(options)
    }

    /// Applies a selected option immediately. The option is revalidated against
    /// current workplace capacity; unsupported interruptions fail atomically
    /// rather than silently selecting an autonomous alternative.
    @discardableResult
    public func issueResidentWorkInstruction(
        residentID: ID,
        option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        guard world.people.first(where: { $0.id == residentID })?.job?.divineFarm != nil else {
            return issueResidentWorkInstructionDirect(residentID: residentID, option: option)
        }
        switch residentWorkInstructionOptions(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let options):
            guard options.contains(option) else { return .failure(.staleOption) }
        }
        let staged = GameEngine(world: world)
        staged.world = world
        guard staged.stageFarmInterruption(residentID: residentID) else {
            return .failure(.unsupportedInterruption)
        }
        staged.stagingFarmInterruption = true
        let result = staged.issueResidentWorkInstructionDirect(residentID: residentID, option: option)
        guard case .success = result else { return result }
        guard staged.world.failure == nil else { return .failure(.simulationFailed) }
        world = staged.world
        return result
    }

    private func issueResidentWorkInstructionDirect(
        residentID: ID,
        option: ResidentWorkInstructionOption
    ) -> Result<ResidentWorkInstructionResult, ResidentWorkInstructionError> {
        guard let person = world.people.first(where: { $0.id == residentID }) else {
            return .failure(.residentNotFound)
        }
        guard !person.isDead else { return .failure(.residentDead) }
        guard let homeID = person.homeID,
              world.houses.contains(where: { $0.id == homeID }) else {
            return .failure(.householdNotFound)
        }

        let currentOptions: [ResidentWorkInstructionOption]
        switch residentWorkInstructionOptions(residentID: residentID) {
        case .failure(let error): return .failure(error)
        case .success(let options): currentOptions = options
        }
        guard currentOptions.contains(option) else { return .failure(.staleOption) }

        if option.task == .farm {
            guard let workplaceID = option.workplaceID else { return .failure(.invalidOption) }
            return executeDivineFarmOrder(residentID: residentID, workplaceID: workplaceID)
        }

        let returnedRawInput: Int
        let returnedNails: Int
        let shortage: Bool
        if let gatheringTask = option.task.gatheringTask {
            switch applyDivineGatheringOrder(
                residentID: residentID,
                task: gatheringTask,
                workplaceID: option.workplaceID
            ) {
            case .failure(let error): return .failure(error)
            case .success(let plan):
                returnedRawInput = plan.returnedRawInput
                returnedNails = plan.returnedNails
                let updated = world.people.first { $0.id == residentID }
                shortage = updated?.divineSleeping == true ||
                    updated?.visitorReturningHome == true ||
                    updated?.journey?.purpose == .home
            }
        } else if let craftTask = option.task.craftTask {
            switch applyDivineCraftOrder(
                residentID: residentID,
                task: craftTask,
                workplaceID: option.workplaceID
            ) {
            case .failure(let error): return .failure(error)
            case .success(let plan):
                returnedRawInput = plan.returnedRawInput
                returnedNails = plan.returnedNails
                shortage = plan.sentHomeForMaterialShortage
            }
        } else {
            return .failure(.unsupportedTask)
        }

        let updated = world.people.first { $0.id == residentID }
        let homeState: ResidentWorkInstructionHomeState
        if shortage {
            if updated?.divineSleeping == true,
               updated?.journey == nil, updated?.position == nil {
                homeState = .sleepingAtHome
            } else if updated?.visitorReturningHome == true ||
                        updated?.journey?.purpose == .home {
                homeState = .travellingHome
            } else {
                // A zero-length route may leave the resident already at home.
                homeState = .sleepingAtHome
            }
        } else {
            homeState = .notReturning
        }
        return .success(.init(
            residentID: residentID,
            task: option.task,
            workplaceID: option.workplaceID,
            outcome: shortage ? .sentHomeForMaterialShortage : .ordered,
            homeState: homeState,
            returnedRawInput: returnedRawInput,
            returnedNails: returnedNails
        ))
    }

    private func applyDivineGatheringOrder(
        residentID: ID,
        task: ResidentGatheringInstruction,
        workplaceID: ID?
    ) -> Result<ResidentGatheringInstructionPlan, ResidentWorkInstructionError> {
        switch executeDivineGatheringOrder(
            residentID: residentID, task: task, workplaceID: workplaceID
        ) {
        case .failure(let error): return .failure(Self.mapResidentInstructionError(error))
        case .success(let plan): return .success(plan)
        }
    }

    private func applyDivineCraftOrder(
        residentID: ID,
        task: ResidentCraftInstruction,
        workplaceID: ID?
    ) -> Result<ResidentCraftInstructionPlan, ResidentWorkInstructionError> {
        switch executeCraftOrder(
            residentID: residentID,
            kind: task.kind,
            forcedWorkplaceID: workplaceID
        ) {
        case .failure(let error): return .failure(Self.mapResidentInstructionError(error))
        case .success(let plan): return .success(plan)
        }
    }

    private static func mapResidentInstructionError(
        _ error: ResidentGatheringInstructionError
    ) -> ResidentWorkInstructionError {
        switch error {
        case .gameOver: .gameOver
        case .simulationFailed: .simulationFailed
        case .residentNotFound: .residentNotFound
        case .residentDead: .residentDead
        case .householdNotFound: .householdNotFound
        case .noWorkplace: .noWorkplace
        case .workplaceFull: .workplaceFull
        case .routeUnavailable: .routeUnavailable
        case .invalidReservation: .invalidReservation
        case .unsupportedInterruption: .unsupportedInterruption
        case .notAdult, .outsideSupportedTime, .insufficientSkill, .ineligible,
             .insufficientObjects, .alternativeNotImplemented:
            .unsupportedTask
        }
    }
}
