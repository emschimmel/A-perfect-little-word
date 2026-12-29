import Foundation

extension GameEngine {
    /// A solo route reaches the plot only through the north gate. This is a
    /// route plan, not permission to cross a multiplayer railway.
    func fairResidentRoute(from start: GridPoint, site: FairSite) -> GridRoute.Route? {
        guard let cells = site.cells, !cells.contains(start) else { return nil }
        let (gateX, xOverflow) = site.origin.x.addingReportingOverflow(FairSite.residentGateOffset)
        let (outsideY, yOverflow) = site.origin.y.subtractingReportingOverflow(1)
        guard !xOverflow, !yOverflow else { return nil }
        let outside = GridPoint(x: gateX, y: outsideY)
        let inside = GridPoint(x: gateX, y: site.origin.y)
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
}
