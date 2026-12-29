import SwiftUI
import GameCore

struct FairTab: View {
    let fair: FairView?
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(preferences.text("fair.tab.pending")).foregroundStyle(.secondary)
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
            Text(preferences.text("fair.tab.statsPending")).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
