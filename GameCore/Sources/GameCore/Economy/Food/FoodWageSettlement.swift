struct FoodWageTransfer {
    let amount: Int
    let donors: [FoodWageProfessionProhibition.DonorAllocation]
}

extension GameEngine {
    /// Stage a whole-item wage before changing any stock or saved randomness.
    /// Nil means there is not enough eligible stock; invalid stock fails the world.
    func transferFoodWage(toHouse home: Int) -> FoodWageTransfer? {
        guard world.houses.indices.contains(home),
              var recipient = houseFoodInventory(at: home) else {
            world.simulationError = "Invalid recipient food inventory for wage."
            return nil
        }
        let houseID = world.houses[home].id
        var compositionRNG = world.foodCompositionRNG ?? SplitMix64(seed: world.seed ^ 0x464F_4F44_5459_5045)
        var gameplayRNG = world.rng
        var changes: [(index: Int, stock: FoodInventory, amount: Int)] = []
        var wage = FoodInventory()

        if world.strictness != .extremelyStrict {
            guard var stock = (world.queenFoodInventory ?? .distributed(world.queenFood))
                .reconciled(to: world.queenFood),
                  stock.maximumWholeTransfer(upTo: world.queenFood) != nil else {
                world.simulationError = "Invalid queen food inventory for wage."
                return nil
            }
            guard stock.total >= Balance.foodWage else { return nil }
            let maxExtra = FoodKind.eggs.pointsPerItem - 1
            for amount in Balance.foodWage...(Balance.foodWage + maxExtra) where amount <= stock.total {
                if let taken = stock.transferWholeItems(amount, using: &compositionRNG) {
                    wage = taken
                    changes.append((index: -1, stock: stock, amount: amount))
                    break
                }
            }
        } else {
            let credits = world.foodWageCredits ?? []
            var candidates: [(index: Int, stock: FoodInventory, available: Int)] = []
            for index in world.houses.indices where index != home {
                let house = world.houses[index]
                let credit = credits.first(where: { $0.houseID == house.id })?.amount ?? 0
                guard credit >= 0, let stock = houseFoodInventory(at: index),
                      let available = stock.maximumWholeTransfer(upTo: max(0, house.food - credit)) else {
                    world.simulationError = "Invalid donor food inventory for wage."
                    return nil
                }
                candidates.append((index, stock, available))
            }
            guard candidates.reduce(0, { $0 + min(Balance.foodWage - $0, $1.available) }) >= Balance.foodWage
            else { return nil }
            let ranks = Set(candidates.map(\.available)).sorted(by: >)
            let ordered = ranks.flatMap { rank -> [(index: Int, stock: FoodInventory, available: Int)] in
                var tied = candidates.filter { $0.available == rank }
                    .sorted { world.houses[$0.index].id < world.houses[$1.index].id }
                tied.shuffle(using: &gameplayRNG)
                return tied
            }
            let maxTotal = Balance.foodWage + FoodKind.eggs.pointsPerItem - 1
            var possible = Array(repeating: Array(repeating: false, count: maxTotal + 1), count: ordered.count + 1)
            possible[ordered.count][0] = true
            if !ordered.isEmpty {
                for position in ordered.indices.reversed() {
                    let donor = ordered[position]
                    for target in 0...maxTotal {
                        for amount in 0...min(target, donor.available)
                            where donor.stock.canTransferWholeItems(amount) && possible[position + 1][target - amount] {
                            possible[position][target] = true
                            break
                        }
                    }
                }
            }
            guard let target = (Balance.foodWage...maxTotal).first(where: { possible[0][$0] }) else { return nil }
            var remaining = target
            for (position, donor) in ordered.enumerated() where remaining > 0 {
                guard let amount = (0...min(remaining, donor.available)).reversed().first(where: {
                    donor.stock.canTransferWholeItems($0) && possible[position + 1][remaining - $0]
                }) else {
                    world.simulationError = "Cannot allocate whole food wage."
                    return nil
                }
                guard amount > 0 else { continue }
                var stock = donor.stock
                guard let taken = stock.transferWholeItems(amount, using: &compositionRNG),
                      wage.add(taken) else {
                    world.simulationError = "Cannot transfer whole food wage."
                    return nil
                }
                changes.append((donor.index, stock, amount))
                remaining -= amount
            }
        }
        guard wage.total >= Balance.foodWage else { return nil }
        let oldCredit = (world.foodWageCredits ?? []).first(where: { $0.houseID == houseID })?.amount ?? 0
        guard oldCredit >= 0,
              !oldCredit.addingReportingOverflow(wage.total).overflow,
              !world.houses[home].food.addingReportingOverflow(wage.total).overflow,
              recipient.add(wage) else {
            world.simulationError = "Food wage overflow for house \(houseID)."
            return nil
        }
        for change in changes {
            if change.index == -1 {
                world.queenFood -= change.amount
                world.queenFoodInventory = change.stock
            } else {
                world.houses[change.index].food -= change.amount
                world.houses[change.index].foodInventory = change.stock
            }
        }
        world.houses[home].food += wage.total
        world.houses[home].foodInventory = recipient
        var credits = world.foodWageCredits ?? []
        if let index = credits.firstIndex(where: { $0.houseID == houseID }) {
            credits[index].amount += wage.total
        } else {
            credits.append(.init(houseID: houseID, amount: wage.total))
        }
        world.foodWageCredits = credits
        world.foodCompositionRNG = compositionRNG
        world.rng = gameplayRNG
        let donors = changes.compactMap { change -> FoodWageProfessionProhibition.DonorAllocation? in
            guard change.index >= 0 else { return nil }
            return .init(houseID: world.houses[change.index].id, amount: change.amount)
        }
        return FoodWageTransfer(amount: wage.total, donors: donors)
    }
}
