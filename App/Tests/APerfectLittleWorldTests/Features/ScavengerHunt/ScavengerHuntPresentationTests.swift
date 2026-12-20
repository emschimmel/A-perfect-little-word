import Testing
import SceneKit
@testable import GameCore
@testable import APerfectLittleWorld

struct ScavengerHuntPresentationTests {
    @Test
    func searchCatalogIsCompleteUniqueAndLocalized() throws {
        let presentations = ScavengerSearchPresentationCatalog.presentations
        #expect(presentations.count == 30)
        #expect(Set(presentations.map(\.kindKey)).count == presentations.count)
        #expect(Set(presentations.map(\.displayKey)).count == presentations.count)

        for language in AppLocalization.availableLanguages {
            for presentation in presentations {
                #expect(AppLocalization.string(presentation.displayKey, language: language)
                    != presentation.displayKey)
            }
        }

        for presentation in presentations {
            let item = ScavengerSearchItemState(
                id: 700, kindKey: presentation.kindKey,
                position: GridPoint(x: 3, y: -2), buildingID: nil,
                isCollected: false
            )
            let marker = ScavengerSearchPresentationCatalog.marker(for: item)
            #expect(marker.name == "scavengerSearchItem:700")
            #expect(!marker.childNodes.isEmpty)
            #expect(marker.childNodes.allSatisfy { $0.geometry != nil })
        }
    }

    @Test
    func outdoorSceneShowsOnlyAvailableOutdoorSearchItems() throws {
        var snapshot = MockWorldSnapshot.make()
        let outsideID: ID = 701
        let interiorID: ID = 702
        let collectedID: ID = 703
        snapshot.scavengerHunt = ScavengerHuntDayState(
            day: snapshot.day,
            quests: [],
            searchItems: [
                .init(id: outsideID, kindKey: ScavengerSearchPresentationCatalog.redCone.rawValue,
                      position: GridPoint(x: 3, y: -2), buildingID: nil, isCollected: false),
                .init(id: interiorID, kindKey: ScavengerSearchPresentationCatalog.cupcake.rawValue,
                      position: GridPoint(x: 1, y: 2), buildingID: 1, isCollected: false, floor: 0),
                .init(id: collectedID, kindKey: ScavengerSearchPresentationCatalog.star.rawValue,
                      position: GridPoint(x: -1, y: 2), buildingID: nil, isCollected: true)
            ],
            generationBlockers: []
        )

        let root = SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode
        let outside = try #require(
            root.childNode(withName: "scavengerSearchItem:\(outsideID)", recursively: false)
        )
        #expect(outside.position.x == 3)
        #expect(outside.position.z == -2)
        #expect(root.childNode(withName: "scavengerSearchItem:\(interiorID)", recursively: true) == nil)
        #expect(root.childNode(withName: "scavengerSearchItem:\(collectedID)", recursively: true) == nil)
    }

    @Test
    func houseInteriorShowsOnlyAvailableItemsForItsFloor() throws {
        var snapshot = MockWorldSnapshot.make()
        let firstFloorID: ID = 711
        let secondFloorID: ID = 712
        let otherHouseID: ID = 713
        let collectedID: ID = 714
        snapshot.scavengerHunt = ScavengerHuntDayState(
            day: snapshot.day,
            quests: [],
            searchItems: [
                .init(id: firstFloorID, kindKey: ScavengerSearchPresentationCatalog.gift.rawValue,
                      position: GridPoint(x: -2, y: 1), buildingID: 1, isCollected: false, floor: 0),
                .init(id: secondFloorID, kindKey: ScavengerSearchPresentationCatalog.penguin.rawValue,
                      position: GridPoint(x: 2, y: -1), buildingID: 1, isCollected: false, floor: 1),
                .init(id: otherHouseID, kindKey: ScavengerSearchPresentationCatalog.ghost.rawValue,
                      position: GridPoint(x: 0, y: 2), buildingID: 2, isCollected: false, floor: 0),
                .init(id: collectedID, kindKey: ScavengerSearchPresentationCatalog.owl.rawValue,
                      position: GridPoint(x: 1, y: 1), buildingID: 1, isCollected: true, floor: 0)
            ],
            generationBlockers: []
        )

        let root = BuildingInteriorBuilder(snapshot: snapshot, id: 1, isSchool: false,
                                           floor: 0, style: .lowPoly).build().rootNode
        let marker = try #require(
            root.childNode(withName: "scavengerSearchItem:\(firstFloorID)", recursively: false)
        )
        #expect(marker.position.x == -2)
        #expect(marker.position.z == 1)
        #expect(root.childNode(withName: "scavengerSearchItem:\(secondFloorID)", recursively: true) == nil)
        #expect(root.childNode(withName: "scavengerSearchItem:\(otherHouseID)", recursively: true) == nil)
        #expect(root.childNode(withName: "scavengerSearchItem:\(collectedID)", recursively: true) == nil)
    }
}
