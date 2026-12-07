import Testing
@testable import GameCore

@Suite struct ResidentMovesTests {
    private func fixture() -> World {
        var w = World(seed: 9)
        w.people[0].wantsOwnHome = true
        w.houses[0].food = 30
        w.houses.append(.init(id: w.nextID, name: "New", position: GridPoint(x: 4, y: 1), food: 0, budget: 0))
        w.nextID += 1
        return w
    }
    @Test func newAdultMovesAtMidnightTakingFoodAndLeavingReserve() {
        let e = GameEngine(world: fixture())
        let id = e.world.people[0].id, destination = e.world.houses[2].id
        e.advance(minutes: Balance.minutesPerDay - 1)
        #expect(e.world.people.first { $0.id == id }?.homeID != destination)
        e.advance(minutes: 1)
        #expect(e.world.people.first { $0.id == id }?.homeID == destination)
        #expect(e.world.houses[2].food == 20)
    }
    @Test func shortfallNeedsKnownPriceAndMoney() {
        var w = fixture(); w.houses[0].food = 15
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[0].id)
        e.world.lastFoodPrice = 10
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[2].id)
        #expect(e.world.houses[0].food == 10 && e.world.houses[0].budget == 50)
        #expect(e.world.houses[2].food == 5 && e.world.houses[2].budget == 150)
    }
    @Test func adultDoesNotLeaveChildWithoutAdult() {
        var w = fixture()
        w.people[1].kind = .child
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[0].id)
    }
    @Test func fullFamilySeeksSpaceWithoutAbandoningChild() {
        var w = fixture(); w.people[0].wantsOwnHome = false
        w.houses[0].level = 3; w.houses[0].food = 35
        w.people.append(.init(id: w.nextID, name: "Kid", sex: .female, kind: .child, homeID: w.houses[0].id, skills: []))
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[2].id)
        #expect(e.world.people[1].homeID == w.houses[0].id)
        #expect(e.world.houses[0].food == 15)
    }
    @Test func rescuesChildOnlyHouse() {
        var w = fixture(); w.people[0].wantsOwnHome = false
        w.people.append(.init(id: w.nextID, name: "Kid", sex: .female, kind: .child, homeID: w.houses[2].id, skills: []))
        w.people[w.people.count - 1].queenTransferred = true
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[2].id)
        e.updateChildSafety(resolveAdoption: true)
        #expect(!e.world.people.last!.isDead)
    }
}
