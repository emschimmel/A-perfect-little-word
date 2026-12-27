import Foundation

/// Work requested by the visitor through a resident conversation.
/// These cases are intentionally limited to work types with an existing
/// resident-order execution path.
public enum ResidentWorkInstructionTask: String, Codable, CaseIterable, Sendable {
    case wood, iron, stone, hunting, plants, farm, market, builder, teacher, student
    case craftWood, craftIron, craftStone

    var gatheringTask: ResidentGatheringInstruction? {
        switch self {
        case .wood: .wood
        case .iron: .iron
        case .stone: .stone
        case .hunting: .hunting
        case .plants: .plants
        case .farm, .market, .builder, .teacher, .student, .craftWood, .craftIron, .craftStone: nil
        }
    }

    var craftTask: ResidentCraftInstruction? {
        switch self {
        case .craftWood: .wood
        case .craftIron: .iron
        case .craftStone: .stone
        case .wood, .iron, .stone, .hunting, .plants, .farm, .market, .builder, .teacher, .student: nil
        }
    }

    var workplaceTypes: [BuildingType]? {
        switch self {
        case .wood: [.woodGathererOffice]
        case .iron: [.ironGathererOffice]
        case .stone: [.stoneGathererOffice]
        case .hunting: [.huntingOffice]
        case .farm: [.farmPlants, .farmAnimals]
        case .market: [.market]
        case .builder: []
        case .teacher, .student: [.school]
        case .craftWood: [.woodWorker]
        case .craftIron: [.forge]
        case .craftStone: [.stoneMasonry]
        case .plants: nil
        }
    }

    public var skill: Skill {
        switch self {
        case .wood: .woodGathering
        case .iron: .ironGathering
        case .stone: .stoneGathering
        case .hunting: .hunting
        case .plants: .farming
        case .farm: .farming
        case .market: .trading
        case .builder: .buildingEfficiency
        case .teacher, .student: .teaching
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
    /// Populated for construction projects, including not-yet-built sites.
    public let workplaceName: String?
    public let workplaceType: BuildingType?
    public let workplacePosition: GridPoint?
    /// D-605: chosen skill for a school student; nil for other tasks.
    public let studySkill: Skill?

    /// Stable quest identity, independent of the resident's changing skill level.
    public var scavengerTargetKey: String {
        "work:\(task.rawValue):\(workplaceID.map(String.init) ?? "-"):\(studySkill?.rawValue ?? "-")"
    }

    public init(task: ResidentWorkInstructionTask, skillLevel: Int, workplaceID: ID?,
                workplaceName: String? = nil, workplaceType: BuildingType? = nil,
                workplacePosition: GridPoint? = nil, studySkill: Skill? = nil) {
        self.task = task
        self.skillLevel = skillLevel
        self.workplaceID = workplaceID
        self.workplaceName = workplaceName
        self.workplaceType = workplaceType
        self.workplacePosition = workplacePosition
        self.studySkill = studySkill
    }
}

public enum ResidentWorkInstructionError: Error, Codable, Equatable, Sendable {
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
    case scavengerRewardUnavailable
}

public enum ResidentWorkInstructionOutcome: String, Codable, Sendable {
    case ordered
    case queuedUntilBusStop
    case sentHomeForMaterialShortage
    case residentDied
}

public enum ResidentWorkInstructionHomeState: String, Codable, Sendable {
    case notReturning
    case travellingHome
    case sleepingAtHome
}

public struct ResidentWorkInstructionResult: Codable, Equatable, Sendable {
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

extension ResidentWorkInstructionResult {
    func reportingResidentDeath() -> Self {
        .init(residentID: residentID, task: task, workplaceID: workplaceID,
              outcome: .residentDied, homeState: .notReturning,
              returnedRawInput: returnedRawInput, returnedNails: returnedNails)
    }
}

