import Foundation
import GameCore

@MainActor
func detailText(_ key: String, _ preferences: Preferences) -> String {
    DetailPresentation.text(key, preferences)
}

enum DetailPresentation {
    static func buildingIcon(_ type: BuildingType) -> String {
        switch type {
        case .main: "building.columns"
        case .house: "house"
        case .school: "books.vertical"
        case .forge: "hammer"
        case .stoneMasonry: "square.stack.3d.up"
        case .woodWorker: "wrench.and.screwdriver"
        case .farmPlants: "leaf"
        case .farmAnimals: "pawprint"
        case .chickenCoop: "house"
        case .woodGathererOffice: "tree"
        case .ironGathererOffice: "gearshape"
        case .stoneGathererOffice: "mountain.2"
        case .huntingOffice: "scope"
        case .market: "storefront"
        case .restaurant: "fork.knife"
        }
    }

    enum Duration: Equatable {
        case empty(Int)
        case occupied(Int)
        case idle(Int)
        case active(completeDays: Int?, today: Bool)
        case notApplicable
        case unavailable
    }

    /// Localized detail label via locale keys (all supported languages).
    @MainActor static func text(_ key: String, _ preferences: Preferences) -> String {
        preferences.text(key)
    }

    @MainActor static func unavailable(_ preferences: Preferences) -> String {
        text(LocalizationKeys.unavailable, preferences)
    }

    @MainActor static func yesNo(_ value: Bool, preferences: Preferences) -> String {
        text(value ? LocalizationKeys.yes : LocalizationKeys.no, preferences)
    }

    @MainActor static func birthAdults(_ women: Int, hasAdultMale: Bool, preferences: Preferences) -> String {
        AppLocalization.format("ui.birth.adults", language: preferences.language,
                               String(women), yesNo(hasAdultMale, preferences: preferences))
    }

    /// Laying and brooding are independent; older snapshots may not know laying state.
    @MainActor static func coopAnimalStates(_ animal: CoopAnimalView, preferences: Preferences) -> [String] {
        guard !animal.isRooster && !animal.isChick else { return [] }
        var states: [String] = []
        if animal.isBroody { states.append(text("coop.hen.broodyState", preferences)) }
        if let nestBox = animal.nestBox {
            states.append(AppLocalization.format("detail.nestBox", language: preferences.language, nestBox + 1))
        }
        if let eggCount = animal.broodyEggCount, eggCount > 0 {
            states.append(AppLocalization.format("detail.incubatingEggs", language: preferences.language, eggCount))
        }
        if animal.isLaying == true {
            states.append(preferences.text("detail.layingEgg"))
        } else if animal.isLaying == nil {
            states.append(preferences.text("detail.layingStatusUnknown"))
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
        return AppLocalization.format("detail.eggsCollectedByPerson", language: preferences.language, count, name)
    }

    static func workerNames(_ ids: [ID], in snapshot: WorldSnapshot) -> [String] {
        let workers = Dictionary(snapshot.workers.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        return ids.map { workers[$0] ?? "#\($0)" }
    }

    static func isAboardBus(_ worker: WorkerView, in snapshot: WorldSnapshot) -> Bool {
        snapshot.busService?.passengerIDs?.contains(worker.id) == true ||
            snapshot.busService?.secondBus?.passengerIDs.contains(worker.id) == true
    }

    static func home(_ worker: WorkerView, in snapshot: WorldSnapshot) -> String? {
        worker.homeName ?? snapshot.houses.first(where: { $0.id == worker.homeID })?.name
    }

    @MainActor static func value(_ value: Int?, preferences: Preferences) -> String {
        value.map(String.init) ?? unavailable(preferences)
    }

    @MainActor static func workplace(_ worker: WorkerView, in snapshot: WorldSnapshot, preferences: Preferences) -> String? {
        guard let building = snapshot.buildings.first(where: { $0.id == worker.workplaceID }) else {
            return worker.workplaceName
        }
        let type = preferences.text(AppLocalization.PresentationKeys.buildingType(building.type))
        guard let name = worker.workplaceName ?? building.name, name != type else { return type }
        return "\(name) (\(type))"
    }

    /// Pupils learning at school read "Studeert in"; teachers keep "Werkt in".
    static func isStudying(_ worker: WorkerView, in snapshot: WorldSnapshot) -> Bool {
        guard let school = snapshot.school, !school.teacherIDs.contains(worker.id) else { return false }
        if school.pupilIDs.contains(worker.id) { return true }
        return worker.workplaceID == school.buildingID && worker.age != nil
    }

    static func workplaceLabelKey(_ worker: WorkerView, in snapshot: WorldSnapshot) -> String {
        isStudying(worker, in: snapshot) ? "resident.school.label" : "resident.workplace.label"
    }

    static func catCount(in house: HouseView, snapshot: WorldSnapshot) -> Int? {
        if let count = house.catCount { return count }
        return cats(in: house, snapshot: snapshot)?.count
    }

    static func catNames(in house: HouseView, snapshot: WorldSnapshot) -> [String]? {
        if let names = house.catNames { return names }
        return cats(in: house, snapshot: snapshot)?.compactMap(\.name)
    }

    private static func cats(in house: HouseView, snapshot: WorldSnapshot) -> [AnimalView]? {
        let cats = snapshot.animals.filter { $0.kind == .cat }
        guard cats.allSatisfy({ $0.homeID != nil }) else { return nil }
        return cats.filter { $0.homeID == house.id }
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
            return AppLocalization.format("duration.empty.value", language: preferences.language, String(days))
        case .occupied(let days):
            return AppLocalization.format("duration.occupied.value", language: preferences.language, String(days))
        case .idle(let days):
            return AppLocalization.format("duration.idle.value", language: preferences.language, String(days))
        case .active(let completeDays, let today):
            let prefix = completeDays.map(String.init) ?? unavailable(preferences)
            let key = today && includeToday ? "duration.active.today" : "duration.active.value"
            return AppLocalization.format(key, language: preferences.language, prefix)
        case .notApplicable:
            return text("building.duration.na", preferences)
        case .unavailable:
            return unavailable(preferences)
        }
    }

    @MainActor static func productionText(_ amounts: [ResourceAmount]?, preferences: Preferences) -> String {
        guard let amounts else { return unavailable(preferences) }
        guard !amounts.isEmpty else { return "0" }
        return amounts.map { "\(preferences.text($0.resource.rawValue)): \($0.amount)" }.joined(separator: ", ")
    }

    static func animalType(_ animal: CoopAnimalView) -> String {
        animal.isChick ? "Chick" : animal.isRooster ? "Rooster" : "Hen"
    }
}
