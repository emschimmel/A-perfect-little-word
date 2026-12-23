import AppKit
import SwiftUI
import GameCore

enum FarmPresentation {
    static func icon(_ type: FarmType?) -> String {
        switch type {
        case .cows: "🐄"
        case .chickens: "🐔"
        case .pigs: "🐖"
        case .goats: "🐐"
        case .sheep: "🐑"
        case .grain: "🌾"
        case .potatoes: "🥔"
        case .corn: "🌽"
        case nil: "🌱"
        }
    }

    static func productionIcon(_ type: FarmType?) -> String {
        switch type {
        case .cows: "🥛"
        case .chickens: "🍗"
        case .pigs: "🥩"
        case .goats: "🧀"
        case .sheep: "🥩"
        case .grain: "🍞"
        case .potatoes: "🥔"
        case .corn: "🌽"
        case nil: "🍽️"
        }
    }

    @MainActor static func stock(_ amount: Int?, foodInventory: FoodInventory? = nil,
                                 preferences: Preferences) -> String {
        guard let amount else { return DetailPresentation.unavailable(preferences) }
        let contents = (foodInventory?.amounts ?? []).filter { $0.quantity > 0 }.map {
            "\(WalkCommerceText.foodIcon($0.kind)) \(WalkCommerceText.food($0.kind, language: preferences.language)) \($0.quantity)"
        }
        let total = "\(amount) \(preferences.text("food"))"
        return contents.isEmpty ? total : "\(contents.joined(separator: " · ")) — \(total)"
    }

    static func name(_ type: FarmType, language: Preferences.Language) -> String {
        switch type {
        case .cows: return AppLocalization.string("farm.type.cows", language: language)
        case .chickens: return AppLocalization.string("farm.type.chickens", language: language)
        case .pigs: return AppLocalization.string("farm.type.pigs", language: language)
        case .goats: return AppLocalization.string("farm.type.goats", language: language)
        case .sheep: return AppLocalization.string("farm.type.sheep", language: language)
        case .grain: return AppLocalization.string("farm.type.grain", language: language)
        case .potatoes: return AppLocalization.string("farm.type.potatoes", language: language)
        case .corn: return AppLocalization.string("farm.type.corn", language: language)
        }
    }
}

struct FarmTypePicker: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    let building: BuildingView
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            FarmTypeControl(
                selected: building.farmType,
                language: preferences.language,
                enabled: controller.canRenameVillage && building.farmType != nil,
                unavailable: DetailPresentation.unavailable(preferences),
                accessibilityLabel: preferences.text("farm.type.accessibility")
            ) { type in
                let result = controller.setFarmType(buildingID: building.id, type: type)
                error = controller.persistenceError ?? result.message
                return error == nil
            }
            .frame(maxWidth: .infinity)
            .frame(height: 26)
            if let error { Text(preferences.text(error)).font(.caption).foregroundStyle(.red) }
        }
    }
}

private struct FarmTypeControl: NSViewRepresentable {
    let selected: FarmType?
    let language: Preferences.Language
    let enabled: Bool
    let unavailable: String
    let accessibilityLabel: String
    let onChange: (FarmType) -> Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        button.target = context.coordinator
        button.action = #selector(Coordinator.changed(_:))
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        let types = Array(FarmType.allCases)
        context.coordinator.types = types
        context.coordinator.selected = selected
        context.coordinator.onChange = onChange
        let titles = types.map { FarmPresentation.name($0, language: language) }
        let items = selected == nil ? [unavailable] + titles : titles
        if button.itemTitles != items {
            button.removeAllItems()
            button.addItems(withTitles: items)
        }
        button.selectItem(at: selected.flatMap { types.firstIndex(of: $0) } ?? 0)
        button.isEnabled = enabled
        button.setAccessibilityLabel(accessibilityLabel)
    }

    final class Coordinator: NSObject {
        var types: [FarmType] = []
        var selected: FarmType?
        var onChange: ((FarmType) -> Bool)?

        @objc func changed(_ button: NSPopUpButton) {
            let index = button.indexOfSelectedItem
            guard types.indices.contains(index), onChange?(types[index]) == true else {
                button.selectItem(at: selected.flatMap { types.firstIndex(of: $0) } ?? 0)
                return
            }
        }
    }
}
