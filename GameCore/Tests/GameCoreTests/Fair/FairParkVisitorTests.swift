import Foundation
import Testing
@testable import GameCore

@Suite struct FairParkVisitorTests {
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

    @Test func dailyAdmissionCountsOnceAndNextEditionResets() throws {
        let engine = openFair()
        #expect(engine.snapshot.fair?.parkVisitorsThisEdition == 0)
        #expect(engine.snapshot.fair?.parkVisitorsTotal == 0)
        try engine.setFairAdmissionPrice(0).get()
        _ = try engine.recordLocalFairVisitorAdmission().get()
        _ = try engine.recordLocalFairVisitorAdmission().get()
        let request = UUID()
        _ = try engine.recordRemoteFairVisitorAdmission(playerID: "remote", requestID: request, day: 61).get()
        _ = try engine.recordRemoteFairVisitorAdmission(playerID: "remote", requestID: request, day: 61).get()
        _ = try engine.recordRemoteFairVisitorAdmission(playerID: "remote", requestID: UUID(), day: 61).get()
        #expect(engine.snapshot.fair?.parkVisitorsThisEdition == 2)
        #expect(engine.snapshot.fair?.parkVisitorsTotal == 2)
        let saved = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        _ = try restored.recordLocalFairVisitorAdmission().get()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == 2)
        restored.world.day = 62
        _ = try restored.recordLocalFairVisitorAdmission().get()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == 3)
        restored.world.day = 141
        restored.reconcileFairCalendar()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == 0)
        #expect(restored.snapshot.fair?.parkVisitorsTotal == 3)
        _ = try restored.recordLocalFairVisitorAdmission().get()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == 1)
        #expect(restored.snapshot.fair?.parkVisitorsTotal == 4)
    }

    @Test func residentsCountPerPersonAndNotOnReadmission() throws {
        let engine = openFair()
        let site = try #require(engine.world.fairSiteReservation)
        let position = try #require(site.residentStallPath(for: .west)?.last)
        let adult = engine.world.people[0].id
        let homeID = try #require(engine.world.people[0].homeID)
        let childIndex = try #require(engine.world.people.indices.first { $0 != 0 && engine.world.people[$0].homeID == homeID })
        let child = engine.world.people[childIndex].id
        let house = try #require(engine.world.houses.firstIndex { $0.id == homeID })
        engine.world.people[childIndex].kind = .child
        engine.world.houses[house].budget = 1_000
        engine.world.houses[house].food = 1_000
        for index in [0, childIndex] {
            engine.world.people[index].position = position
            engine.world.people[index].journey = nil
            engine.world.people[index].residentBusTrip = nil
        }
        try engine.setFairAdmissionPrice(0).get()
        try engine.recordFairResidentArrival(adultID: adult, childIDs: [child]).get()
        try engine.recordFairResidentArrival(adultID: adult, childIDs: [child]).get()
        #expect(engine.snapshot.fair?.parkVisitorsThisEdition == 2)
        #expect(engine.snapshot.fair?.parkVisitorsTotal == 2)
    }

    @Test func legacyUnknownNeverBecomesInventedTotal() throws {
        let engine = openFair()
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var fair = try #require(json["fairState"] as? [String: Any])
        fair.removeValue(forKey: "parkVisitorCounts")
        json["fairState"] = fair
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: json))
        let restored = GameEngine(world: old)
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == nil)
        #expect(restored.snapshot.fair?.parkVisitorsTotal == nil)
        _ = try restored.recordLocalFairVisitorAdmission().get()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == nil)
        restored.world.day = 141
        restored.reconcileFairCalendar()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == 0)
        #expect(restored.snapshot.fair?.parkVisitorsTotal == nil)
        _ = try restored.recordLocalFairVisitorAdmission().get()
        #expect(restored.snapshot.fair?.parkVisitorsThisEdition == 1)
        #expect(restored.snapshot.fair?.parkVisitorsTotal == nil)
        let reload = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(restored.world)))
        #expect(reload.snapshot.fair?.parkVisitorsThisEdition == 1)
        #expect(reload.snapshot.fair?.parkVisitorsTotal == nil)
    }
}
