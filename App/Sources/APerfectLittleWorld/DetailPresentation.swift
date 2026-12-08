import Foundation
import GameCore

@MainActor
func detailText(_ key: String, _ preferences: Preferences) -> String {
    let strings: [String: (String, String)] = [
        "Unavailable values": ("0 kan betekenen dat gegevens niet beschikbaar zijn.", "0 may mean data is unavailable."),
        "No skills": ("Geen vaardigheden", "No skills"),
        "No residents": ("Geen bewoners", "No residents"),
        "No stock": ("Geen voorraad", "No stock"),
        "No animals": ("Geen dieren", "No animals"),
        "No workers": ("Geen werkers", "No workers"),
        "Age in levels": ("Leeftijd (vaardigheidsniveau)", "Age (skill level)"),
        "Study target": ("Studiedoel", "Study target"),
        "Earned yesterday": ("Gisteren verdiend", "Earned yesterday"),
        "Tax per day": ("Belasting per dag", "Tax per day"),
        "Starvation warning": ("Hongerwaarschuwing", "Starvation warning"),
        "Yes": ("Ja", "Yes"), "No": ("Nee", "No"),
        "Upgrade progress": ("Voortgang verbetering", "Upgrade progress"),
        "Upgrade target": ("Doelniveau", "Target level"),
        "Assigned workers": ("Toegewezen werkers", "Assigned workers"),
        "Unused days": ("Dagen ongebruikt", "Days unused"),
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
    return preferences.language == .nl ? value.0 : value.1
}

enum DetailPresentation {
    static func workerNames(_ ids: [ID], in snapshot: WorldSnapshot) -> [String] {
        let workers = Dictionary(snapshot.workers.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return ids.map { workers[$0] ?? "#\($0)" }
    }

    static func home(_ worker: WorkerView, in snapshot: WorldSnapshot) -> String? {
        worker.homeName ?? snapshot.houses.first(where: { $0.id == worker.homeID })?.name
    }

    @MainActor static func workplace(_ worker: WorkerView, in snapshot: WorldSnapshot, preferences: Preferences) -> String? {
        if let name = worker.workplaceName { return name }
        guard let building = snapshot.buildings.first(where: { $0.id == worker.workplaceID }) else { return nil }
        return building.name ?? preferences.text(building.type.rawValue)
    }

    static func duration(_ building: BuildingView, in snapshot: WorldSnapshot) -> Int? {
        guard let market = snapshot.market, market.buildingID == building.id else { return nil }
        return market.unusedDays
    }

    static func animalType(_ animal: CoopAnimalView) -> String {
        animal.isChick ? "Chick" : animal.isRooster ? "Rooster" : "Hen"
    }
}
