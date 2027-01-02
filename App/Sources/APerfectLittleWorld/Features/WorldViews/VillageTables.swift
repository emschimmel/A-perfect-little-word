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
    case .cooking: "fork.knife"
    }
}

struct VillageTables: View {
    enum Section: String, CaseIterable {
        case map = "Kaart", workers = "Werkers", houses = "Huizen", buildings = "Gebouwen"
        case farms = "Boerderijen", coops = "Kippenhokken", main = "Kasteel"
        case fair = "Kermis", events = "Gebeurtenissen"

        var navigationKey: String {
            switch self {
            case .map: "nav.map"
            case .workers: "nav.workers"
            case .houses: "nav.houses"
            case .buildings: "nav.buildings"
            case .farms: "nav.farms"
            case .coops: "nav.coops"
            case .main: "nav.castle"
            case .fair: "nav.fair"
            case .events: "nav.events"
            }
        }

        var titleKey: String {
            switch self {
            case .map: "table.title.map"
            case .workers: "table.title.workers"
            case .houses: "table.title.houses"
            case .buildings: "table.title.buildings"
            case .farms: "table.title.farms"
            case .coops: "table.title.coops"
            case .main: "table.title.castle"
            case .fair: "table.title.fair"
            case .events: "table.title.events"
            }
        }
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
    var callWorker: ((ID) -> Void)? = nil
    var localVisitorAvailable = true
    var goToQueen: (() -> Void)? = nil
    var goToJester: (() -> Void)? = nil
    let open: (String) -> Void
    @State private var houseStorage: TableHouseStorage?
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
                Button(preferences.text("+ Nieuw kippenhok")) {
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
                        Text(preferences.text("events.filter.allSeverity")).tag("")
                        ForEach(EventSeverity.allCases, id: \.self) { Text(preferences.text($0.rawValue)).tag($0.rawValue) }
                    }.frame(width: 230)
                    Picker(preferences.text("Event type"), selection: $kindFilter) {
                        Text(preferences.text("events.filter.allKinds")).tag("")
                        ForEach(EventKind.allCases, id: \.self) { Text(preferences.text(EventPresentation.key($0))).tag($0.rawValue) }
                    }.frame(width: 260)
                }
                if filteredEvents.isEmpty {
                    Text(preferences.text(hasMoreEvents ? "ui.events.moreResultsHint" : "ui.events.empty")).foregroundStyle(.secondary)
                }
            }
            if section == .farms {
                Text(preferences.text("Bewoners kiezen zelf of ze boer worden. Werk op de boerderij telt als verzorging."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            if section == .coops && snapshot.coops.isEmpty {
                Text(preferences.text("Er zijn geen kippenhokken.")).foregroundStyle(.secondary)
            }
            GeometryReader { geometry in
              ScrollView(.vertical) {
              if section == .houses {
                  houseRows(width: max(0, geometry.size.width - 28))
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
        .sheet(item: $houseStorage) { storage in
            WalkHouseStorageView(controller: controller, snapshot: controller.snapshot, houseID: storage.houseID,
                                 generation: storage.generation,
                                 session: WalkHouseStorageSession(isFood: storage.isFood, release: {}),
                                 remoteParticipantID: nil, remoteTake: { _ in .failure(.contextChanged) },
                                 contextIsValid: {
                                     controller.gameGeneration == storage.generation && localVisitorAvailable && controller.visitorCommerceAvailable &&
                                     controller.snapshot.houses.contains { $0.id == storage.houseID }
                                 }, onReaction: { _, _ in }, dismiss: { houseStorage = nil }, embedded: true)
        }
    }
    @ViewBuilder private func otherRows(width: CGFloat) -> some View {
        switch section {
        case .workers:
            let callableAdultIDs = Set(TelephoneBoothLayout.callableAdults(in: snapshot).map(\.id))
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
                                    if let mood = worker.mood {
                                        PersonMoodIndicator(mood: mood, preferences: preferences)
                                    }
                                    if let callWorker, callableAdultIDs.contains(worker.id) {
                                        Button { callWorker(worker.id) } label: { Image(systemName: "phone.fill").foregroundStyle(.green) }
                                            .buttonStyle(.plain)
                                            .disabled(snapshot.isGameOver || !localVisitorAvailable)
                                            .help(preferences.text("worker.action.phone"))
                                            .accessibilityLabel(preferences.text("worker.action.phone"))
                                    }
                                    if let followWorker, !worker.isDead {
                                        Button { followWorker(worker.id) } label: { Image(systemName: "arrow.up.right.square") }
                                            .buttonStyle(.plain)
                                            .help(preferences.text("Volg werker"))
                                            .accessibilityLabel(AppLocalization.format("ui.goToNamed", language: preferences.language, worker.name))
                                    }
                                }
                                Text("\(preferences.text("resident.card.age")): \(preferences.text(worker.kind.rawValue))")
                                Text("\(preferences.text("resident.card.activity")): \(preferences.text(AppLocalization.PresentationKeys.activity(worker.activity)))")
                                if worker.activity == .building {
                                    Text("\(preferences.text("resident.workplace.label")): \(worker.constructionTargetName ?? DetailPresentation.unavailable(preferences))")
                                }
                                if worker.activity == .craftingWood || worker.activity == .craftingIron || worker.activity == .craftingStone {
                                    let product = worker.craftingProduct.map { WalkCommerceText.item($0, language: preferences.language) }
                                    Text("\(preferences.text("walk.crafting.item")): \(product ?? DetailPresentation.unavailable(preferences))")
                                }
                                if DetailPresentation.isAboardBus(worker, in: snapshot) {
                                    Label(preferences.text("bus.resident.aboard"), systemImage: "bus.fill")
                                        .foregroundStyle(.secondary)
                                }
                                if worker.isDead {
                                    if let death = worker.deathTime {
                                        Text("\(preferences.text("Overleden")): \(preferences.text("resident.death.day")) \(death.day), \(String(format: "%02d:%02d", death.minuteOfDay / 60, death.minuteOfDay % 60))")
                                    } else {
                                        Text("\(preferences.text("Overleden")): \(preferences.text("dag en tijd onbekend"))")
                                    }
                                }
                                if let skill = worker.studyingSkill {
                                    Text("\(detailText("resident.study.target", preferences)): \(preferences.text(AppLocalization.PresentationKeys.skill(skill)))")
                                }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(preferences.text("resident.card.skills")).font(.caption.bold()).foregroundStyle(.secondary)
                                if worker.skills.isEmpty { Text(detailText("resident.skills.empty", preferences)).foregroundStyle(.secondary) }
                                ForEach(expandedSkills.contains(worker.id) ? worker.skills : Array(worker.skills.prefix(3))) { skill in
                                    workerSkillRow(skill, worker: worker)
                                }
                                if worker.skills.count > 3 {
                                    Button(expandedSkills.contains(worker.id) ? detailText("resident.skills.fewer", preferences) : "+\(worker.skills.count - 3) \(detailText("resident.skills.more", preferences))") {
                                        if expandedSkills.contains(worker.id) { expandedSkills.remove(worker.id) }
                                        else { expandedSkills.insert(worker.id) }
                                    }
                                }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(preferences.text("Woont in")): \(DetailPresentation.home(worker, in: snapshot) ?? detailText("resident.home.none", preferences))")
                                if worker.activity != .building {
                                    Text("\(preferences.text(DetailPresentation.workplaceLabelKey(worker, in: snapshot))): \(DetailPresentation.workplace(worker, in: snapshot, preferences: preferences) ?? detailText("resident.work.none", preferences))")
                                }
                            }
                        }
                    }
                }
            }
        case .buildings:
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(snapshot.buildings.filter { $0.type != .chickenCoop }) { building in
                    buildingRow(building, farm: false, width: width)
                }
                if snapshot.hotel != nil {
                    tablePanel {
                        HStack {
                            Label(preferences.text("hotel.name"), systemImage: "bed.double.fill")
                                .font(.headline)
                            Spacer()
                            Button { open("__hotel__") } label: { Image(systemName: "arrow.up.right.square") }
                                .buttonStyle(.plain)
                                .help(preferences.text("Open gebouw"))
                                .accessibilityLabel(preferences.text("Open gebouw"))
                        }
                    }
                }
            }
        case .farms:
            LazyVStack(alignment: .leading, spacing: 12) {
                Text(preferences.text("table.title.farms")).font(.headline)
                if farms.isEmpty {
                    Text(preferences.text("farms.list.empty")).foregroundStyle(.secondary)
                }
                ForEach(farms) { building in farmRow(building, width: width) }
                Text(preferences.text("meadow.list.title")).font(.headline)
                if snapshot.meadows.isEmpty {
                    Text(preferences.text("meadow.list.empty")).foregroundStyle(.secondary)
                }
                ForEach(snapshot.meadows) { meadow in
                    tablePanel {
                        HStack {
                            HStack {
                                Text("🐎").accessibilityHidden(true)
                                EditableTableName(name: meadow.name, enabled: controller.canRenameVillage,
                                                  editingWidth: buildingNameWidth(width)) {
                                    controller.rename(id: meadow.id, name: $0, isWorker: false).message
                                }
                                .fixedSize()
                            }
                            .font(.headline)
                            Spacer()
                            Button { open("meadow:\(meadow.id)") } label: {
                                Image(systemName: "arrow.up.right.square")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(preferences.text("Open gebouw"))
                        }
                        HStack(alignment: .top, spacing: 18) {
                            ForEach(Array(zip(meadow.horseIDs, meadow.horseNames)), id: \.0) { id, name in
                                HStack(alignment: .top, spacing: 4) {
                                    Button {
                                        preferences.toggleFavoriteHorse(id)
                                    } label: {
                                        Image(systemName: preferences.favoriteHorseID == id ? "star.fill" : "star")
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(preferences.favoriteHorseID == id ? Color.yellow : Color.primary)
                                    .accessibilityLabel(String(format: preferences.text(
                                        preferences.favoriteHorseID == id ? "horse.fav.clear" : "horse.fav.set"), name))
                                    Text("🐎").accessibilityHidden(true)
                                    EditableTableName(name: name, enabled: controller.canRenameVillage,
                                                      minimumEditingWidth: 200) {
                                        controller.renameMeadowHorse(id: id, name: $0).message
                                    }
                                    .frame(width: 250, alignment: .leading)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                        }
                    }
                }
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
                                    .accessibilityLabel(preferences.text("Goede stemming"))
                            }
                            if let goToQueen {
                                Button(action: goToQueen) { Image(systemName: "arrow.up.right.square") }
                                    .buttonStyle(.plain)
                                    .disabled(QueenNavigationDestination.resolve(in: snapshot) == nil)
                                    .help(preferences.text("Ga naar de koningin"))
                            }
                        }
                    }
                    if let jester = snapshot.castle.jester {
                        tablePanel {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label(preferences.text("queen.card.jester"), systemImage: "theatermasks")
                                    Text(preferences.text(CastleRooms.title(jester.room))).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                if let goToJester {
                                    Button(action: goToJester) { Image(systemName: "arrow.up.right.square") }
                                        .buttonStyle(.plain).help(preferences.text("Ga naar de hofnar"))
                                }
                            }
                        }
                    }
                }
                tablePanel {
                    HStack {
                        EditableTableName(name: snapshot.castle.name, enabled: controller.canRenameVillage,
                                          editingWidth: buildingNameWidth(width)) {
                            controller.rename(id: snapshot.castle.id, name: $0, isWorker: false).message
                        }.font(.headline)
                        Spacer(minLength: 4)
                        Button { open("__castle__") } label: { Image(systemName: "arrow.up.right.square") }
                            .buttonStyle(.plain).layoutPriority(1).help(preferences.text("Open kasteel"))
                    }
                    LazyVGrid(columns: responsiveColumns, alignment: .leading, spacing: 8) {
                        Text("\(preferences.text("castle.card.level")): \(snapshot.castle.level)")
                        Text("\(preferences.text("Uitgegeven")): \(AppLocalization.format("queen.card.coins", language: preferences.language, snapshot.queen.moneySpentTotal))")
                        Text("\(preferences.text("Verdiend")): \(AppLocalization.format("queen.card.coins", language: preferences.language, snapshot.queen.moneyEarnedTotal))")
                        Text("\(preferences.text("Vandaag uitgegeven")): \(AppLocalization.format("queen.card.coins", language: preferences.language, snapshot.queen.spentToday))")
                        Text("\(preferences.text("queen.card.food")): \(snapshot.queen.food)")
                    }
                }
                tablePanel {
                    Text(preferences.text("queen.focus.title")).font(.headline)
                    QueenStrictnessSlider(controller: controller, compact: true)
                    LazyVGrid(columns: responsiveColumns, alignment: .leading, spacing: 8) {
                        ForEach(QueenFocusPresentation.options) { option in
                            let selected = snapshot.queen.focus == option.focus
                            Button { controller.setQueenFocus(option.focus) } label: {
                                Label(preferences.text(option.key), systemImage: option.icon)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(9)
                                    .background(Color.accentColor.opacity(selected ? 0.25 : 0.06),
                                                in: RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8)
                                        .stroke(Color.accentColor.opacity(selected ? 0.9 : 0.2)))
                            }
                            .buttonStyle(.plain)
                            .disabled(!controller.canEditRisk)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                }
                tablePanel {
                    Text(preferences.text("risk.formula.title")).font(.headline)
                    if snapshot.riskFormula != nil || orderedHouses.contains(where: { $0.riskInfluence != nil }) {
                        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                            GridRow {
                                Text(preferences.text("risk.formula.house"))
                                HStack(spacing: 4) {
                                    RiskLegendDot(color: .blue)
                                    Text(preferences.text("risk.formula.village"))
                                }
                                HStack(spacing: 4) {
                                    RiskLegendDot(color: .orange)
                                    Text(preferences.text("risk.formula.household"))
                                }
                                HStack(spacing: 4) {
                                    RiskLegendDot(color: .purple)
                                    Text(preferences.text("risk.formula.queen"))
                                }
                                Text(preferences.text("risk.formula.bar"))
                            }
                            .font(.caption.bold()).foregroundStyle(.secondary)
                            Divider()
                            ForEach(orderedHouses) { house in
                                if let shares = RiskFormulaPresentation.shares(influence: house.riskInfluence, fallback: snapshot.riskFormula) {
                                    GridRow {
                                        Text(house.name).lineLimit(1)
                                        Text("\(shares.village)%").monospacedDigit()
                                        Text("\(shares.household)%").monospacedDigit()
                                        Text("\(shares.queen)%").monospacedDigit()
                                        RiskStackedBar(shares: shares)
                                    }
                                } else {
                                    GridRow {
                                        Text(house.name).lineLimit(1)
                                        Text(DetailPresentation.unavailable(preferences))
                                            .gridCellColumns(4)
                                    }
                                }
                            }
                        }
                    } else {
                        Text(DetailPresentation.unavailable(preferences)).foregroundStyle(.secondary)
                    }
                }
            }
        case .fair:
            FairTab(fair: snapshot.fair, day: snapshot.day, workers: snapshot.workers, controller: controller)
        case .events:
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    tableHeader("events.table.day").frame(width: 50)
                    tableHeader("Tijd").frame(width: 60)
                    tableHeader("events.table.severity").frame(width: 95)
                    tableHeader("events.table.details").frame(maxWidth: .infinity)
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
                                Text(preferences.text(EventPresentation.key(event.kind))).font(.caption.bold())
                            }
                            Text(EventPresentation.summary(event, preferences: preferences, snapshot: snapshot))
                                .fixedSize(horizontal: false, vertical: true)
                            if event.kind == .buildingCompleted,
                               let id = event.facts.first(where: { $0.key == "building" })?.entityID {
                                if snapshot.houses.contains(where: { $0.id == id }) {
                                    Button(preferences.text("Ga naar gebouw")) { open("house:\(id)") }
                                } else if snapshot.buildings.contains(where: { $0.id == id && $0.status != .underConstruction }) {
                                    Button(preferences.text("Ga naar gebouw")) { open("building:\(id)") }
                                } else {
                                    Text(preferences.text("Gebouw niet meer beschikbaar"))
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
            Text(preferences.text("village.risk.general"))
            RiskSlider(value: snapshot.generalRiskLevel, label: preferences.text("village.risk.general"), enabled: controller.canEditRisk) {
                _ = controller.setGeneralRisk($0)
            }.frame(width: 240)
        }
    }

    private var workerSortControls: some View {
        ViewThatFits(in: .horizontal) {
            HStack { workplaceSortButton; homeSortButton; hideDeceasedToggle }
            VStack(alignment: .leading) { workplaceSortButton; homeSortButton; hideDeceasedToggle }
        }
    }

    private var hideDeceasedToggle: some View {
        Toggle(preferences.text("Verberg overleden personen"), isOn: $hideDeceasedWorkers)
            .toggleStyle(.checkbox)
    }

    private var workplaceSortButton: some View {
        workerSortButton(.workplaceType,
                         title: preferences.text("Sorteer op soort werkplek"),
                         help: preferences.text("Sorteer op gebouwtype; werkers zonder bekend type staan achteraan."))
    }

    private var homeSortButton: some View {
        workerSortButton(.homeName,
                         title: preferences.text("Sorteer op huisnaam"),
                         help: preferences.text("Sorteer op huisnaam; werkers zonder bekende huisnaam staan achteraan."))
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
                return (preferences.text(AppLocalization.PresentationKeys.buildingType(type)), type.rawValue)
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
                Text(preferences.text(AppLocalization.PresentationKeys.skill(skill.skill)))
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
                    .help(progress.nextLevelXP.map { "\(Int(progress.currentXP.rounded())) / \($0) XP" } ?? "\(preferences.text("resident.skill.level")) \(skill.level)")
                    .accessibilityLabel(
                        "\(preferences.text(AppLocalization.PresentationKeys.skill(skill.skill))), \(preferences.text("resident.skill.level")) \(skill.level), \(progress.nextLevelXP.map { "\(Int(progress.currentXP.rounded())) / \($0) XP" } ?? "")"
                    )
            }
        }
        .font(.caption)
        .help(preferences.text(AppLocalization.PresentationKeys.skill(skill.skill)))
    }

    private func buildingNameWidth(_ width: CGFloat) -> CGFloat {
        max(0, (width - 24 - 28) / 3)
    }

    private func buildingRow(_ building: BuildingView, farm: Bool, width: CGFloat) -> some View {
        tablePanel {
            if farm {
                HStack {
                    buildingName(building)
                    buildingNavigation(building)
                }
            } else {
                buildingCardHeading(name: building.name ?? preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)),
                                    id: building.id, status: building.status, width: width, showWorkersHeading: true)
            }
            LazyVGrid(columns: farm ? responsiveColumns : Array(repeating: GridItem(.flexible(minimum: 0), spacing: 14, alignment: .topLeading), count: 3),
                      alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)), systemImage: DetailPresentation.buildingIcon(building.type))
                    if !farm {
                        Text("\(preferences.text("workplace.card.level")): \(building.level)")
                        Text("\(preferences.text("Werkers")): \(building.assignedWorkerIDs.count) / \(building.workerCapacity)")
                        Text(preferences.text("max. 5 op niveau 20")).font(.caption).foregroundStyle(.secondary)
                    }
                    if farm {
                        statusBadge(building.status)
                    }
                }
                if !farm {
                    VStack(alignment: .leading, spacing: 4) {
                        if building.assignedWorkerIDs.isEmpty {
                            Text(detailText("workplace.card.noWorkers", preferences)).foregroundStyle(.secondary)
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
                                            .help(AppLocalization.format("ui.goToNamed", language: preferences.language, worker.name))
                                            .accessibilityLabel(AppLocalization.format("ui.goToNamed", language: preferences.language, worker.name))
                                    }
                                }
                            } else {
                                Text("\(DetailPresentation.unavailable(preferences)) (#\(id))")
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(preferences.text("Productie vandaag")): \(DetailPresentation.productionText(building.producedToday, preferences: preferences))")
                    Text("\(preferences.text("workplace.card.duration")): \(DetailPresentation.durationText(DetailPresentation.duration(building, in: snapshot), preferences: preferences, includeToday: farm))")
                    if farm {
                        Text("\(preferences.text("farm.card.stock")): \(DetailPresentation.unavailable(preferences))")
                        Text("\(preferences.text("workplace.card.idleDays")): \(DetailPresentation.value(building.consecutiveIdleDays, preferences: preferences))")
                    }
                }
            }
        }
    }

    private func buildingName(_ building: BuildingView) -> some View {
        EditableTableName(name: building.name ?? preferences.text(AppLocalization.PresentationKeys.buildingType(building.type)), enabled: controller.canRenameVillage) {
            controller.rename(id: building.id, name: $0, isWorker: false).message
        }.font(.headline)
    }

    private func buildingNavigation(_ building: BuildingView) -> some View {
        buildingNavigation(id: building.id)
    }

    private func buildingNavigation(id: ID) -> some View {
        Button { open("building:\(id)") } label: { Image(systemName: "arrow.up.right.square") }
            .buttonStyle(.plain)
            .help(preferences.text("Open gebouw"))
            .accessibilityLabel(preferences.text("Open gebouw"))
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
                    Text("\(preferences.text("farm.card.level")): \(farm.level)")
                }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(FarmPresentation.productionIcon(farm.farmType)).accessibilityHidden(true)
                        Text("\(detailText("farm.card.output", preferences)): \(DetailPresentation.productionText(farm.producedToday, preferences: preferences))")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("🛖").accessibilityHidden(true)
                        Text("\(preferences.text("farm.card.stock")): \(FarmPresentation.stock(farm.farmStock, preferences: preferences))")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(preferences.text("farm.card.idleDays")): \(DetailPresentation.value(farm.consecutiveIdleDays, preferences: preferences))")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func farmWorkBadge(_ worked: Bool?) -> some View {
        let text = worked.map {
            $0 ? preferences.text("Vandaag verzorgd") : preferences.text("Vandaag nog niet verzorgd")
        } ?? DetailPresentation.unavailable(preferences)
        let color: Color = worked == true ? .green : .secondary
        return Text(text)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
            .help(preferences.text("Werk vandaag; dit is niet de status van de oogst of dieren."))
    }

    private func buildingCardHeading(name: String, id: ID, status: BuildingStatus?, width: CGFloat,
                                     showWorkersHeading: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 14) {
            EditableTableName(name: name, enabled: controller.canRenameVillage) {
                controller.rename(id: id, name: $0, isWorker: false).message
            }
            .font(.headline)
            .frame(width: buildingNameWidth(width), alignment: .leading)
            Group {
                if showWorkersHeading {
                    Text(detailText("building.workers.assigned", preferences))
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
                    Text(DetailPresentation.unavailable(preferences)).foregroundStyle(.secondary)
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

    private var orderedHouses: [HouseView] {
        snapshot.houses.sorted { $0.level == $1.level ? $0.name < $1.name : $0.level > $1.level }
    }

    private func houseRows(width: CGFloat) -> some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(orderedHouses) { house in
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        EditableTableName(name: house.name, enabled: controller.canRenameVillage,
                                          editingWidth: buildingNameWidth(width)) {
                            controller.rename(id: house.id, name: $0, isWorker: false).message
                        }
                        Spacer(minLength: 4)
                        Button { open("house:\(house.id)") } label: { Image(systemName: "arrow.up.right.square") }
                            .buttonStyle(.plain)
                            .layoutPriority(1)
                            .help(preferences.text("Open huis"))
                    }
                    .font(.headline)
                    .padding(.bottom, 10)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 0), spacing: 14, alignment: .topLeading), count: 4),
                              alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(preferences.text("house.card.residents")).font(.caption.bold()).foregroundStyle(.secondary)
                            if house.residentIDs.isEmpty {
                                Text(detailText("house.card.noResidents", preferences)).foregroundStyle(.secondary)
                            }
                            ForEach(Array(house.residentIDs.enumerated()), id: \.offset) { index, id in
                                let person = snapshot.workers.first(where: { $0.id == id })
                                HStack(alignment: .top, spacing: 5) {
                                    if let person { residentIcon(person) }
                                    else { Image(systemName: "person.fill").foregroundStyle(.secondary) }
                                    if let person {
                                        EditableTableName(name: person.name,
                                                          enabled: controller.canRenameVillage && !person.isDead) {
                                            controller.rename(id: person.id, name: $0, isWorker: true).message
                                        }
                                    } else {
                                        Text(index < house.residentNames.count ? house.residentNames[index] : "—")
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    if person?.isPregnant == true {
                                        Text(preferences.text("Pregnant"))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 4)
                                    if let person, !person.isDead, let followWorker {
                                        Button { followWorker(id) } label: { Image(systemName: "arrow.up.right.square") }
                                            .buttonStyle(.plain)
                                            .help(AppLocalization.format("ui.goToNamed", language: preferences.language, person.name))
                                            .accessibilityLabel(AppLocalization.format("ui.goToNamed", language: preferences.language, person.name))
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Text("\(preferences.text("house.card.capacity")): \(house.residentIDs.count) / \(house.capacity)")
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text(preferences.text("house.card.stock")).font(.caption.bold()).foregroundStyle(.secondary)
                            if house.inventory.isEmpty {
                                Text(detailText("inventory.empty", preferences)).foregroundStyle(.secondary)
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
                            Text(preferences.text("house.card.cats")).font(.caption.bold()).foregroundStyle(.secondary)
                            HouseholdCats(controller: controller, house: house, snapshot: snapshot)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(preferences.text("house.card.level")): \(house.level)")
                            Text("\(preferences.text("house.card.budget")): \(house.householdBudget)")
                            Text("\(preferences.text("house.card.duration")): \(DetailPresentation.durationText(DetailPresentation.duration(house), preferences: preferences))")
                            Text(preferences.text("house.card.riskSetting")).font(.caption.bold()).foregroundStyle(.secondary)
                            RiskSlider(value: house.riskLevel, label: "\(preferences.text("house.card.riskSetting")): \(house.name)", enabled: controller.canEditRisk) {
                                _ = controller.setHouseholdRisk(houseID: house.id, $0)
                            }
                            Text(preferences.text("risk.formula.title")).font(.caption.bold()).foregroundStyle(.secondary)
                            RiskFormulaBreakdown(influence: house.riskInfluence, formula: snapshot.riskFormula)
                        }
                        // Second grid row: actions sit under their own column at one shared height.
                        Color.clear.frame(height: 0)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) { houseStorageButtons(house) }
                            VStack(alignment: .leading, spacing: 6) { houseStorageButtons(house) }
                        }
                        AddCatButton(controller: controller, houseID: house.id,
                                     count: DetailPresentation.catCount(in: house, snapshot: snapshot))
                        Color.clear.frame(height: 0)
                    }
                    HStack(alignment: .top, spacing: 14) {
                        Label("\(preferences.text("Vandaag door bewoners verzameld of geproduceerd")): \(DetailPresentation.productionText(house.collectedToday, preferences: preferences))", systemImage: "shippingbox")
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .help(preferences.text("Wat de bewoners vandaag hebben verzameld of geproduceerd; dit is niet de huidige voorraad."))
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

    @ViewBuilder private func houseStorageButtons(_ house: HouseView) -> some View {
            ForEach([false, true], id: \.self) { isFood in
                Button {
                    houseStorage = TableHouseStorage(houseID: house.id, isFood: isFood, generation: controller.gameGeneration)
                } label: {
                    Label {
                        Text(preferences.text(isFood ? "walk.storage.fridge" : "walk.storage.chest"))
                    } icon: {
                        Image(systemName: isFood ? "refrigerator.fill" : "shippingbox.fill")
                            .foregroundStyle(isFood ? Color.cyan : Color.brown)
                    }
                }
                .disabled(!localVisitorAvailable || !controller.visitorCommerceAvailable || house.visitorHouseStock == nil)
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
                Text(preferences.text("Kind"))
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
            return preferences.text("onbekende status")
        }
        guard let scenario = consideration.scenarios.first else {
            return preferences.text("beoordeling ontbreekt")
        }
        if scenario.blockers.isEmpty {
            guard let chance = scenario.chance else {
                return preferences.text("kans onbekend")
            }
            return AppLocalization.format("ui.birth.chancePerWoman", language: preferences.language, chance.formatted(.percent.precision(.fractionLength(1))))
        }
        let blockers = scenario.blockers.prefix(2).map {
            birthCompactBlockerText($0, house: house, consideration: consideration)
        }
        let more = scenario.blockers.count > 2
            ? " +\(scenario.blockers.count - 2)"
            : ""
        return blockers.joined(separator: " · ") + more
    }

    @ViewBuilder private func birthConsiderationDetails(_ house: HouseView) -> some View {
        if let consideration = house.birthConsideration {
            VStack(alignment: .leading, spacing: 4) {
                Text(preferences.text("Huidige waarden"))
                    .fontWeight(.semibold)
                Text(AppLocalization.format("ui.birth.space", language: preferences.language, house.residentIDs.count, house.capacity, consideration.freeSlots))
                Text(DetailPresentation.birthAdults(consideration.adultWomen,
                                                   hasAdultMale: consideration.hasAdultMale,
                                                   preferences: preferences))
                Text(AppLocalization.format("ui.birth.childrenInHouse", language: preferences.language, consideration.children))
                Text(AppLocalization.format("ui.birth.food", language: preferences.language, consideration.foodAvailable, consideration.foodRequired))
                    .help(preferences.text("Benodigd voedsel is de risicogecorrigeerde dagvoorraad voor alle bewoners en een mogelijk kind."))

                if consideration.scenarios.isEmpty {
                    Text(preferences.text("Er is geen geboorte-beoordeling beschikbaar."))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(consideration.scenarios.enumerated()), id: \.offset) { _, scenario in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(AppLocalization.format("ui.birth.queenStrictness", language: preferences.language, preferences.text(scenario.strictness.rawValue)))
                            .fontWeight(.semibold)
                        if scenario.blockers.isEmpty {
                            if let chance = scenario.chance {
                                Text(AppLocalization.format("ui.birth.conditionsPass", language: preferences.language, chance.formatted(.percent.precision(.fractionLength(1)))))
                            } else {
                                Text(preferences.text("Kans niet beschikbaar."))
                            }
                        } else {
                            ForEach(scenario.blockers, id: \.self) { blocker in
                                Text("• \(birthBlockerText(blocker, consideration: consideration, strictness: scenario.strictness))")
                            }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Text(preferences.text("Dit is de huidige stand; de geboortecontrole gebeurt om 00:00. Geld is geen voorwaarde."))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .fixedSize(horizontal: false, vertical: true)
        } else {
            Text(preferences.text("Status onbekend voor deze snapshot."))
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
            preferences.text("0 volwassen vrouwen")
        case .allWomenPregnant:
            preferences.text("alle volwassen vrouwen zwanger")
        case .noSpace:
            AppLocalization.format("ui.birth.spaceShort", language: preferences.language, house.residentIDs.count, house.capacity)
        case .noPartner:
            preferences.text("geen volwassen man")
        case .relatedPartner:
            preferences.text("house.birth.related")
        case .insufficientFood:
            AppLocalization.format("ui.birth.foodShort", language: preferences.language, consideration.foodAvailable, consideration.foodRequired)
        case .queenChildLimit:
            AppLocalization.format("ui.birth.childLimit", language: preferences.language, consideration.children)
        case .queenChildSafety:
            preferences.text("koningin: kindveiligheid")
        }
    }

    private func birthBlockerText(
        _ blocker: BirthBlocker,
        consideration: BirthConsideration,
        strictness: QueenStrictness
    ) -> String {
        switch blocker {
        case .noAdultWoman:
            preferences.text("Er woont geen volwassen vrouw.")
        case .allWomenPregnant:
            preferences.text("Alle volwassen vrouwen in dit huis zijn zwanger.")
        case .noSpace:
            AppLocalization.format("ui.birth.noFreeSlot", language: preferences.language, consideration.freeSlots)
        case .noPartner:
            preferences.text("Er woont geen volwassen man. Alleen bij extreme strengheid kan een alleenstaande vrouw deze controle passeren.")
        case .relatedPartner:
            preferences.text("ui.birth.related")
        case .insufficientFood:
            AppLocalization.format("ui.birth.notEnoughFood", language: preferences.language, consideration.foodAvailable, consideration.foodRequired)
        case .queenChildLimit:
            AppLocalization.format("ui.birth.queenBlocks", language: preferences.language, consideration.children, preferences.text(strictness.rawValue))
        case .queenChildSafety:
            preferences.text("De veiligheidscontrole van de koningin blokkeert een kind in deze situatie.")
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
                                    Text(preferences.text("Legt een ei"))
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
                        .help(preferences.text("Verwijder dit kippenhok en alle kippen en eieren"))
                        .accessibilityLabel(preferences.text("Verwijder kippenhok"))
                    }
                    buildingNavigation(id: coop.buildingID).padding(.horizontal, 3)
                }
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 2) {
                            RoosterIcon()
                            Text("\(coop.animals.filter { $0.isRooster && !$0.isChick }.count)")
                        }.help(detailText("coop.count.rooster", preferences))
                            .accessibilityLabel("\(detailText("coop.count.rooster", preferences)): \(coop.animals.filter { $0.isRooster && !$0.isChick }.count)")
                        HStack(spacing: 2) {
                            HenIcon()
                            Text("\(coop.animals.filter { !$0.isRooster && !$0.isChick }.count)")
                        }.help(detailText("coop.count.hen", preferences))
                            .accessibilityLabel("\(detailText("coop.count.hen", preferences)): \(coop.animals.filter { !$0.isRooster && !$0.isChick }.count)")
                        Text("🐤 \(coop.animals.filter(\.isChick).count)").help(detailText("coop.count.chick", preferences))
                            .accessibilityLabel("\(detailText("coop.count.chick", preferences)): \(coop.animals.filter(\.isChick).count)")
                    }.coopCell(widths[0])
                    VStack(alignment: .leading, spacing: 5) {
                        Text("🥚 \(detailText("coop.eggs.laidToday", preferences)): \(DetailPresentation.value(coop.eggsLaidToday, preferences: preferences))")
                        Text("🧺 \(detailText("coop.eggs.uncollected", preferences)): \(coop.eggsUncollected)")
                        Text("🐣 \(detailText("coop.eggs.incubating", preferences)): \(DetailPresentation.value(coop.eggsIncubating, preferences: preferences))")
                        if coop.animals.contains(where: \.isBroody) {
                            Text("\(preferences.text("Tot volgende uitkomst (dagen)")): \(coop.broodyDaysLeft)")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .coopCell(widths[1])
                    coopNameGroup(animals: coop.animals.filter { $0.isRooster && !$0.isChick }, coopID: coop.buildingID,
                                  emptyMessage: preferences.text("Geen haan")).coopCell(widths[2])
                    coopNameGroup(animals: coop.animals.filter { !$0.isRooster && !$0.isChick }, coopID: coop.buildingID,
                                  emptyMessage: preferences.text("Geen hennen")).coopCell(widths[3])
                    coopNameGroup(animals: coop.animals.filter(\.isChick), coopID: coop.buildingID,
                                  emptyMessage: preferences.text("Geen kuikens")).coopCell(widths[4])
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


    private func addCoopMessage(_ result: EngineController.AddCoopResult) -> String? {
        switch result {
        case .success: return nil
        case .unavailable: return preferences.text("Kippenhok toevoegen is nu niet beschikbaar.")
        case .saveFailed: return preferences.text("Het kippenhok is toegevoegd, maar opslaan is mislukt.")
        case .unexpected(let detail): return AppLocalization.format("ui.coop.addFailed", language: preferences.language, detail)
        case .rejected(let reason):
            switch reason {
            case .gameOver: return preferences.text("Het spel is afgelopen.")
            case .simulationFailed: return preferences.text("De simulatie heeft een fout.")
            case .noSpace: return preferences.text("Er is geen plek voor een kippenhok.")
            case .maximumCoopsReached: return preferences.text("Er kunnen maximaal vijf extra kippenhokken worden toegevoegd.")
            case .starterCoopCannotBeRemoved: return preferences.text("Het eerste kippenhok kan niet worden verwijderd.")
            case .coopNotFound: return preferences.text("Het kippenhok bestaat niet meer.")
            case .idExhausted: return preferences.text("Er zijn geen nieuwe ID's beschikbaar.")
            case .nameUnavailable: return preferences.text("Er zijn geen unieke namen beschikbaar.")
            }
        }
    }

    private func removeCoopMessage(_ result: EngineController.RemoveCoopResult) -> String? {
        switch result {
        case .success: return nil
        case .unavailable: return preferences.text("Kippenhok verwijderen is nu niet beschikbaar.")
        case .saveFailed: return preferences.text("Het kippenhok is verwijderd, maar opslaan is mislukt.")
        case .unexpected(let detail): return AppLocalization.format("ui.coop.removeFailed", language: preferences.language, detail)
        case .rejected(let reason):
            switch reason {
            case .gameOver: return preferences.text("Het spel is afgelopen.")
            case .simulationFailed: return preferences.text("De simulatie heeft een fout.")
            case .noSpace: return preferences.text("Er is geen plek voor een kippenhok.")
            case .maximumCoopsReached: return preferences.text("Er kunnen maximaal vijf extra kippenhokken worden toegevoegd.")
            case .starterCoopCannotBeRemoved: return preferences.text("Het eerste kippenhok kan niet worden verwijderd.")
            case .coopNotFound: return preferences.text("Het kippenhok bestaat niet meer.")
            case .idExhausted: return preferences.text("Er zijn geen nieuwe ID's beschikbaar.")
            case .nameUnavailable: return preferences.text("Er zijn geen unieke namen beschikbaar.")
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

    private var sectionTitle: String {
        preferences.text(section.titleKey)
    }

    private func statusBadge(_ status: BuildingStatus) -> some View {
        let color = statusColor(status)
        return Text(preferences.text(AppLocalization.PresentationKeys.buildingStatus(status)))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.12), in: Capsule())
    }

    private func coopBroodinessBadge(isBroody: Bool) -> some View {
        let color: Color = isBroody ? .orange : .secondary
        return Text(isBroody ? detailText("coop.hen.broodyBadge", preferences) : preferences.text("Niet broeds"))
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
    var cancelButtonOnly = false
    var minimumEditingWidth: CGFloat = 0
    var editingWidth: CGFloat? = nil
    let save: (String) -> String?
    @State private var editing = false
    @State private var draft = ""
    @State private var error: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if editing {
                HStack(spacing: 3) {
                    TextField(preferences.text("rename.input.name"), text: $draft)
                        .frame(minWidth: max(minimumEditingWidth, singleLine ? 160 : 0))
                        .focused($focused)
                        .onSubmit(commit)
                    if cancelButtonOnly {
                        Button { cancel() } label: { Image(systemName: "xmark") }
                            .buttonStyle(.plain)
                            .accessibilityLabel(preferences.text("action.cancel"))
                    } else {
                        Button { commit() } label: { Image(systemName: "checkmark") }
                            .buttonStyle(.plain)
                            .accessibilityLabel(preferences.text("Bewaar naam"))
                    }
                }
                .frame(width: editingWidth, alignment: .leading)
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
                            Text(DetailPresentation.unavailable(preferences)).foregroundStyle(.secondary)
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
                                        actionTitle: AppLocalization.string("action.remove", language: preferences.language),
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
            case .gameOver: return AppLocalization.string("games.status.gameOver", language: preferences.language)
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
                Button {
                    result = controller.addCat(houseID: houseID)
                } label: {
                    Label { Text(preferences.text("Kat toevoegen")) } icon: { Text("🐈‍⬛").font(.caption) }
                }
                .disabled(!controller.canAddCat(houseID: houseID))
                .help(preferences.text("Voeg gratis een kat toe aan dit huis."))
            }
            .fixedSize(horizontal: true, vertical: false)
            if let result, let message = catMessage(result) {
                Text(message).foregroundStyle(.red)
            }
        }
    }


    private func catMessage(_ result: EngineController.AddCatResult) -> String? {
        switch result {
        case .success:
            return nil
        case .unavailable:
            return preferences.text("Een kat toevoegen is nu niet beschikbaar.")
        case .saveFailed:
            return preferences.text("De kat is toegevoegd, maar opslaan is mislukt.")
        case .unexpected(let detail):
            return AppLocalization.format("ui.cat.addFailed", language: preferences.language, detail)
        case .rejected(let error):
            switch error {
            case .gameOver: return preferences.text("Het spel is afgelopen.")
            case .simulationFailed: return preferences.text("De simulatie heeft een fout.")
            case .houseNotFound: return preferences.text("Het huis bestaat niet meer.")
            case .houseFull: return preferences.text("Dit huis heeft al het maximale aantal katten.")
            case .nameUnavailable: return preferences.text("Er is geen unieke kattennaam beschikbaar.")
            case .idExhausted: return preferences.text("Er zijn geen nieuwe dier-ID's beschikbaar.")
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
            Button {
                report(controller.addCoopAnimal(coopID: coop.buildingID, animal: .rooster))
            } label: {
                Label { Text(preferences.text("Haan toevoegen")) } icon: { RoosterIcon() }
            }.disabled(!controller.canAddCoopAnimal(coopID: coop.buildingID, animal: .rooster))
            Button {
                report(controller.addCoopAnimal(coopID: coop.buildingID, animal: .hen))
            } label: {
                Label { Text(preferences.text("Hen toevoegen")) } icon: { HenIcon() }
            }.disabled(!controller.canAddCoopAnimal(coopID: coop.buildingID, animal: .hen))
            Label { Text("\(detailText("action.addChick", preferences)):") } icon: { Text("🐤") }
                .foregroundStyle(mothers.isEmpty ? .secondary : .primary)
                .padding(.leading, 8)
            Menu {
                ForEach(Array(mothers.enumerated()), id: \.offset) { _, mother in
                    if let id = mother.id {
                        let name = mothers.filter { $0.name == mother.name }.count > 1 ? "\(mother.name) (#\(id))" : mother.name
                        Button("\(detailText("coop.add.mother", preferences)): \(name)") {
                            report(controller.addCoopAnimal(coopID: coop.buildingID, animal: .chick(motherID: id)))
                        }
                    }
                }
            } label: {
                Text(detailText("coop.chick.pickMother", preferences))
            }
            .fixedSize()
            .accessibilityLabel(detailText("action.addChick", preferences))
            .disabled(mothers.isEmpty)
             .help(preferences.text("Kies een aanwezige hen als moeder."))
        }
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
                    Text("\(detailText("coop.chick.mother", preferences)): \(animal.motherName ?? "—")")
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
                        title: AppLocalization.format("ui.removeAnimal.confirm", language: preferences.language, animal.name),
                        message: "",
                        actionTitle: preferences.text("action.remove"), destructive: true,
                        action: { report(controller.removeCoopAnimal(coopID: coopID, animalID: id)) }))
                } label: { Image(systemName: "trash") }
                    .buttonStyle(.plain)
                    .help(AppLocalization.format("ui.removeAnimal.action", language: preferences.language, animal.name))
                    .accessibilityLabel(AppLocalization.format("ui.removeAnimal.action", language: preferences.language, animal.name))
                    .disabled(animal.id.map { presentConfirmation == nil || !controller.canRemoveCoopAnimal(coopID: coopID, animalID: $0) } ?? true)
            }
        }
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
        .accessibilityLabel(detailText("coop.count.rooster", preferences))
    }
}

private struct HenIcon: View {
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        HStack(spacing: 1) {
            Text("🐔")
            Text("♀").font(.caption.bold()).foregroundStyle(.pink)
        }
        .accessibilityLabel(detailText("coop.count.hen", preferences))
    }
}

@MainActor private func coopEditMessage(_ result: EngineController.CoopEditResult, preferences: Preferences) -> String? {
    switch result {
    case .success: return nil
    case .unavailable: return preferences.text("Kippen aanpassen is nu niet beschikbaar.")
    case .saveFailed: return preferences.text("Het dier is aangepast, maar opslaan is mislukt.")
    case .unexpected(let detail): return AppLocalization.format("ui.coop.editFailed", language: preferences.language, detail)
    case .rejected(let error):
        switch error {
        case .gameOver: return preferences.text("Het spel is afgelopen.")
        case .simulationFailed: return preferences.text("De simulatie heeft een fout.")
        case .coopNotFound: return preferences.text("Het kippenhok bestaat niet meer.")
        case .animalNotFound: return preferences.text("Het dier bestaat niet meer.")
        case .invalidName: return preferences.text("De naam mag niet leeg zijn en mag maximaal 20 tekens bevatten.")
        case .coopFull: return preferences.text("Het kippenhok is vol.")
        case .roosterAlreadyPresent: return preferences.text("Er is al een haan in dit hok.")
        case .motherNotFound: return preferences.text("De gekozen moederhen is niet meer aanwezig.")
        case .idExhausted: return preferences.text("Er zijn geen nieuwe dier-ID's beschikbaar.")
        case .nameUnavailable: return preferences.text("Er is geen unieke dierennaam beschikbaar.")
        }
    }
}

@MainActor func eventSummary(_ event: GameEventView, preferences: Preferences) -> String {
    EventPresentation.summary(event, preferences: preferences)
}

private struct TableHouseStorage: Identifiable {
    let id = UUID()
    let houseID: ID
    let isFood: Bool
    let generation: Int
}
