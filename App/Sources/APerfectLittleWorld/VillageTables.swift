import SwiftUI
import GameCore

struct VillageTables: View {
    enum Section: String, CaseIterable {
        case map = "Kaart", workers = "Werkers", houses = "Huizen", buildings = "Gebouwen", resources = "Grondstoffen", events = "Gebeurtenissen"
    }
    @EnvironmentObject private var preferences: Preferences
    let section: Section
    let snapshot: WorldSnapshot
    @ObservedObject var controller: EngineController
    let events: [GameEventView]
    var hasMoreEvents = false
    var loadMoreEvents: () -> Void = {}
    let open: (String) -> Void
    @State private var minimumSeverity: EventSeverity = .low
    @State private var kindFilter = ""
    @State private var expandedSkills: Set<ID> = []

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(preferences.text(section.rawValue)).font(.title2.bold()).foregroundStyle(.indigo)
            if section == .workers {
                HStack {
                    Text(preferences.text("General risk"))
                    RiskSlider(value: snapshot.generalRiskLevel, label: preferences.text("General risk"), enabled: controller.canEditRisk) {
                        _ = controller.setGeneralRisk($0)
                    }.frame(width: 240)
                }.help(preferences.text("Risk weights depend on queen strictness."))
            }
            if section == .events {
                HStack {
                    Picker(preferences.text("Minimum ernst"), selection: $minimumSeverity) {
                        ForEach(EventSeverity.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0) }
                    }.frame(width: 230)
                    Picker(preferences.text("Event type"), selection: $kindFilter) {
                        Text(preferences.text("Alle")).tag("")
                        ForEach(EventKind.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0.rawValue) }
                    }.frame(width: 260)
                }
                if filteredEvents.isEmpty { Text(preferences.text("No events")).foregroundStyle(.secondary) }
            }
            GeometryReader { geometry in
              ScrollView([.horizontal, .vertical]) {
                Grid(alignment: .topLeading, horizontalSpacing: 18, verticalSpacing: 12) {
                    switch section {
                    case .workers:
                        header(["Naam", "Geslacht", "Leeftijd", "Activiteit", "Vaardigheden", "Woont in", "Werkt in"])
                        ForEach(snapshot.workers) { worker in
                            GridRow(alignment: .top) {
                                Button(worker.name) { open("worker:\(worker.id)") }
                                Text(preferences.text(worker.sex.rawValue))
                                Text(preferences.text(worker.kind.rawValue))
                                VStack(alignment: .leading) {
                                    Text(preferences.text(worker.activity.rawValue))
                                    if let skill = worker.studyingSkill { Text("\(detailText("Study target", preferences)): \(preferences.text(skill.rawValue))").foregroundStyle(.secondary) }
                                }
                                VStack(alignment: .leading) {
                                    if worker.skills.isEmpty { Text(detailText("No skills", preferences)).foregroundStyle(.secondary) }
                                    ForEach(Array((expandedSkills.contains(worker.id) ? worker.skills : Array(worker.skills.prefix(3))))) { skill in
                                        Text("• \(preferences.text(skill.skill.rawValue)) \(skill.level)")
                                    }
                                    if worker.skills.count > 3 {
                                        Button(expandedSkills.contains(worker.id) ? detailText("Fewer skills", preferences) : "+\(worker.skills.count - 3) \(detailText("More skills", preferences))") {
                                            if expandedSkills.contains(worker.id) { expandedSkills.remove(worker.id) } else { expandedSkills.insert(worker.id) }
                                        }
                                    }
                                }
                                Text(DetailPresentation.home(worker, in: snapshot) ?? "0")
                                Text(DetailPresentation.workplace(worker, in: snapshot, preferences: preferences) ?? "0")
                            }
                        }
                    case .houses:
                        header(["Naam", "Level", "Plek", "Voorraad", "Budget", "Bewoners", "Katten", "Household risk", "Effective risk"])
                        ForEach(snapshot.houses.sorted { $0.level == $1.level ? $0.name < $1.name : $0.level > $1.level }) { house in
                            GridRow(alignment: .top) {
                                Button(house.name) { open("house:\(house.id)") }
                                Text("\(house.level)")
                                Text("\(house.residentIDs.count) / \(house.capacity)")
                                VStack(alignment: .leading) {
                                    if house.inventory.isEmpty { Text(detailText("No stock", preferences)).foregroundStyle(.secondary) }
                                    ForEach(Array(house.inventory.enumerated()), id: \.offset) { _, item in Text("• \(preferences.text(item.resource.rawValue)): \(item.amount)") }
                                }
                                Text("\(house.householdBudget)")
                                VStack(alignment: .leading) {
                                    if house.residentNames.isEmpty { Text(detailText("No residents", preferences)).foregroundStyle(.secondary) }
                                    ForEach(Array(house.residentNames.enumerated()), id: \.offset) { _, name in Text("• " + name) }
                                }
                                Text("0")
                                RiskSlider(value: house.riskLevel, label: "\(preferences.text("Household risk")): \(house.name)", enabled: controller.canEditRisk) {
                                    _ = controller.setHouseholdRisk(houseID: house.id, $0)
                                }.frame(width: 150).help(preferences.text("Risk weights depend on queen strictness."))
                                Text(house.effectiveRisk, format: .number.precision(.fractionLength(2)))
                                    .help(preferences.text("Risk weights depend on queen strictness."))
                            }
                        }
                    case .buildings:
                        header(["Naam", "Type", "Level", "Werkers", "Duur", "Status"])
                        ForEach(snapshot.buildings) { building in
                            GridRow(alignment: .top) {
                                Button(building.name ?? preferences.text(building.type.rawValue)) { open("building:\(building.id)") }
                                Text(preferences.text(building.type.rawValue))
                                Text("\(building.level)")
                                Text("\(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
                                if let days = DetailPresentation.duration(building, in: snapshot) {
                                    Text("\(days) · \(detailText("Unused days", preferences))")
                                } else {
                                    Text("0").help(detailText("Duration unavailable", preferences))
                                }
                                Text(preferences.text(building.status.rawValue))
                            }
                        }
                    case .resources:
                        header(["Grondstof", "Totale voorraad"])
                        ForEach(Array(snapshot.resourceTotals.enumerated()), id: \.offset) { _, resource in
                            GridRow(alignment: .top) { Text(preferences.text(resource.resource.rawValue)); Text("\(resource.amount)") }
                        }
                        GridRow { Text(preferences.text("Hoofdgebouw")).bold(); Text("\(preferences.text("Level")) \(snapshot.queen.mainBuildingLevel)") }
                        GridRow { Text(preferences.text("Uitgegeven")); Text("\(snapshot.queen.moneySpentTotal) \(preferences.text("munten"))") }
                        GridRow { Text(preferences.text("Verdiend")); Text("\(snapshot.queen.moneyEarnedTotal) \(preferences.text("munten"))") }
                        GridRow { Text(preferences.text("Eten koningin")); Text("\(snapshot.queen.food)") }
                    case .events:
                        header(["Dag", "Tijd", "Ernst", "Gebeurtenis", "Details"])
                        ForEach(filteredEvents) { event in
                            GridRow(alignment: .top) {
                                Text("\(event.day)")
                                Text(String(format: "%02d:%02d", event.minuteOfDay / 60, event.minuteOfDay % 60))
                                Text(preferences.text(preferences.severity(event).rawValue))
                                Text(preferences.text(event.kind.rawValue))
                                Text(eventSummary(event, preferences: preferences))
                            }
                        }
                    case .map: EmptyView()
                    }
                }.font(.callout).padding(14)
                 .frame(minWidth: geometry.size.width, minHeight: geometry.size.height, alignment: .topLeading)
              }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
             .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            if section == .events && hasMoreEvents {
                Button(preferences.text("Load more"), action: loadMoreEvents)
            }
            if section == .houses || section == .buildings {
                Text(detailText("Unavailable values", preferences)).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private var filteredEvents: [GameEventView] {
        events.filter { preferences.severity($0) >= minimumSeverity && (kindFilter.isEmpty || $0.kind.rawValue == kindFilter) }
            .sorted { ($0.day, $0.minuteOfDay, $0.id) > ($1.day, $1.minuteOfDay, $1.id) }
    }
    private func header(_ titles: [String]) -> some View {
        GridRow(alignment: .top) { ForEach(Array(titles.enumerated()), id: \.offset) { _, title in Text(preferences.text(title)).font(.caption.bold()).foregroundStyle(.secondary) } }
    }
}

@MainActor func eventSummary(_ event: GameEventView, preferences: Preferences) -> String {
    event.facts.map { fact in
        if let text = fact.text { return "\(preferences.text(fact.key)): \(["cause", "skill", "activity"].contains(fact.key) ? preferences.text(text) : text)" }
        if let number = fact.number { return "\(preferences.text(fact.key)): \(number)" }
        if let id = fact.entityID { return "\(preferences.text(fact.key)): #\(id)" }
        return preferences.text(fact.key)
    }.joined(separator: " · ")
}
