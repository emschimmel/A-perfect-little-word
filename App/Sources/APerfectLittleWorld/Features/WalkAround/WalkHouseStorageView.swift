import SwiftUI
import GameCore

final class WalkHouseStorageSession {
    let isFood: Bool
    let isCoop: Bool
    var opensFridge: Bool { isFood && !isCoop }
    private var release: (() -> Void)?

    init(isFood: Bool, isCoop: Bool = false, release: @escaping () -> Void) {
        self.isFood = isFood
        self.isCoop = isCoop
        self.release = release
    }

    func finish() {
        let callback = release
        release = nil
        callback?()
    }
}

struct WalkHouseStorageView: View {
    private struct StockItem: Hashable {
        let kind: VisitorItemKind
        let subtype: CraftedProductSubtype?
    }

    @ObservedObject var controller: EngineController
    let snapshot: WorldSnapshot
    let houseID: ID
    let generation: Int
    let session: WalkHouseStorageSession
    let remoteParticipantID: String?
    let remoteTake: (RemoteVisitorAcquisition) -> Result<Void, WalkCommerceFailure>
    let contextIsValid: () -> Bool
    let onReaction: (MoodView, Int?) -> Void
    let dismiss: () -> Void
    @EnvironmentObject private var preferences: Preferences
    @State private var selected: StockItem?
    @State private var selectedFood: FoodKind?
    @State private var quantity = "1"
    @State private var error: String?
    @State private var saveFailed = false
    @State private var reaction: MoodView?
    @State private var reactionResidentCount: Int?

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: preferences.language)
    }

    private var remotePending: Bool {
        guard let remoteParticipantID else { return false }
        guard let requests = controller.pendingRemoteVisitorAcquisitions() else { return true }
        return requests.contains {
            guard $0.destinationID == remoteParticipantID else { return false }
            switch $0.acquisition {
            case .houseStock(let id, _, _, _, _), .houseDeposit(let id, _):
                return id == houseID
            case .coopStock(let id, _), .coopDeposit(let id, _):
                return id == houseID
            case .purchase, .residentGift, .gathering, .crafting:
                return false
            }
        }
    }

    var body: some View {
        let houseStock = snapshot.houses.first(where: { $0.id == houseID })?.visitorHouseStock
        let coop = snapshot.coops.first(where: { $0.buildingID == houseID })
        let coopFood = coop?.foodStock
        let backpack = controller.visitorInventory ?? []
        let foodInventory = session.isCoop
            ? (coop?.foodInventory ?? FoodInventory(amounts: (coopFood ?? 0) > 0
                ? [FoodAmount(kind: .chickenLegs, quantity: coopFood ?? 0)] : []))
            : (houseStock?.foodInventory ?? FoodInventory())
        let stock: (quantity: (VisitorItemKind) -> Int, unidentifiedGoods: Int)? = {
            if session.isCoop, let coopFood {
                return ({ $0 == .food ? coopFood : 0 }, 0)
            }
            if !session.isCoop, let houseStock {
                return ({ houseStock.quantity(of: $0) }, houseStock.unidentifiedGoods)
            }
            return nil
        }()
        let foodKinds = FoodKind.allCases.filter { kind in
            (!session.isCoop || kind == .chickenLegs) &&
                (foodInventory.quantity(of: kind) > 0 ||
                    backpack.contains(where: { matchesFood($0, kind: kind) }))
        }
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(text(session.opensFridge ? "walk.storage.fridge" : "walk.storage.chest"),
                          systemImage: session.opensFridge ? "refrigerator" : "shippingbox")
                        .font(.title2.bold())
                    Spacer()
                    PopupCloseButton(action: dismiss)
                }
                if let stock {
                    let kinds = VisitorItemKind.allCases.flatMap { kind -> [StockItem] in
                        guard !session.isFood && kind != .food else { return [] }
                        let subtypes = CraftedProductSubtype.allCases.filter { $0.itemKind == kind }
                        if !subtypes.isEmpty, let amounts = houseStock?.craftedAmounts {
                            return subtypes.filter { subtype in
                                amounts.contains { $0.subtype == subtype && $0.quantity > 0 } ||
                                    backpack.contains { $0.craftedSubtype == subtype }
                            }.map { StockItem(kind: kind, subtype: $0) }
                        }
                        return stock.quantity(kind) > 0 || backpack.contains(where: { $0.kind == kind })
                            ? [StockItem(kind: kind, subtype: nil)] : []
                    }
                    HStack {
                        Text(text("walk.storage.item")).frame(maxWidth: .infinity, alignment: .leading)
                        Text(text(session.isCoop ? "walk.storage.chest" : "walk.storage.house"))
                            .frame(width: 80, alignment: .trailing)
                        Text(text("visitor.storage.bagTitle")).frame(width: 80, alignment: .trailing)
                    }.font(.caption.bold()).foregroundStyle(.secondary)
                    if kinds.isEmpty && foodKinds.isEmpty && !session.isFood {
                        Text(text("walk.storage.empty")).foregroundStyle(.secondary)
                    }
                    ScrollView {
                        VStack(spacing: 3) {
                            if session.isFood {
                                if foodKinds.isEmpty {
                                    Text(text("walk.storage.empty")).foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(6)
                                }
                                ForEach(foodKinds, id: \.self) { kind in
                                    let count = backpack.filter { matchesFood($0, kind: kind) }.count
                                    Button {
                                        selectedFood = kind
                                        quantity = "1"
                                        error = nil
                                    } label: {
                                        HStack {
                                            Text("\(WalkCommerceText.foodIcon(kind)) \(WalkCommerceText.food(kind, language: preferences.language))")
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                            Text("\(foodInventory.quantity(of: kind) / foodItemPoints(kind)) (\(foodInventory.quantity(of: kind)))")
                                                .frame(width: 80, alignment: .trailing)
                                            Text("\(count)").frame(width: 80, alignment: .trailing)
                                        }
                                        .padding(6)
                                        .background(selectedFood == kind ? Color.accentColor.opacity(0.2) : Color.clear,
                                                    in: RoundedRectangle(cornerRadius: 5))
                                        .contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                }
                                HStack {
                                    Text(text("food")).fontWeight(.bold).frame(maxWidth: .infinity, alignment: .leading)
                                    Text("\(stock.quantity(.food))").fontWeight(.bold).frame(width: 80, alignment: .trailing)
                                    Text("\(backpack.filter { $0.kind == .food }.reduce(0) { $0 + ($1.foodPoints ?? 1) })")
                                        .fontWeight(.bold).frame(width: 80, alignment: .trailing)
                                }.padding(6)
                            } else {
                                ForEach(kinds, id: \.self) { item in
                                    let count = backpack.filter { matches($0, item: item) }.count
                                    Button {
                                        selected = item
                                        quantity = "1"
                                        error = nil
                                    } label: {
                                        HStack {
                                            Text(itemName(item))
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                            Text("\(quantityAtHouse(item, stock: houseStock))")
                                                .frame(width: 80, alignment: .trailing)
                                            Text("\(count)").frame(width: 80, alignment: .trailing)
                                        }
                                        .padding(6)
                                        .background(selected == item ? Color.accentColor.opacity(0.2) : Color.clear,
                                                    in: RoundedRectangle(cornerRadius: 5))
                                        .contentShape(Rectangle())
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }.frame(maxHeight: 230)
                    if !session.isFood && stock.unidentifiedGoods > 0 {
                        Text("\(text("walk.storage.unidentified")): \(stock.unidentifiedGoods)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if session.isFood,
                       let foodKind = selectedFood.flatMap({ foodKinds.contains($0) ? $0 : nil }) ?? foodKinds.first {
                        let atHome = foodInventory.quantity(of: foodKind) / foodItemPoints(foodKind)
                        let carried = backpack.filter { matchesFood($0, kind: foodKind) }.count
                        let maximum = max(atHome, carried)
                        Text("\(WalkCommerceText.foodIcon(foodKind)) \(WalkCommerceText.food(foodKind, language: preferences.language))")
                            .font(.headline)
                        WalkQuantityPicker(value: $quantity, maximum: maximum, language: preferences.language)
                        let amount = Int(quantity) ?? 0
                        HStack {
                            Button(text("walk.storage.take")) { transferFood(foodKind, amount: amount, take: true) }
                                .disabled(saveFailed || remotePending || amount < 1 || amount > atHome || controller.visitorInventory == nil)
                            Button(text("walk.storage.deposit")) { transferFood(foodKind, amount: amount, take: false) }
                                .disabled(saveFailed || remotePending || amount < 1 || amount > carried)
                        }
                    } else if !session.isFood,
                              let item = selected.flatMap({ kinds.contains($0) ? $0 : nil }) ?? kinds.first {
                        let atHome = quantityAtHouse(item, stock: houseStock)
                        let carried = backpack.filter { matches($0, item: item) }.count
                        let maximum = max(atHome, carried)
                        Text(itemName(item)).font(.headline)
                        WalkQuantityPicker(value: $quantity, maximum: maximum, language: preferences.language)
                        let amount = Int(quantity) ?? 0
                        HStack {
                            Button(text("walk.storage.take")) { transfer(item, amount: amount, take: true) }
                                .disabled(saveFailed || remotePending || amount < 1 || amount > atHome || controller.visitorInventory == nil)
                            Button(text("walk.storage.deposit")) { transfer(item, amount: amount, take: false) }
                                .disabled(saveFailed || remotePending || amount < 1 || amount > carried)
                        }
                    }
                    if remoteParticipantID != nil {
                        if controller.pendingRemoteVisitorAcquisitions() == nil {
                            Text("Bezoekershandel is niet beschikbaar.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else if remotePending {
                            Text(text("walk.stock.pending"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if controller.visitorInventory == nil {
                        Text(WalkCommerceText.message(.engine(.inventoryUnavailable), language: preferences.language))
                            .foregroundStyle(.red)
                    }
                } else {
                    Text(WalkCommerceText.message(.engine(.invalidOffer), language: preferences.language))
                        .foregroundStyle(.red)
                }
                if let error { Text(error).font(.caption).foregroundStyle(.red) }
            }
            .padding(20)
            .frame(width: 460)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .shadow(radius: 12)

            if let reaction {
                reactionBanner(reaction)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            withAnimation { self.reaction = nil }
                        }
                    }
            }
        }
        .onChange(of: controller.persistenceError) { previous, current in
            if previous != nil, current == nil, saveFailed {
                saveFailed = false
                error = nil
            }
        }
        .onChange(of: controller.remoteHouseStorageReaction) { _, notice in
            guard let notice, notice.sourceID == remoteParticipantID,
                  notice.reaction.houseID == houseID, notice.isFood == session.isFood,
                  contextIsValid() else { return }
            reactionResidentCount = notice.reaction.residentCount
            reaction = notice.reaction.mood
            onReaction(notice.reaction.mood, notice.reaction.residentCount)
        }
    }

    private func itemName(_ item: StockItem) -> String {
        item.subtype.map { WalkCommerceText.crafted($0, language: preferences.language) }
            ?? WalkCommerceText.item(item.kind, language: preferences.language)
    }

    private func quantityAtHouse(_ item: StockItem, stock: VisitorHouseStock?) -> Int {
        if let subtype = item.subtype {
            return stock?.craftedAmounts?.first(where: { $0.subtype == subtype })?.quantity ?? 0
        }
        return stock?.quantity(of: item.kind) ?? 0
    }

    private func matches(_ item: VisitorItem, item selection: StockItem) -> Bool {
        item.kind == selection.kind && (selection.subtype == nil || item.craftedSubtype == selection.subtype)
    }

    private func transfer(_ item: StockItem, amount: Int, take: Bool) {
        if remoteParticipantID != nil {
            guard !remotePending else { return }
            if take {
                handleRemoteTransfer(remoteTake(.houseStock(houseID: houseID, kind: item.kind,
                                                            quantity: amount, foodKind: nil,
                                                            subtype: item.subtype)))
            } else {
                guard let backpack = controller.visitorInventory else {
                    handleRemoteTransfer(.failure(.engine(.inventoryUnavailable)))
                    return
                }
                let items = Array(backpack.filter { matches($0, item: item) }.prefix(amount))
                guard items.count == amount else { return }
                handleRemoteTransfer(remoteTake(.houseDeposit(houseID: houseID, items: items)))
            }
            return
        }
        let result = session.isCoop
            ? controller.visitorTransferCoopFood(coopID: houseID, quantity: amount, take: take,
                                                 expectedGeneration: generation, contextIsValid: contextIsValid)
            : controller.visitorTransferHouseStock(houseID: houseID, kind: item.kind, quantity: amount,
                                                   craftedSubtype: item.subtype, take: take,
                                                   expectedGeneration: generation, contextIsValid: contextIsValid)
        handleTransfer(result)
    }

    private func transferFood(_ foodKind: FoodKind, amount: Int, take: Bool) {
        if remoteParticipantID != nil {
            guard !remotePending else { return }
            if take {
                if session.isCoop {
                    handleRemoteTransfer(remoteTake(.coopStock(coopID: houseID, quantity: amount)))
                    return
                }
                let (points, overflow) = amount.multipliedReportingOverflow(by: foodItemPoints(foodKind))
                guard !overflow else {
                    handleRemoteTransfer(.failure(.engine(.arithmeticOverflow)))
                    return
                }
                handleRemoteTransfer(remoteTake(.houseStock(houseID: houseID, kind: .food,
                                                            quantity: points, foodKind: foodKind,
                                                            subtype: nil)))
            } else {
                guard let backpack = controller.visitorInventory else {
                    handleRemoteTransfer(.failure(.engine(.inventoryUnavailable)))
                    return
                }
                let items = Array(backpack.filter { matchesFood($0, kind: foodKind) }.prefix(amount))
                guard items.count == amount else { return }
                let acquisition: RemoteVisitorAcquisition = session.isCoop
                    ? .coopDeposit(coopID: houseID, items: items)
                    : .houseDeposit(houseID: houseID, items: items)
                handleRemoteTransfer(remoteTake(acquisition))
            }
            return
        }
        let result: Result<Void, WalkCommerceFailure>
        if session.isCoop {
            result = controller.visitorTransferCoopFood(coopID: houseID, quantity: amount, take: take,
                                                        expectedGeneration: generation, contextIsValid: contextIsValid)
        } else {
            let (points, overflow) = amount.multipliedReportingOverflow(by: take ? foodItemPoints(foodKind) : 1)
            guard !overflow else { return }
            result = controller.visitorTransferHouseStock(houseID: houseID, kind: .food, quantity: points,
                                                          foodKind: foodKind, take: take,
                                                          expectedGeneration: generation, contextIsValid: contextIsValid)
        }

        handleTransfer(result)
    }

    private func foodItemPoints(_ kind: FoodKind) -> Int {
        switch kind {
        case .eggs, .apple, .pear: return 5
        default: return 1
        }
    }

    private func matchesFood(_ item: VisitorItem, kind: FoodKind) -> Bool {
        guard item.kind == .food else { return false }
        return (item.foodKind ?? .bread) == kind
    }

    private var presentHouseResidents: [WorkerView] {
        let housePosition = snapshot.houses.first(where: { $0.id == houseID })?.position
        return snapshot.workers.filter {
            !$0.isDead && $0.homeID == houseID && ($0.position == nil || $0.position == housePosition)
        }
    }

    @ViewBuilder
    private func reactionBanner(_ mood: MoodView) -> some View {
        let count = reactionResidentCount ?? presentHouseResidents.count
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(0..<min(count, 6), id: \.self) { _ in
                    Image(systemName: "figure.walk")
                        .font(.title3)
                }
                if count > 6 { Text("+\(count - 6)").font(.caption) }
            }
            Image(systemName: mood == .angry ? "face.smiling.inverse" : "face.smiling")
                .font(.title2)
                .foregroundStyle(mood == .angry ? .red : .green)
            Text(mood == .angry
                 ? (preferences.language.rawValue == "nl" ? "Bewoners komen boos aanlopen!" : "Residents come over angry!")
                 : (preferences.language.rawValue == "nl" ? "Bewoners komen blij aanlopen!" : "Residents come over happily!"))
                .font(.headline)
        }
        .padding(12)
        .background(.ultraThickMaterial, in: RoundedRectangle(cornerRadius: 12))
        .shadow(radius: 8)
    }

    private func handleTransfer(_ result: Result<Void, WalkCommerceFailure>) {
        switch result {
        case .success:
            error = nil
            quantity = "1"
            let moodReaction = controller.walkHouseStorageReaction // D-827
            reactionResidentCount = nil
            reaction = moodReaction
            if let moodReaction { onReaction(moodReaction, nil) }
        case .failure(let failure):
            error = WalkCommerceText.message(failure, language: preferences.language)
            if case .saveFailed = failure { saveFailed = true }
        }
    }

    private func handleRemoteTransfer(_ result: Result<Void, WalkCommerceFailure>) {
        switch result {
        case .success:
            error = nil
            quantity = "1"
        case .failure(let failure):
            error = WalkCommerceText.message(failure, language: preferences.language)
            if case .saveFailed = failure { saveFailed = true }
        }
    }
}
