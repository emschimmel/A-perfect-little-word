import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct MarketInteriorTests {
    @Test func queenAppearsOnlyAtHerSnapshotMarket() throws {
        var snapshot = MockWorldSnapshot.make()
        let id = snapshot.buildings[0].id
        snapshot.buildings[0].type = .market
        snapshot.castle.queenTargetBuildingID = id
        let market = MarketInteriorBuilder(snapshot: snapshot, id: id, style: .lowPoly).build()
        #expect(market.rootNode.childNode(withName: "queen", recursively: true) != nil)
        snapshot.castle.queenTargetBuildingID = snapshot.castle.id
        let empty = MarketInteriorBuilder(snapshot: snapshot, id: id, style: .lowPoly).build()
        #expect(empty.rootNode.childNode(withName: "queen", recursively: true) == nil)
    }
    private func snapshot() throws -> WorldSnapshot {
        var snapshot = MockWorldSnapshot.make()
        snapshot.buildings[0].type = .market
        snapshot.markets = [try JSONDecoder().decode(MarketView.self, from: Data("""
            {"id":101,"buildingID":101,"prices":[{"item":"wood","price":12}],
             "workerIDs":[1,2,1,999],"isOpen":true,"unusedDays":0,
             "stalls":[
               {"index":0,"priorityKind":"food","sellerID":1,"item":"wood","price":12},
               {"index":1,"priorityKind":"wood","sellerID":2,"item":"food","price":15},
               {"index":2,"priorityKind":"stone"}, {"index":3,"priorityKind":"iron"},
               {"index":4},{"index":5},{"index":6},{"index":7},{"index":8},{"index":9}]}
            """.utf8))]
        return snapshot
    }

    @Test func marketSelectionAndSellersAreScopedToTheBuilding() throws {
        let snapshot = try snapshot()
        #expect(MarketInteriorPresentation.marketID(for: "building:101", in: snapshot) == 101)
        #expect(MarketInteriorPresentation.marketID(for: "building:105", in: snapshot) == nil)
        #expect(MarketInteriorPresentation.marketID(for: "house:101", in: snapshot) == nil)
        #expect(MarketInteriorPresentation.marketID(for: "building:not-an-id", in: snapshot) == nil)
        #expect(MarketInteriorPresentation.market(for: 105, in: snapshot) == nil)
        #expect(MarketInteriorPresentation.sellerNames(for: 101, in: snapshot) == ["Tom", "Sara", "#999"])
        #expect(MarketInteriorPresentation.sellerNames(for: 105, in: snapshot).isEmpty)
        #expect(SceneBuilder(snapshot: snapshot, style: .lowPoly).build().rootNode.childNode(withName: "select:building:101", recursively: true) != nil)
    }

    @Test func tenStallsUseSnapshotOccupancyAndDistinctPrioritySigns() throws {
        var snapshot = try snapshot()
        snapshot.workers[0].position = nil
        snapshot.workers[0].insideBuildingID = 101
        for style in VisualStyle.allCases {
            let scene = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: style).build()
            for i in 0..<10 {
                let state = i < 2 ? "occupied" : "empty"
                #expect(scene.rootNode.childNode(withName: "stall:\(i):\(state)", recursively: true) != nil)
            }
            for kind in MarketInteriorPresentation.priority {
                #expect(scene.rootNode.childNode(withName: "sign:\(kind.rawValue)", recursively: true) != nil)
                #expect(scene.rootNode.childNode(withName: "prioritySymbol:\(kind.rawValue)", recursively: true) != nil)
            }
            let free = scene.rootNode.childNodes.flatMap(\.childNodes).filter { $0.name == "sign:free" }
            #expect(free.count == 6)
            #expect(scene.rootNode.childNode(withName: "mapCamera", recursively: false)?.camera?.usesOrthographicProjection == true)
            let foodPriority = try #require(scene.rootNode.childNode(withName: "stall:0:occupied", recursively: true))
            #expect(foodPriority.childNode(withName: "seller:1", recursively: true) != nil)
            #expect(foodPriority.childNode(withName: "goods:wood", recursively: true) != nil)
            #expect(foodPriority.childNode(withName: "goods:food", recursively: true) == nil)
        }
    }

    @Test func sceneUsesNightLightingAndDoesNotInventEmptyMarket() throws {
        var snapshot = try snapshot()
        snapshot.dayProgress = 0.5
        let day = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: .lowPoly).build()
        snapshot.dayProgress = 0
        let night = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: .lowPoly).build()
        #expect(day.rootNode.childNode(withName: "nightLight", recursively: true) == nil)
        #expect(night.rootNode.childNode(withName: "nightLight", recursively: true) != nil)
        #expect((day.background.contents as? NSColor) != (night.background.contents as? NSColor))
        snapshot.markets = []
        let unknown = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: .lowPoly).build()
        #expect(unknown.rootNode.childNode(withName: "stall:0:unknown", recursively: true) != nil)
        #expect(MarketInteriorPresentation.market(for: 101, in: snapshot) == nil)
    }

    @Test func assignedSellerIsNotAutomaticallyPresent() throws {
        var snapshot = try snapshot()
        snapshot.workers[0].position = snapshot.buildings[0].position
        snapshot.workers[0].insideBuildingID = nil
        let away = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: .lowPoly).build()
        #expect(away.rootNode.childNode(withName: "seller:1", recursively: true) == nil)
        snapshot.workers[0].position = nil
        snapshot.workers[0].insideBuildingID = 101
        let present = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: .lowPoly).build()
        #expect(present.rootNode.childNode(withName: "seller:1", recursively: true) != nil)
        snapshot.workers[0].isDead = true
        let dead = MarketInteriorBuilder(snapshot: snapshot, id: 101, style: .lowPoly).build()
        #expect(dead.rootNode.childNode(withName: "seller:1", recursively: true) == nil)
    }
}
