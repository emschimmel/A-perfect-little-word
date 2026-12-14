import SwiftUI
import GameCore

enum WalkCommerceText {
    static func item(_ kind: VisitorItemKind, language: Preferences.Language) -> String {
        let key: String
        switch kind {
        case .food: key = "walk.item.food"
        case .wood: key = "walk.item.wood"
        case .iron: key = "walk.item.iron"
        case .stone: key = "walk.item.stone"
        case .bricks: key = "walk.item.bricks"
        case .nails: key = "walk.item.nails"
        case .shovel: key = "walk.item.shovel"
        case .pencil: key = "walk.item.pencil"
        case .pickaxe: key = "walk.item.pickaxe"
        case .gun: key = "walk.item.gun"
        case .fence: key = "walk.item.fence"
        case .grindingStone: key = "walk.item.grindingStone"
        case .furniture: key = "walk.item.furniture"
        case .woodDecoration: key = "walk.item.woodDecoration"
        case .ironDecoration: key = "walk.item.ironDecoration"
        case .stoneDecoration: key = "walk.item.stoneDecoration"
        }
        return AppLocalization.string(key, language: language)
    }

    static func message(_ failure: WalkCommerceFailure, language: Preferences.Language) -> String {
        func text(_ key: String) -> String { AppLocalization.string(key, language: language) }
        switch failure {
        case .contextChanged:
            return text("De interactie is niet meer geldig.")
        case .unavailable:
            return text("Bezoekershandel is niet beschikbaar.")
        case .saveFailed:
            return text("De wijziging is toegepast, maar opslaan is mislukt. Probeer de actie niet opnieuw.")
        case .engine(let error):
            switch error {
            case .gameOver:
                return text("Het spel is afgelopen.")
            case .simulationFailed:
                return text("ui.8f194eba4f8d")
            case .inventoryUnavailable:
                return text("Deze opslag heeft nog geen bezoekersrugzak.")
            case .inventoryAlreadyInitialized:
                return text("De bezoekersrugzak bestaat al.")
            case .marketNotFound:
                return text("Deze markt bestaat niet meer.")
            case .marketClosed:
                return text("De markt is gesloten.")
            case .visitorPurchaseWindowClosed:
                return text("walk.market.visitorWindowClosed")
            case .offerUnavailable:
                return text("Het aanbod is veranderd of niet meer beschikbaar.")
            case .invalidOffer:
                return text("Dit aanbod kan niet worden verwerkt.")
            case .residentNotFound, .residentDead:
                return text("De inwoner is niet beschikbaar.")
            case .householdNotFound:
                return text("Het huishouden van de inwoner ontbreekt.")
            case .residentNotAtHome:
                return text("De inwoner is niet thuis.")
            case .itemNotFound:
                return text("Dit voorwerp zit niet meer in de rugzak.")
            case .arithmeticOverflow:
                return text("De wijziging zou een getallenlimiet overschrijden.")
            }
        }
    }

    static func orderResult(_ result: Result<Void, WalkCommerceFailure>,
                            language: Preferences.Language) -> WalkAroundConversationBackend.OrderResult {
        switch result {
        case .success:
            return .applied
        case .failure(.saveFailed):
            return .notSaved(reason: message(.saveFailed, language: language))
        case .failure(let failure):
            return .rejected(reason: message(failure, language: language))
        }
    }
}

/// Presented only after the scene accepts a reachable stall hit. The host
/// supplies the live market context (nil on exit, dismissal or invalidation).
struct WalkMarketView: View {
    @ObservedObject var controller: EngineController
    let marketID: ID
    let stall: Int
    let expectedGeneration: Int
    let currentMarketID: () -> ID?
    let dismiss: () -> Void

    @EnvironmentObject private var preferences: Preferences
    @State private var feedback: String?
    @State private var feedbackState: DisplayedState?
    @State private var actionFailed = false

    /// What the stall showed when the feedback was reported. Feedback is only
    /// shown while the stall still shows the same thing, so a sell-out, closed
    /// market, departed seller or new day never keeps an old success or error.
    private struct DisplayedState: Equatable {
        let day: Int
        let offer: VisitorMarketOffer?
        let marketOpen: Bool?
        let failure: String?
        let hasInventory: Bool
    }

    private func text(_ key: String) -> String { preferences.text(key) }

    private func displayedState(
        _ offers: Result<[VisitorMarketOffer], WalkCommerceFailure>
    ) -> DisplayedState {
        let offer: VisitorMarketOffer?
        let failure: String?
        switch offers {
        case .success(let list):
            offer = list.first { $0.stall == stall }
            failure = nil
        case .failure(let error):
            offer = nil
            failure = WalkCommerceText.message(error, language: preferences.language)
        }
        return DisplayedState(day: controller.snapshot.day, offer: offer,
                              marketOpen: controller.snapshot.markets.first { $0.buildingID == marketID }?.isOpen,
                              failure: failure, hasInventory: controller.visitorInventory != nil)
    }

    private func currentOffers() -> Result<[VisitorMarketOffer], WalkCommerceFailure> {
        controller.visitorMarketOffers(marketID: marketID, expectedGeneration: expectedGeneration,
                                       currentMarketID: currentMarketID)
    }

    var body: some View {
        let displayedDay = controller.snapshot.day
        let offers = currentOffers()
        let visibleFeedback = feedbackState == displayedState(offers) ? feedback : nil
        VStack(alignment: .leading, spacing: 12) {
            Text(text("Marktkraam")).font(.title2.bold())
            Text("\(text("Kraam")) \(stall + 1)").font(.headline)
            switch offers {
            case .success(let offers):
                if let offer = offers.first(where: { $0.stall == stall }) {
                    offerDetails(offer, displayedDay: displayedDay)
                } else if controller.snapshot.markets.first(where: { $0.buildingID == marketID })?.isOpen == false {
                    Text(WalkCommerceText.message(.engine(.marketClosed), language: preferences.language))
                        .foregroundStyle(.secondary)
                } else {
                    Text(text("Deze kraam heeft op dit moment geen beschikbaar aanbod."))
                        .foregroundStyle(.secondary)
                }
            case .failure(let error):
                let message = WalkCommerceText.message(error, language: preferences.language)
                if visibleFeedback != message {
                    Text(message)
                        .foregroundStyle(.secondary)
                }
            }
            if controller.visitorInventory == nil {
                legacyInventoryControls
            }
            if let feedback = visibleFeedback {
                Text(feedback)
                    .foregroundStyle(actionFailed ? Color.red : Color.secondary)
                    .textSelection(.enabled)
            }
            Button(text("Sluit"), action: dismiss)
                .keyboardShortcut(.cancelAction)
        }
        .padding(20)
        .frame(width: 350, alignment: .leading)
    }

    private func offerDetails(_ offer: VisitorMarketOffer, displayedDay: Int) -> some View {
        let sellerName = controller.snapshot.workers.first { $0.id == offer.sellerID }?.name ?? "#\(offer.sellerID)"
        let item = WalkCommerceText.item(offer.item, language: preferences.language)
        return VStack(alignment: .leading, spacing: 6) {
            Text("\(text("Verkoper")): \(sellerName)")
            Text("\(text("Voorwerp")): \(item)")
            Text("\(text("Op voorraad")): \(offer.remaining)")
            Text("\(text("Prijs per stuk")): \(offer.price) \(preferences.text("munten"))")
            Button(text("Koop één")) {
                report(controller.visitorBuy(offer, marketID: marketID, expectedGeneration: expectedGeneration,
                                             currentMarketID: currentMarketID, expectedDay: displayedDay),
                       success: AppLocalization.format(
                        "walk.purchaseSaved", language: preferences.language, item))
            }
            .buttonStyle(.borderedProminent)
            .disabled(controller.visitorInventory == nil)
        }
    }

    private var legacyInventoryControls: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text("Deze oudere opslag heeft geen bezoekersrugzak. Maak expliciet een lege rugzak aan voordat je iets koopt."))
                .font(.caption)
            Button(text("Maak een lege rugzak aan")) {
                report(controller.initializeVisitorInventory(expectedGeneration: expectedGeneration,
                                                             contextIsValid: { currentMarketID() == marketID }),
                       success: text("De lege rugzak is opgeslagen."))
            }
        }
    }

    private func report(_ result: Result<Void, WalkCommerceFailure>, success: String) {
        // Capture the state after the engine call (including its tick), so the
        // message stays with exactly the stall state it describes.
        feedbackState = displayedState(currentOffers())
        switch result {
        case .success:
            actionFailed = false
            feedback = success
        case .failure(let failure):
            actionFailed = true
            feedback = WalkCommerceText.message(failure, language: preferences.language)
        }
    }
}

/// Place at bottom trailing of the active walk surface. This button is absent
/// for both an empty backpack and a legacy save without an inventory.
struct WalkBackpackButton: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    let restoreInputFocus: () -> Void
    @State private var isOpen = false

    var body: some View {
        if let inventory = controller.visitorInventory, !inventory.isEmpty {
            let title = AppLocalization.string("Rugzak", language: preferences.language)
            Button {
                isOpen.toggle()
            } label: {
                Label("\(title) (\(inventory.count))", systemImage: "backpack")
            }
            .padding(8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .popover(isPresented: $isOpen, arrowEdge: .bottom) {
                let counts = Dictionary(grouping: inventory, by: \.kind).mapValues(\.count)
                VStack(alignment: .leading, spacing: 8) {
                    Text(title).font(.headline)
                    ForEach(VisitorItemKind.allCases, id: \.self) { kind in
                        if let count = counts[kind] {
                            HStack {
                                Text(WalkCommerceText.item(kind, language: preferences.language))
                                Spacer()
                                Text("\(count)").monospacedDigit()
                            }
                        }
                    }
                }
                .padding(14)
                .frame(width: 220)
            }
            .onDisappear { isOpen = false }
            .onChange(of: isOpen) { wasOpen, isOpen in
                if wasOpen && !isOpen { restoreInputFocus() }
            }
            .onChange(of: controller.gameGeneration) { _, _ in isOpen = false }
        }
    }
}
