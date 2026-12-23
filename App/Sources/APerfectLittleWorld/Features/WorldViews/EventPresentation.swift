import Foundation
import GameCore

@MainActor
enum EventPresentation {
    static func severityKey(_ severity: EventSeverity) -> String {
        switch severity {
        case .low: "event.severity.low"
        case .normal: "event.severity.normal"
        case .high: "event.severity.high"
        case .critical: "event.severity.critical"
        }
    }

    private static let factKeys: [String: String] = [
        "animal": "event.fact.animal",
        "amount": "event.fact.amount",
        "building": "event.fact.building",
        "cat": "event.fact.cat",
        "egg": "event.fact.egg",
        "house": "event.fact.house",
        "level": "event.fact.level",
        "mother": "event.fact.mother",
        "mouse": "event.fact.mouse",
        "price": "event.fact.price",
        "quantity": "event.fact.quantity",
        "residents": "event.fact.residents",
        "temperature": "event.fact.temperature",
        "workplace": "event.fact.workplace",
        "x": "event.fact.x",
        "y": "event.fact.y",
        "delayMinutes": "event.fact.delay",
        "locationX": "event.fact.locationX",
        "locationY": "event.fact.locationY",
        "targetLevel": "event.fact.targetLevel",
        "stallCount": "event.fact.stallCount",
        "missedMeals": "event.fact.missedMeals",
        "buildingType": "event.fact.buildingType",
        "subject": "event.fact.subject",
        "recipient": "event.fact.recipient",
        "buyer": "event.fact.buyer",
        "seller": "event.fact.seller",
        "fee": "event.fact.fee",
        "activity": "event.fact.activity",
        "cause": "event.fact.cause",
        "action": "event.fact.action",
        "item": "event.fact.item",
        "skill": "event.fact.skill",
        "from": "event.fact.from",
        "to": "event.fact.to"
    ]

    private static let actionValueKeys: [String: String] = [
        "added": "event.action.added",
        "removed": "event.action.removed",
        "appeared": "event.action.appeared",
        "starved": "event.action.starved",
        "laid": "event.action.laid",
        "hatched": "event.action.hatched",
        "incubated": "event.action.incubated",
        "collected": "event.action.collected",
        "death": "event.action.death",
        "relocation": "event.action.relocation",
        "forcedBirth": "event.action.forcedBirth",
        "protectFamilyTransfer": "event.action.familyMoved",
        "study": "event.action.study"
    ]

    private static let causeValueKeys: [String: String] = [
        "no adult": "event.cause.noAdult",
        "parentless": "event.cause.parentless",
        "starvation": "event.cause.starvation",
        "queen intervention": "event.cause.queen"
    ]

    private static let jobValueKeys: [String: String] = [
        "wood": "event.job.wood",
        "iron": "event.job.iron",
        "stone": "event.job.stone",
        "hunting": "event.job.hunting",
        "plant": "event.job.plant",
        "farm": "event.job.farm",
        "craftWood": "event.job.craftWood",
        "craftIron": "event.job.craftIron",
        "craftStone": "event.job.craftStone",
        "teacher": "event.job.teacher",
        "student": "event.job.student",
        "builder": "event.job.builder",
        "market": "event.job.market",
        "errand": "event.job.errand",
        "restaurant": "event.job.restaurant"
    ]

    private static let itemValueKeys: [String: String] = [
        "fence": "event.item.fence",
        "grindingStone": "event.item.grindingStone",
        "grinding_stone": "event.item.grindingStone",
        "gun": "event.item.gun",
        "pickaxe": "event.item.pickaxe",
        "pencil": "event.item.pencil",
        "shovel": "event.item.shovel"
    ]

    static func valueKey(for factKey: String, text: String) -> String? {
        switch factKey {
        case "action": actionValueKeys[text]
        case "cause": causeValueKeys[text]
        case "activity": jobValueKeys[text]
        case "item": itemValueKeys[text]
        case "skill": Skill(rawValue: text).map(AppLocalization.PresentationKeys.skill)
        default: nil
        }
    }

    static func key(_ kind: EventKind) -> String {
        switch kind {
        case .gameOver: "event.kind.gameOver"
        case .villagerDeath: "event.kind.death"
        case .queenIntervention: "event.kind.intervention"
        case .starvationWarning: "event.kind.hungerWarning"
        case .childAtRisk: "event.kind.childAtRisk"
        case .buildingCollapse: "event.kind.collapse"
        case .homelessness: "event.kind.homelessness"
        case .birth: "event.kind.birth"
        case .adulthood: "event.kind.adulthood"
        case .adoption: "event.kind.adoption"
        case .move: "event.kind.move"
        case .starvationRecovery: "event.kind.hungerRecovery"
        case .skillLevelUp: "event.kind.skillLevelUp"
        case .buildingCompleted: "event.kind.buildingDone"
        case .buildingUpgradeCompleted: "event.kind.upgradeDone"
        case .constructionAbandoned: "event.kind.abandoned"
        case .marketOpened: "event.kind.marketOpened"
        case .gatheringChest: "event.kind.chest"
        case .mouseFoodLoss: "event.kind.mouseFoodLoss"
        case .catCatchesMouse: "event.kind.catHunt"
        case .mouseAppearsOrDies: "event.kind.mouseLifecycle"
        case .buildingWorkStarted: "event.kind.workStarted"
        case .marketTrade: "event.kind.marketTrade"
        case .jobOrStudyAssignment: "event.kind.assignment"
        case .catAssignedOrRehomed: "event.kind.catAssignment"
        case .coopLifecycle: "event.kind.coopLifecycle"
        case .slippedOnIce: "event.kind.iceSlip"
        case .immigrationArrival: "event.kind.immigration"
        case .pregnancyStarted: "event.kind.pregnancy"
        case .busInstructionFailed: "event.kind.busOrderFailed"
        case .busJourneyFailed: "event.kind.busTripFailed"
        case .feastStarted: "event.kind.feastStarted"
        }
    }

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
        case .feastStarted: "🎉"
        case .gatheringChest: "🪙"
        case .mouseFoodLoss, .mouseAppearsOrDies: "🐭"
        case .catCatchesMouse, .catAssignedOrRehomed: "🐈"
        case .buildingWorkStarted: "🛠️"
        case .coopLifecycle: "🐔"
        case .slippedOnIce: "🧊"
        case .immigrationArrival: "🧳"
        case .busInstructionFailed, .busJourneyFailed: "🚌"
        }
    }

    static func filtered(_ events: [GameEventView], kind: String, severity: String, preferences: Preferences) -> [GameEventView] {
        events.filter { (kind.isEmpty || $0.kind.rawValue == kind) &&
                        (severity.isEmpty || preferences.severity($0).rawValue == severity) }
            .sorted { ($0.day, $0.minuteOfDay, $0.id) > ($1.day, $1.minuteOfDay, $1.id) }
    }

    static func summary(_ event: GameEventView, preferences: Preferences, snapshot: WorldSnapshot? = nil) -> String {
        var parts = event.facts.map { fact in
            let labelKey = factKeys[fact.key] ?? fact.key
            let label = preferences.text(labelKey)
            var values: [String] = []
            if let text = fact.text {
                let typed = ["cause", "skill", "activity", "action", "item", "buildingType"].contains(fact.key)
                let queen = fact.key == "buyer" && fact.entityID == nil && text == "queen"
                let localizedKey = valueKey(for: fact.key, text: text)
                values.append(typed || queen ? preferences.text(queen ? "event.buyer.queen" : (localizedKey ?? text)) : text)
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
                let label = AppLocalization.string("event.building.current", language: preferences.language)
                parts.append("\(label): \(preferences.text(AppLocalization.PresentationKeys.buildingType(currentType)))")
            } else {
                let unknown = AppLocalization.string("event.building.unknown", language: preferences.language)
                parts.append(unknown)
            }
        }
        return parts.joined(separator: " · ")
    }

    static func locale(_ preferences: Preferences) -> Locale {
        Locale(identifier: preferences.language.rawValue)
    }
}
