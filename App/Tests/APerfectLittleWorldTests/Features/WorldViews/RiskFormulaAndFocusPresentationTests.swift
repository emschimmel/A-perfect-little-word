import Foundation
import GameCore
import Testing
@testable import APerfectLittleWorld

struct RiskFormulaAndFocusPresentationTests {
    @Test func formulaUsesSnapshotWeightsAndLocale() throws {
        var snapshot = MockWorldSnapshot.make()
        let formula = try #require(snapshot.riskFormula)
        var house = try #require(snapshot.houses.first)
        house.riskLevel = 4
        house.effectiveRisk = 2.5
        snapshot.generalRiskLevel = 3
        let args = try #require(RiskFormulaPresentation.arguments(formula: formula, general: 3,
                                    household: 4, effective: 2.5, language: .nl))
        #expect(args == .init(general: 3, generalPercent: 33, household: 4,
                              householdPercent: 50, queenPercent: 17, effective: "2,5"))
        _ = house
        // Friendly queen: village 33%, household 50%, queen 17%; a full slider uses the whole weight.
        let full = try #require(RiskFormulaPresentation.shares(formula: formula, general: 6, household: 6))
        #expect(full == .init(villageWeight: 33, householdWeight: 50, queenWeight: 17, village: 33, household: 50))
        #expect(full.total == 83)
        let mixed = try #require(RiskFormulaPresentation.shares(formula: formula, general: 6, household: 3))
        #expect(mixed.village == 33 && mixed.household == 25 && mixed.total == 58)
        #expect(RiskFormulaPresentation.shares(formula: formula, general: 0, household: 0)?.total == 0)
        #expect(RiskFormulaPresentation.share(33, of: 33, language: .nl) == "33% van 33%")
        #expect(RiskFormulaPresentation.shares(formula: nil, general: 6, household: 6) == nil)
        #expect(RiskFormulaPresentation.arguments(formula: nil, general: 3, household: 4,
                                                   effective: 2.5, language: .en) == nil)
        let invalid = try JSONDecoder().decode(RiskFormulaView.self, from: Data(
            #"{"generalWeight":0,"householdWeight":0,"queenWeight":0,"scale":0}"#.utf8))
        #expect(RiskFormulaPresentation.arguments(formula: invalid, general: 3, household: 4,
                                                   effective: 2.5, language: .en) == nil)
    }

    @Test func focusOptionsCoverAllCasesWithStableKeysAndIcons() {
        let options = QueenFocusPresentation.options
        #expect(options.map(\.focus) == QueenFocus.allCases)
        #expect(options.map(\.key) == ["queen.focus.none", "queen.focus.residents",
                                      "queen.focus.farms", "queen.focus.learning"])
        #expect(options.map(\.icon) == ["circle.slash", "person.3.fill", "leaf.fill", "graduationcap.fill"])
    }

    @Test func countdownPrefersEngineAndProductMappingsAreComplete() {
        #expect(FairCountdownPresentation.text(day: 1, daysUntil: 1, language: .en) == "1 day until the fair")
        #expect(FairCountdownPresentation.text(day: 1, daysUntil: nil, language: .en) ==
                FairCountdownPresentation.text(day: 1, language: .en))
        #expect(FairFoodProduct.allCases.map(FairFoodProductPresentation.key) ==
                ["fair.food.popcorn", "fair.food.skewers", "fair.food.iceCream", "fair.food.fries"])
    }
}
