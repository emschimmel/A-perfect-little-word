import Foundation

public enum VisitorCraftingProduct: String, Codable, Equatable, Sendable, CaseIterable {
    case woodDecoration, ironDecoration, stoneDecoration
    case furniture, fence, nails, shovel, pencil, pickaxe, gun, bricks, grindingStone

    public var itemKind: VisitorItemKind {
        switch self {
        case .woodDecoration: .woodDecoration
        case .ironDecoration: .ironDecoration
        case .stoneDecoration: .stoneDecoration
        case .furniture: .furniture
        case .fence: .fence
        case .nails: .nails
        case .shovel: .shovel
        case .pencil: .pencil
        case .pickaxe: .pickaxe
        case .gun: .gun
        case .bricks: .bricks
        case .grindingStone: .grindingStone
        }
    }

    public var inputKind: VisitorItemKind {
        switch self {
        case .woodDecoration, .furniture, .fence: return .wood
        case .ironDecoration, .nails, .shovel, .pencil, .pickaxe, .gun: return .iron
        case .stoneDecoration, .bricks, .grindingStone: return .stone
        }
    }

    public var buildingType: BuildingType {
        switch self {
        case .woodDecoration, .furniture, .fence: return .woodWorker
        case .ironDecoration, .nails, .shovel, .pencil, .pickaxe, .gun: return .forge
        case .stoneDecoration, .bricks, .grindingStone: return .stoneMasonry
        }
    }
}

public struct VisitorGatheringAction: Codable, Equatable, Sendable {
    public let objectID: ID
    public let kind: GatherableKind
    public var remainingMilliseconds: Int

    public init(objectID: ID, kind: GatherableKind, remainingMilliseconds: Int) {
        self.objectID = objectID
        self.kind = kind
        self.remainingMilliseconds = remainingMilliseconds
    }
}

public struct VisitorCraftingAction: Codable, Equatable, Sendable {
    public let buildingID: ID
    public let product: VisitorCraftingProduct
    public let buildingLevel: Int
    public let castleLevel: Int
    /// Nil for a craft started before visitor skill progression was introduced.
    public var skillLevel: Int? = nil
    public var elapsedWorkMinutes: Int
    public var producedQuantity: Int
    public var reservedInputs: [VisitorItem]
    /// Nil identifies a continuous action saved before D-711.
    public var durationMinutes: Int? = nil
    /// Nil identifies a single-item action started before nail tracking.
    public var requiresNail: Bool? = nil

    public init(buildingID: ID, product: VisitorCraftingProduct, buildingLevel: Int,
                castleLevel: Int, elapsedWorkMinutes: Int = 0, producedQuantity: Int = 0,
                reservedInputs: [VisitorItem]) {
        self.buildingID = buildingID
        self.product = product
        self.buildingLevel = buildingLevel
        self.castleLevel = castleLevel
        self.elapsedWorkMinutes = elapsedWorkMinutes
        self.producedQuantity = producedQuantity
        self.reservedInputs = reservedInputs
    }
}

public enum VisitorAction: Codable, Equatable, Sendable {
    case gathering(VisitorGatheringAction)
    case crafting(VisitorCraftingAction)
}
