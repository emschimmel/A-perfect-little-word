import Foundation
import Testing
@testable import GameCore

@Suite struct TemporaryFairRideProbe {
    @Test func startsGuardsCountsAndSaves() throws {
        var source = World(seed: 42)
        source.day = 3 * Balance.daysPerSeason + 1
        source.minute = Balance.fairOpenMinute
        let engine = GameEngine(world: source)
        let initialID = engine.world.nextID
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(engine.world)
        #expect(throws: FairWalkRideStartError.admissionRequired) {
            try engine.recordLocalFairRideStart(.rollerCoaster).get()
        }
        #expect(try encoder.encode(engine.world) == before)
        #expect(engine.recordLocalFairVisitorAdmission() == .success(.charged))
        var noEdition = engine.world
        noEdition.fairState?.editionStatistics = []
        let missing = GameEngine(projecting: noEdition)
        #expect(throws: FairWalkRideStartError.missingEdition) {
            try missing.recordLocalFairRideStart(.rollerCoaster).get()
        }
        try engine.recordLocalFairRideStart(.rollerCoaster).get()
        try engine.recordLocalFairRideStart(.rollerCoaster).get()
        try engine.recordLocalFairRideStart(.carousel).get()
        let ids = try #require(engine.world.fairState?.attractionIDs)
        #expect(ids.rollerCoaster == initialID && ids.carousel == initialID + 1)
        #expect(engine.world.nextID == initialID + 2)
        #expect(engine.world.fairState?.totalAttractionVisits(id: ids.rollerCoaster) == 2)
        #expect(engine.world.fairState?.totalAttractionVisits(id: ids.carousel) == 1)

        let saved = try encoder.encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        try restored.recordLocalFairRideStart(.carousel).get()
        #expect(restored.world.nextID == initialID + 2)
        #expect(restored.world.fairState?.attractionIDs?.carousel == ids.carousel)
        #expect(restored.world.fairState?.totalAttractionVisits(id: ids.carousel) == 2)
        restored.world.minute = Balance.fairCloseMinute
        #expect(throws: FairWalkRideStartError.fairClosed) {
            try restored.recordLocalFairRideStart(.carousel).get()
        }
        restored.world.minute = Balance.fairOpenMinute
        let point = try #require(restored.world.fairSiteReservation?.origin)
        restored.world.roads.append(point)
        #expect(throws: FairWalkRideStartError.siteUnavailable) {
            try restored.recordLocalFairRideStart(.carousel).get()
        }
        restored.world.simulationError = "probe"
        #expect(throws: FairWalkRideStartError.simulationFailed) {
            try restored.recordLocalFairRideStart(.carousel).get()
        }
        restored.world.gameOver = true
        #expect(throws: FairWalkRideStartError.gameOver) {
            try restored.recordLocalFairRideStart(.carousel).get()
        }

        let exhausted = GameEngine(world: source)
        #expect(exhausted.recordLocalFairVisitorAdmission() == .success(.charged))
        exhausted.world.nextID = ID.max - 1
        #expect(throws: FairWalkRideStartError.idExhausted) {
            try exhausted.recordLocalFairRideStart(.carousel).get()
        }
        #expect(exhausted.world.fairState?.attractionIDs == nil)

        var json = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        var fair = try #require(json["fairState"] as? [String: Any])
        var editions = try #require(fair["editionStatistics"] as? [[String: Any]])
        var counts = try #require(editions[0]["attractionVisits"] as? [[String: Any]])
        counts[0]["value"] = Int.max
        editions[0]["attractionVisits"] = counts
        fair["editionStatistics"] = editions
        json["fairState"] = fair
        let full = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: json))
        let overflow = GameEngine(world: full)
        let beforeOverflow = try encoder.encode(overflow.world)
        #expect(throws: FairWalkRideStartError.countOverflow) {
            try overflow.recordLocalFairRideStart(.rollerCoaster).get()
        }
        #expect(try encoder.encode(overflow.world) == beforeOverflow)

        let nextEdition = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
        nextEdition.world.day += 4 * Balance.daysPerSeason
        nextEdition.reconcileFairCalendar()
        nextEdition.reconcileFairSite()
        #expect(nextEdition.recordLocalFairVisitorAdmission() == .success(.charged))
        try nextEdition.recordLocalFairRideStart(.rollerCoaster).get()
        #expect(nextEdition.world.fairState?.attractionIDs?.rollerCoaster == ids.rollerCoaster)
        #expect(nextEdition.world.fairState?.totalAttractionVisits(id: ids.rollerCoaster) == 3)

        let nextData = try encoder.encode(nextEdition.world)
        var aggregateJSON = try #require(JSONSerialization.jsonObject(with: nextData) as? [String: Any])
        var aggregateFair = try #require(aggregateJSON["fairState"] as? [String: Any])
        var aggregateEditions = try #require(aggregateFair["editionStatistics"] as? [[String: Any]])
        var firstCounts = try #require(aggregateEditions[0]["attractionVisits"] as? [[String: Any]])
        firstCounts[0]["value"] = Int.max - 1
        aggregateEditions[0]["attractionVisits"] = firstCounts
        aggregateFair["editionStatistics"] = aggregateEditions
        aggregateJSON["fairState"] = aggregateFair
        let aggregateWorld = try JSONDecoder().decode(World.self,
            from: JSONSerialization.data(withJSONObject: aggregateJSON))
        let aggregateEngine = GameEngine(world: aggregateWorld)
        #expect(throws: FairWalkRideStartError.countOverflow) {
            try aggregateEngine.recordLocalFairRideStart(.rollerCoaster).get()
        }

        var legacyJSON = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        var legacyFair = try #require(legacyJSON["fairState"] as? [String: Any])
        legacyFair.removeValue(forKey: "attractionIDs")
        legacyJSON["fairState"] = legacyFair
        let legacyWithCounts = try JSONDecoder().decode(World.self,
            from: JSONSerialization.data(withJSONObject: legacyJSON))
        let legacyEngine = GameEngine(world: legacyWithCounts)
        try legacyEngine.recordLocalFairRideStart(.rollerCoaster).get()
        #expect(legacyEngine.world.fairState?.totalAttractionVisits(id: ids.rollerCoaster) == 2)
        #expect(legacyEngine.world.fairState?.attractionIDs?.rollerCoaster == initialID + 2)

        fair.removeValue(forKey: "attractionIDs")
        fair.removeValue(forKey: "sitePlan")
        fair["editionStatistics"] = []
        fair["editionStartDays"] = []
        json["fairState"] = fair
        let legacy = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.fairState?.attractionIDs == nil)
    }
}
