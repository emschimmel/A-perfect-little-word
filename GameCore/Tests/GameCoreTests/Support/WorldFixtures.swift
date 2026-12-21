import Foundation
import Testing
@testable import GameCore

/// Shared world builders for the visitor order and commerce characterization
/// suites. They keep the same setup as the inline fixtures they replace.

/// A starter world with one resident already out at `minute` on a work trip.
func interruptedHomeWorld(kind: World.WorkKind, seed: UInt64 = 42) throws -> World {
    var world = World(seed: seed)
    world.minute = 600
    let home = try #require(world.houses.first { $0.id == world.people[0].homeID })
    world.people[0].position = GridPoint(x: home.position.x + 1, y: home.position.y)
    world.people[0].job = .init(kind: kind, buildingID: nil, skill: 10)
    return world
}

/// A starter world with one resident selling a wooden stall at the market.
func marketVisitorWorld(seed: UInt64 = 42) throws -> World {
    var world = World(seed: seed)
    world.minute = 600
    let market = try #require(world.buildings.first { $0.type == .market })
    let home = try #require(world.people[0].homeID)
    world.people[0].position = market.position
    world.people[0].job = .init(kind: .market, buildingID: market.id, skill: 10)
    world.marketDays = [.init(buildingID: market.id, closeMinute: 900, offers: [
        .init(sellerID: world.people[0].id, houseID: home, resource: .wood,
              remaining: 2, price: 11, stall: 0)
    ], queenArrival: nil, queenReturn: nil)]
    return world
}
