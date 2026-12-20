import Foundation

/// Builds the widened layout on a copy. Nothing is committed until every
/// affected saved journey and object has a valid replacement.
enum RoadWideningMigration {
    static func prepare(_ original: World) -> World? {
        var result = original
        let water = StarterLayout.waterCells
        guard let roads = RoadWideningLayout.widened(roads: Set(original.roads),
                                                      water: water, castle: original.main.position) else {
            return nil
        }
        result.roads = StarterLayout.sorted(roads)
        var occupied = water.union(roads).union([original.main.position])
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

        // Queen, animal and chicken journeys must be handled before this copy
        // can be returned. Until then, refuse rather than save a partial layout.
        guard original.queenMarketTrip?.journey == nil,
              original.queenVisitTrip?.journey == nil,
              original.queenVisitTrip?.returnJourney == nil,
              original.cats.allSatisfy({ $0.journey == nil }),
              original.mice.allSatisfy({ $0.journey == nil }),
              original.coops.allSatisfy({ ($0.foragingGroups ?? []).allSatisfy { $0.nestJourney == nil } }) else {
            return nil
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
