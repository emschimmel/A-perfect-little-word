import GameCore
import SceneKit
import Testing
@testable import APerfectLittleWorld

struct ExteriorWallFinishTests {
    @Test @MainActor
    func workplaceAndCoopFacadesKeepWindowsAndUseTheirMaterial() throws {
        let cases: [(BuildingType, String)] = [
            (.woodGathererOffice, "exteriorWoodSeam"), (.woodWorker, "exteriorWoodSeam"),
            (.chickenCoop, "exteriorWoodSeam"),
            (.stoneGathererOffice, "exteriorBrickMortar"), (.stoneMasonry, "exteriorBrickMortar"),
            (.ironGathererOffice, "exteriorIronSeam"), (.forge, "exteriorIronSeam")
        ]
        for (type, seamName) in cases {
            var snapshot = GameEngine(seed: 12).snapshot
            snapshot.buildings[0].type = type
            let id = snapshot.buildings[0].id
            let root = SceneBuilder(snapshot: snapshot, style: .realistic).build().rootNode
            let building = try #require(root.childNode(withName: "select:building:\(id)", recursively: false))
            for side in 0..<4 {
                let facade = try #require(building.childNode(withName: "windowedFacade:\(side)", recursively: true))
                #expect(facade.childNode(withName: "window", recursively: false) != nil)
                let walls = facade.childNodes.filter { $0.geometry is SCNBox && $0.name == nil }
                #expect(!walls.isEmpty)
                #expect(walls.allSatisfy { $0.childNode(withName: seamName, recursively: false) != nil })
                for wall in walls {
                    let wallBounds = wall.boundingBox
                    for seam in wall.childNodes where seam.name == seamName {
                        let seamBounds = seam.boundingBox
                        let min = seam.convertPosition(seamBounds.min, to: wall)
                        let max = seam.convertPosition(seamBounds.max, to: wall)
                        #expect(min.x >= wallBounds.min.x - 0.0001)
                        #expect(max.x <= wallBounds.max.x + 0.0001)
                        #expect(min.y >= wallBounds.min.y - 0.0001)
                        #expect(max.y <= wallBounds.max.y + 0.0001)
                    }
                }
            }
        }
    }

    @Test @MainActor
    func ordinarySchoolDoesNotGetWorkplaceSeams() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        snapshot.buildings[0].type = .school
        let id = snapshot.buildings[0].id
        let root = SceneBuilder(snapshot: snapshot, style: .realistic).build().rootNode
        let building = try #require(root.childNode(withName: "select:building:\(id)", recursively: false))
        for name in ["exteriorWoodSeam", "exteriorBrickMortar", "exteriorIronSeam"] {
            #expect(building.childNode(withName: name, recursively: true) == nil)
        }
    }

    @Test @MainActor
    func exteriorFinishSurvivesEveryVisualStyle() throws {
        var snapshot = GameEngine(seed: 12).snapshot
        snapshot.buildings[0].type = .forge
        snapshot.buildings[0].appearance.wallColorHex = "#5683aa"
        let id = snapshot.buildings[0].id
        for style in [VisualStyle.lowPoly, .realistic, .cartoon] {
            let root = SceneBuilder(snapshot: snapshot, style: style).build().rootNode
            let building = try #require(root.childNode(withName: "select:building:\(id)", recursively: false))
            for side in 0..<4 {
                let facade = try #require(building.childNode(withName: "windowedFacade:\(side)", recursively: true))
                #expect(facade.childNode(withName: "window", recursively: false) != nil)
                #expect(facade.childNode(withName: "exteriorIronSeam", recursively: true) != nil)
            }
        }
    }
}
