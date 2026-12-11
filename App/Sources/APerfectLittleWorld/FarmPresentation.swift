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
        case .sheep: "🧶"
        case .grain: "🍞"
        case .potatoes: "🍟"
        case .corn: "🍿"
        case nil: "🍽️"
        }
    }

    @MainActor static func stock(_ amount: Int?, preferences: Preferences) -> String {
        guard let amount else { return detailText("Not available", preferences) }
        return "\(amount) \(preferences.text("food"))"
    }

    static func name(_ type: FarmType, dutch: Bool) -> String {
        switch type {
        case .cows: return dutch ? "Koeien" : "Cows"
        case .chickens: return dutch ? "Kippen" : "Chickens"
        case .pigs: return dutch ? "Varkens" : "Pigs"
        case .goats: return dutch ? "Geiten" : "Goats"
        case .sheep: return dutch ? "Schapen" : "Sheep"
        case .grain: return dutch ? "Graan" : "Grain"
        case .potatoes: return dutch ? "Aardappelen" : "Potatoes"
        case .corn: return dutch ? "Maïs" : "Corn"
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
                dutch: preferences.language == .nl,
                enabled: controller.canRenameVillage && building.farmType != nil,
                unavailable: detailText("Not available", preferences),
                accessibilityLabel: preferences.text("Type")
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
    let dutch: Bool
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
        let titles = types.map { FarmPresentation.name($0, dutch: dutch) }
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
