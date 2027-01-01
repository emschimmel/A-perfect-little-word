/// The scoring and tie-breaking part of the ordinary autonomous work policy.
/// It does not construct jobs, inspect or mutate the world, or reserve inputs.
/// A same-day planner may use this on its own staged candidates and RNG only
/// after applying D-592 eligibility and D-593 full-task feasibility.
enum AutonomousWorkSelection {
    struct Candidate {
        let kind: World.WorkKind
        let building: World.Building?
        var score: Int
        let ordinaryScore: Int
        let level: Int
        let blocked: Bool
        var expectedFood: Int = 0
        var unhappyWork: Bool = false
        var survival: Bool = false
        var villageNeed: Bool = false
    }

    struct Priorities {
        let materials: (wood: Int, iron: Int, stone: Int)?
        let protectFoodProducer: Bool
        let hungry: Bool
        let needsUpgradeWood: Bool
        let canCraftBricks: Bool
        var prioritizeFoodSale: Bool = false
        var preferVillage: Bool = false
    }

    /// Keep a blocked preference only when no place in that field is free.
    static func preferredPool(_ candidates: [Candidate], available: [Candidate]) -> [Candidate] {
        candidates.filter { candidate in
            guard candidate.blocked,
                  let group = WorkplaceGroup.allCases.first(where: { $0.workKinds.contains(candidate.kind) }) else {
                return true
            }
            return !available.contains { group.workKinds.contains($0.kind) }
        }
    }

    /// Returns nil for an empty pool. On a nonempty pool it consumes exactly
    /// the same seeded tie-break draw as the ordinary morning assignment.
    static func choose(
        _ pool: [Candidate],
        priorities: Priorities,
        rng: inout SplitMix64
    ) -> Candidate? {
        guard let bestScore = pool.map(\.score).max() else { return nil }
        var scoreMatches = pool.filter { $0.score == bestScore }
        let neededMaterialCandidates = pool.filter { candidate in
            (candidate.kind == .wood && (priorities.materials?.wood ?? 0) > 0) ||
            (candidate.kind == .iron && (priorities.materials?.iron ?? 0) > 0) ||
            (candidate.kind == .stone && (priorities.materials?.stone ?? 0) > 0)
        }
        let immediateFood = pool.filter { [.hunting, .plant, .farm].contains($0.kind) }
        if priorities.prioritizeFoodSale, pool.contains(where: { $0.kind == .market && !$0.blocked }) {
            scoreMatches = pool.filter { $0.kind == .market && !$0.blocked }
        } else if priorities.hungry, !immediateFood.isEmpty {
            scoreMatches = immediateFood
        } else if !neededMaterialCandidates.isEmpty {
            scoreMatches = neededMaterialCandidates
        } else if priorities.protectFoodProducer,
                  scoreMatches.contains(where: { [.hunting, .plant, .farm].contains($0.kind) }) {
            scoreMatches = scoreMatches.filter { [.hunting, .plant, .farm].contains($0.kind) }
        } else if !priorities.hungry, priorities.needsUpgradeWood,
                  scoreMatches.contains(where: { $0.kind == .wood }) {
            scoreMatches = scoreMatches.filter { $0.kind == .wood }
        } else if !priorities.hungry, priorities.canCraftBricks,
                  scoreMatches.contains(where: { $0.kind == .craftStone }) {
            scoreMatches = scoreMatches.filter { $0.kind == .craftStone }
        } else if priorities.preferVillage, scoreMatches.contains(where: \.villageNeed) {
            scoreMatches = scoreMatches.filter(\.villageNeed)
        }
        if scoreMatches.allSatisfy({ [.hunting, .plant, .farm].contains($0.kind) }),
           let bestFood = scoreMatches.map(\.expectedFood).max() {
            scoreMatches = scoreMatches.filter { $0.expectedFood == bestFood }
        }
        if scoreMatches.contains(where: \.unhappyWork),
           scoreMatches.contains(where: { !$0.unhappyWork }) {
            let candidates = scoreMatches.sorted {
                if $0.kind != $1.kind { return $0.kind.rawValue < $1.kind.rawValue }
                return ($0.building?.id ?? 0) < ($1.building?.id ?? 0)
            }
            let weights = candidates.map {
                Double($0.level) * ($0.unhappyWork ? Balance.moodAngryProductionMultiplier : 1)
            }
            let total = weights.reduce(0, +)
            if total > 0 {
                var roll = rng.nextUnit() * total
                for (candidate, weight) in zip(candidates, weights) {
                    if roll < weight { return candidate }
                    roll -= weight
                }
                return candidates.last
            }
        }
        let bestSkill = scoreMatches.map(\.level).max()!
        let tied = scoreMatches.filter { $0.level == bestSkill }.sorted {
            ($0.building?.id ?? 0) < ($1.building?.id ?? 0)
        }
        return tied[Int.random(in: tied.indices, using: &rng)]
    }
}
