import Foundation

enum TrainStationLayout {
    static let distanceFromSquare = 9

    struct Site {
        var position: GridPoint
        var roadExtension: Set<GridPoint>
    }

    static func neighbors(of point: GridPoint) -> [GridPoint] {
        [(0, -1), (1, 0), (0, 1), (-1, 0)].compactMap { direction in
            let (dx, dy) = direction
            let (x, overflowX) = point.x.addingReportingOverflow(dx)
            let (y, overflowY) = point.y.addingReportingOverflow(dy)
            return overflowX || overflowY ? nil : GridPoint(x: x, y: y)
        }
    }

    static func site(squareCells: Set<GridPoint>, roads: Set<GridPoint>,
                     occupied: Set<GridPoint>) -> Site? {
        guard let southEdge = squareCells.map(\.y).max(),
              let westEdge = squareCells.map(\.x).min(),
              let eastEdge = squareCells.map(\.x).max() else { return nil }
        let (stationY, overflow) = southEdge.addingReportingOverflow(distanceFromSquare)
        let (firstRoadY, firstOverflow) = southEdge.addingReportingOverflow(1)
        guard !overflow, !firstOverflow else { return nil }

        let roadPath = Set((firstRoadY..<stationY).map { GridPoint(x: westEdge, y: $0) })
        let centerX = (Double(westEdge) + Double(eastEdge)) / 2
        let columns = Set(squareCells.map(\.x)).sorted {
            let leftDistance = abs(Double($0) - centerX)
            let rightDistance = abs(Double($1) - centerX)
            return leftDistance == rightDistance ? $0 < $1 : leftDistance < rightDistance
        }

        for column in columns {
            let position = GridPoint(x: column, y: stationY)
            guard !roads.contains(position), !occupied.contains(position) else { continue }
            for offset in [1, -1] {
                let (adjacentColumn, overflow) = column.addingReportingOverflow(offset)
                guard !overflow else { continue }
                let path = Set(roadPath.flatMap {
                    [GridPoint(x: column, y: $0.y), GridPoint(x: adjacentColumn, y: $0.y)]
                })
                let connectsToRoads = path.contains { point in
                    roads.contains(point) || neighbors(of: point).contains(where: roads.contains)
                }
                let roadExtension = path.subtracting(roads)
                guard connectsToRoads, roadExtension.isDisjoint(with: occupied),
                      !RoadWideningLayout.addsPavedBlock(roads: roads, added: roadExtension) else { continue }
                return Site(position: position, roadExtension: roadExtension)
            }
        }
        return nil
    }
}

extension GameEngine {
    func migrateTrainStation() {
        guard world.failure == nil else { return }
        var occupied = busOccupiedCells()
        if let service = world.busService { occupied.formUnion(service.stationFootprint) }
        let roads = Set(world.roads)

        if let station = world.trainStation {
            occupied.remove(station.position)
            let entityIDs = Set([world.main.id] + world.houses.map(\.id) + world.buildings.map(\.id) +
                                world.people.map(\.id) + world.gatherables.map(\.id) +
                                (world.meadows ?? []).map(\.id) + world.cats.map(\.id) + world.mice.map(\.id))
            guard station.id > 0, station.id < world.nextID, !entityIDs.contains(station.id),
                  !roads.contains(station.position), !occupied.contains(station.position),
                  TrainStationLayout.neighbors(of: station.position).contains(where: roads.contains) else {
                world.simulationError = "Train station save state is invalid."
                return
            }
            return
        }

        guard world.nextID > 0, world.nextID < ID.max,
              let site = TrainStationLayout.site(
                squareCells: Set(world.squareCells), roads: roads, occupied: occupied
              ) else {
            world.simulationError = "Train station migration could not find a safe connected site."
            return
        }

        let appearance = world.houses.sorted { $0.id < $1.id }.first?.appearance
            ?? BuildingAppearance(wallColorHex: "#c9a27a", roofColorHex: "#8b3a2f", layoutIndex: 0)
        world.roads = StarterLayout.sorted(roads.union(site.roadExtension))
        world.trainStation = World.TrainStation(id: world.nextID, position: site.position,
                                                appearance: appearance)
        world.nextID += 1
    }
}
