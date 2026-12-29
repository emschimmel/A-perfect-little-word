/// Saved counts for one fair edition (D-876, D-879, D-896). IDs identify
/// individual attractions and stalls, not their kinds.
struct FairEditionStatistics: Codable, Sendable {
    struct Count: Codable, Sendable {
        let id: ID
        var value: Int
    }

    let startDay: Int
    private(set) var attractionVisits: [Count] = []
    private(set) var foodStallSales: [Count] = []

    func isValid() -> Bool {
        func valid(_ counts: [Count]) -> Bool {
            counts.allSatisfy { $0.id > 0 && $0.value > 0 } &&
                zip(counts, counts.dropFirst()).allSatisfy { $0.id < $1.id }
        }
        return startDay > 0 && valid(attractionVisits) && valid(foodStallSales)
    }

    mutating func recordAttractionVisit(id: ID) {
        Self.increment(id: id, counts: &attractionVisits)
    }

    mutating func recordFoodSale(id: ID) {
        Self.increment(id: id, counts: &foodStallSales)
    }

    private static func increment(id: ID, counts: inout [Count]) {
        if let index = counts.firstIndex(where: { $0.id == id }) {
            counts[index].value += 1
        } else {
            counts.append(.init(id: id, value: 1))
            counts.sort { $0.id < $1.id }
        }
    }
}

enum FairStatisticsError: Error, Equatable {
    case fairClosed, missingEdition, invalidID, countOverflow
}

extension FairState {
    /// Call only as part of committing an actual ride start. Each rider and
    /// repeat start is a separate call, even if the ride is later interrupted.
    mutating func recordRideStart(attractionID: ID, day: Int, minute: Int)
        -> Result<Void, FairStatisticsError> {
        recordCount(id: attractionID, day: day, minute: minute, isFood: false)
    }

    /// Call only as part of committing a served portion, including free food.
    mutating func recordFoodPortion(stallID: ID, day: Int, minute: Int)
        -> Result<Void, FairStatisticsError> {
        recordCount(id: stallID, day: day, minute: minute, isFood: true)
    }

    func totalAttractionVisits(id: ID) -> Int {
        totalCount(id: id, isFood: false)
    }

    func totalFoodStallSales(id: ID) -> Int {
        totalCount(id: id, isFood: true)
    }

    private func totalCount(id: ID, isFood: Bool) -> Int {
        editionStatistics.reduce(0) { total, edition in
            let counts = isFood ? edition.foodStallSales : edition.attractionVisits
            return total + (counts.first { $0.id == id }?.value ?? 0)
        }
    }

    private mutating func recordCount(id: ID, day: Int, minute: Int, isFood: Bool)
        -> Result<Void, FairStatisticsError> {
        guard WorldCalendar.isFairOpen(day: day, minute: minute),
              let start = WorldCalendar.fairEditionStartDay(day: day) else {
            return .failure(.fairClosed)
        }
        guard id > 0 else { return .failure(.invalidID) }
        guard let index = editionStatistics.firstIndex(where: { $0.startDay == start }) else {
            return .failure(.missingEdition)
        }
        guard totalCount(id: id, isFood: isFood) < Int.max else { return .failure(.countOverflow) }
        if isFood {
            editionStatistics[index].recordFoodSale(id: id)
        } else {
            editionStatistics[index].recordAttractionVisit(id: id)
        }
        return .success(())
    }
}
