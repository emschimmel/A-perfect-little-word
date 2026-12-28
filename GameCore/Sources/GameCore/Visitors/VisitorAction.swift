import Foundation

public enum VisitorCraftingProduct: String, Codable, Equatable, Sendable, CaseIterable {
    case woodDecoration, ironDecoration, stoneDecoration
    case furniture, fence, nails, shovel, pencil, pickaxe, gun, bricks, grindingStone
    case chair, table, cupboard, bed, planks, fireplace, countertop, fountain, bucket, bathtub

    public var craftedSubtype: CraftedProductSubtype? {
        CraftedProductSubtype(rawValue: rawValue) ??
            World.SoldProduct(rawValue: itemKind.rawValue).flatMap { CraftedProductSubtype.defaultSubtype(for: $0) }
    }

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
        case .chair, .table, .cupboard, .bed: .furniture
        case .planks: .woodDecoration
        case .fireplace, .countertop, .fountain: .stoneDecoration
        case .bucket, .bathtub: .ironDecoration
        }
    }

    public var inputKind: VisitorItemKind {
        switch self {
        case .woodDecoration, .furniture, .fence, .chair, .table, .cupboard, .bed, .planks: return .wood
        case .ironDecoration, .nails, .shovel, .pencil, .pickaxe, .gun, .bucket, .bathtub: return .iron
        case .stoneDecoration, .bricks, .grindingStone, .fireplace, .countertop, .fountain: return .stone
        }
    }

    public var buildingType: BuildingType {
        switch self {
        case .woodDecoration, .furniture, .fence, .chair, .table, .cupboard, .bed, .planks: return .woodWorker
        case .ironDecoration, .nails, .shovel, .pencil, .pickaxe, .gun, .bucket, .bathtub: return .forge
        case .stoneDecoration, .bricks, .grindingStone, .fireplace, .countertop, .fountain: return .stoneMasonry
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

public struct VisitorBusAction: Codable, Equatable, Sendable {
    public enum Phase: String, Codable, Sendable {
        case waiting, riding, arrived, destinationRemoved, originRemoved
    }

    public let originStopID: ID
    public var destinationStopID: ID
    public let originX: Double
    public let originZ: Double
    public var phase: Phase
    public var busIndex: Int? = nil
    public var arrivalStopID: ID? = nil
    public var arrivalRoad: GridPoint? = nil
    public var arrivalOffsetX: Int? = nil
    public var arrivalOffsetY: Int? = nil

    public var isValidRemotePresentation: Bool {
        guard originStopID >= 0, destinationStopID >= 0,
              originX.isFinite, originZ.isFinite, (0...1).contains(busIndex ?? 0),
              phase != .waiting || originStopID != destinationStopID else { return false }
        if phase == .arrived {
            guard let id = arrivalStopID, id >= 0, arrivalRoad != nil,
                  let x = arrivalOffsetX, let y = arrivalOffsetY else { return false }
            return [(0, -1), (1, 0), (0, 1), (-1, 0)].contains { $0 == (x, y) }
        }
        return arrivalStopID == nil && arrivalRoad == nil && arrivalOffsetX == nil && arrivalOffsetY == nil
    }
}

public enum VisitorAction: Codable, Equatable, Sendable {
    case gathering(VisitorGatheringAction)
    case crafting(VisitorCraftingAction)
    case bus(VisitorBusAction)
}
