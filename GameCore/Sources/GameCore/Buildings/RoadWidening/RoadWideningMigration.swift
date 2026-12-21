import Foundation

/// Builds the widened layout on a copy. Nothing is committed until every
/// affected saved journey and object has a valid replacement.
enum RoadWideningMigration {
    static func prepare(_ original: World, expandedRoads: Set<GridPoint>? = nil,
                        reserved: Set<GridPoint> = []) -> World? {
        var result = original
        let water = StarterLayout.waterCells
        let roads: Set<GridPoint>
        if let expandedRoads {
            guard Set(original.roads).isSubset(of: expandedRoads),
                  expandedRoads.isDisjoint(with: water.union([original.main.position])),
                  expandedRoads.isDisjoint(with: reserved) else { return nil }
            if let paths = original.squareFootpaths {
                guard expandedRoads.isDisjoint(with: Set(original.squareCells).union(paths)) else { return nil }
            }
            roads = expandedRoads
        } else {
            guard let widened = RoadWideningLayout.widened(roads: Set(original.roads),
                water: water, castle: original.main.position) else { return nil }
            roads = widened
        }
        result.roads = StarterLayout.sorted(roads)
        var occupied = water.union(roads).union([original.main.position]).union(reserved)
        occupied.formUnion(original.squareCells)
        occupied.formUnion(original.squareFootpaths ?? [])
        if original.squareFootpaths != nil {
            occupied.formUnion(StarterLayout.castleBuffer(around: original.main.position))
        }
        occupied.formUnion(original.houses.map(\.position))
        occupied.formUnion(original.buildings.map(\.position))
        occupied.formUnion(original.gatherables.map(\.position))
        if let project = original.firstMarketProject { occupied.insert(project.building.position) }
        if let project = original.constructionProject, project.isNew { occupied.insert(project.building.position) }
        if let project = original.deferredConstructionProject, project.isNew { occupied.insert(project.building.position) }

        // A newly placed building must not cover an actor already part-way
        // across an edge, regardless of which endpoint the model currently stores.
        var actorCells = Set(original.people.compactMap(\.position))
        for journey in original.people.compactMap(\.journey) where journey.next > 0 && journey.next < journey.points.count {
            actorCells.formUnion([journey.points[journey.next - 1], journey.points[journey.next]])
        }
        actorCells.formUnion(original.cats.map(\.position))
        actorCells.formUnion(original.mice.map(\.position))
        let animalJourneys = original.cats.compactMap(\.journey) + original.mice.compactMap(\.journey) +
            original.coops.flatMap { ($0.foragingGroups ?? []).compactMap(\.nestJourney) }
        for journey in animalJourneys where journey.next > 0 && journey.next < journey.points.count {
            actorCells.formUnion([journey.points[journey.next - 1], journey.points[journey.next]])
        }
        for coop in original.coops {
            actorCells.formUnion((coop.foragingGroups ?? []).map(\.position))
            actorCells.formUnion((coop.insideLayingGroups ?? []).map(\.position))
        }
        if let trip = original.queenMarketTrip { actorCells.insert(trip.position) }
        if let trip = original.queenVisitTrip { actorCells.insert(trip.position) }
        for journey in [original.queenMarketTrip?.journey, original.queenVisitTrip?.journey].compactMap({ $0 })
            where journey.next > 0 && journey.next < journey.points.count {
            actorCells.formUnion([journey.points[journey.next - 1], journey.points[journey.next]])
        }
        if let hunt = original.scavengerHuntState {
            actorCells.formUnion(hunt.searchItems.compactMap { $0.buildingID == nil ? $0.position : nil })
        }

        var relocated: [GridPoint: GridPoint] = [:]
        var positionsByID: [ID: GridPoint] = [original.main.id: original.main.position]
        func place(_ id: ID, _ current: GridPoint) -> GridPoint? {
            if let existing = positionsByID[id] { return existing }
            guard roads.contains(current) else {
                positionsByID[id] = current
                return current
            }
            guard let point = RoadWideningLayout.frontage(roads: roads,
                occupied: occupied.union(actorCells), nearest: current) else { return nil }
            occupied.insert(point)
            positionsByID[id] = point
            relocated[current] = point
            return point
        }
        for i in result.houses.indices {
            guard let position = place(result.houses[i].id, result.houses[i].position) else { return nil }
            result.houses[i].position = position
        }
        for i in result.buildings.indices {
            guard let position = place(result.buildings[i].id, result.buildings[i].position) else { return nil }
            result.buildings[i].position = position
        }
        if var project = result.firstMarketProject {
            guard let position = place(project.building.id, project.building.position) else { return nil }
            project.building.position = position
            result.firstMarketProject = project
        }
        if var project = result.constructionProject {
            guard let position = place(project.building.id, project.building.position) else { return nil }
            project.building.position = position
            result.constructionProject = project
        }
        if var project = result.deferredConstructionProject {
            guard let position = place(project.building.id, project.building.position) else { return nil }
            project.building.position = position
            result.deferredConstructionProject = project
        }

        for i in result.gatherables.indices where roads.contains(result.gatherables[i].position) {
            let current = result.gatherables[i].position
            guard let position = freeCell(near: current, occupied: occupied.union(actorCells)) else { return nil }
            occupied.insert(position)
            result.gatherables[i].position = position
            relocated[current] = position
        }

        let blocked = water.union([result.main.position] + result.houses.map(\.position) +
                                  result.buildings.map(\.position))
        for i in result.people.indices {
            guard let journey = original.people[i].journey else {
                if let p = original.people[i].position, let moved = relocated[p] {
                    result.people[i].position = moved
                }
                continue
            }
            guard let oldDestination = journey.points.last else { return nil }
            let destination = journey.targetID.flatMap { positionsByID[$0] } ??
                relocated[oldDestination] ?? oldDestination
            guard let redirected = RoadWideningJourney.redirect(
                journey, in: original, to: destination, blocked: blocked, roads: roads) else { return nil }
            result.people[i].position = redirected.position
            result.people[i].journey = redirected.journey
        }

        func animal(_ old: World.AnimalJourney, destination: GridPoint,
                    speed: Double) -> (GridPoint, World.AnimalJourney)? {
            let times = zip(old.points, old.points.dropFirst()).enumerated().map { index, pair -> Double in
                if let saved = old.stepMinutes, saved.count == old.points.count - 1 {
                    return saved[index]
                }
                let (a, b) = pair
                return (a.x != b.x && a.y != b.y ? sqrt(2.0) : 1) * old.pace * speed
            }
            let equivalent = World.Journey(purpose: .target, points: old.points,
                next: old.next, remainingOnEdge: old.remaining, stepMinutes: times,
                walkingMinutesPerHouseWidth: old.walkingMinutesPerHouseWidth)
            guard let redirected = RoadWideningJourney.redirect(
                equivalent, in: original, to: destination, blocked: blocked, roads: []) else { return nil }
            let j = redirected.journey
            return (redirected.position, World.AnimalJourney(points: j.points, next: j.next,
                remaining: j.remainingOnEdge, stepMinutes: j.stepMinutes,
                walkingMinutesPerHouseWidth: j.walkingMinutesPerHouseWidth))
        }
        for i in result.cats.indices {
            guard let old = original.cats[i].journey else {
                if let p = relocated[original.cats[i].position] { result.cats[i].position = p }
                continue
            }
            guard let end = old.points.last, let new = animal(old, destination: relocated[end] ?? end, speed: 1) else {
                return nil
            }
            result.cats[i].position = new.0
            result.cats[i].journey = new.1
        }
        for i in result.mice.indices {
            guard let old = original.mice[i].journey else {
                if let p = relocated[original.mice[i].position] { result.mice[i].position = p }
                continue
            }
            guard let end = old.points.last,
                  let new = animal(old, destination: original.mice[i].targetID.flatMap({ positionsByID[$0] }) ??
                                   relocated[end] ?? end, speed: Balance.mouseSpeedFactor) else { return nil }
            result.mice[i].position = new.0
            result.mice[i].journey = new.1
        }
        for i in result.coops.indices {
            guard var groups = result.coops[i].foragingGroups else { continue }
            for j in groups.indices {
                if let old = groups[j].nestJourney {
                    guard let end = old.points.last,
                          let new = animal(old, destination: positionsByID[result.coops[i].buildingID] ??
                                           relocated[end] ?? end, speed: 1) else { return nil }
                    groups[j].position = new.0
                    groups[j].nestJourney = new.1
                } else if let p = relocated[groups[j].position] {
                    groups[j].position = p
                    groups[j].movedFrom = nil
                }
            }
            result.coops[i].foragingGroups = groups
        }
        func redirectQueen(_ journey: World.Journey, target: GridPoint?,
                           carriage: Bool) -> RoadWideningJourney.Result? {
            guard let oldEnd = journey.points.last else { return nil }
            let roadSet = roads.union([result.main.position])
            let carriageBlocked = blocked.subtracting([result.main.position])
            let destination = target ?? relocated[oldEnd] ?? oldEnd
            if carriage && destination != result.main.position && target != nil {
                let candidates = roadSet.filter {
                    abs(Double($0.x) - Double(destination.x)) +
                        abs(Double($0.y) - Double(destination.y)) == 1 &&
                        !carriageBlocked.contains($0)
                }.sorted {
                        let a = hypot(Double($0.x) - Double(oldEnd.x), Double($0.y) - Double(oldEnd.y))
                        let b = hypot(Double($1.x) - Double(oldEnd.x), Double($1.y) - Double(oldEnd.y))
                        return a == b ? ($0.y == $1.y ? $0.x < $1.x : $0.y < $1.y) : a < b
                }
                for candidate in candidates {
                    if let redirected = RoadWideningJourney.redirect(journey, in: original, to: candidate,
                            blocked: carriageBlocked, roads: roadSet, roadOnly: true) {
                        return redirected
                    }
                }
                return nil
            }
            return RoadWideningJourney.redirect(journey, in: original, to: destination,
                blocked: carriage ? carriageBlocked : blocked,
                roads: carriage ? roadSet : roads, roadOnly: carriage)
        }
        if var trip = result.queenMarketTrip, let old = trip.journey {
            let target = trip.phase == .returning ? result.main.position :
                trip.marketID.flatMap { positionsByID[$0] }
            guard let redirected = redirectQueen(old, target: target, carriage: trip.usesCarriage == true) else {
                return nil
            }
            trip.position = redirected.position
            trip.journey = redirected.journey
            result.queenMarketTrip = trip
        }
        if var trip = result.queenVisitTrip {
            if let old = trip.journey {
                let target = trip.phase == .returning ? result.main.position :
                    trip.buildingID.flatMap { positionsByID[$0] }
                guard let redirected = redirectQueen(old, target: target, carriage: trip.usesCarriage == true) else {
                    return nil
                }
                trip.position = redirected.position
                trip.journey = redirected.journey
            }
            if let old = trip.returnJourney {
                if trip.usesCarriage == true && trip.phase != .returning {
                    let start = trip.journey?.points.last ?? trip.position
                    let roadSet = roads.union([result.main.position])
                    let carriageBlocked = blocked.subtracting([result.main.position])
                    guard old.points.count > 1,
                          let path = GridRoute.roadCells(from: start, to: result.main.position,
                                                         roads: roadSet, blocked: carriageBlocked),
                          path.count > 1, old.next == 1, old.remainingOnEdge == 0 else {
                        return nil
                    }
                    let duration = (0..<(old.points.count - 1)).reduce(0.0) {
                        $0 + original.journeyStepMinutes(old, at: $1)
                    }
                    guard duration.isFinite, duration > 0 else { return nil }
                    let steps = Array(repeating: duration / Double(path.count - 1), count: path.count - 1)
                    trip.returnJourney = World.Journey(purpose: old.purpose, points: path,
                        targetID: old.targetID, stepMinutes: steps,
                        walkingMinutesPerHouseWidth: old.walkingMinutesPerHouseWidth)
                    if trip.phase == .visiting { trip.position = start }
                } else {
                    guard let redirected = redirectQueen(old, target: result.main.position,
                                                         carriage: trip.usesCarriage == true) else { return nil }
                    trip.returnJourney = redirected.journey
                }
            }
            result.queenVisitTrip = trip
        }
        return result
    }

    private static func freeCell(near origin: GridPoint, occupied: Set<GridPoint>) -> GridPoint? {
        // A finite occupied set cannot fill every cell in an unbounded grid.
        for radius in 1...occupied.count + 1 {
            for dy in -radius...radius {
                for dx in -radius...radius where max(abs(dx), abs(dy)) == radius {
                    let (x, ox) = origin.x.addingReportingOverflow(dx)
                    let (y, oy) = origin.y.addingReportingOverflow(dy)
                    guard !ox, !oy else { continue }
                    let point = GridPoint(x: x, y: y)
                    if !occupied.contains(point) { return point }
                }
            }
        }
        return nil
    }
}

/// Preparing a D-686 reroute is deliberately separate from committing a layout.
/// The caller must commit neither unless all affected saved state can be migrated.
enum RoadWideningJourney {
    struct Result {
        let position: GridPoint
        let journey: World.Journey
    }

    static func redirect(_ old: World.Journey, in oldWorld: World,
                         to destination: GridPoint, blocked: Set<GridPoint>,
                         roads: Set<GridPoint>, roadOnly: Bool = false) -> Result? {
        guard old.next >= 1, old.next < old.points.count,
              old.remainingOnEdge.isFinite, old.remainingOnEdge >= 0 else { return nil }
        let index = old.next - 1
        let currentDuration = oldWorld.journeyStepMinutes(old, at: index)
        guard currentDuration.isFinite, currentDuration > 0,
              old.remainingOnEdge <= currentDuration else { return nil }
        let durations = (old.next..<old.points.count).map {
            oldWorld.journeyStepMinutes(old, at: $0 - 1)
        }
        guard durations.allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
        let remaining = (old.remainingOnEdge > 0 ? old.remainingOnEdge : currentDuration)
            + durations.dropFirst().reduce(0, +)
        guard remaining.isFinite, remaining > 0 else { return nil }

        let from = old.points[index]
        let to = old.points[old.next]
        let fraction = old.remainingOnEdge > 0 ? 1 - old.remainingOnEdge / currentDuration : 0
        let canUse: (GridPoint) -> Bool = { !blocked.contains($0) || $0 == destination }
        var prefix: [GridPoint] = []
        var firstFraction = 0.0
        let anchor: GridPoint
        if fraction == 0 {
            guard canUse(from) else { return nil }
            anchor = from
        } else if canUse(to) {
            prefix = [from]
            firstFraction = fraction
            anchor = to
        } else {
            guard canUse(from) else { return nil }
            prefix = [to]
            firstFraction = 1 - fraction
            anchor = from
        }
        let route: [GridPoint]
        if roadOnly {
            guard let found = GridRoute.roadCells(from: anchor, to: destination,
                                                  roads: roads, blocked: blocked) else { return nil }
            route = found
        } else {
            guard let found = GridRoute.find(from: anchor, to: destination,
                                             blocked: blocked, roads: roads) else { return nil }
            route = found.points
        }
        let points = prefix + route
        guard points.count > 1 else { return nil }
        let weights = zip(points, points.dropFirst()).map { a, b -> Double in
            let diagonal = a.x != b.x && a.y != b.y
            return (diagonal ? sqrt(2.0) : 1) *
                (roads.contains(a) && roads.contains(b) ? Balance.roadTravelMultiplier : 1)
        }
        let weightedRemaining = weights.reduce(0, +) - weights[0] * firstFraction
        guard weightedRemaining.isFinite, weightedRemaining > 0 else { return nil }
        let scale = remaining / weightedRemaining
        let steps = weights.map { $0 * scale }
        guard steps.allSatisfy({ $0.isFinite && $0 > 0 }) else { return nil }
        var journey = World.Journey(purpose: old.purpose, points: points,
                                    targetID: old.targetID, stepMinutes: steps,
                                    walkingMinutesPerHouseWidth: old.walkingMinutesPerHouseWidth)
        if firstFraction > 0 {
            journey.remainingOnEdge = steps[0] * (1 - firstFraction)
        }
        return Result(position: points[0], journey: journey)
    }
}
