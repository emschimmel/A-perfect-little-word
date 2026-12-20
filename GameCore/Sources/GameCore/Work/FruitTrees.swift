/// Saved independently of gameplay randomness; nil on a tree means legacy data.
struct FruitTree: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case ordinary, apple, pear
    }

    var kind: Kind
    var bearsFruit: Bool

    var foodKind: FoodKind? {
        guard bearsFruit else { return nil }
        switch kind {
        case .ordinary: return nil
        case .apple: return .apple
        case .pear: return .pear
        }
    }

    static func initialRNG(seed: UInt64) -> SplitMix64 {
        SplitMix64.derived(seed: seed, 0x46525549)
    }

    static func draw(using rng: inout SplitMix64) -> FruitTree {
        let selection = rng.nextUnit()
        let kind: Kind
        if selection < Balance.appleTreeChance {
            kind = .apple
        } else if selection < Balance.appleTreeChance + Balance.pearTreeChance {
            kind = .pear
        } else {
            return FruitTree(kind: .ordinary, bearsFruit: false)
        }
        return FruitTree(kind: kind, bearsFruit: rng.nextUnit() < Balance.fruitTreeBearingChance)
    }
}

extension GameEngine {
    func carryFruit(from tree: FruitTree?, by person: Int) -> Bool {
        guard let kind = tree?.foodKind else { return true }
        var carried = world.people[person].carriedFruit ?? FoodInventory()
        guard carried.isValid, carried.add(Balance.fruitFoodPoints, of: kind) else { return false }
        world.people[person].carriedFruit = carried
        return true
    }

    /// Migrate in ID order, not storage order, without touching gameplay RNG.
    func migrateFruitTrees() {
        var rng = world.fruitTreeRNG ?? FruitTree.initialRNG(seed: world.seed)
        let missing = world.gatherables.indices.filter {
            world.gatherables[$0].kind == .tree && world.gatherables[$0].fruitTree == nil
        }.sorted { world.gatherables[$0].id < world.gatherables[$1].id }
        for index in missing {
            world.gatherables[index].fruitTree = FruitTree.draw(using: &rng)
        }
        world.fruitTreeRNG = rng
    }

    func drawFruitTree() -> FruitTree {
        var rng = world.fruitTreeRNG ?? FruitTree.initialRNG(seed: world.seed)
        let tree = FruitTree.draw(using: &rng)
        world.fruitTreeRNG = rng
        return tree
    }
}
