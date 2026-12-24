import Foundation
import Testing
@testable import GameCore

@Suite struct ResidentMovesTests {
    @Test func immigrantSiblingsCannotMoveIntoSameOtherHouse() throws {
        var world = World(seed: 9)
        let familyHome = world.houses[0].id
        let otherHome = world.houses[1].id
        let first = world.people[0].id, second = world.people[2].id
        world.people[0].immigrantSibling = .init(siblingID: second, familyHomeID: familyHome)
        world.people[2].immigrantSibling = .init(siblingID: first, familyHomeID: familyHome)
        world.people[0].wantsOwnHome = true
        world.houses[1].level = 3
        let engine = GameEngine(world: world)
        #expect(!engine.adultMayMove(engine.world.people[0], to: otherHome))
        #expect(engine.adultMayMove(engine.world.people[0], to: familyHome))
        #expect(engine.setGeneralRisk(6))
        #expect(engine.setHouseholdRisk(houseID: familyHome, 6))
        engine.resolveAdultMoves()
        #expect(engine.world.people[0].homeID == familyHome)
        #expect(engine.world.people[0].wantsOwnHome == true)

        let decoded = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world))
        let restored = GameEngine(world: decoded)
        #expect(!restored.adultMayMove(restored.world.people[0], to: otherHome))
        restored.world.people[2].isDead = true
        #expect(restored.adultMayMove(restored.world.people[0], to: otherHome))
    }

    @Test func immigrantSiblingRestrictionDoesNotAffectOtherFamilies() {
        let world = World(seed: 9)
        let engine = GameEngine(world: world)
        #expect(engine.adultMayMove(engine.world.people[0], to: world.houses[1].id))
    }

    private func fixture() -> World {
        var w = World(seed: 9)
        w.people[0].wantsOwnHome = true
        w.houses[0].food = 300
        w.houses.append(.init(id: w.nextID, name: "New", position: GridPoint(x: 4, y: 1), food: 0, budget: 0))
        w.nextID += 1
        return w
    }
    @Test func newAdultMovesAtMidnightWithFood() {
        let e = GameEngine(world: fixture())
        let id = e.world.people[0].id, destination = e.world.houses[2].id
        e.advance(minutes: Balance.minutesPerDay - 1)
        #expect(e.world.people.first { $0.id == id }?.homeID != destination)
        let sourceFood = e.world.houses[0].food, sourceBudget = e.world.houses[0].budget
        e.advance(minutes: 1)
        #expect(e.world.people.first { $0.id == id }?.homeID == destination)
        #expect(e.world.houses[2].food == 100 && e.world.houses[2].budget == 0)
        #expect(e.world.houses[0].food == sourceFood - 100 && e.world.houses[0].budget == sourceBudget - 1)
        #expect(e.world.houses[2].housingTaxDebt == 1)
    }

    @Test func newAdultWaitsUntilMovingFoodIsAvailable() {
        var w = fixture(); w.houses[0].food = 99
        w.houses[0].foodInventory = FoodInventory(amounts: [
            .init(kind: .eggs, quantity: 95), .init(kind: .bread, quantity: 4)
        ])
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[0].id)
        #expect(e.world.people[0].wantsOwnHome == true)
        #expect(e.world.houses[0].food == 99 && e.world.houses[2].food == 0)
        #expect(e.addFood(1, of: .bread, toHouse: 0))
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[2].id)
        #expect(e.world.houses[0].food == 0 && e.world.houses[0].budget == 198)
        #expect(e.world.houses[2].food == 100 && e.world.houses[2].budget == 0)
        #expect(e.houseFoodInventory(at: 2)?.quantity(of: .eggs) == 95)
        #expect(e.houseFoodInventory(at: 2)?.quantity(of: .bread) == 5)
    }

    @Test func fullRiskyFamilyTransfersChildToOccupiedHomeWithoutExceedingCapacity() {
        var w = World(seed: 9)
        w.houses[0].level = 3; w.houses[1].level = 3
        w.people.append(.init(id: w.nextID, name: "Kid", sex: .female, kind: .child, homeID: w.houses[0].id, skills: []))
        let e = GameEngine(world: w)
        e.resolveFamilyMoves()
        #expect(e.world.people.last?.homeID == w.houses[0].id)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        e.resolveFamilyMoves()
        #expect(e.world.people.last?.homeID == w.houses[1].id)
        #expect(e.world.people.last?.queenTransferred == false)
        #expect(e.world.people.filter { !$0.isDead && $0.homeID == w.houses[1].id }.count == Balance.houseCapacity(level: 3))
        #expect(!e.world.events.contains { $0.kind == .adoption })
        e.resolveFamilyMoves()
        #expect(e.world.people.last?.homeID == w.houses[1].id)
    }

    @Test func familyTransferDoesNotLeaveChildAlone() {
        var w = World(seed: 9)
        w.houses[0].level = 3; w.people[2].isDead = true; w.people[3].isDead = true
        w.people.append(.init(id: w.nextID, name: "Kid", sex: .female, kind: .child, homeID: w.houses[0].id, skills: []))
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        e.resolveFamilyMoves()
        #expect(e.world.people.last?.homeID == w.houses[0].id)
    }

    @Test func riskyNewAdultPrefersAnAvailableOppositeSexPartner() {
        var w = World(seed: 9)
        w.houses[0].level = 3; w.houses[0].food = 100
        var newcomer = w.people[0]
        newcomer.id = w.nextID; w.nextID += 1
        newcomer.wantsOwnHome = true
        w.people.append(newcomer)
        w.houses[1].level = 3
        w.people[2].isDead = true
        w.people[3].sex = .female
        w.houses.append(.init(id: w.nextID, name: "Empty", position: GridPoint(x: 4, y: 1), food: 0, budget: 0))
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        e.resolveAdultMoves()
        #expect(e.world.people.first { $0.id == newcomer.id }?.homeID == w.houses[1].id)
    }

    @Test func newAdultCanMoveToOccupiedHouseAtRisk() {
        var w = World(seed: 9)
        w.people[0].wantsOwnHome = true; w.houses[0].food = 100
        w.houses[1].level = 3
        let e = GameEngine(world: w)
        #expect(e.setGeneralRisk(6)); #expect(e.setHouseholdRisk(houseID: w.houses[0].id, 6))
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[1].id)
        #expect(e.world.people.filter { !$0.isDead && $0.homeID == w.houses[1].id }.count == 3)
    }

    @Test func adultDoesNotLeaveChildWithoutAdult() {
        var w = fixture()
        w.people[1].kind = .child
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[0].id)
    }
    @Test func fullFamilyDoesNotSplitWhenItStillFits() {
        var w = fixture(); w.people[0].wantsOwnHome = false
        w.houses[0].level = 3; w.houses[0].food = 35
        w.people.append(.init(id: w.nextID, name: "Kid", sex: .female, kind: .child, homeID: w.houses[0].id, skills: []))
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[0].id)
        #expect(e.world.people[1].homeID == w.houses[0].id)
        #expect(e.world.houses[0].food == 35)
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
    @Test func childBecomesAdultAndLooksForHomeUntilMidnightMove() throws {
        var w = World(seed: 77)
        w.houses[0].food = 200; w.houses[1].food = 100
        w.people[1].kind = .child
        w.people[1].skills = [.init(skill: .cooking, level: 9)]
        w.people[1].skillExperience = [.init(skill: .cooking, xp: 179)]
        w.houses.append(.init(id: w.nextID, name: "New", position: GridPoint(x: 4, y: 1), food: 0, budget: 0))
        w.nextID += 1
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.schoolEndMinute)
        #expect(e.world.people[1].kind == .adult)
        #expect(e.world.people[1].wantsOwnHome == true)
        #expect(e.world.people[1].homeID == w.houses[0].id)
        e.advance(minutes: Balance.minutesPerDay - e.world.minute)
        #expect(e.world.people[1].homeID == w.houses[2].id)
        #expect(e.world.people[1].wantsOwnHome == false)
    }
    @Test func newAdultWaitsWhenNoVacancyOrChildWouldBeAlone() {
        var w = World(seed: 9)
        w.people[0].wantsOwnHome = true
        let e = GameEngine(world: w)
        e.resolveAdultMoves()
        #expect(e.world.people[0].wantsOwnHome == true)
        e.world.houses.append(.init(id: e.world.nextID, name: "New", position: GridPoint(x: 4, y: 1), food: 0, budget: 0))
        e.world.people[1].kind = .child
        e.resolveAdultMoves()
        #expect(e.world.people[0].homeID == w.houses[0].id)
        #expect(e.world.people[0].wantsOwnHome == true)
    }
}
