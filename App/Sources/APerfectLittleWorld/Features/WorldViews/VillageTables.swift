import SwiftUI
import GameCore

private func skillSymbol(_ skill: Skill) -> String {
    switch skill {
    case .woodWorking: "hammer.fill"
    case .ironWorking: "hammer"
    case .stoneWorking: "cube.fill"
    case .buildingEfficiency: "building.2.fill"
    case .woodGathering: "tree.fill"
    case .ironGathering: "wrench.and.screwdriver"
    case .stoneGathering: "mountain.2.fill"
    case .hunting: "scope"
    case .farming: "leaf.fill"
    case .trading: "cart.fill"
    case .teaching: "book.fill"
    }
}

struct VillageTables: View {
    enum Section: String, CaseIterable {
        case map = "Kaart", workers = "Werkers", houses = "Huizen", buildings = "Gebouwen"
        case farms = "Boerderijen", coops = "Kippenhokken", main = "Kasteel"
        case events = "Gebeurtenissen"
    }
    private enum WorkerSort {
        case workplaceType, homeName
    }
    @EnvironmentObject private var preferences: Preferences
    let section: Section
    let snapshot: WorldSnapshot
    @ObservedObject var controller: EngineController
    let events: [GameEventView]
    var hasMoreEvents = false
    var loadMoreEvents: () -> Void = {}
    var followWorker: ((ID) -> Void)? = nil
    var goToQueen: (() -> Void)? = nil
    var goToJester: (() -> Void)? = nil
    let open: (String) -> Void
    @State private var severityFilter = ""
    @State private var kindFilter = ""
    @State private var expandedSkills: Set<ID> = []
    @State private var expandedBirthConsiderations: Set<ID> = []
    @State private var workerSort: WorkerSort?
    @State private var hideDeceasedWorkers = false
    @State private var coopResult: EngineController.CoopEditResult?
    @State private var addCoopResult: EngineController.AddCoopResult?
    @State private var removeCoopResult: EngineController.RemoveCoopResult?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(sectionTitle).font(.title2.bold()).foregroundStyle(.indigo)
            if section == .coops {
                Button(local("+ Nieuw kippenhok", "+ New chicken coop")) {
                    addCoopResult = controller.addChickenCoop()
                }
                .disabled(!controller.canAddChickenCoop)
                if let addCoopResult, let message = addCoopMessage(addCoopResult) {
                    Text(message).foregroundStyle(.red)
                }
                if let removeCoopResult, let message = removeCoopMessage(removeCoopResult) {
                    Text(message).foregroundStyle(.red)
                }
            }
            if section == .coops, let coopResult,
               let message = coopEditMessage(coopResult, preferences: preferences) {
                Text(message).foregroundStyle(.red)
            }
            if section == .workers {
                ViewThatFits(in: .horizontal) {
                    HStack { workerRiskControl; workerSortControls }
                    VStack(alignment: .leading) { workerRiskControl; workerSortControls }
                }
            }
            if section == .events {
                HStack {
                    Picker(preferences.text("Severity filter"), selection: $severityFilter) {
                        Text(preferences.text("Alle")).tag("")
                        ForEach(EventSeverity.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0.rawValue) }
                    }.frame(width: 230)
                    Picker(preferences.text("Event type"), selection: $kindFilter) {
                        Text(preferences.text("Alle")).tag("")
                        ForEach(EventKind.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0.rawValue) }
                    }.frame(width: 260)
                }
                if filteredEvents.isEmpty {
                    Text(preferences.text(hasMoreEvents ? "More events may match" : "No events")).foregroundStyle(.secondary)
                }
            }
            if section == .farms && farms.isEmpty {
                Text(local("Er zijn nog geen boerderijen.", "There are no farms yet.")).foregroundStyle(.secondary)
            }
            if section == .farms {
                Text(local("Bewoners kiezen zelf of ze boer worden. Werk op de boerderij telt als verzorging.",
                           "Residents choose whether to become farmers. Work on the farm counts as care."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            if section == .coops && snapshot.coops.isEmpty {
                Text(local("Er zijn geen kippenhokken.", "There are no chicken coops.")).foregroundStyle(.secondary)
            }
            GeometryReader { geometry in
              ScrollView(.vertical) {
              if section == .houses {
                  houseRows
                      .frame(width: max(0, geometry.size.width - 28), alignment: .leading)
                      .padding(14)
              } else if section == .coops {
                  coopRows(width: max(0, geometry.size.width - 28))
                      .frame(width: max(0, geometry.size.width - 28), alignment: .leading)
                      .padding(14)
              } else if section != .map {
                  otherRows(width: max(0, geometry.size.width - 28))
                      .frame(width: max(0, geometry.size.width - 28), alignment: .leading)
                      .padding(14)
              }
              }
            }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
             .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
             .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.secondary.opacity(0.18)))
            if section == .events && hasMoreEvents {
                Button(preferences.text("Load more"), action: loadMoreEvents)
            }
        }
    }
    @ViewBuilder private func otherRows(width: CGFloat) -> some View {
        switch section {
        case .workers:
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(sortedWorkers) { worker in
                    tablePanel {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 14, alignment: .topLeading), count: 3), alignment: .leading, spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .top, spacing: 4) {
                                    residentIcon(worker)
                                    Text(preferences.text(worker.sex.rawValue))
                                        .foregroundStyle(worker.sex == .male ? Color.blue : Color.pink)
                                    EditableTableName(name: worker.name, enabled: controller.canRenameVillage && !worker.isDead) {
                                        controller.rename(id: worker.id, name: $0, isWorker: true).message
                                    }.font(.headline)
                                    if let followWorker, !worker.isDead {
                                        Button { followWorker(worker.id) } label: { Image(systemName: "arrow.up.right.square") }
                                            .buttonStyle(.plain)
                                            .help(local("Volg werker", "Follow worker"))
                                            .accessibilityLabel(local("Ga naar \(worker.name)", "Go to \(worker.name)"))
                                    }
                                }
                                Text("\(preferences.text("Leeftijd")): \(preferences.text(worker.kind.rawValue))")
                                Text("\(preferences.text("Activiteit")): \(preferences.text(worker.activity.rawValue))")
                                if worker.isDead {
                                    if let death = worker.deathTime {
                                        Text("\(local("Overleden", "Died")): \(preferences.text("Dag")) \(death.day), \(String(format: "%02d:%02d", death.minuteOfDay / 60, death.minuteOfDay % 60))")
                                    } else {
                                        Text("\(local("Overleden", "Died")): \(local("dag en tijd onbekend", "day and time unknown"))")
                                    }
                                }
                                if let skill = worker.studyingSkill {
                                    Text("\(detailText("Study target", preferences)): \(preferences.text(skill.rawValue))")
                                }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(preferences.text("Vaardigheden")).font(.caption.bold()).foregroundStyle(.secondary)
                                if worker.skills.isEmpty { Text(detailText("No skills", preferences)).foregroundStyle(.secondary) }
                                ForEach(expandedSkills.contains(worker.id) ? worker.skills : Array(worker.skills.prefix(3))) { skill in
                                    workerSkillRow(skill, worker: worker)
                                }
                                if worker.skills.count > 3 {
                                    Button(expandedSkills.contains(worker.id) ? detailText("Fewer skills", preferences) : "+\(worker.skills.count - 3) \(detailText("More skills", preferences))") {
                                        if expandedSkills.contains(worker.id) { expandedSkills.remove(worker.id) }
                                        else { expandedSkills.insert(worker.id) }
                                    }
                                }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(preferences.text("Woont in")): \(DetailPresentation.home(worker, in: snapshot) ?? detailText("No home", preferences))")
                                Text("\(preferences.text("Werkt in")): \(DetailPresentation.workplace(worker, in: snapshot, preferences: preferences) ?? detailText("No workplace", preferences))")
                            }
                        }
                    }
                }
            }
        case .buildings:
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(snapshot.buildings.filter { $0.type != .chickenCoop }) { building in
                    buildingRow(building, farm: false)
                }
            }
        case .farms:
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(farms) { building in farmRow(building, width: width) }
            }
        case .main:
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    tablePanel {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("👑")
                                    EditableTableName(name: snapshot.queen.name, enabled: controller.canRenameVillage) {
                                        controller.renameQueen($0).message
                                    }
                                }
                                Text(preferences.text(snapshot.castle.queenActivityText)).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 4)
                            if snapshot.queenGoodMood == true {
                                Image(systemName: "face.smiling.fill").foregroundStyle(.green)
                                    .accessibilityLabel(local("Goede stemming", "Good mood"))
                            }
                            if let goToQueen {
                                Button(action: goToQueen) { Image(systemName: "arrow.up.right.square") }
                                    .buttonStyle(.plain)
                                    .disabled(QueenNavigationDestination.resolve(in: snapshot) == nil)
                                    .help(local("Ga naar de koningin", "Go to the queen"))
                            }
                        }
                    }
                    if let jester = snapshot.castle.jester {
                        tablePanel {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label(preferences.text("Hofnar"), systemImage: "theatermasks")
                                    Text(preferences.text(CastleRooms.title(jester.room))).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                if let goToJester {
                                    Button(action: goToJester) { Image(systemName: "arrow.up.right.square") }
                                        .buttonStyle(.plain).help(local("Ga naar de hofnar", "Go to the jester"))
                                }
                            }
                        }
                    }
                }
                tablePanel {
                    HStack {
                        EditableTableName(name: snapshot.castle.name, enabled: controller.canRenameVillage) {
                            controller.rename(id: snapshot.castle.id, name: $0, isWorker: false).message
                        }.font(.headline)
                        Button { open("__castle__") } label: { Image(systemName: "arrow.up.right.square") }
                            .buttonStyle(.plain).help(local("Open kasteel", "Open castle"))
                    }
                    LazyVGrid(columns: responsiveColumns, alignment: .leading, spacing: 8) {
                        Text("\(preferences.text("Level")): \(snapshot.castle.level)")
                        Text("\(preferences.text("Uitgegeven")): \(snapshot.queen.moneySpentTotal) \(preferences.text("munten"))")
                        Text("\(preferences.text("Verdiend")): \(snapshot.queen.moneyEarnedTotal) \(preferences.text("munten"))")
                        Text("\(local("Vandaag uitgegeven", "Spent today")): \(snapshot.queen.spentToday) \(preferences.text("munten"))")
                        Text("\(preferences.text("Eten koningin")): \(snapshot.queen.food)")
                    }
                }
            }
        case .events:
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    tableHeader("Dag").frame(width: 50)
                    tableHeader("Tijd").frame(width: 60)
                    tableHeader("Ernst").frame(width: 95)
                    tableHeader("Details").frame(maxWidth: .infinity)
                }
                ForEach(filteredEvents) { event in
                    HStack(alignment: .top, spacing: 0) {
                        Text("\(event.day)").frame(width: 50, alignment: .leading)
                        Text(String(format: "%02d:%02d", event.minuteOfDay / 60, event.minuteOfDay % 60))
                            .monospacedDigit().frame(width: 60, alignment: .leading)
                        eventSeverityBadge(preferences.severity(event))
                            .frame(width: 95, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(alignment: .top, spacing: 5) {
                                Text(EventPresentation.icon(event.kind)).accessibilityHidden(true)
                                Text(preferences.text(event.kind.rawValue)).font(.caption.bold())
                            }
                            Text(EventPresentation.summary(event, preferences: preferences, snapshot: snapshot))
                                .fixedSize(horizontal: false, vertical: true)
                            if event.kind == .buildingCompleted,
                               let id = event.facts.first(where: { $0.key == "building" })?.entityID {
                                if snapshot.houses.contains(where: { $0.id == id }) {
                                    Button(local("Ga naar gebouw", "Go to building")) { open("house:\(id)") }
                                } else if snapshot.buildings.contains(where: { $0.id == id && $0.status != .underConstruction }) {
                                    Button(local("Ga naar gebouw", "Go to building")) { open("building:\(id)") }
                                } else {
                                    Text(local("Gebouw niet meer beschikbaar", "Building no longer available"))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .font(.callout)
                    .padding(.vertical, 8)
                    .overlay(alignment: .bottom) {
                        Rectangle().fill(Color.secondary.opacity(0.14)).frame(height: 1)
                    }
                }
            }
        case .map, .houses, .coops:
            EmptyView()
        }
    }

    private var workerRiskControl: some View {
        HStack {
            Text(preferences.text("General risk"))
            RiskSlider(value: snapshot.generalRiskLevel, label: preferences.text("General risk"), enabled: controller.canEditRisk) {
                _ = controller.setGeneralRisk($0)
            }.frame(width: 240)
        }.help(preferences.text("Risk weights depend on queen strictness."))
    }

    private var workerSortControls: some View {
        ViewThatFits(in: .horizontal) {
            HStack { workplaceSortButton; homeSortButton; hideDeceasedToggle }
            VStack(alignment: .leading) { workplaceSortButton; homeSortButton; hideDeceasedToggle }
        }
    }

    private var hideDeceasedToggle: some View {
        Toggle(local("Verberg overleden personen", "Hide deceased people"), isOn: $hideDeceasedWorkers)
            .toggleStyle(.checkbox)
    }

    private var workplaceSortButton: some View {
        workerSortButton(.workplaceType,
                         title: local("Sorteer op soort werkplek", "Sort by workplace type"),
                         help: local("Sorteer op gebouwtype; werkers zonder bekend type staan achteraan.",
                                     "Sort by building type; workers without a known type appear last."))
    }

    private var homeSortButton: some View {
        workerSortButton(.homeName,
                         title: local("Sorteer op huisnaam", "Sort by house name"),
                         help: local("Sorteer op huisnaam; werkers zonder bekende huisnaam staan achteraan.",
                                     "Sort by house name; workers without a known house name appear last."))
    }

    private func workerSortButton(_ sort: WorkerSort, title: String, help: String) -> some View {
        Button { workerSort = sort } label: {
            HStack(spacing: 4) {
                if workerSort == sort {
                    Image(systemName: "checkmark").accessibilityHidden(true)
                }
                Text(title)
            }
        }
        .buttonStyle(.bordered)
        .help(help)
        .accessibilityAddTraits(workerSort == sort ? .isSelected : [])
    }

    private var sortedWorkers: [WorkerView] {
        let workers = hideDeceasedWorkers ? snapshot.workers.filter { !$0.isDead } : snapshot.workers
        guard let workerSort else { return workers }
        let locale = Locale(identifier: preferences.language.rawValue)
        let houses = Dictionary(snapshot.houses.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let buildings = Dictionary(snapshot.buildings.map { ($0.id, $0.type) }, uniquingKeysWith: { first, _ in first })

        func key(_ worker: WorkerView) -> (label: String, type: String)? {
            switch workerSort {
            case .homeName:
                // Prefer the current house name, so renames immediately change the order.
                guard let name = worker.homeID.flatMap({ houses[$0] }) ?? worker.homeName else { return nil }
                return (name, "")
            case .workplaceType:
                guard let id = worker.workplaceID else { return nil }
                let type: BuildingType?
                if id == snapshot.castle.id {
                    type = .main
                } else if houses[id] != nil {
                    type = .house
                } else {
                    type = buildings[id]
                }
                guard let type else { return nil }
                return (preferences.text(type.rawValue), type.rawValue)
            }
        }

        let keys = Dictionary(workers.map { ($0.id, key($0)) }, uniquingKeysWith: { first, _ in first })
        return workers.sorted { left, right in
            let leftKey = keys[left.id] ?? nil
            let rightKey = keys[right.id] ?? nil
            switch (leftKey, rightKey) {
            case let (leftKey?, rightKey?):
                let comparison = leftKey.label.compare(rightKey.label, options: [.caseInsensitive, .diacriticInsensitive, .numeric], locale: locale)
                if comparison != .orderedSame { return comparison == .orderedAscending }
                if leftKey.type != rightKey.type { return leftKey.type < rightKey.type }
                return left.id < right.id
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return left.id < right.id
            }
        }

    }

    private func tablePanel<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    @ViewBuilder private func workerSkillRow(_ skill: SkillLevel, worker: WorkerView) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Image(systemName: skillSymbol(skill.skill))
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                Text(preferences.text(skill.skill.rawValue))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text("\(skill.level)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            if let progress = worker.skillProgress.first(where: { $0.skill == skill.skill }) {
                let fraction = SkillProgressPresentation.fraction(
                    currentXP: progress.currentXP,
                    nextLevelXP: progress.nextLevelXP
                )
                ProgressView(value: fraction)
                    .controlSize(.mini)
                    .help(progress.nextLevelXP.map { "\(Int(progress.currentXP.rounded())) / \($0) XP" } ?? "\(preferences.text("Level")) \(skill.level)")
                    .accessibilityLabel(
                        "\(preferences.text(skill.skill.rawValue)), \(preferences.text("Level")) \(skill.level), \(progress.nextLevelXP.map { "\(Int(progress.currentXP.rounded())) / \($0) XP" } ?? "")"
                    )
            }
        }
        .font(.caption)
        .help(preferences.text(skill.skill.rawValue))
    }

    private func buildingRow(_ building: BuildingView, farm: Bool) -> some View {
        tablePanel {
            if farm {
                HStack {
                    buildingName(building)
                    buildingNavigation(building)
                }
            } else {
                buildingCardHeading(name: building.name ?? preferences.text(building.type.rawValue),
                                    id: building.id, status: building.status, showWorkersHeading: true)
            }
            LazyVGrid(columns: farm ? responsiveColumns : Array(repeating: GridItem(.flexible(minimum: 0), spacing: 14, alignment: .topLeading), count: 3),
                      alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(preferences.text(building.type.rawValue), systemImage: buildingIcon(building.type))
                    if !farm {
                        Text("\(preferences.text("Level")): \(building.level)")
                        Text("\(preferences.text("Werkers")): \(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
                        Text(local("max. 5 op niveau 20", "max. 5 at level 20")).font(.caption).foregroundStyle(.secondary)
                    }
                    if farm {
                        statusBadge(building.status)
                    }
                }
                if !farm {
                    VStack(alignment: .leading, spacing: 4) {
                        if building.assignedWorkerIDs.isEmpty {
                            Text(detailText("No workers", preferences)).foregroundStyle(.secondary)
                        }
                        ForEach(building.assignedWorkerIDs, id: \.self) { id in
                            if let worker = snapshot.workers.first(where: { $0.id == id }) {
                                HStack(alignment: .top, spacing: 5) {
                                    residentIcon(worker)
                                    Text(worker.name).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 4)
                                    if let followWorker, !worker.isDead {
                                        Button { followWorker(id) } label: { Image(systemName: "arrow.up.right.square") }
                                            .buttonStyle(.plain)
                                            .help(local("Ga naar \(worker.name)", "Go to \(worker.name)"))
                                            .accessibilityLabel(local("Ga naar \(worker.name)", "Go to \(worker.name)"))
                                    }
                                }
                            } else {
                                Text("\(detailText("Not available", preferences)) (#\(id))")
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(preferences.text("Productie vandaag")): \(DetailPresentation.productionText(building.producedToday, preferences: preferences))")
                    Text("\(preferences.text("Duur")): \(DetailPresentation.durationText(DetailPresentation.duration(building, in: snapshot), preferences: preferences, includeToday: farm))")
                    if farm {
                        Text("\(local("Op voorraad", "In stock")): \(detailText("Not available", preferences))")
                        Text("\(local("Volledige dagen zonder werk", "Completed days without work")): \(DetailPresentation.value(building.consecutiveIdleDays, preferences: preferences))")
                    }
                }
            }
        }
    }

    private func buildingName(_ building: BuildingView) -> some View {
        EditableTableName(name: building.name ?? preferences.text(building.type.rawValue), enabled: controller.canRenameVillage) {
            controller.rename(id: building.id, name: $0, isWorker: false).message
        }.font(.headline)
    }

    private func buildingNavigation(_ building: BuildingView) -> some View {
        buildingNavigation(id: building.id)
    }

    private func buildingNavigation(id: ID) -> some View {
        Button { open("building:\(id)") } label: { Image(systemName: "arrow.up.right.square") }
            .buttonStyle(.plain)
            .help(local("Open gebouw", "Open building"))
            .accessibilityLabel(local("Open gebouw", "Open building"))
    }

    private func farmRow(_ farm: BuildingView, width: CGFloat) -> some View {
        let contentWidth = max(0, width - 24 - 28)
        let columns = [
            GridItem(.fixed(contentWidth * 0.4), spacing: 14, alignment: .topLeading),
            GridItem(.fixed(contentWidth * 0.3), spacing: 14, alignment: .topLeading),
            GridItem(.fixed(contentWidth * 0.3), spacing: 0, alignment: .topLeading)
        ]
        return tablePanel {
            HStack(alignment: .top, spacing: 14) {
                HStack(alignment: .top, spacing: 4) {
                    Text(FarmPresentation.icon(farm.farmType)).accessibilityHidden(true)
                    buildingName(farm)
                }
                .frame(width: contentWidth * 0.4, alignment: .leading)
                Color.clear.frame(width: contentWidth * 0.3, height: 0).accessibilityHidden(true)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        farmWorkBadge(farm.hasWorkedToday)
                        if farm.status == .upgrading || farm.status == .underConstruction {
                            statusBadge(farm.status)
                        }
                    }
                    Spacer(minLength: 4)
                    buildingNavigation(farm)
                }
                .frame(width: contentWidth * 0.3, alignment: .leading)
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(preferences.text("Type")):")
                        FarmTypePicker(controller: controller, building: farm)
                            .frame(maxWidth: .infinity)
                    }
                    Text("\(preferences.text("Level")): \(farm.level)")
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(FarmPresentation.productionIcon(farm.farmType)).accessibilityHidden(true)
                        Text("\(detailText("Produced today", preferences)): \(DetailPresentation.productionText(farm.producedToday, preferences: preferences))")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("🛖").accessibilityHidden(true)
                        Text("\(local("Op voorraad", "In stock")): \(FarmPresentation.stock(farm.farmStock, foodInventory: farm.farmFoodInventory, preferences: preferences))")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(local("Volledige dagen zonder werk", "Completed days without work")): \(DetailPresentation.value(farm.consecutiveIdleDays, preferences: preferences))")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func farmWorkBadge(_ worked: Bool?) -> some View {
        let text = worked.map {
            $0 ? local("Vandaag verzorgd", "Taken care of today") : local("Vandaag nog niet verzorgd", "Not taken care of today")
        } ?? detailText("Not available", preferences)
        let color: Color = worked == true ? .green : .secondary
        return Text(text)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
            .help(local("Werk vandaag; dit is niet de status van de oogst of dieren.",
                        "Work today; this is not the status of the crops or animals."))
    }

    private func buildingCardHeading(name: String, id: ID, status: BuildingStatus?, showWorkersHeading: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 14) {
            EditableTableName(name: name, enabled: controller.canRenameVillage) {
                controller.rename(id: id, name: $0, isWorker: false).message
            }
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if showWorkersHeading {
                    Text(detailText("Assigned workers", preferences))
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)
                } else {
                    Color.clear.frame(height: 0).accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .top) {
                if let status {
                    statusBadge(status)
                } else {
                    Text(detailText("Not available", preferences)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                buildingNavigation(id: id)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var responsiveColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 210, maximum: .infinity), spacing: 14, alignment: .topLeading)]
    }

    private var houseRows: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(snapshot.houses.sorted { $0.level == $1.level ? $0.name < $1.name : $0.level > $1.level }) { house in
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        EditableTableName(name: house.name, enabled: controller.canRenameVillage) {
                            controller.rename(id: house.id, name: $0, isWorker: false).message
                        }
                        Button { open("house:\(house.id)") } label: { Image(systemName: "arrow.up.right.square") }
                            .buttonStyle(.plain)
                            .help(local("Open huis", "Open house"))
                    }
                    .font(.headline)
                    .padding(.bottom, 10)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 14, alignment: .topLeading), count: 4),
                              alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(preferences.text("Bewoners")).font(.caption.bold()).foregroundStyle(.secondary)
                            if house.residentIDs.isEmpty {
                                Text(detailText("No residents", preferences)).foregroundStyle(.secondary)
                            }
                            ForEach(Array(house.residentIDs.enumerated()), id: \.offset) { index, id in
                                let person = snapshot.workers.first(where: { $0.id == id })
                                HStack(alignment: .top, spacing: 5) {
                                    if let person { residentIcon(person) }
                                    else { Image(systemName: "person.fill").foregroundStyle(.secondary) }
                                    Text(person?.name ?? (index < house.residentNames.count ? house.residentNames[index] : "—"))
                                        .fixedSize(horizontal: false, vertical: true)
                                    if person?.isPregnant == true {
                                        Text(preferences.text("Pregnant"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                    if let person, !person.isDead, let followWorker {
                                        Button { followWorker(id) } label: { Image(systemName: "arrow.up.right.square") }
                                            .buttonStyle(.plain)
                                            .help(local("Ga naar \(person.name)", "Go to \(person.name)"))
                                            .accessibilityLabel(local("Ga naar \(person.name)", "Go to \(person.name)"))
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Text("\(preferences.text("Plek")): \(house.residentIDs.count) / \(house.capacity)")
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(preferences.text("Voorraad")).font(.caption.bold()).foregroundStyle(.secondary)
                            if house.inventory.isEmpty {
                                Text(detailText("No stock", preferences)).foregroundStyle(.secondary)
                            }
                            ForEach(Array(house.inventory.enumerated()), id: \.offset) { _, item in
                                HStack {
                                    Text(resourceIcon(item.resource))
                                    Text(preferences.text(item.resource.rawValue))
                                    Spacer(minLength: 4)
                                    Text("\(item.amount)").monospacedDigit()
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(preferences.text("Katten")).font(.caption.bold()).foregroundStyle(.secondary)
                            HouseholdCats(controller: controller, house: house, snapshot: snapshot)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(preferences.text("Level")): \(house.level)")
                            Text("\(preferences.text("Budget")): \(house.householdBudget)")
                            Text("\(preferences.text("Duur")): \(DetailPresentation.durationText(DetailPresentation.duration(house), preferences: preferences))")
                            Text(preferences.text("Household risk")).font(.caption.bold()).foregroundStyle(.secondary)
                            RiskSlider(value: house.riskLevel, label: "\(preferences.text("Household risk")): \(house.name)", enabled: controller.canEditRisk) {
                                _ = controller.setHouseholdRisk(houseID: house.id, $0)
                            }
                            Text("\(preferences.text("Effective risk")): \(house.effectiveRisk.formatted(.number.precision(.fractionLength(2))))")
                                .help(preferences.text("Risk weights depend on queen strictness."))
                        }
                    }
                    HStack(alignment: .top, spacing: 14) {
                        Label("\(local("Vandaag door bewoners verzameld of geproduceerd", "Collected or produced by residents today")): \(DetailPresentation.productionText(house.collectedToday, preferences: preferences))", systemImage: "shippingbox")
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .help(local("Wat de bewoners vandaag hebben verzameld of geproduceerd; dit is niet de huidige voorraad.", "What residents collected or produced today; this is not the current stock."))
                        AddCatButton(controller: controller, houseID: house.id,
                                     count: DetailPresentation.catCount(in: house, snapshot: snapshot))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    birthConsideration(house)
                        .padding(.top, 6)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func birthConsideration(_ house: HouseView) -> some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { expandedBirthConsiderations.contains(house.id) },
                set: { isExpanded in
                    if isExpanded {
                        expandedBirthConsiderations.insert(house.id)
                    } else {
                        expandedBirthConsiderations.remove(house.id)
                    }
                }
            )
        ) {
            birthConsiderationDetails(house)
                .padding(.top, 4)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "figure.and.child.holdinghands")
                    .accessibilityHidden(true)
                Text(local("Kind", "Child"))
                    .fontWeight(.semibold)
                Text(birthSummary(house))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .font(.caption)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.caption)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func birthSummary(_ house: HouseView) -> String {
        guard let consideration = house.birthConsideration else {
            return local("onbekende status", "status unknown")
        }
        guard let scenario = consideration.scenarios.first else {
            return local("beoordeling ontbreekt", "assessment unavailable")
        }
        if scenario.blockers.isEmpty {
            guard let chance = scenario.chance else {
                return local("kans onbekend", "chance unknown")
            }
            return local("kans \(chance.formatted(.percent.precision(.fractionLength(1)))) per vrouw",
                         "\(chance.formatted(.percent.precision(.fractionLength(1)))) per woman")
        }
        let blockers = scenario.blockers.prefix(2).map {
            birthCompactBlockerText($0, house: house, consideration: consideration)
        }
        let more = scenario.blockers.count > 2
            ? local(" +\(scenario.blockers.count - 2)", " +\(scenario.blockers.count - 2)")
            : ""
        return blockers.joined(separator: " · ") + more
    }

    @ViewBuilder private func birthConsiderationDetails(_ house: HouseView) -> some View {
        if let consideration = house.birthConsideration {
            VStack(alignment: .leading, spacing: 4) {
                Text(local("Huidige waarden", "Current values"))
                    .fontWeight(.semibold)
                Text(local("Ruimte: \(house.residentIDs.count)/\(house.capacity) bezet; \(consideration.freeSlots) vrij",
                          "Space: \(house.residentIDs.count)/\(house.capacity) occupied; \(consideration.freeSlots) free"))
                Text(local("Volwassen vrouwen: \(consideration.adultWomen); volwassen man: \(consideration.hasAdultMale ? "ja" : "nee")",
                          "Adult women: \(consideration.adultWomen); adult man: \(consideration.hasAdultMale ? "yes" : "no")"))
                Text(local("Kinderen in huis: \(consideration.children)",
                          "Children in house: \(consideration.children)"))
                Text(local("Voedsel: \(consideration.foodAvailable) aanwezig / \(consideration.foodRequired) nodig",
                          "Food: \(consideration.foodAvailable) available / \(consideration.foodRequired) required"))
                    .help(local("Benodigd voedsel is de risicogecorrigeerde dagvoorraad voor alle bewoners en een mogelijk kind.",
                                "Required food is the risk-adjusted daily amount for all residents and a possible child."))

                if consideration.scenarios.isEmpty {
                    Text(local("Er is geen geboorte-beoordeling beschikbaar.",
                              "No birth assessment is available."))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(consideration.scenarios.enumerated()), id: \.offset) { _, scenario in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(local("Koningin: \(preferences.text(scenario.strictness.rawValue))",
                                  "Queen: \(preferences.text(scenario.strictness.rawValue))"))
                            .fontWeight(.semibold)
                        if scenario.blockers.isEmpty {
                            if let chance = scenario.chance {
                                Text(local("Voorwaarden kloppen; kans \(chance.formatted(.percent.precision(.fractionLength(1)))) per vrouw die wordt beoordeeld.",
                                          "Checks pass; \(chance.formatted(.percent.precision(.fractionLength(1)))) chance per woman considered."))
                            } else {
                                Text(local("Kans niet beschikbaar.", "Chance unavailable."))
                            }
                        } else {
                            ForEach(scenario.blockers, id: \.self) { blocker in
                                Text("• \(birthBlockerText(blocker, consideration: consideration, strictness: scenario.strictness))")
                            }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Text(local("Dit is de huidige stand; de geboortecontrole gebeurt om 00:00. Geld is geen voorwaarde.",
                          "These are current values; births are checked at 00:00. Money is not a requirement."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(local("Status onbekend voor deze snapshot.", "Status unknown for this snapshot."))
                .foregroundStyle(.secondary)
        }
    }

    private func birthCompactBlockerText(
        _ blocker: BirthBlocker,
        house: HouseView,
        consideration: BirthConsideration
    ) -> String {
        switch blocker {
        case .noAdultWoman:
            local("0 volwassen vrouwen", "0 adult women")
        case .allWomenPregnant:
            local("alle volwassen vrouwen zwanger", "all adult women pregnant")
        case .noSpace:
            local("ruimte \(house.residentIDs.count)/\(house.capacity)",
                  "space \(house.residentIDs.count)/\(house.capacity)")
        case .noPartner:
            local("geen volwassen man", "no adult man")
        case .insufficientFood:
            local("voedsel \(consideration.foodAvailable)/\(consideration.foodRequired)",
                  "food \(consideration.foodAvailable)/\(consideration.foodRequired)")
        case .queenChildLimit:
            local("koningin: kindlimiet (\(consideration.children))",
                  "queen: child limit (\(consideration.children))")
        case .queenChildSafety:
            local("koningin: kindveiligheid", "queen: child safety")
        }
    }

    private func birthBlockerText(
        _ blocker: BirthBlocker,
        consideration: BirthConsideration,
        strictness: QueenStrictness
    ) -> String {
        switch blocker {
        case .noAdultWoman:
            local("Er woont geen volwassen vrouw.", "There is no adult woman in this house.")
        case .allWomenPregnant:
            local("Alle volwassen vrouwen in dit huis zijn zwanger.",
                  "All adult women in this house are pregnant.")
        case .noSpace:
            local("Geen vrije plek: \(consideration.freeSlots) vrij; een huis moet eerst ruimte hebben.",
                  "No free slot: \(consideration.freeSlots) available; the house needs room first.")
        case .noPartner:
            local("Er woont geen volwassen man. Alleen bij extreme strengheid kan een alleenstaande vrouw deze controle passeren.",
                  "There is no adult man in the house. Only extreme strictness lets a lone woman pass this check.")
        case .insufficientFood:
            local("Te weinig voedsel: \(consideration.foodAvailable) aanwezig, \(consideration.foodRequired) nodig.",
                  "Not enough food: \(consideration.foodAvailable) available, \(consideration.foodRequired) required.")
        case .queenChildLimit:
            local("De koningin blokkeert dit aantal kinderen (\(consideration.children)) bij strengheid \(preferences.text(strictness.rawValue)).",
                  "The queen blocks this child count (\(consideration.children)) at \(preferences.text(strictness.rawValue)) strictness.")
        case .queenChildSafety:
            local("De veiligheidscontrole van de koningin blokkeert een kind in deze situatie.",
                  "The queen's child-safety check blocks a birth in this situation.")
        }
    }

    private func coopRows(width: CGFloat) -> some View {
        let contentWidth = max(0, width - 16)
        let widths = [contentWidth * 0.23, contentWidth * 0.27, contentWidth * 0.15,
                      contentWidth * 0.15, contentWidth * 0.20]
        return LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(snapshot.coops) { coop in
                let building = snapshot.buildings.first(where: { $0.id == coop.buildingID })
                VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 0) {
                    EditableTableName(name: building?.name ?? preferences.text("chickenCoop"), enabled: controller.canRenameVillage) {
                        controller.rename(id: coop.buildingID, name: $0, isWorker: false).message
                    }
                    .font(.headline)
                    .coopCell(widths[0])
                    Group {
                        if coop.animals.contains(where: { $0.isBroody || $0.isLaying == true }) {
                            VStack(alignment: .leading, spacing: 3) {
                                if coop.animals.contains(where: \.isBroody) {
                                    coopBroodinessBadge(isBroody: true)
                                }
                                if coop.animals.contains(where: { $0.isLaying == true }) {
                                    Text(local("Legt een ei", "Laying an egg"))
                                        .font(.caption.bold())
                                        .foregroundStyle(.orange)
                                }
                            }
                        } else if let building, building.status == .upgrading || building.status == .underConstruction {
                            statusBadge(building.status)
                        } else {
                            coopBroodinessBadge(isBroody: false)
                        }
                    }
                    .coopCell(widths[1])
                    Spacer(minLength: 0)
                    if coop.buildingID != snapshot.coops.first?.buildingID {
                        Button(role: .destructive) {
                            removeCoopResult = controller.removeChickenCoop(id: coop.buildingID)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.plain)
                        .disabled(!controller.canRemoveChickenCoop(id: coop.buildingID))
                        .help(local("Verwijder dit kippenhok en alle kippen en eieren", "Remove this coop and all its chickens and eggs"))
                        .accessibilityLabel(local("Verwijder kippenhok", "Remove chicken coop"))
                    }
                    buildingNavigation(id: coop.buildingID).padding(.horizontal, 3)
                }
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 2) {
                            RoosterIcon()
                            Text("\(coop.animals.filter { $0.isRooster && !$0.isChick }.count)")
                        }.help(detailText("Rooster", preferences))
                            .accessibilityLabel("\(detailText("Rooster", preferences)): \(coop.animals.filter { $0.isRooster && !$0.isChick }.count)")
                        HStack(spacing: 2) {
                            HenIcon()
                            Text("\(coop.animals.filter { !$0.isRooster && !$0.isChick }.count)")
                        }.help(detailText("Hen", preferences))
                            .accessibilityLabel("\(detailText("Hen", preferences)): \(coop.animals.filter { !$0.isRooster && !$0.isChick }.count)")
                        Text("🐤 \(coop.animals.filter(\.isChick).count)").help(detailText("Chick", preferences))
                            .accessibilityLabel("\(detailText("Chick", preferences)): \(coop.animals.filter(\.isChick).count)")
                    }.coopCell(widths[0])
                    VStack(alignment: .leading, spacing: 5) {
                        Text("🥚 \(detailText("Eggs laid today", preferences)): \(DetailPresentation.value(coop.eggsLaidToday, preferences: preferences))")
                        Text("🧺 \(detailText("Uncollected eggs", preferences)): \(coop.eggsUncollected)")
                        Text("🐣 \(detailText("Eggs incubating", preferences)): \(DetailPresentation.value(coop.eggsIncubating, preferences: preferences))")
                        if coop.animals.contains(where: \.isBroody) {
                            Text("\(local("Tot volgende uitkomst (dagen)", "Days until next hatch")): \(coop.broodyDaysLeft)")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .coopCell(widths[1])
                    coopNameGroup(animals: coop.animals.filter { $0.isRooster && !$0.isChick }, coopID: coop.buildingID,
                                  emptyMessage: local("Geen haan", "No rooster")).coopCell(widths[2])
                    coopNameGroup(animals: coop.animals.filter { !$0.isRooster && !$0.isChick }, coopID: coop.buildingID,
                                  emptyMessage: local("Geen hennen", "No hens")).coopCell(widths[3])
                    coopNameGroup(animals: coop.animals.filter(\.isChick), coopID: coop.buildingID,
                                  emptyMessage: local("Geen kuikens", "No chicks")).coopCell(widths[4])
                }
                .font(.callout)
                    CoopAddControls(controller: controller, coop: coop) { coopResult = $0 }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func coopNameGroup(animals: [CoopAnimalView], coopID: ID, emptyMessage: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if animals.isEmpty {
                Text(emptyMessage).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            ForEach(Array(animals.enumerated()), id: \.offset) { _, animal in
                CoopAnimalName(controller: controller, coopID: coopID, animal: animal) { coopResult = $0 }
                    .id(animal.id.map { "animal-\($0)" } ?? "legacy-\(animal.name)")
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var farms: [BuildingView] {
        snapshot.buildings.filter { $0.type == .farmPlants || $0.type == .farmAnimals }
    }

    private func local(_ nl: String, _ en: String) -> String {
        AppLocalization.pair(nl, englishFallback: en, language: preferences.language)
    }

    private func addCoopMessage(_ result: EngineController.AddCoopResult) -> String? {
        switch result {
        case .success: return nil
        case .unavailable: return local("Kippenhok toevoegen is nu niet beschikbaar.", "Adding a chicken coop is currently unavailable.")
        case .saveFailed: return local("Het kippenhok is toegevoegd, maar opslaan is mislukt.", "The coop was added, but saving failed.")
        case .unexpected(let detail): return local("Kippenhok toevoegen mislukt: \(detail)", "Adding a chicken coop failed: \(detail)")
        case .rejected(let reason):
            switch reason {
            case .gameOver: return local("Het spel is afgelopen.", "The game is over.")
            case .simulationFailed: return local("De simulatie heeft een fout.", "The simulation has failed.")
            case .noSpace: return local("Er is geen plek voor een kippenhok.", "There is no space for a chicken coop.")
            case .maximumCoopsReached: return local("Er kunnen maximaal vijf extra kippenhokken worden toegevoegd.", "At most five additional chicken coops can be added.")
            case .starterCoopCannotBeRemoved: return local("Het eerste kippenhok kan niet worden verwijderd.", "The first chicken coop cannot be removed.")
            case .coopNotFound: return local("Het kippenhok bestaat niet meer.", "The chicken coop no longer exists.")
            case .idExhausted: return local("Er zijn geen nieuwe ID's beschikbaar.", "No new IDs are available.")
            case .nameUnavailable: return local("Er zijn geen unieke namen beschikbaar.", "No unique names are available.")
            }
        }
    }

    private func removeCoopMessage(_ result: EngineController.RemoveCoopResult) -> String? {
        switch result {
        case .success: return nil
        case .unavailable: return local("Kippenhok verwijderen is nu niet beschikbaar.", "Removing a chicken coop is currently unavailable.")
        case .saveFailed: return local("Het kippenhok is verwijderd, maar opslaan is mislukt.", "The coop was removed, but saving failed.")
        case .unexpected(let detail): return local("Kippenhok verwijderen mislukt: \(detail)", "Removing a chicken coop failed: \(detail)")
        case .rejected(let reason):
            switch reason {
            case .gameOver: return local("Het spel is afgelopen.", "The game is over.")
            case .simulationFailed: return local("De simulatie heeft een fout.", "The simulation has failed.")
            case .noSpace: return local("Er is geen plek voor een kippenhok.", "There is no space for a chicken coop.")
            case .maximumCoopsReached: return local("Er kunnen maximaal vijf extra kippenhokken worden toegevoegd.", "At most five additional chicken coops can be added.")
            case .starterCoopCannotBeRemoved: return local("Het eerste kippenhok kan niet worden verwijderd.", "The first chicken coop cannot be removed.")
            case .coopNotFound: return local("Het kippenhok bestaat niet meer.", "The chicken coop no longer exists.")
            case .idExhausted: return local("Er zijn geen nieuwe ID's beschikbaar.", "No new IDs are available.")
            case .nameUnavailable: return local("Er zijn geen unieke namen beschikbaar.", "No unique names are available.")
            }
        }
    }

    private func resourceIcon(_ resource: ResourceKind) -> String {
        switch resource {
        case .wood: "🪵"
        case .iron: "⚙️"
        case .stone: "🪨"
        case .food: "🍎"
        case .luxury: "💎"
        }
    }

    @ViewBuilder private func residentIcon(_ person: WorkerView) -> some View {
        if person.kind == .child && (person.age ?? person.highestSkillLevel ?? 0) < 5 {
            Text("👶")
        } else {
            HStack(spacing: 0) {
                Text(person.kind == .child
                     ? (person.sex == .female ? "👧" : "👦")
                     : (person.sex == .female ? "👩" : "👨"))
                Text(person.sex == .female ? "♀" : "♂")
                    .font(.caption.bold())
                    .foregroundStyle(person.sex == .female ? Color.pink : Color.blue)
            }
        }
    }

    private func buildingIcon(_ type: BuildingType) -> String {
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
        }
    }

    private var sectionTitle: String {
        switch section {
        case .farms: return local("Boerderijen", "Farms")
        case .coops: return local("Kippenhokken", "Chicken coops")
        default: return preferences.text(section.rawValue)
        }
    }

    private func statusBadge(_ status: BuildingStatus) -> some View {
        let color = statusColor(status)
        return Text(preferences.text(status.rawValue))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func coopBroodinessBadge(isBroody: Bool) -> some View {
        let color: Color = isBroody ? .orange : .secondary
        return Text(isBroody ? detailText("Broody", preferences) : local("Niet broeds", "Not broody"))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func statusColor(_ status: BuildingStatus) -> Color {
        switch status {
        case .active: .green
        case .idle: .orange
        case .upgrading: .blue
        case .underConstruction: .purple
        }
    }

    private func eventSeverityBadge(_ severity: EventSeverity) -> some View {
        let color = eventSeverityColor(severity)
        let symbol: String = switch severity {
        case .low: "info.circle.fill"
        case .normal: "checkmark.circle.fill"
        case .high: "exclamationmark.triangle.fill"
        case .critical: "exclamationmark.octagon.fill"
        }
        return Label(preferences.text(severity.rawValue), systemImage: symbol)
            .foregroundStyle(color)
    }

    private func eventSeverityColor(_ severity: EventSeverity) -> Color {
        switch severity {
        case .low: .blue
        case .normal: .green
        case .high: .orange
        case .critical: .red
        }
    }
    private var filteredEvents: [GameEventView] {
        EventPresentation.filtered(events, kind: kindFilter, severity: severityFilter, preferences: preferences)
    }
    private func tableHeader(_ title: String) -> some View {
        Text(preferences.text(title))
            .font(.caption.bold())
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .frame(maxWidth: 140, minHeight: 30, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.06))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.accentColor.opacity(0.35)).frame(height: 1)
            }
    }
}

private extension View {
    func coopCell(_ width: CGFloat) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 3)
            .frame(width: width, alignment: .topLeading)
    }
}

struct EditableTableName: View {
    @EnvironmentObject private var preferences: Preferences
    let name: String
    let enabled: Bool
    var onEditingChange: (Bool) -> Void = { _ in }
    var singleLine = false
    var saveOnOutsideClick = false
    let save: (String) -> String?
    @State private var editing = false
    @State private var draft = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if editing {
                HStack(spacing: 3) {
                    TextField(preferences.text("Naam"), text: $draft)
                        .frame(minWidth: singleLine ? 160 : 0)
                        .focused($focused)
                        .onSubmit(commit)
                    Button { commit() } label: { Image(systemName: "checkmark") }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preferences.text("Bewaar naam"))
                }
                .background(OutsideClickMonitor {
                    if saveOnOutsideClick { commit() } else { cancel() }
                })
                .onAppear { focused = true }
                .onExitCommand { cancel() }
            } else {
                Button {
                    draft = name
                    error = nil
                    editing = true
                } label: {
                    if singleLine {
                        Text(name).lineLimit(1).truncationMode(.tail)
                    } else {
                        Text(name)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .buttonStyle(.plain)
                .disabled(!enabled)
                .help(AppLocalization.string("Naam wijzigen", language: preferences.language))
            }
            if let error { Text(preferences.text(error)).font(.caption).foregroundStyle(.red) }
        }
        .frame(minWidth: 0, alignment: .leading)
        .onChange(of: editing) { _, isEditing in onEditingChange(isEditing) }
    }

    private func commit() {
        if let message = save(draft) {
            error = message
        } else {
            cancel()
        }
    }

    private func cancel() {
        editing = false
        focused = false
        error = nil
    }
}

private struct HouseholdCats: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.confirmationPresenter) private var presentConfirmation
    let house: HouseView
    let snapshot: WorldSnapshot
    @State private var error: String?
    @State private var editingCatID: ID?

    private var cats: [AnimalView] {
        snapshot.animals.filter { $0.kind == .cat && $0.homeID == house.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(0..<5, id: \.self) { _ in
                    HStack {
                        Text("🐱")
                        Text("Cat")
                        Spacer(minLength: 4)
                        Text("0").monospacedDigit()
                    }
                }
            }
            .hidden()
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) {
              ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 5) {
                    if cats.isEmpty {
                        if let names = DetailPresentation.catNames(in: house, snapshot: snapshot), !names.isEmpty {
                            ForEach(Array(names.enumerated()), id: \.offset) { _, name in
                                Text("• \(name)")
                            }
                        } else if let count = DetailPresentation.catCount(in: house, snapshot: snapshot), count == 0 {
                            Text(AppLocalization.string("Geen katten", language: preferences.language)).foregroundStyle(.secondary)
                        } else {
                            Text(detailText("Not available", preferences)).foregroundStyle(.secondary)
                        }
                    }
                    ForEach(cats) { cat in
                        HStack(spacing: 4) {
                            Text("🐱")
                            EditableTableName(name: cat.name ?? "—", enabled: controller.canRenameVillage,
                                              onEditingChange: { isEditing in
                                if isEditing { editingCatID = cat.id }
                                else if editingCatID == cat.id { editingCatID = nil }
                            }) { name in
                                let result = controller.renameCat(id: cat.id, name: name)
                                return catEditMessage(result)
                            }
                            if editingCatID != cat.id {
                                Button {
                                    let name = cat.name ?? "—"
                                    presentConfirmation?(InWindowConfirmation(
                                        title: AppLocalization.format(
                                            "cat.confirmRemove.title", language: preferences.language, name),
                                        message: AppLocalization.string("De kat wordt uit het spel verwijderd.", language: preferences.language),
                                        actionTitle: AppLocalization.string("Verwijder", language: preferences.language),
                                        destructive: true,
                                        action: { showResult(controller.removeCat(id: cat.id)) }))
                                } label: { Image(systemName: "trash") }
                                    .buttonStyle(.plain)
                                    .help(AppLocalization.format(
                                        "cat.remove.help", language: preferences.language,
                                        cat.name ?? AppLocalization.string("cat", language: preferences.language)))
                                    .accessibilityLabel(AppLocalization.format(
                                        "cat.remove.help", language: preferences.language,
                                        cat.name ?? AppLocalization.string("cat", language: preferences.language)))
                                    .disabled(presentConfirmation == nil || !controller.canRemoveCat(id: cat.id))
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
              }
            }
            if let error { Text(error).font(.caption).foregroundStyle(.red) }
        }
    }

    private func showResult(_ result: EngineController.CatEditResult) {
        error = catEditMessage(result)
    }

    private func catEditMessage(_ result: EngineController.CatEditResult) -> String? {
        switch result {
        case .success: return nil
        case .unavailable: return preferences.text("Aanpassen is niet beschikbaar.")
        case .saveFailed:
            return AppLocalization.string("De kat is aangepast, maar opslaan is mislukt.", language: preferences.language)
        case .rejected(let reason):
            switch reason {
            case .gameOver: return AppLocalization.string("ui.c27750e62d0b", language: preferences.language)
            case .simulationFailed: return AppLocalization.string("De simulatie heeft een fout.", language: preferences.language)
            case .catNotFound: return AppLocalization.string("De kat bestaat niet meer.", language: preferences.language)
            case .invalidName: return preferences.text("De wijziging is niet geaccepteerd.")
            case .idExhausted: return AppLocalization.string("Er zijn geen nieuwe ID's beschikbaar.", language: preferences.language)
            }
        case .unexpected(let detail): return detail
        }
    }
}

struct AddCatButton: View {
    @EnvironmentObject private var preferences: Preferences
    @ObservedObject var controller: EngineController
    let houseID: ID
    var count: Int? = nil
    @State private var result: EngineController.AddCatResult?

    var body: some View {
        VStack(alignment: .leading) {
            HStack(spacing: 8) {
                if let count {
                    Text("\(count) / 5").font(.caption).foregroundStyle(.secondary)
                }
                Button(local("Kat toevoegen", "Add cat")) {
                    result = controller.addCat(houseID: houseID)
                }
                .disabled(!controller.canAddCat(houseID: houseID))
                .help(local("Voeg gratis een kat toe aan dit huis.", "Add a cat to this house for free."))
            }
            .fixedSize(horizontal: true, vertical: false)
            if let result, let message = catMessage(result) {
                Text(message).foregroundStyle(.red)
            }
        }
    }

    private func local(_ nl: String, _ en: String) -> String {
        AppLocalization.pair(nl, englishFallback: en, language: preferences.language)
    }

    private func catMessage(_ result: EngineController.AddCatResult) -> String? {
        switch result {
        case .success:
            return nil
        case .unavailable:
            return local("Een kat toevoegen is nu niet beschikbaar.", "Adding a cat is currently unavailable.")
        case .saveFailed:
            return local("De kat is toegevoegd, maar opslaan is mislukt.", "The cat was added, but saving failed.")
        case .unexpected(let detail):
            return local("Kat toevoegen mislukt: \(detail)", "Adding a cat failed: \(detail)")
        case .rejected(let error):
            switch error {
            case .gameOver: return local("Het spel is afgelopen.", "The game is over.")
            case .simulationFailed: return local("De simulatie heeft een fout.", "The simulation has failed.")
            case .houseNotFound: return local("Het huis bestaat niet meer.", "The house no longer exists.")
            case .houseFull: return local("Dit huis heeft al het maximale aantal katten.", "This house already has the maximum number of cats.")
            case .nameUnavailable: return local("Er is geen unieke kattennaam beschikbaar.", "No unique cat name is available.")
            case .idExhausted: return local("Er zijn geen nieuwe dier-ID's beschikbaar.", "No new animal IDs are available.")
            }
        }
    }

}

private struct CoopAddControls: View {
    @EnvironmentObject private var preferences: Preferences
    @ObservedObject var controller: EngineController
    let coop: CoopView
    let report: (EngineController.CoopEditResult) -> Void

    private var mothers: [CoopAnimalView] {
        let eligible = Set(controller.eligibleCoopMotherIDs(coopID: coop.buildingID))
        return coop.animals.filter { animal in
            guard let id = animal.id else { return false }
            return eligible.contains(id)
                && controller.canAddCoopAnimal(coopID: coop.buildingID, animal: .chick(motherID: id))
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(local("Haan toevoegen", "Add rooster")) {
                report(controller.addCoopAnimal(coopID: coop.buildingID, animal: .rooster))
            }.disabled(!controller.canAddCoopAnimal(coopID: coop.buildingID, animal: .rooster))
            Button(local("Hen toevoegen", "Add hen")) {
                report(controller.addCoopAnimal(coopID: coop.buildingID, animal: .hen))
            }.disabled(!controller.canAddCoopAnimal(coopID: coop.buildingID, animal: .hen))
            Menu(local("Kuiken toevoegen", "Add chick")) {
                ForEach(Array(mothers.enumerated()), id: \.offset) { _, mother in
                    if let id = mother.id {
                        let name = mothers.filter { $0.name == mother.name }.count > 1 ? "\(mother.name) (#\(id))" : mother.name
                        Button("\(detailText("Mother", preferences)): \(name)") {
                            report(controller.addCoopAnimal(coopID: coop.buildingID, animal: .chick(motherID: id)))
                        }
                    }
                }
            }.disabled(mothers.isEmpty)
             .help(local("Kies een aanwezige hen als moeder.", "Choose a present hen as the mother."))
        }
    }

    private func local(_ nl: String, _ en: String) -> String {
        AppLocalization.pair(nl, englishFallback: en, language: preferences.language)
    }
}

private struct CoopAnimalName: View {
    @EnvironmentObject private var preferences: Preferences
    @Environment(\.confirmationPresenter) private var presentConfirmation
    @ObservedObject var controller: EngineController
    let coopID: ID
    let animal: CoopAnimalView
    let report: (EngineController.CoopEditResult) -> Void
    @State private var editing = false

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            if animal.isRooster && !animal.isChick {
                RoosterIcon()
            } else if !animal.isChick {
                HenIcon()
            } else {
                Text("🐤")
            }
            VStack(alignment: .leading, spacing: 2) {
                EditableTableName(name: animal.name, enabled: animal.id != nil && controller.canRenameVillage,
                                  onEditingChange: { editing = $0 }) { name in
                    guard let id = animal.id else { return preferences.text("Aanpassen is niet beschikbaar.") }
                    let result = controller.renameCoopAnimal(coopID: coopID, animalID: id, name: name)
                    report(result)
                    return coopEditMessage(result, preferences: preferences)
                }
                if animal.isChick {
                    Text("\(detailText("Mother", preferences)): \(animal.motherName ?? "—")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(DetailPresentation.coopAnimalStates(animal, preferences: preferences), id: \.self) { state in
                    Text(state)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !editing {
                Button {
                    guard let id = animal.id else { return }
                    presentConfirmation?(InWindowConfirmation(
                        title: local("\(animal.name) verwijderen?", "Remove \(animal.name)?"),
                        message: "",
                        actionTitle: local("Verwijder", "Remove"), destructive: true,
                        action: { report(controller.removeCoopAnimal(coopID: coopID, animalID: id)) }))
                } label: { Image(systemName: "trash") }
                    .buttonStyle(.plain)
                    .help(local("Verwijder \(animal.name)", "Remove \(animal.name)"))
                    .accessibilityLabel(local("Verwijder \(animal.name)", "Remove \(animal.name)"))
                    .disabled(animal.id.map { presentConfirmation == nil || !controller.canRemoveCoopAnimal(coopID: coopID, animalID: $0) } ?? true)
            }
        }
    }

    private func local(_ nl: String, _ en: String) -> String {
        AppLocalization.pair(nl, englishFallback: en, language: preferences.language)
    }
}

private struct RoosterIcon: View {
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        HStack(spacing: 1) {
            Canvas { context, size in
                let sx = size.width / 22, sy = size.height / 22
                func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
                    CGRect(x: x * sx, y: y * sy, width: width * sx, height: height * sy)
                }
                context.fill(Path(ellipseIn: rect(0, 4, 8, 11)), with: .color(.teal))
                context.fill(Path(ellipseIn: rect(3, 10, 13, 9)), with: .color(.brown))
                context.fill(Path(ellipseIn: rect(11, 6, 8, 9)), with: .color(.brown))
                for x: CGFloat in [12, 14, 16] {
                    context.fill(Path(ellipseIn: rect(x, 3, 3, 5)), with: .color(.red))
                }
                var beak = Path()
                beak.move(to: CGPoint(x: 18 * sx, y: 9 * sy))
                beak.addLine(to: CGPoint(x: 22 * sx, y: 11 * sy))
                beak.addLine(to: CGPoint(x: 18 * sx, y: 12 * sy))
                beak.closeSubpath()
                context.fill(beak, with: .color(.orange))
                context.fill(Path(ellipseIn: rect(15.8, 8, 1.3, 1.3)), with: .color(.black))
                context.fill(Path(rect(8, 18, 1.5, 3)), with: .color(.orange))
                context.fill(Path(rect(13, 18, 1.5, 3)), with: .color(.orange))
            }
            .frame(width: 22, height: 22)
            .accessibilityHidden(true)
            Text("♂").font(.caption.bold()).foregroundStyle(.blue)
        }
        .accessibilityLabel(detailText("Rooster", preferences))
    }
}

private struct HenIcon: View {
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        HStack(spacing: 1) {
            Text("🐔")
            Text("♀").font(.caption.bold()).foregroundStyle(.pink)
        }
        .accessibilityLabel(detailText("Hen", preferences))
    }
}

@MainActor private func coopEditMessage(_ result: EngineController.CoopEditResult, preferences: Preferences) -> String? {
    func local(_ nl: String, _ en: String) -> String {
        AppLocalization.pair(nl, englishFallback: en, language: preferences.language)
    }
    switch result {
    case .success: return nil
    case .unavailable: return local("Kippen aanpassen is nu niet beschikbaar.", "Editing chickens is currently unavailable.")
    case .saveFailed: return local("Het dier is aangepast, maar opslaan is mislukt.", "The animal was changed, but saving failed.")
    case .unexpected(let detail): return local("Kippen aanpassen mislukt: \(detail)", "Editing chickens failed: \(detail)")
    case .rejected(let error):
        switch error {
        case .gameOver: return local("Het spel is afgelopen.", "The game is over.")
        case .simulationFailed: return local("De simulatie heeft een fout.", "The simulation has failed.")
        case .coopNotFound: return local("Het kippenhok bestaat niet meer.", "The coop no longer exists.")
        case .animalNotFound: return local("Het dier bestaat niet meer.", "The animal no longer exists.")
        case .invalidName: return local("De naam mag niet leeg zijn en mag maximaal 20 tekens bevatten.", "The name cannot be empty or exceed 20 characters.")
        case .coopFull: return local("Het kippenhok is vol.", "The coop is full.")
        case .roosterAlreadyPresent: return local("Er is al een haan in dit hok.", "This coop already has a rooster.")
        case .motherNotFound: return local("De gekozen moederhen is niet meer aanwezig.", "The selected mother hen is no longer present.")
        case .idExhausted: return local("Er zijn geen nieuwe dier-ID's beschikbaar.", "No new animal IDs are available.")
        case .nameUnavailable: return local("Er is geen unieke dierennaam beschikbaar.", "No unique animal name is available.")
        }
    }
}

@MainActor func eventSummary(_ event: GameEventView, preferences: Preferences) -> String {
    EventPresentation.summary(event, preferences: preferences)
}
