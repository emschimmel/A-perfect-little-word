import Foundation

extension World {
    enum SoldProduct: String, Codable, Sendable, CaseIterable {
        case food, wood, iron, stone, bricks, nails, shovel, pencil, pickaxe, gun, fence, grindingStone
        case furniture, woodDecoration, ironDecoration, stoneDecoration
    }

    struct ProductSalesDay: Codable, Sendable, Equatable {
        struct Amount: Codable, Sendable, Equatable {
            var product: SoldProduct
            var quantity: Int
        }

        var day: Int
        var amounts: [Amount]
    }

    struct ProductStockDay: Codable, Sendable, Equatable {
        var day: Int
        var amounts: [ProductSalesDay.Amount]
    }

    struct MarketProperty: Codable, Sendable {
        var proceeds: Int
        var goods: [ProductSalesDay.Amount]
        var foodInventory: FoodInventory? = nil
    }

    struct MarketProject: Codable, Sendable {
        var building: Building
        var workUnits = 0
        var idleDays = 0
        var needsRestartPayment = false
        // Optional for worlds predating divine construction accounting.
        var divineWorkedDay: Int? = nil
        var skillGains = 0
    }
    struct MarketOffer: Codable, Sendable {
        var sellerID: ID
        var houseID: ID
        var resource: ResourceKind
        var remaining: Int
        var sold = 0
        var proceeds = 0
        var price: Int
        var tool: ToolKind? = nil
        var farmItem: FarmItem? = nil
        var product: SoldProduct? = nil
        var foodKind: FoodKind? = nil
        var foodInventory: FoodInventory? = nil
        var stall: Int? = nil // D-433: 0..<4 priority (food, wood, stone, iron), 4..<10 free
        var arrivedAt: Double? = nil
        // Nil identifies a legacy offer; its earlier offered units are not
        // retroactively credited after loading a pre-XP save.
        var tradingXPCredited: Bool? = nil
    }
    struct MarketDay: Codable, Sendable {
        var buildingID: ID
        var closeMinute: Int
        var offers: [MarketOffer]
        var queenArrival: Int?
        var queenReturn: Int?
        var queenShoppingDone = false
        var opened: Bool? = nil
        var dynamicStalls: Bool? = nil
        var queenFood = 0
        var queenFoodInventory: FoodInventory? = nil
        var queenWood = 0
        var queenIron = 0
        var queenStone = 0
        var queenTools: [ToolKind] = []
        var queenBricks = 0
        var queenFarmItems: [FarmItem]? = nil
        var queenProducts: [ProductSalesDay.Amount]? = nil
    }
}

