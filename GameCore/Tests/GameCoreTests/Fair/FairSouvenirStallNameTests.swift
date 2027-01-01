import Foundation
import Testing
@testable import GameCore

@Suite struct FairSouvenirStallNameTests {
    @Test func namePersistsAndDoesNotChangeOtherFairState() throws {
        let engine = GameEngine(world: World(seed: 2))
        #expect(engine.snapshot.fair?.souvenirStallName == nil)
        try engine.setFairStallName("Feest 42!", for: .west).get()
        let prices = engine.fairSouvenirPrices
        let beforeSales = engine.snapshot.fair?.souvenirSales
        try engine.setFairSouvenirStallName("Feest 42!").get()
        #expect(engine.snapshot.fair?.souvenirStallName == "Feest 42!")
        #expect(engine.snapshot.fair?.stallNames?[.west] == "Feest 42!")
        #expect(engine.fairSouvenirPrices == prices)
        #expect(engine.snapshot.fair?.souvenirSales == beforeSales)
        let data = try JSONEncoder().encode(engine.world)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: data))
        #expect(restored.snapshot.fair?.souvenirStallName == "Feest 42!")
        let snapshot = try JSONDecoder().decode(WorldSnapshot.self, from: JSONEncoder().encode(restored.snapshot))
        #expect(snapshot.fair?.souvenirStallName == "Feest 42!")
    }

    @Test func validatesNameAndReadsLegacySave() throws {
        let engine = GameEngine(world: World(seed: 2))
        try engine.setFairSouvenirStallName("Valid").get()
        for invalid in ["", "  ", String(repeating: "x", count: Balance.nameMaximumLength + 1)] {
            #expect(throws: FairStallNameError.invalidName) { try engine.setFairSouvenirStallName(invalid).get() }
            #expect(engine.snapshot.fair?.souvenirStallName == "Valid")
        }
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(engine.world)) as? [String: Any])
        var fair = try #require(object["fairState"] as? [String: Any])
        fair["souvenirStallName"] = "  "
        object["fairState"] = fair
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        }
        fair.removeValue(forKey: "souvenirStallName")
        object["fairState"] = fair
        let old = try JSONDecoder().decode(World.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(GameEngine(world: old).snapshot.fair?.souvenirStallName == nil)
    }
}
