import Foundation

extension World {
    struct QueenResidentPlan: Codable, Sendable {
        enum HousingChoice: Codable, Equatable, Sendable {
            case extend
            case familyTransfer
            case educate(ID, Skill)
            case moveAdult(ID)
        }

        struct Context: Codable, Equatable, Sendable {
            var residents: [ID]
            var level: Int
            var occupiedSlots: Int
            var foodShort: Bool
            var influence: RiskInfluenceView
            var strictness: QueenStrictness
            var queenMood: MoodView?
            var queenGoodMood: Bool
        }

        indirect enum Storage: Codable, Sendable {
            case value(Context, OrdinaryWorkPlan.Interest, QueenStrictness?)
        }
        private var storage: Storage
        var housingChoice: HousingChoice? = nil

        init(context: Context, interest: OrdinaryWorkPlan.Interest, decision: QueenStrictness?) {
            storage = .value(context, interest, decision)
        }
        var context: Context {
            switch storage { case let .value(context, _, _): return context }
        }
        var interest: OrdinaryWorkPlan.Interest {
            switch storage { case let .value(_, interest, _): return interest }
        }
        var decision: QueenStrictness? {
            switch storage { case let .value(_, _, decision): return decision }
        }
    }

    struct House: Codable, Sendable {
        var id: ID
        var name: String
        var position: GridPoint
        var food: Int
        var foodInventory: FoodInventory? = nil
        var budget: Int
        var housingTaxDebt: Int? = nil
        var level = Balance.starterLevel
        var wood = 0
        var iron = 0
        var stone = 0
        var goods = 0
        var identifiedGoods: [ProductSalesDay.Amount]? = nil
        var wool: Int? = nil
        var nails = 0
        var bricks = 0
        var farmItems: [FarmItem]? = nil
        var tools: [ToolKind] = []
        var vacantSince: Int? = nil
        var occupiedSince: Int? = nil
        var appearance: BuildingAppearance? = nil
        var riskLevel: Int? = nil // D-417; nil in older saves means zero.
        var queenResidentPlan: QueenResidentPlan? = nil
        var dinner: HouseholdDinner? = nil // Missing in older saves: do not reconstruct.
        var fairConsideredDay: Int? = nil
        var immigrantLanguage: String? = nil
        var immigrationDay: Int? = nil
        // D-785: nil means no complete recorded day, not zero production.
        var foodProductionYesterday: Int? = nil
        var foodProductionToday: Int? = nil
        var foodProductionTrackingDay: Int? = nil
        // D-717: luxury additions counting toward next automatic house upgrade.
        var luxuryUpgradeProgress: Int? = nil
    }
}

extension World.House {
    mutating func registerLuxuryAdditions(_ count: Int) -> Int {
        guard count > 0 else { return 0 }
        var progress = (luxuryUpgradeProgress ?? 0) + count
        var upgrades = 0
        while progress >= 7 && level < Balance.maximumHouseLevel {
            progress -= 7
            level += 1
            upgrades += 1
        }
        luxuryUpgradeProgress = progress
        return upgrades
    }

    mutating func registerLuxuryRemovals(_ count: Int) {
        guard count > 0 else { return }
        let progress = max(0, (luxuryUpgradeProgress ?? 0) - count)
        luxuryUpgradeProgress = progress
    }
}

