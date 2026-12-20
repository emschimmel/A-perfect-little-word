import Foundation

public enum FoodKind: String, Codable, Hashable, Sendable, CaseIterable {
    case milk, eggs, chickenLegs, meat, cheese, lamb, bread, potato, corn, vegetables
}

public struct FoodAmount: Codable, Hashable, Sendable {
    public var kind: FoodKind
    public var quantity: Int

    public init(kind: FoodKind, quantity: Int) {
        self.kind = kind
        self.quantity = quantity
    }
}

public struct FoodInventory: Codable, Hashable, Sendable {
    public var amounts: [FoodAmount]

    public init(amounts: [FoodAmount] = []) {
        self.amounts = amounts.sorted { Self.order(of: $0.kind) < Self.order(of: $1.kind) }
    }

    private static func order(of kind: FoodKind) -> Int {
        FoodKind.allCases.firstIndex(of: kind) ?? Int.max
    }

    public var total: Int {
        amounts.reduce(0) { total, amount in
            let (sum, overflow) = total.addingReportingOverflow(amount.quantity)
            return overflow ? Int.max : sum
        }
    }

    public var isValid: Bool {
        amounts.allSatisfy { $0.quantity >= 0 } &&
            Set(amounts.map(\.kind)).count == amounts.count &&
            amounts.reduce((0, false)) { result, amount in
                let sum = result.0.addingReportingOverflow(amount.quantity)
                return (sum.partialValue, result.1 || sum.overflow)
            }.1 == false
    }

    public func quantity(of kind: FoodKind) -> Int {
        amounts.first(where: { $0.kind == kind })?.quantity ?? 0
    }

    @discardableResult
    public mutating func add(_ quantity: Int, of kind: FoodKind) -> Bool {
        guard quantity >= 0 else { return false }
        let current = self.quantity(of: kind)
        let (updated, overflow) = current.addingReportingOverflow(quantity)
        guard !overflow else { return false }
        if let index = amounts.firstIndex(where: { $0.kind == kind }) {
            amounts[index].quantity = updated
        } else if quantity > 0 {
            amounts.append(FoodAmount(kind: kind, quantity: quantity))
            amounts.sort { Self.order(of: $0.kind) < Self.order(of: $1.kind) }
        }
        return isValid
    }

    @discardableResult
    public mutating func add(_ other: FoodInventory) -> Bool {
        guard other.isValid else { return false }
        var updated = self
        for amount in other.amounts where amount.quantity > 0 {
            guard updated.add(amount.quantity, of: amount.kind) else { return false }
        }
        self = updated
        return true
    }

    @discardableResult
    public mutating func remove(_ quantity: Int, of kind: FoodKind) -> Bool {
        guard quantity >= 0, self.quantity(of: kind) >= quantity,
              let index = amounts.firstIndex(where: { $0.kind == kind }) else {
            return quantity == 0
        }
        amounts[index].quantity -= quantity
        amounts.removeAll { $0.quantity == 0 }
        return true
    }

    public mutating func removeRandom(_ quantity: Int, using rng: inout SplitMix64) -> FoodInventory? {
        guard isValid, quantity >= 0, total >= quantity else { return nil }
        var removed = FoodInventory()
        for _ in 0..<quantity {
            let total = self.total
            guard total > 0 else { return nil }
            var selection = Int(rng.next() % UInt64(total))
            guard let kind = FoodKind.allCases.first(where: { kind in
                let amount = self.quantity(of: kind)
                guard amount > 0 else { return false }
                if selection < amount { return true }
                selection -= amount
                return false
            }) else { return nil }
            guard remove(1, of: kind), removed.add(1, of: kind) else { return nil }
        }
        return removed
    }

    public func reconciled(to total: Int, addingMissingAs kind: FoodKind = .bread) -> FoodInventory? {
        guard total >= 0, isValid else { return nil }
        var result = self
        if result.total < total {
            guard result.add(total - result.total, of: kind) else { return nil }
        } else if result.total > total {
            var excess = result.total - total
            for foodKind in FoodKind.allCases.reversed() where excess > 0 {
                let removed = min(excess, result.quantity(of: foodKind))
                guard result.remove(removed, of: foodKind) else { return nil }
                excess -= removed
            }
            guard excess == 0 else { return nil }
        }
        return result
    }

    public static func distributed(_ quantity: Int, offset: Int = 0) -> FoodInventory {
        guard quantity > 0 else { return FoodInventory() }
        let kinds = FoodKind.allCases
        let base = quantity / kinds.count
        let remainder = quantity % kinds.count
        let start = ((offset % kinds.count) + kinds.count) % kinds.count
        return FoodInventory(amounts: kinds.enumerated().compactMap { index, kind in
            let distance = (index - start + kinds.count) % kinds.count
            let amount = base + (distance < remainder ? 1 : 0)
            return amount > 0 ? FoodAmount(kind: kind, quantity: amount) : nil
        })
    }
}

extension FarmType {
    var foodKind: FoodKind {
        switch self {
        case .cows: .milk
        case .chickens: .chickenLegs
        case .pigs: .meat
        case .goats: .cheese
        case .sheep: .lamb
        case .grain: .bread
        case .potatoes: .potato
        case .corn: .corn
        }
    }
}
