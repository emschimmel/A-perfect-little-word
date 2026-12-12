import SwiftUI
import GameCore

enum WalkCommerceText {
    static func item(_ kind: VisitorItemKind, language: Preferences.Language) -> String {
        let labels: (String, String)
        switch kind {
        case .food: labels = ("Voedsel", "Food")
        case .wood: labels = ("Hout", "Wood")
        case .iron: labels = ("IJzer", "Iron")
        case .stone: labels = ("Steen", "Stone")
        case .bricks: labels = ("Bakstenen", "Bricks")
        case .nails: labels = ("Spijkers", "Nails")
        case .shovel: labels = ("Schep", "Shovel")
        case .pencil: labels = ("Potlood", "Pencil")
        case .pickaxe: labels = ("Houweel", "Pickaxe")
        case .gun: labels = ("Geweer", "Gun")
        case .fence: labels = ("Hek", "Fence")
        case .grindingStone: labels = ("Maalsteen", "Grinding stone")
        case .furniture: labels = ("Meubels", "Furniture")
        case .woodDecoration: labels = ("Houten decoratie", "Wood decoration")
        case .ironDecoration: labels = ("IJzeren decoratie", "Iron decoration")
        case .stoneDecoration: labels = ("Stenen decoratie", "Stone decoration")
        }
        return language == .nl ? labels.0 : labels.1
    }

    static func message(_ failure: WalkCommerceFailure, language: Preferences.Language) -> String {
        func text(_ nl: String, _ en: String) -> String { language == .nl ? nl : en }
        switch failure {
        case .contextChanged:
            return text("De interactie is niet meer geldig.", "This interaction is no longer valid.")
        case .unavailable:
            return text("Bezoekershandel is niet beschikbaar.", "Visitor commerce is unavailable.")
        case .saveFailed:
            return text("De wijziging is toegepast, maar opslaan is mislukt. Probeer de actie niet opnieuw.",
                        "The change was applied, but saving failed. Do not repeat the action.")
        case .engine(let error):
            switch error {
            case .gameOver:
                return text("Het spel is afgelopen.", "The game has ended.")
            case .simulationFailed:
                return text("De simulatie is gestopt door een fout.", "The simulation stopped due to an error.")
            case .inventoryUnavailable:
                return text("Deze opslag heeft nog geen bezoekersrugzak.", "This save does not yet have a visitor backpack.")
            case .inventoryAlreadyInitialized:
                return text("De bezoekersrugzak bestaat al.", "The visitor backpack already exists.")
            case .marketNotFound:
                return text("Deze markt bestaat niet meer.", "This market no longer exists.")
            case .marketClosed:
                return text("De markt is gesloten.", "The market is closed.")
            case .offerUnavailable:
                return text("Het aanbod is veranderd of niet meer beschikbaar.",
                            "The offer has changed or is no longer available.")
            case .invalidOffer:
                return text("Dit aanbod kan niet worden verwerkt.", "This offer could not be processed.")
            case .residentNotFound, .residentDead:
                return text("De inwoner is niet beschikbaar.", "The resident is unavailable.")
            case .householdNotFound:
                return text("Het huishouden van de inwoner ontbreekt.", "The resident’s household is missing.")
            case .residentNotAtHome:
                return text("De inwoner is niet thuis.", "The resident is not at home.")
            case .itemNotFound:
                return text("Dit voorwerp zit niet meer in de rugzak.", "This item is no longer in the backpack.")
            case .arithmeticOverflow:
                return text("De wijziging zou een getallenlimiet overschrijden.", "The change would exceed a numeric limit.")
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
    @State private var actionFailed = false

    private func text(_ nl: String, _ en: String) -> String { preferences.language == .nl ? nl : en }

    var body: some View {
        let displayedDay = controller.snapshot.day
        let offers = controller.visitorMarketOffers(marketID: marketID, expectedGeneration: expectedGeneration,
                                                   currentMarketID: currentMarketID)
        VStack(alignment: .leading, spacing: 12) {
            Text(text("Marktkraam", "Market stall")).font(.title2.bold())
            Text("\(text("Kraam", "Stall")) \(stall + 1)").font(.headline)
            switch offers {
            case .success(let offers):
                if let offer = offers.first(where: { $0.stall == stall }) {
                    offerDetails(offer, displayedDay: displayedDay)
                } else if controller.snapshot.markets.first(where: { $0.buildingID == marketID })?.isOpen == false {
                    Text(WalkCommerceText.message(.engine(.marketClosed), language: preferences.language))
                        .foregroundStyle(.secondary)
                } else {
                    Text(text("Deze kraam heeft op dit moment geen beschikbaar aanbod.",
                              "This stall has no available offer right now."))
                        .foregroundStyle(.secondary)
                }
                if controller.visitorInventory == nil {
                    legacyInventoryControls
                }
            case .failure(let error):
                let message = WalkCommerceText.message(error, language: preferences.language)
                if feedback != message {
                    Text(message)
                        .foregroundStyle(.secondary)
                }
            }
            if let feedback {
                Text(feedback)
                    .foregroundStyle(actionFailed ? Color.red : Color.secondary)
                    .textSelection(.enabled)
            }
            Button(text("Sluit", "Close"), action: dismiss)
                .keyboardShortcut(.cancelAction)
        }
        .padding(20)
        .frame(width: 350, alignment: .leading)
    }

    private func offerDetails(_ offer: VisitorMarketOffer, displayedDay: Int) -> some View {
        let sellerName = controller.snapshot.workers.first { $0.id == offer.sellerID }?.name ?? "#\(offer.sellerID)"
        let item = WalkCommerceText.item(offer.item, language: preferences.language)
        return VStack(alignment: .leading, spacing: 6) {
            Text("\(text("Verkoper", "Seller")): \(sellerName)")
            Text("\(text("Voorwerp", "Item")): \(item)")
            Text("\(text("Op voorraad", "In stock")): \(offer.remaining)")
            Text("\(text("Prijs per stuk", "Price per item")): \(offer.price) \(preferences.text("munten"))")
            Button(text("Koop één", "Buy one")) {
                report(controller.visitorBuy(offer, marketID: marketID, expectedGeneration: expectedGeneration,
                                             currentMarketID: currentMarketID, expectedDay: displayedDay),
                       success: text("Gekocht en opgeslagen: \(item).", "Purchased and saved: \(item)."))
            }
            .buttonStyle(.borderedProminent)
            .disabled(controller.visitorInventory == nil)
        }
    }

    private var legacyInventoryControls: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(text("Deze oudere opslag heeft geen bezoekersrugzak. Maak expliciet een lege rugzak aan voordat je iets koopt.",
                      "This older save has no visitor backpack. Create an empty backpack before buying anything."))
                .font(.caption)
            Button(text("Maak een lege rugzak aan", "Create an empty backpack")) {
                report(controller.initializeVisitorInventory(expectedGeneration: expectedGeneration,
                                                             contextIsValid: { currentMarketID() == marketID }),
                       success: text("De lege rugzak is opgeslagen.", "The empty backpack was saved."))
            }
        }
    }

    private func report(_ result: Result<Void, WalkCommerceFailure>, success: String) {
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
    @State private var isOpen = false

    var body: some View {
        if let inventory = controller.visitorInventory, !inventory.isEmpty {
            let title = preferences.language == .nl ? "Rugzak" : "Backpack"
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
            .onChange(of: controller.gameGeneration) { _, _ in isOpen = false }
        }
    }
}
