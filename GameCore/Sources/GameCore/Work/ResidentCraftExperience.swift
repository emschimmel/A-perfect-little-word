extension World.Job {
    /// Product selection and old-save fallbacks match the delivery paths.
    var craftXPPerItem: Int? {
        if let item = productFarmItem { return item.minimumSkill }
        if let tool = productTool { return tool.minimumSkill }
        if let product {
            switch product {
            case .bricks: return Balance.brickCraftMinimumSkill
            case .nails: return Balance.nailsMinimumSkill
            case .shovel, .pencil: return Balance.shovelPencilMinimumSkill
            case .pickaxe: return Balance.pickaxeMinimumSkill
            case .gun: return Balance.gunMinimumSkill
            case .fence: return Balance.fenceCraftMinimumSkill
            case .grindingStone: return Balance.grindingStoneCraftMinimumSkill
            case .furniture: return Balance.furnitureMinimumSkill
            case .woodDecoration, .ironDecoration, .stoneDecoration: return Balance.minimumWorkSkill
            default: return nil
            }
        }
        switch kind {
        // Legacy untyped wood goods may be furniture or decorations; their
        // recipe minimum cannot be reconstructed without inventing a product.
        // TODO(implementation): retain recipe identity for all legacy jobs.
        case .craftWood: return nil
        case .craftIron:
            return skill >= Balance.nailsMinimumSkill ? Balance.nailsMinimumSkill : Balance.minimumWorkSkill
        case .craftStone:
            return skill >= Balance.brickCraftMinimumSkill ? Balance.brickCraftMinimumSkill : Balance.minimumWorkSkill
        default: return nil
        }
    }
}
