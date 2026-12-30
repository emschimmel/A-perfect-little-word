import Foundation

extension GameEngine {
    /// A solo route reaches the plot only through the north gate. This is a
    /// route plan, not permission to cross a multiplayer railway.
    func fairResidentRoute(from start: GridPoint, site: FairSite) -> GridRoute.Route? {
        guard let cells = site.cells, !cells.contains(start),
              let (outside, inside) = site.residentGate else { return nil }
        let obstacles = blockedCells.union(cells)
        guard !obstacles.contains(outside), cells.contains(inside),
              let approach = GridRoute.find(from: start, to: outside, blocked: obstacles,
                                            roads: Set(world.roads), avoidBlockedCorners: true) else {
            return nil
        }
        let minutes = approach.minutes + Balance.walkingMinutesPerHouseWidth
        guard minutes.isFinite, minutes > 0 else { return nil }
        return GridRoute.Route(points: approach.points + [inside],
                               distance: approach.distance + 1, minutes: minutes)
    }

    /// Selection-time grid proof only; Walk has additional scene geometry and
    /// the railway is deliberately not treated as a cleared crossing.
    func fairGateHasGridAccess(site: FairSite, square: [GridPoint],
                               connectedHomes: [GridPoint], obstacles: Set<GridPoint>) -> Bool {
        guard let cells = site.cells, let (outside, _) = site.residentGate,
              !obstacles.contains(outside) else { return false }
        let blocked = obstacles.union(cells)
        // A fair can still serve Walk visitors when no occupied home can
        // reach the square; resident trips keep their own route checks.
        return fairGridReachable(from: [outside], to: square.filter { !cells.contains($0) },
                                 blocked: blocked) &&
            (connectedHomes.isEmpty ||
             fairGridReachable(from: [outside], to: connectedHomes.filter { !cells.contains($0) },
                               blocked: blocked))
    }

    /// D-392 reachability without route reconstruction. Search both ends so
    /// an enclosed gate or household exhausts its small component first.
    func fairGridReachable(from starts: [GridPoint], to destinations: [GridPoint],
                           blocked: Set<GridPoint>) -> Bool {
        let start = Set(starts), end = Set(destinations)
        guard !start.isEmpty, !end.isEmpty else { return false }
        if !start.isDisjoint(with: end) { return true }
        let extent = Array(blocked) + Array(start) + Array(end)
        guard let minX = extent.map(\.x).min(), let maxX = extent.map(\.x).max(),
              let minY = extent.map(\.y).min(), let maxY = extent.map(\.y).max(),
              minX > Int.min, minY > Int.min, maxX < Int.max, maxY < Int.max else { return false }
        let rangeX = (minX - 1)...(maxX + 1), rangeY = (minY - 1)...(maxY + 1)
        var seenStart = start, seenEnd = end
        var frontStart = StarterLayout.sorted(start), frontEnd = StarterLayout.sorted(end)

        func expand(_ front: [GridPoint], seen: inout Set<GridPoint>,
                    other: Set<GridPoint>) -> (found: Bool, next: [GridPoint]) {
            var nextFront: [GridPoint] = []
            for point in front {
                for dx in -1...1 {
                    for dy in -1...1 where dx != 0 || dy != 0 {
                        let (x, ox) = point.x.addingReportingOverflow(dx)
                        let (y, oy) = point.y.addingReportingOverflow(dy)
                        guard !ox, !oy, rangeX.contains(x), rangeY.contains(y) else { continue }
                        let next = GridPoint(x: x, y: y)
                        if dx != 0 && dy != 0 &&
                            (blocked.contains(GridPoint(x: x, y: point.y)) ||
                             blocked.contains(GridPoint(x: point.x, y: y))) { continue }
                        if other.contains(next) { return (true, []) }
                        guard !blocked.contains(next), seen.insert(next).inserted else { continue }
                        nextFront.append(next)
                    }
                }
            }
            return (false, nextFront)
        }

        while !frontStart.isEmpty && !frontEnd.isEmpty {
            if frontStart.count <= frontEnd.count {
                let result = expand(frontStart, seen: &seenStart, other: seenEnd)
                if result.found { return true }
                frontStart = result.next
            } else {
                let result = expand(frontEnd, seen: &seenEnd, other: seenStart)
                if result.found { return true }
                frontEnd = result.next
            }
        }
        return false
    }

    /// One deterministic representative per connected square component.
    /// Site clearance keeps the new plot away from all of these square cells.
    func fairSquareAccessAnchors(obstacles: Set<GridPoint>) -> [GridPoint] {
        let cells = Set(world.squareCells).subtracting(obstacles)
        var seen: Set<GridPoint> = []
        var anchors: [GridPoint] = []
        for seed in StarterLayout.sorted(cells) where seen.insert(seed).inserted {
            anchors.append(seed)
            var pending = [seed]
            var index = 0
            while index < pending.count {
                let point = pending[index]
                index += 1
                for dx in -1...1 {
                    for dy in -1...1 where dx != 0 || dy != 0 {
                        let (x, ox) = point.x.addingReportingOverflow(dx)
                        let (y, oy) = point.y.addingReportingOverflow(dy)
                        guard !ox, !oy else { continue }
                        let next = GridPoint(x: x, y: y)
                        guard cells.contains(next), !seen.contains(next) else { continue }
                        if dx != 0 && dy != 0 &&
                            (obstacles.contains(GridPoint(x: x, y: point.y)) ||
                             obstacles.contains(GridPoint(x: point.x, y: y))) { continue }
                        seen.insert(next)
                        pending.append(next)
                    }
                }
            }
        }
        return anchors
    }
}
