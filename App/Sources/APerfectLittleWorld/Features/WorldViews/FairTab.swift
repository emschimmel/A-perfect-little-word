import SwiftUI
import GameCore

enum FairAttractionPresentation {
    enum EditionLabel: Equatable {
        case current, last, dated(Int)
    }

    struct EditionRow: Identifiable, Equatable {
        let id: Int?
        let label: EditionLabel
        let visits: Int?
    }

    static func icon(_ attraction: FairWalkAttraction) -> String {
        switch attraction {
        case .rollerCoaster: "🎢"
        case .carousel: "🎠"
        }
    }

    static func typeKey(_ attraction: FairWalkAttraction) -> String {
        switch attraction {
        case .rollerCoaster: "fair.ride.coaster"
        case .carousel: "fair.ride.carousel"
        }
    }

    static func name(_ attraction: FairWalkAttraction, names: FairAttractionNames?,
                     language: Preferences.Language) -> String {
        names?[attraction] ?? AppLocalization.string(typeKey(attraction), language: language)
    }

    static func editionRows(statistics: FairStatisticsView?, attraction: FairWalkAttraction,
                            day: Int, isFairWeek: Bool) -> [EditionRow] {
        let editions = statistics?.editions ?? []
        let currentStart = isFairWeek ? WorldCalendar.fairEditionStartDay(day: day) : nil
        let lastStart = editions.last?.startDay
        var rows = editions.reversed().map { edition in
            let label: EditionLabel
            if edition.startDay == currentStart {
                label = .current
            } else if !isFairWeek && edition.startDay == lastStart {
                label = .last
            } else {
                label = .dated(edition.startDay)
            }
            return EditionRow(id: edition.startDay, label: label,
                              visits: edition.attractions.first { $0.attraction == attraction }?.visits)
        }
        if isFairWeek && !rows.contains(where: { $0.label == .current }) {
            rows.insert(EditionRow(id: nil, label: .current, visits: nil), at: 0)
        } else if !isFairWeek && rows.isEmpty {
            rows.append(EditionRow(id: nil, label: .last,
                                   visits: FairStatisticsPresentation.countBeforeFirstEdition(day: day)))
        }
        return rows
    }
}

enum FairStatisticsPresentation {
    static func countBeforeFirstEdition(day: Int) -> Int? {
        guard day > 0, let days = WorldCalendar.daysUntilFair(day: 1) else { return nil }
        return day < 1 + days ? 0 : nil
    }

    static func souvenirCount(_ sales: FairSouvenirSales?, kind: FairSouvenirKind,
                              currentEdition: Bool, day: Int) -> Int? {
        if currentEdition {
            return sales?.edition?[kind] ?? countBeforeFirstEdition(day: day)
        }
        guard let sales, sales.allTimeKnown else { return countBeforeFirstEdition(day: day) }
        return sales[kind]
    }
}

struct FairTab: View {
    let fair: FairView?
    let day: Int
    let workers: [WorkerView]
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let fair {
                fairPanel {
                    HStack(alignment: .center, spacing: 14) {
                        Label(preferences.text("fair.tab.wallet"), systemImage: "building.columns.fill")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(AppLocalization.format("queen.card.coins", language: preferences.language, fair.wallet))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .center)
                        Text(FairCountdownPresentation.text(day: day, language: preferences.language))
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.headline)
                }

                ViewThatFits(in: .horizontal) {
                    Grid(horizontalSpacing: 12) {
                        GridRow(alignment: .top) {
                            souvenirPricesPanel(fair, fillHeight: true)
                                .frame(minWidth: 300)
                            visitorStatisticsPanel(fair, fillHeight: true)
                                .frame(minWidth: 300)
                        }
                    }
                    VStack(spacing: 12) {
                        souvenirPricesPanel(fair)
                        visitorStatisticsPanel(fair)
                    }
                }

                let stallIDs = FairStallPresentation.stallIDs(stalls: fair.foodStalls,
                                                              statistics: fair.statistics)
                Text(preferences.text("fair.stalls.title")).font(.headline)
                if fair.foodStalls?.isEmpty == true, let names = fair.stallNames {
                    ForEach(FairFoodStallSide.allCases, id: \.self) { side in
                        fairPanel {
                            stallEditableName(side: side, names: names)
                            Label(preferences.text("fair.stall.planned"), systemImage: "fork.knife")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if stallIDs.isEmpty {
                    if fair.foodStalls == nil {
                        unavailable()
                    } else if fair.stallNames == nil {
                        Text(preferences.text("fair.stall.notYet")).foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(stallIDs, id: \.self) { id in
                        let stall = fair.foodStalls?.first { $0.stallID == id }
                        fairPanel {
                            if let side = stall?.side, let names = fair.stallNames {
                                stallEditableName(side: side, names: names)
                            } else {
                                Text(stallName(id, stalls: fair.foodStalls)).font(.headline)
                            }
                            LazyVGrid(columns: fairItemColumns, alignment: .leading, spacing: 8) {
                                Label(preferences.text("fair.stall.type"), systemImage: "fork.knife")
                                    .frame(maxWidth: .infinity, alignment: .topLeading)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preferences.text("nav.workers"))
                                        .font(.caption.bold()).foregroundStyle(.secondary)
                                    stallStaff(stall)
                                }
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preferences.text("fair.stall.portions")).font(.subheadline)
                                    statisticRow(preferences.text("fair.stats.total"),
                                                 value: FairStallPresentation.totalSales(id: id, statistics: fair.statistics))
                                    if let statistics = fair.statistics {
                                        ForEach(statistics.editions, id: \.startDay) { edition in
                                            statisticRow(editionTitle(edition.startDay),
                                                         value: edition.foodStalls.first { $0.stallID == id }?.sales)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                            }
                        }
                    }
                }

                Text(preferences.text("fair.tab.rides")).font(.headline)
                ForEach(FairWalkAttraction.allCases, id: \.self) { attraction in
                    fairPanel {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            EditableTableName(
                                name: FairAttractionPresentation.name(
                                    attraction, names: fair.attractionNames, language: preferences.language
                                ),
                                enabled: controller.canRenameVillage,
                                cancelButtonOnly: true
                            ) {
                                controller.renameFairAttraction($0, attraction: attraction).message
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(preferences.text("fair.stats.visits")).font(.subheadline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        HStack(alignment: .top, spacing: 14) {
                            HStack(spacing: 5) {
                                Text(FairAttractionPresentation.icon(attraction)).accessibilityHidden(true)
                                Text(preferences.text(FairAttractionPresentation.typeKey(attraction)))
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            VStack(alignment: .leading, spacing: 4) {
                                statisticRow(preferences.text("fair.stats.total"),
                                             value: fair.statistics?.attractions.first {
                                                 $0.attraction == attraction
                                             }?.totalVisits)
                                ForEach(FairAttractionPresentation.editionRows(
                                    statistics: fair.statistics, attraction: attraction,
                                    day: day, isFairWeek: fair.isFairWeek
                                )) { row in
                                    statisticRow(attractionEditionTitle(row.label), value: row.visits)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        }
                    }
                }
            } else {
                unavailable()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fairItemColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: 0), spacing: 14, alignment: .topLeading), count: 3)
    }

    private func stallEditableName(side: FairFoodStallSide, names: FairStallNames) -> some View {
        EditableTableName(name: names[side] ?? preferences.text(stallDefaultKey(side)),
                          enabled: controller.canRenameVillage, cancelButtonOnly: true) {
            controller.renameFairStall($0, side: side).message
        }
        .font(.headline)
    }

    @ViewBuilder private func stallStaff(_ stall: FairFoodStallView?) -> some View {
        switch FairStallPresentation.staffing(stall) {
        case .unavailable:
            unavailable()
        case .unstaffed:
            Text(preferences.text("workplace.card.noWorkers")).foregroundStyle(.secondary)
        case .replacement:
            Text(preferences.text("fair.stall.replacement"))
        case .resident(let id):
            if let name = FairStallPresentation.residentName(id: id, workers: workers) {
                Label(name, systemImage: "person.fill")
            } else {
                Text("\(preferences.text("fair.stats.countUnknown")) (#\(id))")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func souvenirPricesPanel(_ fair: FairView, fillHeight: Bool = false) -> some View {
        fairPanel(fillHeight: fillHeight) {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 8) {
                GridRow(alignment: .firstTextBaseline) {
                    Text(preferences.text("fair.tab.prices")).font(.headline)
                    Text(preferences.text("fair.item.price"))
                        .font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    salesHeading(fair.isFairWeek || fair.editionStartDays.isEmpty
                                 ? "fair.item.thisFair" : "fair.item.lastFair")
                    salesHeading("fair.item.totalSold")
                }
                if let prices = fair.souvenirPrices {
                    ForEach(FairSouvenirKind.allCases, id: \.self) { kind in
                        GridRow {
                            HStack(spacing: 5) {
                                Text(FairSouvenirPresentation.icon(kind)).accessibilityHidden(true)
                                Text(preferences.text(FairSouvenirPresentation.nameKey(kind)))
                            }
                            .frame(minWidth: 120, alignment: .leading)
                            FairPriceEditor(kind: kind, price: prices[kind], controller: controller)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            salesValue(FairStatisticsPresentation.souvenirCount(
                                fair.souvenirSales, kind: kind, currentEdition: true, day: day
                            ))
                            salesValue(FairStatisticsPresentation.souvenirCount(
                                fair.souvenirSales, kind: kind, currentEdition: false, day: day
                            ))
                        }
                    }
                } else {
                    GridRow {
                        unavailable().gridCellColumns(4)
                    }
                }
            }
        }
    }

    private func salesHeading(_ key: String) -> some View {
        Text(preferences.text(key))
            .font(.caption).foregroundStyle(.secondary)
            .multilineTextAlignment(.trailing)
            .frame(width: 82, alignment: .trailing)
    }

    private func salesValue(_ count: Int?) -> some View {
        Group {
            if let count {
                Text("\(count)").monospacedDigit()
            } else {
                unavailable().font(.caption)
            }
        }
        .multilineTextAlignment(.trailing)
        .frame(width: 82, alignment: .trailing)
    }

    private func visitorStatisticsPanel(_ fair: FairView, fillHeight: Bool = false) -> some View {
        fairPanel(fillHeight: fillHeight) {
            Text(preferences.text("fair.visitors.title")).font(.headline)
            Label(preferences.text("fair.visitors.count"), systemImage: "person.2.fill")
            statisticRow(preferences.text(fair.isFairWeek || fair.editionStartDays.isEmpty
                                         ? "fair.visit.thisFair" : "fair.visit.lastFair"),
                         value: FairStatisticsPresentation.countBeforeFirstEdition(day: day))
                .padding(.leading, 20)
            statisticRow(preferences.text("fair.visit.total"),
                         value: FairStatisticsPresentation.countBeforeFirstEdition(day: day))
                .padding(.leading, 20)
            HStack {
                Label(preferences.text("fair.entry.price"), systemImage: "banknote.fill")
                Spacer(minLength: 8)
                if let price = controller.fairAdmissionPrice {
                    Text("\(price)").monospacedDigit()
                } else {
                    unavailable()
                }
            }
        }
    }

    private func fairPanel<Content: View>(fillHeight: Bool = false,
                                          @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil, alignment: .topLeading)
            .background(Color.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
    }

    private func unavailable() -> some View {
        Text(preferences.text("fair.stats.countUnknown")).foregroundStyle(.secondary)
    }

    private func statisticRow(_ label: String, value: Int?) -> some View {
        HStack {
            Text(label)
            Spacer(minLength: 8)
            if let value {
                Text("\(value)").monospacedDigit()
            } else {
                unavailable()
            }
        }
    }

    private func editionTitle(_ day: Int) -> String {
        AppLocalization.format("fair.stats.edition", language: preferences.language, day)
    }

    private func attractionEditionTitle(_ label: FairAttractionPresentation.EditionLabel) -> String {
        switch label {
        case .current: preferences.text("fair.stats.current")
        case .last: preferences.text("fair.stats.last")
        case .dated(let day): editionTitle(day)
        }
    }

    private func stallName(_ id: ID, stalls: [FairFoodStallView]?) -> String {
        guard let side = stalls?.first(where: { $0.stallID == id })?.side else {
            return AppLocalization.format("fair.stats.stall", language: preferences.language, id)
        }
        return preferences.text(stallDefaultKey(side))
    }

    private func stallDefaultKey(_ side: FairFoodStallSide) -> String {
        switch side {
        case .west: "fair.stall.red"
        case .east: "fair.stall.teal"
        }
    }
}

enum FairCountdownPresentation {
    static func text(day: Int, language: Preferences.Language) -> String {
        guard let days = WorldCalendar.daysUntilFair(day: day) else {
            return AppLocalization.string("fair.stats.countUnknown", language: language)
        }
        if days == 0 { return AppLocalization.string("fair.next.thisWeek", language: language) }
        return AppLocalization.format(days == 1 ? "fair.next.oneDay" : "fair.next.days",
                                      language: language, days)
    }
}

enum FairStallPresentation {
    enum Staffing: Equatable {
        case unavailable, unstaffed, replacement, resident(ID)
    }

    static func staffing(_ stall: FairFoodStallView?) -> Staffing {
        guard let stall else { return .unavailable }
        guard stall.isStaffed else { return .unstaffed }
        guard let staffing = stall.staffing else { return .unavailable }
        return staffing.residentID.map { .resident($0) } ?? .replacement
    }

    static func residentName(id: ID, workers: [WorkerView]) -> String? {
        workers.first { $0.id == id }?.name
    }

    static func stallIDs(stalls: [FairFoodStallView]?, statistics: FairStatisticsView?) -> [ID] {
        Set((stalls ?? []).map(\.stallID) + (statistics?.foodStalls ?? []).map(\.stallID)).sorted()
    }

    static func totalSales(id: ID, statistics: FairStatisticsView?) -> Int? {
        guard let statistics,
              statistics.foodSalesAvailable,
              let stall = statistics.foodStalls.first(where: { $0.stallID == id }),
              statistics.editions.allSatisfy({ edition in
                  edition.foodStalls.contains { $0.stallID == id }
              }) else { return nil }
        return stall.totalSales
    }
}

private enum FairSouvenirPresentation {
    static func nameKey(_ kind: FairSouvenirKind) -> String {
        switch kind {
        case .balloon: "fair.item.balloon"
        case .cuddlyToy: "fair.item.toy"
        case .partyHat: "fair.item.hat"
        }
    }

    static func icon(_ kind: FairSouvenirKind) -> String {
        switch kind {
        case .balloon: "🎈"
        case .cuddlyToy: "🧸"
        case .partyHat: "🥳"
        }
    }
}

private struct FairPriceEditor: View {
    let kind: FairSouvenirKind
    let price: Int
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @State private var draft = ""
    @State private var errorKey: String?
    @State private var editing = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                if editing {
                    HStack(spacing: 8) {
                        TextField(preferences.text(FairSouvenirPresentation.nameKey(kind)), text: $draft)
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                            .focused($focused)
                            .onSubmit(save)
                            .onExitCommand(perform: cancel)
                        Button(action: cancel) {
                            Image(systemName: "xmark")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(preferences.text("action.cancel"))
                    }
                    .background(OutsideClickMonitor { cancel() })
                } else {
                    Button {
                        draft = String(price)
                        errorKey = nil
                        editing = true
                    } label: {
                        Text("\(price)").monospacedDigit()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(AppLocalization.format("queen.card.coins",
                                                              language: preferences.language, price))
                    .disabled(!controller.canEditFairPrices)
                    .onAppear { errorKey = nil }
                }
            }
            .onChange(of: editing) { _, isEditing in
                focused = isEditing
            }
            if let errorKey {
                Text(preferences.text(errorKey)).foregroundStyle(.red)
            }
        }
        .onChange(of: price) { _, value in
            if !editing { draft = String(value) }
        }
        .onChange(of: controller.canEditFairPrices) { _, enabled in
            if !enabled { cancel() }
        }
    }

    private func save() {
        guard let value = Int(draft.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            errorKey = "fair.price.invalid"
            return
        }
        switch controller.setFairSouvenirPrice(value, for: kind) {
        case .success:
            errorKey = nil
            editing = false
        case .invalidPrice: errorKey = "fair.price.invalid"
        case .unavailable: errorKey = "fair.price.unavailable"
        case .saveFailed: errorKey = "fair.price.saveFailed"
        }
    }

    private func cancel() {
        editing = false
        focused = false
        draft = String(price)
        errorKey = nil
    }
}
