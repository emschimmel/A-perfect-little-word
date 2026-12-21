import Foundation
import GameCore

@MainActor
enum EventPresentation {
    // Pictograms distinguish event types; severity is a separate user preference.
    static func icon(_ kind: EventKind) -> String {
        switch kind {
        case .gameOver: "🏁"
        case .villagerDeath: "🕯️"
        case .queenIntervention: "👑"
        case .starvationWarning, .starvationRecovery: "🍞"
        case .childAtRisk: "🧒"
        case .buildingCollapse, .constructionAbandoned: "🏚️"
        case .homelessness, .move: "🏠"
        case .birth: "👶"
        case .pregnancyStarted: "🤰"
        case .adulthood: "🧑"
        case .adoption: "🤝"
        case .skillLevelUp, .jobOrStudyAssignment: "📚"
        case .buildingCompleted, .buildingUpgradeCompleted: "🏗️"
        case .marketOpened, .marketTrade: "🛒"
        case .gatheringChest: "🪙"
        case .mouseFoodLoss, .mouseAppearsOrDies: "🐭"
        case .catCatchesMouse, .catAssignedOrRehomed: "🐈"
        case .buildingWorkStarted: "🛠️"
        case .coopLifecycle: "🐔"
        case .slippedOnIce: "🧊"
        case .immigrationArrival: "🧳"
        case .busInstructionFailed: "🚌"
        }
    }

    static func filtered(_ events: [GameEventView], kind: String, severity: String, preferences: Preferences) -> [GameEventView] {
        events.filter { (kind.isEmpty || $0.kind.rawValue == kind) &&
                        (severity.isEmpty || preferences.severity($0).rawValue == severity) }
            .sorted { ($0.day, $0.minuteOfDay, $0.id) > ($1.day, $1.minuteOfDay, $1.id) }
    }

    static func summary(_ event: GameEventView, preferences: Preferences, snapshot: WorldSnapshot? = nil) -> String {
        var parts = event.facts.map { fact in
            let label = fact.key == "building" ? preferences.text("Gebouwen") : preferences.text(fact.key)
            var values: [String] = []
            if let text = fact.text {
                let typed = ["cause", "skill", "activity", "action", "item", "buildingType"].contains(fact.key)
                let queen = fact.key == "buyer" && fact.entityID == nil && text == "queen"
                values.append(typed || queen ? preferences.text(text) : text)
            }
            if let number = fact.number { values.append(number.formatted(.number.locale(locale(preferences)))) }
            if values.isEmpty, let id = fact.entityID { values.append("#\(id)") }
            return values.isEmpty ? label : "\(label): \(values.joined(separator: " · "))"
        }
        if (event.kind == .buildingCompleted || event.kind == .buildingCollapse),
           !event.facts.contains(where: { $0.key == "buildingType" }) {
            let id = event.facts.first(where: { $0.key == "building" })?.entityID
            let currentType = id.flatMap { id -> BuildingType? in
                guard let snapshot else { return nil }
                if snapshot.houses.contains(where: { $0.id == id }) { return .house }
                if snapshot.castle.id == id { return .main }
                return snapshot.buildings.first(where: { $0.id == id })?.type
            }
            if let currentType {
                let label = AppLocalization.string("Huidig gebouwtype", language: preferences.language)
                parts.append("\(label): \(preferences.text(currentType.rawValue))")
            } else {
                let unknown = AppLocalization.string("Gebouwtype onbekend", language: preferences.language)
                parts.append(unknown)
            }
        }
        return parts.joined(separator: " · ")
    }

    static func locale(_ preferences: Preferences) -> Locale {
        Locale(identifier: preferences.language.rawValue)
    }
}
