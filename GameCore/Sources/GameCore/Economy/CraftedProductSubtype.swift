/// Specific products retain their existing economy category and effects.
enum CraftedProductSubtype: String, Codable, CaseIterable, Sendable {
    case chair, table, cupboard, bed, planks
    case fireplace, countertop, fountain
    case bucket, bathtub

    var category: World.SoldProduct {
        switch self {
        case .chair, .table, .cupboard, .bed: .furniture
        case .planks: .woodDecoration
        case .fireplace, .countertop, .fountain: .stoneDecoration
        case .bucket, .bathtub: .ironDecoration
        }
    }

    var minimumSkill: Int {
        category == .furniture ? Balance.furnitureMinimumSkill : Balance.minimumWorkSkill
    }

    struct Amount: Equatable, Sendable {
        let subtype: CraftedProductSubtype
        let quantity: Int
    }

    /// Stable allocation never consumes the simulation's gameplay RNG.
    /// Unknown categories must stay unknown rather than acquiring an effect.
    static func legacyAllocation(category: World.SoldProduct, quantity: Int) -> [Amount]? {
        guard quantity >= 0 else { return nil }
        let subtypes = allCases.filter { $0.category == category }
        guard !subtypes.isEmpty else { return nil }
        let quotient = quantity / subtypes.count
        let remainder = quantity % subtypes.count
        return subtypes.enumerated().compactMap { index, subtype in
            let count = quotient + (index < remainder ? 1 : 0)
            return count > 0 ? Amount(subtype: subtype, quantity: count) : nil
        }
    }
}
