import Foundation

public enum FoodKind: String, Codable, Hashable, Sendable, CaseIterable {
    case milk, eggs, chickenLegs, meat, cheese, lamb, bread, potato, corn, vegetables, apple, pear

    public var pointsPerItem: Int {
        [.eggs, .apple, .pear].contains(self) ? 5 : 1
    }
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

    /// Remove whole items for a meal. The returned total includes any unused
    /// points from the last item, which must also be deducted from the stock.
    mutating func consumeWholeItems(_ quantity: Int, using rng: inout SplitMix64) -> FoodInventory? {
        removeWholeItems(quantity, consuming: true, using: &rng)
    }

    /// Remove exactly the requested number of points without splitting items.
    mutating func transferWholeItems(_ quantity: Int, using rng: inout SplitMix64) -> FoodInventory? {
        removeWholeItems(quantity, consuming: false, using: &rng)
    }

    /// Select one affordable item, weighting each subtype by its food points.
    mutating func takeRandomWholeItem(maximumPoints: Int, using rng: inout SplitMix64) -> FoodInventory? {
        guard isValid, maximumPoints > 0,
              amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }) else { return nil }
        let candidates = amounts.filter { $0.quantity > 0 && $0.kind.pointsPerItem <= maximumPoints }
        let available = candidates.reduce(0) { $0 + $1.quantity }
        guard available > 0 else { return nil }
        var nextRNG = rng
        var selection = Int(nextRNG.next() % UInt64(available))
        guard let chosen = candidates.first(where: { amount in
            if selection < amount.quantity { return true }
            selection -= amount.quantity
            return false
        }) else { return nil }
        let size = chosen.kind.pointsPerItem
        var updated = self
        guard updated.remove(size, of: chosen.kind) else { return nil }
        self = updated
        rng = nextRNG
        return FoodInventory(amounts: [.init(kind: chosen.kind, quantity: size)])
    }

    func normalizingLegacyEggs() -> FoodInventory? {
        guard isValid else { return nil }
        var result = self
        let remainder = result.quantity(of: .eggs) % FoodKind.eggs.pointsPerItem
        guard remainder == 0 ||
                (result.remove(remainder, of: .eggs) && result.add(remainder, of: .bread)) else {
            return nil
        }
        return result
    }

    func normalizingLegacyWholeItems() -> FoodInventory? {
        guard var result = normalizingLegacyEggs() else { return nil }
        for kind in [FoodKind.apple, .pear] {
            let remainder = result.quantity(of: kind) % kind.pointsPerItem
            guard remainder == 0 ||
                    (result.remove(remainder, of: kind) && result.add(remainder, of: .bread)) else {
                return nil
            }
        }
        return result
    }

    private mutating func removeWholeItems(
        _ quantity: Int, consuming: Bool, using rng: inout SplitMix64
    ) -> FoodInventory? {
        guard isValid, quantity >= 0, total >= quantity,
              amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }) else { return nil }
        var stock = self
        var nextRNG = rng
        var removed = FoodInventory()
        var remaining = quantity
        while remaining > 0 {
            let candidates = FoodKind.allCases.filter { kind in
                let size = kind.pointsPerItem
                guard stock.quantity(of: kind) >= size else { return false }
                if consuming { return true }
                guard size <= remaining else { return false }
                var after = stock
                guard after.remove(size, of: kind) else { return false }
                return after.canTransferWholeItems(remaining - size)
            }
            let available = candidates.reduce(0) { $0 + stock.quantity(of: $1) }
            guard available > 0 else { return nil }
            var selection = Int(nextRNG.next() % UInt64(available))
            guard let kind = candidates.first(where: { kind in
                let amount = stock.quantity(of: kind)
                if selection < amount { return true }
                selection -= amount
                return false
            }) else { return nil }
            let size = kind.pointsPerItem
            guard stock.remove(size, of: kind), removed.add(size, of: kind) else { return nil }
            remaining = max(0, remaining - size)
        }
        self = stock
        rng = nextRNG
        return removed
    }

    func canTransferWholeItems(_ quantity: Int) -> Bool {
        guard quantity >= 0, total >= quantity else { return false }
        let singlePoints = amounts.filter { $0.kind.pointsPerItem == 1 }
            .reduce(0) { $0 + $1.quantity }
        let requiredWholePoints = max(0, quantity - singlePoints)
        return requiredWholePoints <= (quantity / 5) * 5
    }

    func maximumWholeTransfer(upTo limit: Int) -> Int? {
        guard isValid, limit >= 0,
              amounts.allSatisfy({ $0.quantity % $0.kind.pointsPerItem == 0 }) else { return nil }
        let target = min(limit, total)
        let singles = amounts.filter { $0.kind.pointsPerItem == 1 }.reduce(0) { $0 + $1.quantity }
        let remainder = target % 5
        return remainder <= singles ? target : target - (remainder - singles)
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
        // Keep the legacy distribution stable when new food kinds are added.
        let kinds: [FoodKind] = [
            .milk, .eggs, .chickenLegs, .meat, .cheese, .lamb,
            .bread, .potato, .corn, .vegetables
        ]
        let base = quantity / kinds.count
        let remainder = quantity % kinds.count
        let start = ((offset % kinds.count) + kinds.count) % kinds.count
        var amounts = kinds.enumerated().compactMap { index, kind -> FoodAmount? in
            let distance = (index - start + kinds.count) % kinds.count
            let amount = base + (distance < remainder ? 1 : 0)
            return amount > 0 ? FoodAmount(kind: kind, quantity: amount) : nil
        }
        for kind in kinds where kind.pointsPerItem > 1 {
            guard let item = amounts.firstIndex(where: { $0.kind == kind }) else { continue }
            let remainder = amounts[item].quantity % kind.pointsPerItem
            amounts[item].quantity -= remainder
            if remainder > 0 {
                if let bread = amounts.firstIndex(where: { $0.kind == .bread }) {
                    amounts[bread].quantity += remainder
                } else {
                    amounts.append(FoodAmount(kind: .bread, quantity: remainder))
                }
            }
        }
        amounts.removeAll { $0.quantity == 0 }
        return FoodInventory(amounts: amounts)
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
