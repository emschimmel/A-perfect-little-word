import Foundation
import SwiftUI
import GameCore

struct RiskFormulaPresentation {
    static let maximumLevel = 6.0

    static func fraction(_ effective: Double) -> Double {
        min(1, max(0, effective / maximumLevel))
    }

    struct Arguments: Equatable {
        let general: Int
        let generalPercent: Int
        let household: Int
        let householdPercent: Int
        let queenPercent: Int
        let effective: String
    }

    static func arguments(formula: RiskFormulaView?, general: Int, household: Int,
                          effective: Double, language: Preferences.Language) -> Arguments? {
        guard let formula, formula.scale > 0 else { return nil }
        func percent(_ weight: Int) -> Int {
            Int((Double(weight) * 100 / Double(formula.scale)).rounded())
        }
        return Arguments(general: general, generalPercent: percent(formula.generalWeight),
                         household: household, householdPercent: percent(formula.householdWeight),
                         queenPercent: percent(formula.queenWeight),
                         effective: effective.formatted(.number.precision(.fractionLength(1))
                            .locale(Locale(identifier: language.rawValue))))
    }

    static func effective(_ value: Double, language: Preferences.Language) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: language.rawValue)))
    }

    struct LegacyShares: Equatable {
        let villageWeight: Int
        let householdWeight: Int
        let queenWeight: Int
        let village: Int
        let household: Int
        var total: Int { village + household }
    }

    static func shares(formula: RiskFormulaView?, general: Int, household: Int) -> LegacyShares? {
        guard let formula, formula.scale > 0 else { return nil }
        func percent(_ weight: Int, level: Int = Int(maximumLevel)) -> Int {
            Int((Double(weight * level) * 100 / (Double(formula.scale) * maximumLevel)).rounded())
        }
        let clampedGeneral = min(max(general, 0), Int(maximumLevel))
        let clampedHousehold = min(max(household, 0), Int(maximumLevel))
        return LegacyShares(villageWeight: percent(formula.generalWeight),
                            householdWeight: percent(formula.householdWeight),
                            queenWeight: percent(formula.queenWeight),
                            village: percent(formula.generalWeight, level: clampedGeneral),
                            household: percent(formula.householdWeight, level: clampedHousehold))
    }

    static func share(_ used: Int, of weight: Int, language: Preferences.Language) -> String {
        AppLocalization.format("risk.formula.share", language: language, used, weight)
    }

    struct Shares: Equatable {
        let village: Int
        let household: Int
        let queen: Int
    }

    static func shares(formula: RiskFormulaView?) -> Shares? {
        guard let formula, formula.scale > 0 else { return nil }
        let weights = [formula.generalWeight, formula.householdWeight, formula.queenWeight]
        guard weights.allSatisfy({ $0 >= 0 }),
              weights.map(Double.init).reduce(0, +) == Double(formula.scale) else { return nil }
        let exact = weights.map { Double($0) * 100 / Double(formula.scale) }
        var rounded = exact.map { Int($0.rounded(.down)) }
        let remaining = 100 - rounded.reduce(0, +)
        guard (0...weights.count).contains(remaining) else { return nil }
        let order = exact.indices.sorted {
            let left = exact[$0] - Double(rounded[$0])
            let right = exact[$1] - Double(rounded[$1])
            return left == right ? $0 < $1 : left > right
        }
        for index in order.prefix(remaining) {
            rounded[index] += 1
        }
        return Shares(village: rounded[0], household: rounded[1], queen: rounded[2])
    }

    static func shares(influence: RiskInfluenceView?, fallback: RiskFormulaView?) -> Shares? {
        guard let influence else { return shares(formula: fallback) }
        let exact = [influence.village, influence.household, influence.queen].map { $0 * 100 }
        guard exact.allSatisfy({ $0.isFinite && $0 >= 0 }),
              abs(exact.reduce(0, +) - 100) < 0.000001 else { return nil }
        var rounded = exact.map { Int($0.rounded(.down)) }
        let remaining = 100 - rounded.reduce(0, +)
        guard (0...exact.count).contains(remaining) else { return nil }
        let order = exact.indices.sorted {
            let left = exact[$0] - Double(rounded[$0])
            let right = exact[$1] - Double(rounded[$1])
            return left == right ? $0 < $1 : left > right
        }
        for index in order.prefix(remaining) { rounded[index] += 1 }
        return Shares(village: rounded[0], household: rounded[1], queen: rounded[2])
    }
}

struct RiskStackedBar: View {
    let shares: RiskFormulaPresentation.Shares
    var width: CGFloat = 160

    var body: some View {
        let unit = width / 100
        HStack(spacing: 0) {
            Color.blue.frame(width: CGFloat(shares.village) * unit)
            Color.orange.frame(width: CGFloat(shares.household) * unit)
            Color.purple.frame(width: CGFloat(shares.queen) * unit)
        }
        .frame(width: width, height: 10, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .accessibilityHidden(true)
    }
}

/// Legend dot for the stacked-bar colours.
struct RiskLegendDot: View {
    let color: Color
    var body: some View { Circle().fill(color).frame(width: 8, height: 8).accessibilityHidden(true) }
}

enum QueenFocusPresentation {
    struct Option: Identifiable {
        let focus: QueenFocus
        let key: String
        let icon: String
        var id: QueenFocus { focus }
    }

    static let options: [Option] = [
        Option(focus: .none, key: "queen.focus.none", icon: "circle.slash"),
        Option(focus: .moreResidents, key: "queen.focus.residents", icon: "person.3.fill"),
        Option(focus: .buildFarms, key: "queen.focus.farms", icon: "leaf.fill"),
        Option(focus: .learnMore, key: "queen.focus.learning", icon: "graduationcap.fill")
    ]
}

/// Per-household breakdown for house cards, matching the Castle tab table.
struct RiskFormulaBreakdown: View {
    let influence: RiskInfluenceView?
    let formula: RiskFormulaView?
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        if let shares = RiskFormulaPresentation.shares(influence: influence, fallback: formula) {
            VStack(alignment: .leading, spacing: 3) {
                row(.blue, "risk.formula.village", "\(shares.village)%")
                row(.orange, "risk.formula.household", "\(shares.household)%")
                row(.purple, "risk.formula.queen", "\(shares.queen)%")
                RiskStackedBar(shares: shares, width: 110)
            }
            .font(.caption)
        } else {
            Text(DetailPresentation.unavailable(preferences)).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func row(_ color: Color, _ key: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            RiskLegendDot(color: color)
            Text(preferences.text(key))
            Spacer(minLength: 6)
            Text(value).monospacedDigit()
        }
    }
}
