import Foundation
import Testing
@testable import GameCore

/// D-865/D-893/K-37: the solo fair site lies south of the station, is larger
/// than six house tiles and every occupied house reaches it over the grid
/// without multiplayer rails.
struct FairSiteAccessTests {
    @Test(arguments: [1, 2, 3, 5, 8, 13] as [UInt64])
    func soloSiteIsSouthOfStationAndReachableFromEveryHome(seed: UInt64) throws {
        var world = World(seed: seed)
        world.day = 3 * Balance.daysPerSeason + 1
        world.minute = Balance.fairOpenMinute
        addFairEligibleResidents(&world)
        let engine = GameEngine(world: world)
        let site = try #require(engine.world.fairSiteReservation)
        let station = try #require(engine.world.trainStation)
        #expect(site.origin.y >= station.position.y + 3)
        #expect(try #require(site.cells).count >= 6)
        let occupied = Set(engine.world.people.filter { !$0.isDead }.compactMap(\.homeID))
        let homes = engine.world.houses.filter { occupied.contains($0.id) }
        try #require(!homes.isEmpty)
        for home in homes {
            #expect(engine.fairResidentRoute(from: home.position, site: site) != nil,
                    "house \(home.id) cannot reach the fair site")
        }
    }
}
