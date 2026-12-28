import SwiftUI
import GameCore

enum WalkCommerceText {
    static func crafted(_ subtype: CraftedProductSubtype, language: Preferences.Language) -> String {
        AppLocalization.string("walk.crafted.\(subtype.rawValue)", language: language)
    }

    static func food(_ kind: FoodKind, language: Preferences.Language) -> String {
        AppLocalization.string("food.kind.\(kind.rawValue)", language: language)
    }

    static func foodIcon(_ kind: FoodKind) -> String {
        switch kind {
        case .milk: "🥛"
        case .eggs: "🥚"
        case .chickenLegs: "🍗"
        case .meat, .lamb: "🥩"
        case .cheese: "🧀"
        case .bread: "🍞"
        case .potato: "🥔"
        case .corn: "🌽"
        case .vegetables: "🥕"
        case .apple: "🍎"
        case .pear: "🍐"
        }
    }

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
        case .wool: key = "walk.item.wool"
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
                return text("trade.simulation.error")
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
            case .invalidQuantity:
                return text("walk.quantity.invalid")
            case .arithmeticOverflow:
                return text("De wijziging zou een getallenlimiet overschrijden.")
            case .scavengerRewardUnavailable:
                return text("hunt.generationUnavailable")
            }
        }
    }

}

struct WalkQuantityPicker: View {
    @Binding var value: String
    let maximum: Int
    let language: Preferences.Language

    private var amount: Int? {
        guard let number = Int(value), number >= 1, number <= maximum else { return nil }
        return number
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(AppLocalization.string("quantity", language: language))
            Button {
                value = String(max(1, (amount ?? 1) - 1))
            } label: { Image(systemName: "minus") }
                .disabled(amount == 1)
                .accessibilityLabel(AppLocalization.string("walk.quantity.decrease", language: language))
            TextField(AppLocalization.string("quantity", language: language), text: $value)
                .frame(width: 65)
                .multilineTextAlignment(.center)
            Button {
                value = String(min(maximum, (amount ?? 0) + 1))
            } label: { Image(systemName: "plus") }
                .disabled(amount == maximum)
                .accessibilityLabel(AppLocalization.string("walk.quantity.increase", language: language))
            Button(AppLocalization.string("walk.quantity.maximum", language: language)) {
                value = String(maximum)
            }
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
    var remoteSnapshot: WorldSnapshot? = nil
    var remotePreview: LANMarketPreview? = nil
    var remotePending = false
    var remoteBuy: ((VisitorMarketOffer, Int, Int, FoodKind?, CraftedProductSubtype?,
                     @escaping () -> Bool) -> Result<Void, WalkCommerceFailure>)? = nil

    @EnvironmentObject private var preferences: Preferences
    @State private var feedback: String?
    @State private var feedbackState: DisplayedState?
    @State private var actionFailed = false
    @State private var quantity = "1"
    @State private var selectedFoodKind: FoodKind?
    @State private var selectedCraftedSubtype: CraftedProductSubtype?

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
    private var displayedSnapshot: WorldSnapshot { remoteSnapshot ?? controller.snapshot }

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
        return DisplayedState(day: remotePreview?.day ?? displayedSnapshot.day, offer: offer,
                              marketOpen: displayedSnapshot.markets.first { $0.buildingID == marketID }?.isOpen,
                              failure: failure, hasInventory: controller.visitorInventory != nil)
    }

    private func currentOffers() -> Result<[VisitorMarketOffer], WalkCommerceFailure> {
        if remoteBuy != nil {
            guard currentMarketID() == marketID, let preview = remotePreview,
                  preview.marketID == marketID else { return .failure(.unavailable) }
            if let offers = preview.offers { return .success(offers) }
            if case .engine(let error) = preview.failure { return .failure(.engine(error)) }
            return .failure(.unavailable)
        }
        return controller.visitorMarketOffers(marketID: marketID, expectedGeneration: expectedGeneration,
                                             currentMarketID: currentMarketID)
    }

    var body: some View {
        let displayedDay = remotePreview?.day ?? displayedSnapshot.day
        let offers = currentOffers()
        let visibleFeedback = feedbackState == displayedState(offers) ? feedback : nil
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text(text("Marktkraam")).font(.title2.bold())
                Spacer()
                PopupCloseButton(action: dismiss)
            }
            Text("\(text("Kraam")) \(stall + 1)").font(.headline)
            switch offers {
            case .success(let offers):
                if let offer = offers.first(where: { $0.stall == stall }) {
                    offerDetails(offer, displayedDay: displayedDay)
                } else if displayedSnapshot.markets.first(where: { $0.buildingID == marketID })?.isOpen == false {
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
            if remotePending {
                Text(text("walk.market.pending")).foregroundStyle(.secondary)
            }
            if let feedback = visibleFeedback {
                Text(feedback)
                    .foregroundStyle(actionFailed ? Color.red : Color.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(20)
        .frame(width: 460, alignment: .leading)
    }

    private func offerDetails(_ offer: VisitorMarketOffer, displayedDay: Int) -> some View {
        let sellerName = displayedSnapshot.workers.first { $0.id == offer.sellerID }?.name ?? "#\(offer.sellerID)"
        let foods = offer.item == .food ? (offer.foodInventory?.amounts ?? []).filter { $0.quantity > 0 } : []
        let crafted = (offer.craftedInventory ?? []).filter { $0.quantity > 0 }
        let foodKind = foods.contains { $0.kind == selectedFoodKind }
            ? selectedFoodKind
            : foods.first?.kind
        let craftedSubtype = crafted.contains { $0.subtype == selectedCraftedSubtype }
            ? selectedCraftedSubtype
            : crafted.first?.subtype
        let selectedFood = foodKind.flatMap { kind in foods.first { $0.kind == kind } }
        let selectedCrafted = craftedSubtype.flatMap { subtype in crafted.first { $0.subtype == subtype } }
        let item: String
        if let foodKind {
            item = "\(WalkCommerceText.foodIcon(foodKind)) \(WalkCommerceText.food(foodKind, language: preferences.language))"
        } else if let craftedSubtype {
            item = WalkCommerceText.crafted(craftedSubtype, language: preferences.language)
        } else {
            item = WalkCommerceText.item(offer.item, language: preferences.language)
        }
        let unitPoints = foodKind?.pointsPerItem ?? 1
        let maxItems = selectedFood.map { $0.quantity / unitPoints }
            ?? selectedCrafted?.quantity
            ?? (foods.isEmpty && crafted.isEmpty ? offer.remaining : 0)
        let count = Int(quantity)
        let validCount = count.map { $0 > 0 && $0 <= maxItems } ?? false
        let total = count.flatMap { value -> Int? in
            guard value > 0, value <= maxItems else { return nil }
            let (foodPoints, overflow) = value.multipliedReportingOverflow(by: unitPoints)
            guard !overflow else { return nil }
            let result = offer.price.multipliedReportingOverflow(by: foodPoints)
            return result.overflow ? nil : result.partialValue
        }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(text("Voorwerp")).frame(maxWidth: .infinity, alignment: .leading)
                    Text(text("market.offer.seller")).frame(width: 66, alignment: .trailing)
                    Text(text("market.offer.stock")).frame(width: 52, alignment: .trailing)
                    Text(text(offer.item == .food ? "food.pricePerPoint" : "Prijs per stuk"))
                        .frame(width: 84, alignment: .trailing)
                }
                .font(.caption.bold())
                .foregroundStyle(.secondary)
                Divider()
                if !foods.isEmpty {
                    ForEach(foods, id: \.kind) { amount in
                        let pieces = amount.quantity / amount.kind.pointsPerItem
                        let stock = amount.kind.pointsPerItem > 1
                            ? "\(pieces) (\(amount.quantity))"
                            : "\(amount.quantity)"
                        offerRow(
                            name: "\(WalkCommerceText.foodIcon(amount.kind)) \(WalkCommerceText.food(amount.kind, language: preferences.language))",
                            seller: sellerName,
                            stock: stock,
                            price: AppLocalization.format("market.offer.coins", language: preferences.language, offer.price),
                            selected: foodKind == amount.kind
                        ) {
                            selectedFoodKind = amount.kind
                            selectedCraftedSubtype = nil
                            quantity = "1"
                        }
                    }
                } else if !crafted.isEmpty {
                    ForEach(crafted, id: \.subtype) { amount in
                        offerRow(
                            name: WalkCommerceText.crafted(amount.subtype, language: preferences.language),
                            seller: sellerName,
                            stock: "\(amount.quantity)",
                            price: AppLocalization.format("market.offer.coins", language: preferences.language, offer.price),
                            selected: craftedSubtype == amount.subtype
                        ) {
                            selectedFoodKind = nil
                            selectedCraftedSubtype = amount.subtype
                            quantity = "1"
                        }
                    }
                } else {
                    offerRow(
                        name: item,
                        seller: sellerName,
                        stock: "\(offer.remaining)",
                        price: AppLocalization.format("market.offer.coins", language: preferences.language, offer.price),
                        selected: true,
                        action: {}
                    )
                }
            }
            WalkQuantityPicker(value: $quantity, maximum: maxItems, language: preferences.language)
            if let total {
                Text("\(text("walk.quantity.total")): \(AppLocalization.format("market.total.coins", language: preferences.language, total))")
                    .monospacedDigit()
            } else {
                Text(text(validCount ? "De wijziging zou een getallenlimiet overschrijden." : "walk.quantity.invalid"))
                    .font(.caption).foregroundStyle(.red)
            }
            Button(text("walk.purchase.buy")) {
                let result: Result<Void, WalkCommerceFailure>
                if let remoteBuy {
                    result = remoteBuy(offer, count ?? 0, displayedDay, foodKind, craftedSubtype,
                                       { currentMarketID() == marketID })
                } else {
                    result = controller.visitorBuy(offer, marketID: marketID, expectedGeneration: expectedGeneration,
                                                   currentMarketID: currentMarketID, expectedDay: displayedDay,
                                                   quantity: count ?? 0, foodKind: foodKind,
                                                   craftedSubtype: craftedSubtype)
                }
                if remoteBuy != nil, case .success = result {
                    feedback = nil
                    feedbackState = nil
                } else {
                    report(result, success: AppLocalization.format(
                        "walk.purchase.quantitySaved", language: preferences.language, count ?? 0, item))
                }
                if case .success = result { quantity = "1" }
            }
            .buttonStyle(.borderedProminent)
            .disabled(controller.visitorInventory == nil || remotePending ||
                      total == nil)
        }
    }

    private func offerRow(name: String, seller: String, stock: String, price: String,
                          selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(name)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(seller)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(width: 66, alignment: .trailing)
                Text(stock)
                    .monospacedDigit()
                    .frame(width: 52, alignment: .trailing)
                Text(price)
                    .monospacedDigit()
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .frame(width: 84, alignment: .trailing)
            }
            .font(.caption)
            .padding(6)
            .background(selected ? Color.accentColor.opacity(0.2) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

struct WalkSidebarControl: ViewModifier {
    func body(content: Content) -> some View {
        content
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
    }
}

/// Place at bottom trailing of the active walk surface. An empty backpack and a
/// legacy save without an inventory show a disabled button with count 0.
struct WalkBackpackButton: View {
    @ObservedObject var controller: EngineController
    @EnvironmentObject private var preferences: Preferences
    let restoreInputFocus: () -> Void
    @State private var isOpen = false

    var body: some View {
        let inventory = controller.visitorInventory ?? []
        let title = AppLocalization.string("visitor.bag.title", language: preferences.language)
        Button {
            isOpen.toggle()
        } label: {
            Label("\(title) (\(inventory.count))", systemImage: "backpack")
                .lineLimit(1)
                .frame(maxWidth: .infinity)
        }
            .disabled(inventory.isEmpty)
            .modifier(WalkSidebarControl())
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
                            if kind == .food {
                                ForEach(FoodKind.allCases, id: \.self) { food in
                                    let items = inventory.filter { $0.kind == .food && ($0.foodKind ?? .bread) == food }
                                    if !items.isEmpty {
                                        HStack {
                                            Text("\(WalkCommerceText.foodIcon(food)) \(WalkCommerceText.food(food, language: preferences.language))")
                                            Spacer()
                                            Text("\(items.count) (\(items.reduce(0) { $0 + ($1.foodPoints ?? 1) }))")
                                                .monospacedDigit()
                                        }
                                        .font(.caption)
                                    }
                                }
                            } else {
                                ForEach(CraftedProductSubtype.allCases.filter { $0.itemKind == kind }, id: \.self) { subtype in
                                    let count = inventory.filter { $0.craftedSubtype == subtype }.count
                                    if count > 0 {
                                        HStack {
                                            Text(WalkCommerceText.crafted(subtype, language: preferences.language))
                                            Spacer()
                                            Text("\(count)").monospacedDigit()
                                        }
                                        .font(.caption)
                                    }
                                }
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
            .onChange(of: inventory.isEmpty) { _, isEmpty in
                if isEmpty { isOpen = false }
            }
    }
}
