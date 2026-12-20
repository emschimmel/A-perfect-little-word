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
    @ObservedObject var controller: EngineController
    let houseID: ID
    let generation: Int
    let session: WalkHouseStorageSession
    let contextIsValid: () -> Bool
    let dismiss: () -> Void
    @EnvironmentObject private var preferences: Preferences
    @State private var selected: VisitorItemKind?
    @State private var quantity = "1"
    @State private var error: String?
    @State private var saveFailed = false

    private func text(_ key: String) -> String {
        AppLocalization.string(key, language: preferences.language)
    }

    var body: some View {
        let houseStock = controller.snapshot.houses.first(where: { $0.id == houseID })?.visitorHouseStock
        let coopFood = controller.snapshot.coops.first(where: { $0.buildingID == houseID })?.foodStock
        let stock: (quantity: (VisitorItemKind) -> Int, unidentifiedGoods: Int)? = {
            if session.isCoop, let coopFood {
                return ({ $0 == .food ? coopFood : 0 }, 0)
            }
            if !session.isCoop, let houseStock {
                return ({ houseStock.quantity(of: $0) }, houseStock.unidentifiedGoods)
            }
            return nil
        }()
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
                    let backpack = controller.visitorInventory ?? []
                    let kinds = VisitorItemKind.allCases.filter { kind in
                        (kind == .food) == session.isFood &&
                            (stock.quantity(kind) > 0 || backpack.contains(where: { $0.kind == kind }))
                    }
                    if session.isFood {
                        HStack(spacing: 5) {
                            let food = stock.quantity(.food)
                            if food == 0 {
                                Text(text("walk.storage.empty")).foregroundStyle(.secondary)
                            } else {
                                ForEach(0..<min(food, 6), id: \.self) { _ in
                                    Image(systemName: "fork.knife.circle.fill").foregroundStyle(.green)
                                }
                            }
                            Spacer()
                            Text("\(food)").monospacedDigit()
                        }
                    }
                    HStack {
                        Text(text("walk.storage.item")).frame(maxWidth: .infinity, alignment: .leading)
                        Text(text(session.isCoop ? "walk.storage.chest" : "walk.storage.house"))
                            .frame(width: 80, alignment: .trailing)
                        Text(text("Rugzak")).frame(width: 80, alignment: .trailing)
                    }.font(.caption.bold()).foregroundStyle(.secondary)
                    if kinds.isEmpty && !session.isFood {
                        Text(text("walk.storage.empty")).foregroundStyle(.secondary)
                    }
                    ScrollView {
                        VStack(spacing: 3) {
                            ForEach(kinds, id: \.self) { kind in
                                let count = backpack.filter { $0.kind == kind }.count
                                Button {
                                    selected = kind
                                    quantity = "1"
                                    error = nil
                                } label: {
                                    HStack {
                                        Text(WalkCommerceText.item(kind, language: preferences.language))
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                        Text("\(stock.quantity(kind))")
                                            .frame(width: 80, alignment: .trailing)
                                        Text("\(count)").frame(width: 80, alignment: .trailing)
                                    }
                                    .padding(6)
                                    .background(selected == kind ? Color.accentColor.opacity(0.2) : Color.clear,
                                                in: RoundedRectangle(cornerRadius: 5))
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }
                    }.frame(maxHeight: 230)
                    if !session.isFood && stock.unidentifiedGoods > 0 {
                        Text("\(text("walk.storage.unidentified")): \(stock.unidentifiedGoods)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let kind = selected.flatMap({ kinds.contains($0) ? $0 : nil }) ?? kinds.first {
                        let atHome = stock.quantity(kind)
                        let carried = backpack.filter { $0.kind == kind }.count
                        let maximum = max(atHome, carried)
                        Text(WalkCommerceText.item(kind, language: preferences.language)).font(.headline)
                        WalkQuantityPicker(value: $quantity, maximum: maximum, language: preferences.language)
                        let amount = Int(quantity) ?? 0
                        HStack {
                            Button(text("walk.storage.take")) { transfer(kind, amount: amount, take: true) }
                                .disabled(saveFailed || amount < 1 || amount > atHome || controller.visitorInventory == nil)
                            Button(text("walk.storage.deposit")) { transfer(kind, amount: amount, take: false) }
                                .disabled(saveFailed || amount < 1 || amount > carried)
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
        }
    }

    private func transfer(_ kind: VisitorItemKind, amount: Int, take: Bool) {
        let result = session.isCoop
            ? controller.visitorTransferCoopFood(coopID: houseID, quantity: amount, take: take,
                                                 expectedGeneration: generation, contextIsValid: contextIsValid)
            : controller.visitorTransferHouseStock(houseID: houseID, kind: kind, quantity: amount, take: take,
                                                   expectedGeneration: generation, contextIsValid: contextIsValid)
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
