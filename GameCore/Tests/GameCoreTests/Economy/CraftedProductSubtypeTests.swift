import Testing
@testable import GameCore

@Suite struct CraftedProductSubtypeTests {
    @Test func categoriesAndSkillGatesFollowExistingProducts() {
        for subtype in CraftedProductSubtype.allCases {
            switch subtype {
            case .chair, .table, .cupboard, .bed:
                #expect(subtype.category == .furniture)
                #expect(subtype.minimumSkill == Balance.furnitureMinimumSkill)
            case .planks:
                #expect(subtype.category == .woodDecoration)
                #expect(subtype.minimumSkill == Balance.minimumWorkSkill)
            case .fireplace, .countertop, .fountain:
                #expect(subtype.category == .stoneDecoration)
                #expect(subtype.minimumSkill == Balance.minimumWorkSkill)
            case .bucket, .bathtub:
                #expect(subtype.category == .ironDecoration)
                #expect(subtype.minimumSkill == Balance.minimumWorkSkill)
            }
        }
    }

    @Test(arguments: [
        World.SoldProduct.furniture, .woodDecoration, .stoneDecoration, .ironDecoration
    ], [0, 1, 3, 10, Int.max])
    func legacyAllocationPreservesCategoryAndQuantity(category: World.SoldProduct, quantity: Int) throws {
        let allocation = try #require(CraftedProductSubtype.legacyAllocation(
            category: category, quantity: quantity))
        #expect(allocation == CraftedProductSubtype.legacyAllocation(category: category, quantity: quantity))
        #expect(allocation.allSatisfy { $0.subtype.category == category && $0.quantity > 0 })
        #expect(allocation.reduce(0) { $0 + $1.quantity } == quantity)
    }

    @Test func migrationDoesNotGuessUnknownOrInvalidCategories() {
        #expect(CraftedProductSubtype.legacyAllocation(category: .bricks, quantity: 1) == nil)
        #expect(CraftedProductSubtype.legacyAllocation(category: .furniture, quantity: -1) == nil)
    }
}
