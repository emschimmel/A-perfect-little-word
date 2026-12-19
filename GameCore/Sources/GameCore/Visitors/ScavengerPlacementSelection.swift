enum ScavengerPlacementSelection {
    /// Candidates are already shuffled by the caller's saved random stream.
    /// The budget bounds pathological maps; exhausting it never accepts an
    /// unproven placement or consumes the caller's random state.
    static func select(from candidates: [GridPoint], count: Int, clearance: Double,
                       maximumChecks: Int = 1_000_000) -> [GridPoint]? {
        guard count > 0, candidates.count >= count, clearance.isFinite,
              clearance > 0, maximumChecks > 0 else { return nil }
        var selected: [GridPoint] = []
        var checks = 0
        var exhausted = false

        func search(from start: Int) -> Bool {
            if selected.count == count { return true }
            guard candidates.count - start >= count - selected.count else { return false }
            for index in start..<candidates.count {
                if candidates.count - index < count - selected.count { break }
                guard checks < maximumChecks else {
                    exhausted = true
                    return false
                }
                checks += 1
                let point = candidates[index]
                guard selected.allSatisfy({
                    abs(Double(point.x) - Double($0.x)) > 2 * clearance ||
                    abs(Double(point.y) - Double($0.y)) > 2 * clearance
                }) else { continue }
                selected.append(point)
                if search(from: index + 1) { return true }
                selected.removeLast()
                if exhausted { return false }
            }
            return false
        }

        return search(from: 0) ? selected : nil
    }
}
