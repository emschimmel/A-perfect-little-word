import Foundation
import Testing
import GameCore
@testable import APerfectLittleWorld

struct FeastPresentationTests {
    @Test
    func feastProjectsStallsQueenJesterAndDecorations() throws {
        var snapshot = MockWorldSnapshot.make()
        snapshot.feast = try JSONDecoder().decode(FeastDayView.self, from: Data("""
        {
          "day": 20,
          "ordinaryBusinessesClosed": true,
          "busServiceClosed": true,
          "queenAndJesterAttend": true,
          "residentsCelebrate": true,
          "jesterMakesResidentsExtraCheerful": true,
          "decorationsAndMusicActive": true,
          "stalls": [{
            "id": 900,
            "sellerID": \(snapshot.workers[0].id),
            "isFoodStall": false,
            "restaurantID": null,
            "position": {"x": 20, "y": 20},
            "isStreetLocation": false,
            "item": "wood",
            "remaining": 2,
            "price": 10,
            "foodInventory": null,
            "unsettledCoins": 0
          }],
          "mealPurchases": [],
          "queenPosition": {"x": 21, "y": 20},
          "jesterPosition": {"x": 22, "y": 20}
        }
        """.utf8))

        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode

        #expect(root.childNode(withName: "feastDecorations", recursively: true) != nil)
        #expect(root.childNode(withName: "feastStall:900", recursively: true) != nil)
        #expect(root.childNode(withName: "queen", recursively: true) != nil)
        #expect(root.childNode(withName: "feastJester", recursively: true) != nil)
    }

    @MainActor
    @Test
    func feastStartedEventIsTranslatedInEveryBundledLanguage() {
        let languages = AppLocalization.availableLanguages
        #expect(Set(languages.map(\.rawValue)) == Set(["de", "en", "es", "fr", "it", "ja", "nl"]))
        for language in languages {
            let text = AppLocalization.string("feastStarted", language: language)
            #expect(!text.isEmpty && text != "feastStarted")
        }
    }
}
