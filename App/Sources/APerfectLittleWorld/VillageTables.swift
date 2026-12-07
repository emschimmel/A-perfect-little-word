import SwiftUI
import GameCore

struct VillageTables: View {
    enum Section: String, CaseIterable {
        case map = "Kaart", workers = "Werkers", houses = "Huizen", buildings = "Gebouwen", resources = "Grondstoffen", events = "Gebeurtenissen"
    }
    let section: Section
    let snapshot: WorldSnapshot
    let events: [GameEventView]
    let open: (String) -> Void
    @State private var minimumSeverity: EventSeverity = .low

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(section.rawValue).font(.title2.bold()).foregroundStyle(.indigo)
            if section == .events {
                Picker("Minimum ernst", selection: $minimumSeverity) {
                    Text("Alle").tag(EventSeverity.low)
                    Text("Normaal").tag(EventSeverity.normal)
                    Text("Hoog").tag(EventSeverity.high)
                    Text("Kritiek").tag(EventSeverity.critical)
                }.frame(width: 230)
                Text("Alleen gebeurtenissen ontvangen tijdens deze sessie; volledige historie is nog niet aangesloten.")
                    .font(.caption).foregroundStyle(.secondary)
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
                                Text(worker.sex.rawValue)
                                Text(worker.kind.rawValue)
                                Text(worker.activityText)
                                VStack(alignment: .leading) {
                                    ForEach(worker.skills) { skill in Text("• \(skill.skill.rawValue) \(skill.level)") }
                                }
                                Text(worker.homeName ?? "—")
                                Text(worker.workplaceName ?? "—")
                            }
                        }
                    case .houses:
                        header(["Naam", "Level", "Plek", "Voorraad", "Budget", "Bewoners", "Katten"])
                        ForEach(snapshot.houses.sorted { $0.level == $1.level ? $0.name < $1.name : $0.level > $1.level }) { house in
                            GridRow(alignment: .top) {
                                Button(house.name) { open("house:\(house.id)") }
                                Text("\(house.level)")
                                Text("\(house.residentIDs.count) / \(house.capacity)")
                                VStack(alignment: .leading) {
                                    ForEach(Array(house.inventory.enumerated()), id: \.offset) { _, item in Text("• \(item.resource.rawValue): \(item.amount)") }
                                }
                                Text("\(house.householdBudget)")
                                VStack(alignment: .leading) { ForEach(Array(house.residentNames.enumerated()), id: \.offset) { _, name in Text("• " + name) } }
                                Text("—")
                            }
                        }
                    case .buildings:
                        header(["Naam", "Type", "Level", "Werkers", "Duur", "Status"])
                        ForEach(snapshot.buildings) { building in
                            GridRow(alignment: .top) {
                                Button(building.name ?? building.type.rawValue) { open("building:\(building.id)") }
                                Text(building.type.rawValue)
                                Text("\(building.level)")
                                Text("\(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
                                Text("—")
                                Text(building.status.rawValue)
                            }
                        }
                    case .resources:
                        header(["Grondstof", "Totale voorraad"])
                        ForEach(Array(snapshot.resourceTotals.enumerated()), id: \.offset) { _, resource in
                            GridRow(alignment: .top) { Text(resource.resource.rawValue); Text("\(resource.amount)") }
                        }
                        GridRow { Text("Hoofdgebouw").bold(); Text("Level \(snapshot.queen.mainBuildingLevel)") }
                        GridRow { Text("Uitgegeven"); Text("\(snapshot.queen.moneySpentTotal) munten") }
                        GridRow { Text("Verdiend"); Text("\(snapshot.queen.moneyEarnedTotal) munten") }
                        GridRow { Text("Eten koningin"); Text("\(snapshot.queen.food)") }
                    case .events:
                        header(["Dag", "Tijd", "Ernst", "Gebeurtenis", "Details"])
                        ForEach(events.filter { $0.defaultSeverity >= minimumSeverity }) { event in
                            GridRow(alignment: .top) {
                                Text("\(event.day)")
                                Text(String(format: "%02d:%02d", event.minuteOfDay / 60, event.minuteOfDay % 60))
                                Text(event.defaultSeverity.rawValue)
                                Text(event.kind.rawValue)
                                Text(eventSummary(event))
                            }
                        }
                    case .map: EmptyView()
                    }
                }.font(.callout).padding(14)
                 .frame(minWidth: geometry.size.width, minHeight: geometry.size.height, alignment: .topLeading)
              }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
             .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            if section == .houses || section == .buildings {
                Text("— = niet beschikbaar in de huidige snapshot.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
    private func header(_ titles: [String]) -> some View {
        GridRow(alignment: .top) { ForEach(Array(titles.enumerated()), id: \.offset) { _, title in Text(title).font(.caption.bold()).foregroundStyle(.secondary) } }
    }
}

func eventSummary(_ event: GameEventView) -> String {
    event.facts.map { fact in
        if let text = fact.text { return "\(fact.key): \(text)" }
        if let number = fact.number { return "\(fact.key): \(number)" }
        if let id = fact.entityID { return "\(fact.key): #\(id)" }
        return fact.key
    }.joined(separator: " · ")
}
