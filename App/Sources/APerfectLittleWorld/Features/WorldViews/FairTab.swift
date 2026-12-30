import SwiftUI
import GameCore

private func attractionSymbol(_ attraction: FairWalkAttraction) -> String {
    switch attraction {
    case .rollerCoaster: "tram.fill"
    case .carousel: "sun.max.fill"
    }
}

private func attractionDefaultKey(_ attraction: FairWalkAttraction) -> String {
    switch attraction {
    case .rollerCoaster: "fair.ride.coaster"
    case .carousel: "fair.ride.carousel"
    }
}

struct FairTab: View {
    let fair: FairView?
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let fair {
                walletCard(fair.wallet)

                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(FairWalkAttraction.allCases, id: \.self) { attraction in
                            HStack(spacing: 10) {
                                Image(systemName: attractionSymbol(attraction))
                                    .foregroundStyle(.orange)
                                    .frame(width: 24)
                                EditableTableName(
                                    name: fair.attractionNames?[attraction] ??
                                        preferences.text(attractionDefaultKey(attraction)),
                                    enabled: controller.canRenameVillage,
                                    cancelButtonOnly: true
                                ) {
                                    controller.renameFairAttraction($0, attraction: attraction).message
                                }
                                .font(.headline)
                            }
                        }
                    }
                } label: {
                    Text(preferences.text("fair.tab.rides"))
                }
                .groupBoxStyle(FairGroupBoxStyle())

                GroupBox {
                    if let prices = fair.souvenirPrices {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(FairSouvenirKind.allCases, id: \.self) { kind in
                                FairPriceEditor(kind: kind, price: prices[kind], controller: controller)
                            }
                        }
                    } else {
                        Text(preferences.text("fair.tab.unavailable")).foregroundStyle(.secondary)
                    }
                } label: {
                    Text(preferences.text("fair.tab.prices"))
                }
                .groupBoxStyle(FairGroupBoxStyle())
            } else {
                Text(preferences.text("fair.tab.unavailable")).foregroundStyle(.secondary)
            }
            if let statistics = fair?.statistics {
                GroupBox {
                    FairStatisticsPanel(statistics: statistics, attractionNames: fair?.attractionNames,
                                        foodStalls: fair?.foodStalls)
                } label: {
                    Text(preferences.text("fair.tab.stats"))
                }
                .groupBoxStyle(FairGroupBoxStyle())
            } else {
                GroupBox {
                    Text(preferences.text("fair.tab.unavailable")).foregroundStyle(.secondary)
                } label: {
                    Text(preferences.text("fair.tab.stats"))
                }
                .groupBoxStyle(FairGroupBoxStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func walletCard(_ wallet: Int) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(preferences.text("fair.tab.wallet"), systemImage: "building.columns.fill")
                .font(.headline)
                .foregroundStyle(Color(red: 0.96, green: 0.83, blue: 0.52))
            Text(AppLocalization.format("queen.card.coins", language: preferences.language, wallet))
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(LinearGradient(
                    colors: [Color(red: 0.17, green: 0.30, blue: 0.24),
                             Color(red: 0.10, green: 0.19, blue: 0.16)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(red: 0.82, green: 0.68, blue: 0.38).opacity(0.7), lineWidth: 1)
        }
    }
}

private struct FairStatisticsPanel: View {
    let statistics: FairStatisticsView
    let attractionNames: FairAttractionNames?
    let foodStalls: [FairFoodStallView]?
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(preferences.text("fair.stats.editions")).font(.subheadline)
            ForEach(statistics.editions, id: \.startDay) { edition in
                VStack(alignment: .leading, spacing: 6) {
                    Text(AppLocalization.format("fair.stats.edition", language: preferences.language,
                                                edition.startDay))
                        .font(.subheadline)
                    Text(preferences.text("fair.stats.visits")).font(.caption)
                    ForEach(edition.attractions, id: \.attraction) { count in
                        statisticRow(attractionName(count.attraction), value: count.visits)
                    }
                    Text(preferences.text("fair.stats.food")).font(.caption)
                    foodStallRows(in: edition.foodStalls)
                }
                .padding(.leading, 8)
            }

            Text(preferences.text("fair.stats.total")).font(.subheadline)
            Text(preferences.text("fair.stats.visits")).font(.caption)
            ForEach(statistics.attractions, id: \.attraction) { count in
                statisticRow(attractionName(count.attraction), value: count.totalVisits)
            }
            Text(preferences.text("fair.stats.food")).font(.caption)
            if statistics.foodSalesAvailable {
                ForEach(statistics.foodStalls, id: \.stallID) { stall in
                    let complete = statistics.editions.allSatisfy { edition in
                        edition.foodStalls.contains { $0.stallID == stall.stallID }
                    }
                    statisticRow(stallName(stall.stallID), value: complete ? stall.totalSales : nil)
                }
            } else {
                Text(preferences.text("fair.stats.foodMissing"))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func foodStallRows(in editionStalls: [FairFoodStallCountView]) -> some View {
        if statistics.foodSalesAvailable {
            ForEach(statistics.foodStalls, id: \.stallID) { stall in
                let sales = editionStalls.first { $0.stallID == stall.stallID }?.sales
                statisticRow(stallName(stall.stallID), value: sales)
            }
        } else {
            Text(preferences.text("fair.stats.foodMissing"))
                .foregroundStyle(.secondary)
        }
    }

    private func statisticRow(_ label: String, value: Int?) -> some View {
        HStack {
            Text(label)
            Spacer(minLength: 8)
            if let value {
                Text("\(value)").monospacedDigit()
            } else {
                Text(preferences.text("fair.stats.countUnknown"))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func attractionName(_ attraction: FairWalkAttraction) -> String {
        attractionNames?[attraction] ?? preferences.text(attractionDefaultKey(attraction))
    }

    private func stallName(_ id: ID) -> String {
        guard let side = foodStalls?.first(where: { $0.stallID == id })?.side else {
            return AppLocalization.format("fair.stats.stall", language: preferences.language, id)
        }
        switch side {
        case .west: return preferences.text("fair.stall.red")
        case .east: return preferences.text("fair.stall.teal")
        }
    }
}

private struct FairGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            configuration.label.font(.headline)
            configuration.content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.secondary.opacity(0.18)))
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

    private var nameKey: String {
        switch kind {
        case .balloon: "fair.item.balloon"
        case .cuddlyToy: "fair.item.toy"
        case .partyHat: "fair.item.hat"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(preferences.text(nameKey)).frame(minWidth: 120, alignment: .leading)
                if editing {
                    HStack(spacing: 8) {
                        TextField(preferences.text(nameKey), text: $draft)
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
                        Text(AppLocalization.format("queen.card.coins",
                                                    language: preferences.language, price))
                    }
                    .buttonStyle(.plain)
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
