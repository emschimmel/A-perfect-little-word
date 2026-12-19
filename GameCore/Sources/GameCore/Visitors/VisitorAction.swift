import Foundation

public enum VisitorCraftingProduct: String, Codable, Equatable, Sendable, CaseIterable {
    case woodDecoration, ironDecoration, stoneDecoration

    public var itemKind: VisitorItemKind {
        switch self {
        case .woodDecoration: return .woodDecoration
        case .ironDecoration: return .ironDecoration
        case .stoneDecoration: return .stoneDecoration
        }
    }

    public var inputKind: VisitorItemKind {
        switch self {
        case .woodDecoration: return .wood
        case .ironDecoration: return .iron
        case .stoneDecoration: return .stone
        }
    }

    public var buildingType: BuildingType {
        switch self {
        case .woodDecoration: return .woodWorker
        case .ironDecoration: return .forge
        case .stoneDecoration: return .stoneMasonry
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
