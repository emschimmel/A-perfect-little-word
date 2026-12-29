import Foundation

extension GameEngine {
    private static let meadowHorseNames = [
        "Apple", "Biscuit", "Clover", "Daisy", "Ember", "Fudge",
        "Hazel", "Honey", "Maple", "Misty", "Poppy", "Rosie",
        "Sprout", "Sunny", "Toffee", "Willow"
    ]

    func migrateMeadows() {
        var meadows = world.meadows ?? []
        let desiredCount = 2
        guard meadows.count < desiredCount else {
            world.meadows = meadows
            return
        }
        let horseCount = 3
        let missing = desiredCount - meadows.count
        let totalIDs = missing * (1 + horseCount)
        guard world.nextID > 0, world.nextID <= ID.max - ID(totalIDs) else {
            world.simulationError = "Cannot allocate meadow identifiers."
            return
        }

        let occupied = meadowOccupiedCells()
        let parks = parkCenters(occupied: occupied)
        var blocked = occupied
        for meadow in meadows { blocked.insert(meadow.position) }
        for center in parks {
            for x in -1...1 {
                for z in -1...1 {
                    var cell = center
                    cell.x += x
                    cell.y += z
                    blocked.insert(cell)
                }
            }
        }
        // Keep existing meadows separated.
        for meadow in meadows {
            for ox in -2...2 {
                for oy in -2...2 {
                    var b = meadow.position; b.x += ox; b.y += oy
                    blocked.insert(b)
                }
            }
        }

        let roads = world.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        var nameIndex = Int(world.seed % UInt64(Self.meadowHorseNames.count)) + meadows.count * horseCount
        for road in roads where meadows.count < desiredCount {
            for (dx, dz) in [(0, -2), (2, 0), (0, 2), (-2, 0)] {
                var center = road
                center.x += dx
                center.y += dz
                let cell = center
                let dx = center.x - world.main.position.x
                let dy = center.y - world.main.position.y
                let castleDistanceOK = dx > 2 || dx < -2 || dy > 2 || dy < -2
                let footprint = (-1...1).flatMap { ox in (-1...1).map { oy in GridPoint(x: cell.x + ox, y: cell.y + oy) } }
                guard castleDistanceOK, footprint.allSatisfy({ !blocked.contains($0) }) else { continue }
                // Block footprint plus margin so meadows are not placed next to each other.
                for ox in -2...2 {
                    for oy in -2...2 {
                        var b = cell; b.x += ox; b.y += oy
                        blocked.insert(b)
                    }
                }
                let meadowID = world.nextID
                world.nextID += 1
                var horseIDs: [ID] = []
                var horseNames: [String] = []
                for _ in 0..<horseCount {
                    horseIDs.append(world.nextID)
                    world.nextID += 1
                    horseNames.append(Self.meadowHorseNames[nameIndex % Self.meadowHorseNames.count])
                    nameIndex += 1
                }
                let meadowNumber = meadows.count + 1
                let name = "Meadow \(meadowNumber)"
                meadows.append(.init(id: meadowID, name: name, position: cell, horseIDs: horseIDs, horseNames: horseNames))
                break
            }
        }
        world.meadows = meadows
    }

    private func meadowOccupiedCells() -> Set<GridPoint> {
        var occupied = StarterLayout.waterCells
        occupied.insert(world.main.position)
        for house in world.houses { occupied.insert(house.position) }
        for building in world.buildings { occupied.insert(building.position) }
        if let station = world.trainStation { occupied.insert(station.position) }
        for gatherable in world.gatherables { occupied.insert(gatherable.position) }
        for road in world.roads { occupied.insert(road) }
        occupied.formUnion(world.squareCells)
        occupied.formUnion(world.squareFootpaths ?? [])
        occupied.formUnion(world.fairSiteClearance)
        if world.squareFootpaths != nil {
            occupied.formUnion(StarterLayout.castleBuffer(around: world.main.position))
        }
        return occupied
    }

    /// Mirrors App park placement so meadows do not overlap park areas (D-720).
    private func parkCenters(occupied: Set<GridPoint>) -> [GridPoint] {
        let roads = world.roads.sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
        let desiredCount = (world.houses.count + 4) / 5
        var centers: [GridPoint] = []
        var blocked = occupied
        for road in roads where centers.count < desiredCount {
            for (dx, dz) in [(0, -2), (2, 0), (0, 2), (-2, 0)] {
                var center = road
                center.x += dx
                center.y += dz
                var cells: [GridPoint] = []
                for x in -1...1 {
                    for z in -1...1 {
                        var cell = center
                        cell.x += x
                        cell.y += z
                        cells.append(cell)
                    }
                }
                let dx = center.x - world.main.position.x
                let dy = center.y - world.main.position.y
                let castleDistanceOK = dx > 2 || dx < -2 || dy > 2 || dy < -2
                guard cells.allSatisfy({ !blocked.contains($0) }), castleDistanceOK else { continue }
                blocked.formUnion(cells)
                centers.append(center)
                break
            }
        }
        return centers
    }
}
