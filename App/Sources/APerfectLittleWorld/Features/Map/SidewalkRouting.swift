import Foundation
import GameCore

struct SidewalkLocation: Hashable {
    let road: GridPoint
    let offsetX: Int
    let offsetY: Int
}

typealias TelephoneBoothPosition = SidewalkLocation

enum MeadowAccess {
    static let horseRadius: CGFloat = 0.24
    static let gateOffset: CGFloat = 0.66
    static let approachOffset: CGFloat = 1.10

    static func obstructs(_ location: SidewalkLocation, in snapshot: WorldSnapshot) -> Bool {
        let x = Double(location.road.x) + Double(location.offsetX) * PedestrianRouteProjection.sidewalkOffset
        let y = Double(location.road.y) + Double(location.offsetY) * PedestrianRouteProjection.sidewalkOffset
        // The largest sidewalk fixture has a 0.065 half-width; retain a small clearance.
        let clearance = Double(horseRadius) + 0.065 + 0.01
        return snapshot.meadows.contains { meadow in
            let dx = x - Double(meadow.position.x)
            let dy = y - Double(meadow.position.y)
            return abs(dx) <= clearance &&
                dy >= Double(gateOffset) - clearance && dy <= Double(approachOffset) + clearance
        }
    }
}

enum BusStationLayout {
    static func footprint(in snapshot: WorldSnapshot) -> Set<GridPoint> {
        guard let bus = snapshot.busService else { return [] }
        let dx = bus.station.x - bus.stationRoad.x
        let dy = bus.station.y - bus.stationRoad.y
        return Set((-1...1).map { offset in
            var cell = bus.station
            cell.x -= dy * offset
            cell.y += dx * offset
            return cell
        })
    }
}

enum StreetLampLayout {
    private static let sides = [(0, -1), (1, 0), (0, 1), (-1, 0)]

    static func positions(in snapshot: WorldSnapshot) -> [SidewalkLocation] {
        let requested = (snapshot.houses.count + snapshot.buildings.count + 2) / 3
        let roads = Set(snapshot.roads)
        let squares = Set(snapshot.squareCells)
        let clearance = Set(snapshot.castleClearance)
        let stationFootprint = BusStationLayout.footprint(in: snapshot)
        let busStops = Set((snapshot.busService?.stops ?? []).map {
            SidewalkLocation(road: $0.road, offsetX: $0.offsetX, offsetY: $0.offsetY)
        })
        let squareLamps = squareCornerLamps(in: squares)
        let candidates = snapshot.roads
            .sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }
            .filter { !squares.contains($0) }
            .flatMap { road in
                sides.compactMap { dx, dy -> SidewalkLocation? in
                    var adjacent = road
                    adjacent.x += dx
                    adjacent.y += dy
                    let location = SidewalkLocation(road: road, offsetX: dx, offsetY: dy)
                    return roads.contains(adjacent) || clearance.contains(adjacent) || stationFootprint.contains(adjacent) ||
                        busStops.contains(location) || MeadowAccess.obstructs(location, in: snapshot) ? nil : location
                }
            }

        var selected = squareLamps
        let targetCount = squareLamps.count + requested
        while selected.count < targetCount {
            let remaining = candidates.filter { !selected.contains($0) }
            guard let next = remaining.max(by: { lhs, rhs in
                func spacing(_ candidate: SidewalkLocation) -> Double {
                    selected.map {
                        hypot(Double(candidate.road.x - $0.road.x),
                              Double(candidate.road.y - $0.road.y))
                    }.min() ?? 0
                }
                let left = spacing(lhs), right = spacing(rhs)
                if left != right { return left < right }
                if lhs.road.y != rhs.road.y { return lhs.road.y > rhs.road.y }
                if lhs.road.x != rhs.road.x { return lhs.road.x > rhs.road.x }
                return lhs.offsetY == rhs.offsetY
                    ? lhs.offsetX > rhs.offsetX
                    : lhs.offsetY > rhs.offsetY
            }) else { break }
            selected.append(next)
        }
        return selected
    }

    private static func squareCornerLamps(in cells: Set<GridPoint>) -> [SidewalkLocation] {
        guard let minX = cells.map(\.x).min(), let maxX = cells.map(\.x).max(),
              let minY = cells.map(\.y).min(), let maxY = cells.map(\.y).max(),
              minX < maxX, minY < maxY else { return [] }

        let corners = [
            (minX, minY, -1, -1),
            (maxX, minY, 1, -1),
            (minX, maxY, -1, 1),
            (maxX, maxY, 1, 1)
        ]
        let lamps: [SidewalkLocation] = corners.compactMap { corner in
            let (x, y, offsetX, offsetY) = corner
            guard let road = cells.first(where: { $0.x == x && $0.y == y }) else { return nil }
            return SidewalkLocation(road: road, offsetX: offsetX, offsetY: offsetY)
        }
        return lamps.count == 4 ? lamps : []
    }
}

enum PedestrianRouteProjection {
    static let sidewalkWidth = 0.39
    static let roadwayWidth = 2.0
    static let roadSurfaceWidth = 1.0
    static let sidewalkOffset = (1 - sidewalkWidth) / 2

    static func positions(route: [GridPoint], roads: Set<GridPoint>,
                          fixtures: Set<SidewalkLocation>) -> [WorkerRouteInterpolator.Position] {
        var offsets = Array(repeating: (x: 0.0, y: 0.0, count: 0), count: route.count)
        guard route.count > 1 else {
            return route.map { .init(x: Double($0.x), y: Double($0.y)) }
        }

        var previousDirection: (x: Int, y: Int)?
        var previousSide: (x: Int, y: Int)?
        for index in 0..<(route.count - 1) {
            let start = route[index]
            let end = route[index + 1]
            guard roads.contains(start), roads.contains(end) else { continue }
            let dx = end.x - start.x
            let dy = end.y - start.y
            guard abs(dx) + abs(dy) == 1 else { continue }
            let candidates = dy == 0 ? [(0, -1), (0, 1)] : [(-1, 0), (1, 0)]
            let available = candidates.filter { sideX, sideY in
                !hasRoad(at: start, offsetX: sideX, offsetY: sideY, roads: roads) &&
                !hasRoad(at: end, offsetX: sideX, offsetY: sideY, roads: roads) &&
                !fixtures.contains(.init(road: start, offsetX: sideX, offsetY: sideY)) &&
                !fixtures.contains(.init(road: end, offsetX: sideX, offsetY: sideY))
            }
            let direction = (x: dx == 0 ? 0 : 1, y: dy == 0 ? 0 : 1)
            let keepsPreviousSide = previousDirection?.x == direction.x &&
                previousDirection?.y == direction.y &&
                previousSide.map { previous in
                    available.contains { $0.0 == previous.x && $0.1 == previous.y }
                } == true
            let side = keepsPreviousSide
                ? previousSide.map { ($0.x, $0.y) }
                : available.first
            previousDirection = direction
            guard let side else { continue }
            previousSide = (side.0, side.1)
            let x = Double(side.0) * sidewalkOffset
            let y = Double(side.1) * sidewalkOffset
            offsets[index].x += x
            offsets[index].y += y
            offsets[index].count += 1
            offsets[index + 1].x += x
            offsets[index + 1].y += y
            offsets[index + 1].count += 1
        }

        return route.enumerated().map { index, point in
            let offset = offsets[index]
            guard roads.contains(point), offset.count > 0 else {
                return .init(x: Double(point.x), y: Double(point.y))
            }
            return .init(x: Double(point.x) + offset.x / Double(offset.count),
                         y: Double(point.y) + offset.y / Double(offset.count))
        }
    }

    private static func hasRoad(at point: GridPoint, offsetX: Int, offsetY: Int,
                                roads: Set<GridPoint>) -> Bool {
        var adjacent = point
        adjacent.x += offsetX
        adjacent.y += offsetY
        return roads.contains(adjacent)
    }
}
