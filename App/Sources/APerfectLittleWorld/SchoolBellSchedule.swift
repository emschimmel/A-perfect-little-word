import GameCore

enum SchoolBellSchedule {
    enum Event: Equatable {
        case schoolStarts
        case schoolEnds
    }

    static func crossings(from previous: WorldSnapshot, to current: WorldSnapshot) -> [Event] {
        guard !previous.isPaused, !current.isPaused, !previous.isGameOver,
              !current.isGameOver else { return [] }

        let start = absoluteMinute(previous)
        let end = absoluteMinute(current)
        guard end > start else { return [] }

        var events: [Event] = []
        let firstDay = max(1, Int(start / 1_440) + 1)
        let lastDay = Int(end / 1_440) + 1
        for day in firstDay...lastDay {
            let dayStart = Double(day - 1) * 1_440
            let schoolStart = dayStart + 7 * 60
            let schoolEnd = dayStart + 14 * 60 + 15
            if start < schoolStart, end >= schoolStart { events.append(.schoolStarts) }
            if start < schoolEnd, end >= schoolEnd { events.append(.schoolEnds) }
        }
        return events
    }

    private static func absoluteMinute(_ snapshot: WorldSnapshot) -> Double {
        Double(snapshot.day - 1) * 1_440 + snapshot.dayProgress * 1_440
    }
}
