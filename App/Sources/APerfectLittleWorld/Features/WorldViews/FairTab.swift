import SwiftUI
import GameCore

struct FairTab: View {
    let fair: FairView?
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let fair {
                HStack {
                    Text(preferences.text("fair.tab.wallet")).font(.headline)
                    Text(AppLocalization.format("queen.card.coins", language: preferences.language, fair.wallet))
                }
                Text(preferences.text("fair.tab.prices")).font(.headline)
                if let prices = fair.souvenirPrices {
                    ForEach(FairSouvenirKind.allCases, id: \.self) { kind in
                        FairPriceEditor(kind: kind, price: prices[kind], controller: controller)
                    }
                } else {
                    Text(preferences.text("fair.tab.unavailable")).foregroundStyle(.secondary)
                }
            } else {
                Text(preferences.text("fair.tab.unavailable")).foregroundStyle(.secondary)
            }
            Text(preferences.text("fair.tab.stats")).font(.headline)
            if let statistics = fair?.statistics {
                FairStatisticsPanel(statistics: statistics)
            } else {
                Text(preferences.text("fair.tab.unavailable")).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct FairStatisticsPanel: View {
    let statistics: FairStatisticsView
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
                        statisticRow(preferences.text(attractionKey(count.attraction)), value: count.visits)
                    }
                    Text(preferences.text("fair.stats.food")).font(.caption)
                    foodStallRows(in: edition.foodStalls)
                }
                .padding(.leading, 8)
            }

            Text(preferences.text("fair.stats.total")).font(.subheadline)
            Text(preferences.text("fair.stats.visits")).font(.caption)
            ForEach(statistics.attractions, id: \.attraction) { count in
                statisticRow(preferences.text(attractionKey(count.attraction)), value: count.totalVisits)
            }
            Text(preferences.text("fair.stats.food")).font(.caption)
            if statistics.foodSalesAvailable {
                ForEach(statistics.foodStalls, id: \.stallID) { stall in
                    statisticRow(stallName(stall.stallID), value: stall.totalSales)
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

    private func attractionKey(_ attraction: FairWalkAttraction) -> String {
        switch attraction {
        case .rollerCoaster: "fair.ride.coaster"
        case .carousel: "fair.ride.carousel"
        }
    }

    private func stallName(_ id: ID) -> String {
        AppLocalization.format("fair.stats.stall", language: preferences.language, id)
    }
}

private struct FairPriceEditor: View {
    let kind: FairSouvenirKind
    let price: Int
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    @State private var draft = ""
    @State private var errorKey: String?

    private var nameKey: String {
        switch kind {
        case .balloon: "fair.item.balloon"
        case .cuddlyToy: "fair.item.toy"
        case .partyHat: "fair.item.hat"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(preferences.text(nameKey)).frame(width: 150, alignment: .leading)
                TextField(preferences.text(nameKey), text: $draft)
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                    .onSubmit(save)
                Button(preferences.text("fair.price.save"), action: save)
            }
            .disabled(!controller.canEditFairPrices)
            if let errorKey {
                Text(preferences.text(errorKey)).foregroundStyle(.red)
            }
        }
        .onAppear { draft = String(price) }
        .onChange(of: price) { _, value in draft = String(value) }
    }

    private func save() {
        guard let value = Int(draft.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            errorKey = "fair.price.invalid"
            return
        }
        switch controller.setFairSouvenirPrice(value, for: kind) {
        case .success: errorKey = nil
        case .invalidPrice: errorKey = "fair.price.invalid"
        case .unavailable: errorKey = "fair.price.unavailable"
        case .saveFailed: errorKey = "fair.price.saveFailed"
        }
    }
}
