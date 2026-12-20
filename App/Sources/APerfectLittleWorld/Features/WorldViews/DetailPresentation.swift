import Foundation
import GameCore

@MainActor
func detailText(_ key: String, _ preferences: Preferences) -> String {
    let strings: [String: (String, String)] = [
        "Unavailable values": ("— betekent dat gegevens niet beschikbaar zijn in de huidige snapshot.", "— means data is unavailable in the current snapshot."),
        "Not available": ("Niet beschikbaar", "Not available"),
        "No skills": ("Geen vaardigheden", "No skills"),
        "No residents": ("Geen bewoners", "No residents"),
        "No stock": ("Geen voorraad", "No stock"),
        "No animals": ("Geen dieren", "No animals"),
        "No workers": ("Geen werkers", "No workers"),
        "No home": ("Geen huis", "No home"),
        "No workplace": ("Geen werkplek", "No workplace"),
        "Age in levels": ("Leeftijd (vaardigheidsniveau)", "Age (skill level)"),
        "Study target": ("Studiedoel", "Study target"),
        "Earned yesterday": ("Gisteren verdiend", "Earned yesterday"),
        "Earned today": ("Vandaag verdiend", "Earned today"),
        "Collected today": ("Vandaag verzameld", "Collected today"),
        "Produced today": ("Vandaag geproduceerd", "Produced today"),
        "Cat names": ("Katten", "Cat names"),
        "Eggs laid today": ("Vandaag gelegde eieren", "Eggs laid today"),
        "Eggs incubating": ("Eieren in broed", "Eggs incubating"),
        "Tax per day": ("Belasting per dag", "Tax per day"),
        "Starvation warning": ("Hongerwaarschuwing", "Starvation warning"),
        "Yes": ("Ja", "Yes"), "No": ("Nee", "No"),
        "Upgrade progress": ("Voortgang verbetering", "Upgrade progress"),
        "Upgrade target": ("Doelniveau", "Target level"),
        "Assigned workers": ("Toegewezen werkers", "Assigned workers"),
        "Unused days": ("Dagen ongebruikt", "Days unused"),
        "Days empty": ("dagen leeg", "days empty"),
        "Days occupied": ("dagen bewoond", "days occupied"),
        "Complete days in use": ("volledige dagen in gebruik", "complete days in use"),
        "Today": ("vandaag", "today"),
        "Not applicable": ("Niet van toepassing", "Not applicable"),
        "Duration unavailable": ("Duur niet beschikbaar", "Duration unavailable"),
        "School session": ("School geopend", "School in session"),
        "Teachers": ("Leraren", "Teachers"), "Pupils": ("Leerlingen", "Pupils"),
        "Playground": ("Speeltuin", "Playground"),
        "Market open": ("Markt geopend", "Market open"),
        "Prices": ("Prijzen", "Prices"),
        "Animals": ("Dieren", "Animals"), "Rooster": ("Haan", "Rooster"),
        "Hen": ("Hen", "Hen"), "Chick": ("Kuiken", "Chick"),
        "Mother": ("Moeder", "Mother"), "Broody": ("Broeds", "Broody"),
        "Uncollected eggs": ("Niet opgehaalde eieren", "Uncollected eggs"),
        "Broody days left": ("Resterende broeddagen", "Broody days left"),
        "No prices": ("Geen prijzen", "No prices"),
        "More skills": ("Meer vaardigheden", "More skills"),
        "Fewer skills": ("Minder vaardigheden", "Fewer skills")
    ]
    guard let value = strings[key] else { return preferences.text(key) }
    return AppLocalization.pair(value.0, englishFallback: value.1, language: preferences.language)
}

enum DetailPresentation {
    enum Duration: Equatable {
        case empty(Int)
        case occupied(Int)
        case idle(Int)
        case active(completeDays: Int?, today: Bool)
        case notApplicable
        case unavailable
    }

    /// Laying and brooding are independent; older snapshots may not know laying state.
    @MainActor static func coopAnimalStates(_ animal: CoopAnimalView, preferences: Preferences) -> [String] {
        guard !animal.isRooster && !animal.isChick else { return [] }
        var states: [String] = []
        if animal.isBroody { states.append(detailText("Broody", preferences)) }
        if let nestBox = animal.nestBox {
            states.append(AppLocalization.pair("Nestkast \(nestBox + 1)", englishFallback: "Nest box \(nestBox + 1)",
                                               language: preferences.language))
        }
        if let eggCount = animal.broodyEggCount, eggCount > 0 {
            states.append(AppLocalization.pair("\(eggCount) broedeieren", englishFallback: "\(eggCount) incubating eggs",
                                               language: preferences.language))
        }
        if animal.isLaying == true {
            states.append(AppLocalization.pair("Legt een ei", englishFallback: "Laying an egg",
                                               language: preferences.language))
        } else if animal.isLaying == nil {
            states.append(AppLocalization.pair("Legstatus onbekend", englishFallback: "Laying status unknown",
                                               language: preferences.language))
        }
        return states
    }

    @MainActor static func recentEggCollection(for coop: CoopView, in snapshot: WorldSnapshot,
                                                preferences: Preferences) -> String? {
        let collections = snapshot.newEvents.filter { event in
            event.kind == .coopLifecycle &&
                event.facts.contains { $0.key == "action" && $0.text == "collected" } &&
                event.facts.contains { $0.key == "building" && $0.entityID == coop.buildingID }
        }
        guard let latest = collections.last,
              let collector = latest.facts.first(where: { $0.key == "subject" }),
              let name = collector.text else { return nil }
        let count = collections.filter { event in
            event.facts.contains { $0.key == "subject" && $0.entityID == collector.entityID }
        }.count
        return AppLocalization.pair("\(count) eieren verzameld door \(name)",
                                    englishFallback: "\(count) eggs collected by \(name)",
                                    language: preferences.language)
    }

    static func workerNames(_ ids: [ID], in snapshot: WorldSnapshot) -> [String] {
        let workers = Dictionary(snapshot.workers.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return ids.map { workers[$0] ?? "#\($0)" }
    }

    static func home(_ worker: WorkerView, in snapshot: WorldSnapshot) -> String? {
        worker.homeName ?? snapshot.houses.first(where: { $0.id == worker.homeID })?.name
    }

    @MainActor static func value(_ value: Int?, preferences: Preferences) -> String {
        value.map(String.init) ?? detailText("Not available", preferences)
    }

    @MainActor static func workplace(_ worker: WorkerView, in snapshot: WorldSnapshot, preferences: Preferences) -> String? {
        guard let building = snapshot.buildings.first(where: { $0.id == worker.workplaceID }) else {
            return worker.workplaceName
        }
        let type = preferences.text(building.type.rawValue)
        guard let name = worker.workplaceName ?? building.name, name != type else { return type }
        return "\(name) (\(type))"
    }

    static func catCount(in house: HouseView, snapshot: WorldSnapshot) -> Int? {
        if let count = house.catCount { return count }
        let cats = snapshot.animals.filter { $0.kind == .cat }
        guard cats.allSatisfy({ $0.homeID != nil }) else { return nil }
        return cats.filter { $0.homeID == house.id }.count
    }

    static func catNames(in house: HouseView, snapshot: WorldSnapshot) -> [String]? {
        if let names = house.catNames { return names }
        let cats = snapshot.animals.filter { $0.kind == .cat }
        guard cats.allSatisfy({ $0.homeID != nil }) else { return nil }
        return cats.filter { $0.homeID == house.id }.compactMap(\.name)
    }

    static func duration(_ house: HouseView) -> Duration {
        if house.residentIDs.isEmpty {
            return house.emptyDays.map(Duration.empty) ?? .unavailable
        }
        return house.occupiedDays.map(Duration.occupied) ?? .unavailable
    }

    static func duration(_ building: BuildingView, in snapshot: WorldSnapshot) -> Duration {
        guard building.type != .main && building.type != .chickenCoop else { return .notApplicable }
        if building.hasWorkedToday == true {
            return .active(completeDays: building.consecutiveActiveDays, today: true)
        }
        if let idle = building.consecutiveIdleDays, let active = building.consecutiveActiveDays {
            if idle > 0 { return .idle(idle) }
            if active > 0 { return .active(completeDays: active, today: false) }
            return .idle(0)
        }
        if let market = snapshot.markets.first(where: { $0.buildingID == building.id }),
           building.hasWorkedToday == nil {
            return .idle(market.unusedDays)
        }
        return .unavailable
    }

    @MainActor static func durationText(_ duration: Duration, preferences: Preferences, includeToday: Bool = true) -> String {
        switch duration {
        case .empty(let days):
            return "\(days) \(detailText("Days empty", preferences))"
        case .occupied(let days):
            return "\(days) \(detailText("Days occupied", preferences))"
        case .idle(let days):
            return "\(days) \(detailText("Days unused", preferences))"
        case .active(let completeDays, let today):
            let prefix = completeDays.map(String.init) ?? detailText("Not available", preferences)
            let completed = "\(prefix) \(detailText("Complete days in use", preferences))"
            return today && includeToday ? "\(completed) + \(detailText("Today", preferences))" : completed
        case .notApplicable:
            return detailText("Not applicable", preferences)
        case .unavailable:
            return detailText("Not available", preferences)
        }
    }

    @MainActor static func productionText(_ amounts: [ResourceAmount]?, preferences: Preferences) -> String {
        guard let amounts else { return detailText("Not available", preferences) }
        guard !amounts.isEmpty else { return "0" }
        return amounts.map { "\(preferences.text($0.resource.rawValue)): \($0.amount)" }.joined(separator: ", ")
    }

    static func animalType(_ animal: CoopAnimalView) -> String {
        animal.isChick ? "Chick" : animal.isRooster ? "Rooster" : "Hen"
    }
}
