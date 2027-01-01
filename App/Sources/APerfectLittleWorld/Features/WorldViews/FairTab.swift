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
    @State private var productErrors: [FairFoodStallSide: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let fair {
                fairPanel {
                    HStack(alignment: .firstTextBaseline, spacing: 14) {
                        Label(preferences.text("fair.tab.wallet"), systemImage: "building.columns.fill")
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(AppLocalization.format("queen.card.coins", language: preferences.language, fair.wallet))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .center)
                        VStack(alignment: .trailing, spacing: 4) {
                            Text(FairCountdownPresentation.text(day: day, daysUntil: fair.daysUntilNextEdition,
                                                                language: preferences.language))
                            if let residents = fair.residentCount, let minimum = fair.minimumResidents,
                               residents < minimum {
                                Text(AppLocalization.format("fair.residents.tooFew", language: preferences.language,
                                                            residents, minimum))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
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

                Text(preferences.text("fair.stalls.title")).font(.headline)
                ForEach(FairStallPresentation.visibleSides(stalls: fair.foodStalls), id: \.self) { side in
                    let stall = fair.foodStalls?.first { $0.side == side }
                    fairPanel {
                        stallEditableName(side: side, names: fair.stallNames)
                        LazyVGrid(columns: fairItemColumns, alignment: .leading, spacing: 8) {
                            VStack(alignment: .leading, spacing: 4) {
                                Label(preferences.text("fair.stall.type"), systemImage: "fork.knife")
                                stallProduct(side: side, fair: fair)
                                if fair.isFairWeek, let isOpen = stall?.isOpen {
                                    if isOpen {
                                        Text(preferences.text("fair.stall.open")).foregroundStyle(.green)
                                    } else {
                                        Text(preferences.text("market.status.closed")).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                            if let stall {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preferences.text("nav.workers"))
                                        .font(.caption.bold()).foregroundStyle(.secondary)
                                    stallStaff(stall)
                                }
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preferences.text("fair.stall.portions")).font(.subheadline)
                                    statisticRow(preferences.text("fair.stats.total"),
                                                 value: FairStallPresentation.totalSales(id: stall.stallID, statistics: fair.statistics))
                                    if let statistics = fair.statistics {
                                        ForEach(statistics.editions, id: \.startDay) { edition in
                                            statisticRow(editionTitle(edition.startDay),
                                                         value: edition.foodStalls.first { $0.stallID == stall.stallID }?.sales)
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

    private func stallEditableName(side: FairFoodStallSide, names: FairStallNames?) -> some View {
        EditableTableName(name: names?[side] ?? preferences.text(stallDefaultKey(side)),
                          enabled: names != nil && controller.canRenameVillage, cancelButtonOnly: true) {
            controller.renameFairStall($0, side: side).message
        }
        .font(.headline)
    }

    @ViewBuilder private func stallProduct(side: FairFoodStallSide, fair: FairView) -> some View {
        if let product = fair.stallProducts?.first(where: { $0.side == side })?.product {
            HStack {
                Text(preferences.text("fair.stall.product"))
                Menu {
                    ForEach(FairFoodProduct.allCases, id: \.self) { choice in
                        Button {
                            switch controller.setFairFoodStallProduct(side: side, product: choice) {
                            case .success: productErrors[side] = nil
                            case .saveFailed: productErrors[side] = "storage.saveError"
                            case .unavailable: productErrors[side] = "change.error.rejected"
                            }
                        } label: {
                            Text("\(FairFoodProductPresentation.icon(choice)) \(preferences.text(FairFoodProductPresentation.key(choice)))")
                        }
                    }
                } label: {
                    Text("\(FairFoodProductPresentation.icon(product)) \(preferences.text(FairFoodProductPresentation.key(product)))")
                }
                .disabled(!controller.canEditFairPrices)
            }
            if let error = productErrors[side] { Text(preferences.text(error)).foregroundStyle(.red) }
        } else {
            HStack {
                Text(preferences.text("fair.stall.product"))
                unavailable()
            }
        }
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
                    HStack(spacing: 5) {
                        Image(systemName: "gift.fill").accessibilityHidden(true)
                        EditableTableName(name: fair.souvenirStallName ?? preferences.text("fair.souvenir.stall"),
                                          enabled: controller.canRenameVillage, cancelButtonOnly: true) {
                            controller.renameFairSouvenirStall($0).message
                        }
                    }.font(.headline)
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
                            FairPriceEditor(labelKey: FairSouvenirPresentation.nameKey(kind), price: prices[kind],
                                            controller: controller) { controller.setFairSouvenirPrice($0, for: kind) }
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
            statisticRow(preferences.text("fair.visitors.now"), value: fair.parkVisitorsNow, bullet: true)
                .padding(.leading, 48)
            statisticRow(preferences.text(fair.isFairWeek || fair.editionStartDays.isEmpty
                                         ? "fair.visit.thisFair" : "fair.visit.lastFair"),
                         value: fair.parkVisitorsThisEdition ?? FairStatisticsPresentation.countBeforeFirstEdition(day: day), bullet: true)
                .padding(.leading, 48)
            statisticRow(preferences.text("fair.visit.total"),
                         value: fair.parkVisitorsTotal ?? FairStatisticsPresentation.countBeforeFirstEdition(day: day), bullet: true)
                .padding(.leading, 48)
            HStack {
                Label(preferences.text("fair.entry.price"), systemImage: "banknote.fill")
                Spacer(minLength: 8)
                if let price = fair.admissionPrice, let minimum = fair.admissionPriceMinimum,
                   let maximum = fair.admissionPriceMaximum, minimum <= maximum {
                    FairPriceEditor(labelKey: "fair.entry.price", price: price, range: minimum...maximum,
                                    controller: controller) { controller.setFairAdmissionPrice($0) }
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

    private func statisticRow(_ label: String, value: Int?, bullet: Bool = false) -> some View {
        HStack(spacing: 6) {
            if bullet { Text("–").foregroundStyle(.secondary).accessibilityHidden(true) }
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

    private func stallDefaultKey(_ side: FairFoodStallSide) -> String {
        switch side {
        case .west: "fair.stall.red"
        case .east: "fair.stall.teal"
        }
    }
}

enum FairCountdownPresentation {
    static func text(day: Int, daysUntil: Int? = nil, language: Preferences.Language) -> String {
        guard let days = daysUntil ?? WorldCalendar.daysUntilFair(day: day) else {
            return AppLocalization.string("fair.stats.countUnknown", language: language)
        }
        if days == 0 { return AppLocalization.string("fair.next.thisWeek", language: language) }
        return AppLocalization.format(days == 1 ? "fair.next.oneDay" : "fair.next.days",
                                      language: language, days)
    }
}

enum FairFoodProductPresentation {
    static func key(_ product: FairFoodProduct) -> String {
        switch product {
        case .popcorn: "fair.food.popcorn"
        case .chickenSkewers: "fair.food.skewers"
        case .iceCream: "fair.food.iceCream"
        case .fries: "fair.food.fries"
        }
    }

    static func icon(_ product: FairFoodProduct) -> String {
        switch product {
        case .popcorn: "🍿"
        case .chickenSkewers: "🍢"
        case .iceCream: "🍦"
        case .fries: "🍟"
        }
    }
}

enum FairStallPresentation {
    static func visibleSides(stalls: [FairFoodStallView]?) -> [FairFoodStallSide] {
        FairFoodStallSide.allCases.filter { side in
            side == .west || stalls?.first(where: { $0.side == side })?.isOpen == true
        }
    }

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
    let labelKey: String
    let price: Int
    var range: ClosedRange<Int>? = nil
    @ObservedObject var controller: EngineController
    let commit: (Int) -> EngineController.FairPriceEditResult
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
                        TextField(preferences.text(labelKey), text: $draft)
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
        guard let value = Int(draft.trimmingCharacters(in: .whitespacesAndNewlines)),
              range?.contains(value) ?? true else {
            errorKey = "fair.price.invalid"
            return
        }
        switch commit(value) {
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
