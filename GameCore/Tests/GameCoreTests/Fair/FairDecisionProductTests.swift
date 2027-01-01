import Foundation
import Testing
@testable import GameCore

@Suite struct FairDecisionProductTests {
    private func world(residents count: Int, day: Int = 61, minute: Int = 0) -> World {
        var world = World(seed: 731)
        world.day = day
        world.minute = minute
        while world.people.filter({ !$0.isDead }).count < count {
            var person = world.people[0]
            person.id = world.nextID
            world.nextID += 1
            person.position = nil
            person.journey = nil
            person.job = nil
            person.isDead = false
            world.people.append(person)
        }
        return world
    }

    @Test func fairIsSkippedBelowMinimumAndHeldAtMinimum() throws {
        let skippedEngine = GameEngine(world: world(residents: Balance.fairMinimumResidents - 1))
        let skipped = skippedEngine.snapshot.fair
        #expect(skipped?.isFairWeek == false)
        #expect(skipped?.isOpen == false)
        #expect(skipped?.editionStartDays.isEmpty == true)
        #expect(skipped?.residentCount == Balance.fairMinimumResidents - 1)
        #expect(skipped?.daysUntilNextEdition == Balance.daysPerSeason * 4)
        #expect(skippedEngine.world.fairState?.decision(for: 61)?.held == false)

        let heldEngine = GameEngine(world: world(residents: Balance.fairMinimumResidents))
        #expect(heldEngine.snapshot.fair?.isFairWeek == true)
        #expect(heldEngine.snapshot.fair?.editionStartDays == [61])
        #expect(heldEngine.snapshot.fair?.daysUntilNextEdition == 0)
        #expect(heldEngine.world.fairState?.decision(for: 61)?.held == true)
    }

    @Test func eastStallOpensAboveThresholdAndResetsNextFairDay() throws {
        let world = world(residents: Balance.fairMinimumResidents, minute: Balance.fairOpenMinute)
        let engine = GameEngine(world: world)
        let site = try #require(engine.world.fairSiteReservation)
        let cells = try #require(site.cells)
        let inside = Array(cells).sorted { $0.y == $1.y ? $0.x < $1.x : $0.y < $1.y }.first!
        for index in engine.world.people.indices.prefix(Balance.fairSecondStallVisitorThreshold + 1) {
            engine.world.people[index].position = inside
        }
        engine.world.updateFairSecondStallOpening(site: site)
        let east = try #require(engine.snapshot.fair?.foodStalls?.first { $0.side == .east })
        #expect(east.isOpen == true)
        for index in engine.world.people.indices { engine.world.people[index].position = nil }
        engine.world.updateFairSecondStallOpening(site: site)
        #expect(engine.snapshot.fair?.foodStalls?.first { $0.side == .east }?.isOpen == true)

        engine.world.day += 1
        engine.world.minute = Balance.fairOpenMinute
        for index in engine.world.people.indices {
            engine.world.people[index].position = index < Balance.fairSecondStallVisitorThreshold
                ? inside : nil
        }
        engine.world.updateFairSecondStallOpening(site: site)
        let nextDayEast = try #require(engine.snapshot.fair?.foodStalls?.first { $0.side == .east })
        #expect(engine.world.fairState?.secondStallOpenedDay == 61)
        #expect(nextDayEast.isOpen == false)
    }

    @Test func closedEastStallCannotServeOrPayReplacement() throws {
        let engine = GameEngine(world: world(residents: Balance.fairMinimumResidents, minute: Balance.fairOpenMinute))
        _ = try engine.recordLocalFairVisitorAdmission().get()
        let wallet = engine.world.fairState?.wallet
        let spent = engine.world.queenSpent
        let sales = engine.snapshot.fair?.statistics?.foodStalls
        #expect(throws: FairFoodServiceError.fairClosed) {
            try engine.recordLocalFairFoodPortion(.east).get()
        }
        #expect(engine.world.fairState?.wallet == wallet)
        #expect(engine.world.queenSpent == spent)
        #expect(engine.snapshot.fair?.statistics?.foodStalls == sales)
        #expect(engine.snapshot.fair?.foodStalls?.first { $0.side == .east }?.isStaffed == false)
    }

    @Test func newStallProductsAreSeededAndPreserveChosenProducts() throws {
        let products = (1...16).map { seed in
            GameEngine(seed: UInt64(seed)).snapshot.fair!.stallProducts!
        }
        #expect(Set(products.compactMap { $0.first(where: { $0.side == .west })?.product.rawValue }).count > 1)
        #expect(GameEngine(seed: 8).snapshot.fair?.stallProducts == GameEngine(seed: 8).snapshot.fair?.stallProducts)

        let engine = GameEngine(world: world(residents: Balance.fairMinimumResidents, day: 60))
        try engine.setFairFoodStallProduct(side: .west, product: .iceCream).get()
        engine.world.day = 61
        engine.reconcileFairCalendar()
        #expect(engine.world.fairState?.foodStalls != nil)
        #expect(engine.snapshot.fair?.stallProducts?.first { $0.side == .west }?.product == .iceCream)
        let saved = try JSONEncoder().encode(engine.world)
        let restored = try JSONDecoder().decode(World.self, from: saved)
        #expect(restored.fairState?.stallProducts[.west] == .iceCream)
        #expect(restored.fairState?.stallProducts[.east] == engine.world.fairState?.stallProducts[.east])
    }

    @Test func oldWorldWithoutProductsKeepsLegacyDefaults() throws {
        let engine = GameEngine(world: World(seed: 8))
        let saved = try JSONEncoder().encode(engine.world)
        var legacy = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        var fair = try #require(legacy["fairState"] as? [String: Any])
        fair.removeValue(forKey: "stallProducts")
        legacy["fairState"] = fair
        let oldData = try JSONSerialization.data(withJSONObject: legacy)
        let oldWorld = try JSONDecoder().decode(World.self, from: oldData)
        #expect(oldWorld.fairState?.stallProducts[.west] == .popcorn)
        #expect(oldWorld.fairState?.stallProducts[.east] == .fries)
    }
}
