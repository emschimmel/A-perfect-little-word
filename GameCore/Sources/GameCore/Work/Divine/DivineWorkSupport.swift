func sortedDivineWorkResidentIndices(_ world: World) -> [Int] {
    world.people.indices.sorted { world.people[$0].id < world.people[$1].id }
}

func sortedResidentIndices(_ world: World) -> [Int] {
    sortedDivineWorkResidentIndices(world)
}

func divineWorkMinuteIndex(_ world: World) -> Int {
    (world.day - 1) * Balance.minutesPerDay + world.minute
}

func currentMinuteIndex(_ world: World) -> Int {
    divineWorkMinuteIndex(world)
}

func isResidentActiveForDivineWork(_ person: World.Person) -> Bool {
    !person.isDead && person.job?.finished == false
}

func isAtBuilding(_ world: World, person: World.Person, buildingID: ID) -> Bool {
    guard let position = person.position else { return false }
    return world.buildings.contains { $0.id == buildingID && $0.position == position }
}

func hasArrived(_ journey: World.Journey) -> Bool {
    journey.next >= journey.points.count
}

extension GameEngine {
    func advanceDivineWorkJourney(_ i: Int, journey: inout World.Journey) {
        var time = 1.0
        while journey.next < journey.points.count && time > 0 {
            if world.fairResidentMovementBoundary?.stops(journey, position: world.people[i].position, in: world) == true { break }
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

    func stepJourneyMinute(_ residentIndex: Int, journey: inout World.Journey) {
        advanceDivineWorkJourney(residentIndex, journey: &journey)
    }
}
