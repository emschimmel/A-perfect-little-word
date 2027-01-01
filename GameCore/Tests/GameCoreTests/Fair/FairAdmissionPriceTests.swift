import Foundation
import Testing
@testable import GameCore

@Suite struct FairAdmissionPriceTests {
    private func openFair() -> GameEngine {
        var world = World(seed: 2)
        world.day = 61
        world.minute = Balance.fairOpenMinute
        while world.livingResidentCount < Balance.fairMinimumResidents {
            var person = world.people[0]
            person.id = world.nextID
            world.nextID += 1
            person.isDead = false
            person.position = nil
            person.journey = nil
            person.job = nil
            world.people.append(person)
        }
        return GameEngine(world: world)
    }

    @Test func validatesAndPersistsPriceWithLegacyDefault() throws {
        let engine = openFair()
        let initial = engine.fairAdmissionPrice
        #expect(engine.fairAdmissionPriceRange == 0...1_000)
        #expect(throws: FairAdmissionPriceError.invalidPrice) { try engine.setFairAdmissionPrice(-1).get() }
        #expect(throws: FairAdmissionPriceError.invalidPrice) { try engine.setFairAdmissionPrice(1_001).get() }
        #expect(engine.fairAdmissionPrice == initial)
        try engine.setFairAdmissionPrice(0).get()
        try engine.setFairAdmissionPrice(1_000).get()
        let saved = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        #expect(restored.fairAdmissionPrice == 1_000)
        var object = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        var fair = try #require(object["fairState"] as? [String: Any])
        fair.removeValue(forKey: "admissionPrice")
        object["fairState"] = fair
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.fairState?.admissionPrice == Balance.fairAdmissionPrice)
    }

    @Test func priceChangesOnlyAffectNewLocalAndRemoteAdmissions() throws {
        let engine = openFair()
        try engine.setFairAdmissionPrice(17).get()
        let initial = try #require(engine.world.fairState?.wallet)
        #expect(try engine.recordLocalFairVisitorAdmission().get() == .charged)
        let first = UUID()
        #expect(try engine.recordRemoteFairVisitorAdmission(playerID: "one", requestID: first, day: 61).get() == .charged)
        try engine.setFairAdmissionPrice(53).get()
        #expect(try engine.recordLocalFairVisitorAdmission().get() == .alreadyPaid)
        #expect(try engine.recordRemoteFairVisitorAdmission(playerID: "one", requestID: UUID(), day: 61).get() == .alreadyPaid)
        #expect(try engine.recordRemoteFairVisitorAdmission(playerID: "two", requestID: UUID(), day: 61).get() == .charged)
        #expect(engine.world.fairState?.wallet == initial + 17 + 17 + 53)
        try engine.setFairAdmissionPrice(0).get()
        #expect(try engine.recordRemoteFairVisitorAdmission(playerID: "free", requestID: UUID(), day: 61).get() == .charged)
        #expect(engine.world.fairState?.wallet == initial + 17 + 17 + 53)
    }

    @Test func residentReadmissionDoesNotChargeAgain() throws {
        let engine = openFair()
        let site = try #require(engine.world.fairSiteReservation)
        let position = try #require(site.residentStallPath(for: .west)?.last)
        let adult = engine.world.people[0].id
        let houseID = try #require(engine.world.people[0].homeID)
        let house = try #require(engine.world.houses.firstIndex { $0.id == houseID })
        engine.world.people[0].position = position
        engine.world.people[0].journey = nil
        engine.world.people[0].residentBusTrip = nil
        engine.world.houses[house].budget = 1_000
        engine.world.houses[house].food = 1_000
        try engine.setFairAdmissionPrice(25).get()
        try engine.recordFairResidentArrival(adultID: adult, childIDs: []).get()
        #expect(engine.world.houses[house].budget == 975)
        let wallet = try #require(engine.world.fairState?.wallet)
        try engine.setFairAdmissionPrice(55).get()
        try engine.recordFairResidentArrival(adultID: adult, childIDs: []).get()
        #expect(engine.world.houses[house].budget == 975)
        #expect(engine.world.fairState?.wallet == wallet)
        let secondIndex = try #require(engine.world.people.indices.first {
            engine.world.people[$0].homeID != nil && engine.world.people[$0].homeID != houseID
        })
        let secondID = engine.world.people[secondIndex].id
        let secondHome = try #require(engine.world.people[secondIndex].homeID)
        let secondHouse = try #require(engine.world.houses.firstIndex { $0.id == secondHome })
        engine.world.people[secondIndex].position = position
        engine.world.people[secondIndex].journey = nil
        engine.world.people[secondIndex].residentBusTrip = nil
        engine.world.houses[secondHouse].budget = 1_000
        engine.world.houses[secondHouse].food = 1_000
        try engine.recordFairResidentArrival(adultID: secondID, childIDs: []).get()
        #expect(engine.world.houses[secondHouse].budget == 945)
        #expect(engine.world.fairState?.wallet == wallet + 55)
    }
}

