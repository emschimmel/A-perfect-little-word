import Foundation
import Testing
@testable import GameCore

@Suite struct D427Tests {
    @Test func freeSlotsCountsRemainingCapacity() {
        let w = World(seed: 3)
        let e = GameEngine(world: w)
        let id = w.houses[0].id
        #expect(e.freeSlots(homeID: id) == Balance.houseCapacity(level: w.houses[0].level) - 2)
        #expect(e.freeSlots(homeID: nil) == 0)
    }

    @Test func animalsAppearInSnapshotWithConsistentRouteFields() {
        let e = GameEngine(seed: 12)
        var sawRoute = false
        for _ in 0..<(Balance.minutesPerDay * 2) {
            e.advance(minutes: 1)
            for a in e.snapshot.animals {
                #expect(a.routeStepMinutes.count == max(0, a.route.count - 1))
                #expect(a.routeProgress >= 0 && a.routeProgress < 1)
                if !a.route.isEmpty { sawRoute = true; #expect(a.position == a.route.first) }
            }
        }
        #expect(sawRoute)
        #expect(e.snapshot.animals.contains { $0.kind == .cat })
    }

    @Test func animalRouteHasNoRoadBonusAndKeepsStepLength() throws {
        let e = GameEngine(seed: 4)
        let h = e.world.houses[0].position
        let route = try #require(e.animalRoute(GridPoint(x: h.x + 3, y: h.y + 3), h, prefersHouses: true))
        #expect(abs(route.minutes - route.distance * Balance.walkingMinutesPerHouseWidth) < 1e-9)
    }

    @Test func catsPreferCellsNextToHousesAndOthersAvoidThem() throws {
        let e = GameEngine(seed: 4)
        let a = e.world.houses[0].position, b = e.world.houses[1].position
        let start = GridPoint(x: a.x, y: a.y - 4), end = GridPoint(x: b.x, y: b.y - 4)
        func nextToHouse(_ p: GridPoint) -> Int {
            e.world.houses.filter { abs($0.position.x - p.x) <= 1 && abs($0.position.y - p.y) <= 1 }.isEmpty ? 0 : 1
        }
        let prefer = try #require(e.animalRoute(start, end, prefersHouses: true))
        let avoid = try #require(e.animalRoute(start, end, prefersHouses: false))
        #expect(prefer.points.map(nextToHouse).reduce(0, +) >= avoid.points.map(nextToHouse).reduce(0, +))
    }

    @Test func orphanChickJoinsAHenGroup() {
        var w = World(seed: 6)
        let chickID = w.nextID
        w.coops[0].animals.append(.init(id: chickID, name: "Lone", kind: .chick, motherID: nil))
        var spare = chickID + 1
        while w.coops[0].animals.count < Balance.coopAnimalCapacity {
            w.coops[0].animals.append(.init(id: spare, name: "Hen\(spare)", kind: .hen, motherID: nil)); spare += 1
        }
        let e = GameEngine(world: w)
        e.beginChickenForaging()
        let groups = e.world.coops[0].foragingGroups ?? []
        let group = groups.first { $0.animalIDs.contains(chickID) }
        #expect(group != nil)
        // The chick stays at the position of a hen group (a new group when that one is full).
        #expect(groups.contains { $0.position == group?.position && $0.animalIDs.contains { id in e.world.coops[0].animals.contains { $0.id == id && $0.kind != .chick } } })
    }

    @Test func moversTakeNothingAlong() {
        var w = World(seed: 9)
        w.people[0].wantsOwnHome = true
        w.houses[0].food = 7; w.houses[0].budget = 11
        w.houses[1].food = 5; w.houses[1].budget = 3
        let e = GameEngine(world: w)
        let budgets = e.world.houses.map(\.budget)
        e.resolveAdultMoves()
        #expect(e.world.houses[0].food == 7 && e.world.houses[0].budget == budgets[0])
        #expect(e.world.houses[1].food == 5 && e.world.houses[1].budget == budgets[1])
    }
}
