func sortedDivineWorkResidentIndices(_ world: World) -> [Int] {
    world.people.indices.sorted { world.people[$0].id < world.people[$1].id }
}

func divineWorkMinuteIndex(_ world: World) -> Int {
    (world.day - 1) * Balance.minutesPerDay + world.minute
}

extension GameEngine {
    func advanceDivineWorkJourney(_ i: Int, journey: inout World.Journey) {
        var time = 1.0
        while journey.next < journey.points.count && time > 0 {
            let to = journey.points[journey.next]
            if journey.remainingOnEdge == 0 {
                journey.remainingOnEdge = world.journeyStepMinutes(journey, at: journey.next - 1)
            }
            let step = min(time, journey.remainingOnEdge)
            time -= step
            journey.remainingOnEdge -= step
            if journey.remainingOnEdge < 1e-10 {
                journey.remainingOnEdge = 0
                world.people[i].position = to
                journey.next += 1
            }
        }
    }
}
