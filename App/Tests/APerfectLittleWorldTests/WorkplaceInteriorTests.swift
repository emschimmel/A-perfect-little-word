import Foundation
import Testing
import SceneKit
import GameCore
@testable import APerfectLittleWorld

struct WorkplaceInteriorTests {
    @Test func visitingQueenIsVisibleAtFarmDestination() {
        var snapshot = MockWorldSnapshot.make()
        let id = snapshot.buildings[0].id
        snapshot.castle.queenPosition = nil
        snapshot.castle.queenTargetBuildingID = id
        for type in [BuildingType.farmPlants, .farmAnimals] {
            snapshot.buildings[0].type = type
            let destination = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: type == .farmAnimals, style: .lowPoly).build()
            #expect(destination.rootNode.childNode(withName: "queen", recursively: true) != nil)
            snapshot.castle.queenTargetBuildingID = nil
            let absent = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: type == .farmAnimals, style: .lowPoly).build()
            #expect(absent.rootNode.childNode(withName: "queen", recursively: true) == nil)
            snapshot.castle.queenTargetBuildingID = id
        }
    }

    @Test func visitingQueenAppearsOnlyInHerCurrentInterior() {
        var snapshot = MockWorldSnapshot.make()
        let id = snapshot.buildings[0].id
        snapshot.buildings[0].type = .woodGathererOffice
        snapshot.castle.queenTargetBuildingID = id
        let workplace = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(workplace.rootNode.childNode(withName: "queen", recursively: true) != nil)
        let house = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: false, floor: 0, style: .lowPoly).build()
        #expect(house.rootNode.childNode(withName: "queen", recursively: true) != nil)
        let upstairs = BuildingInteriorBuilder(snapshot: snapshot, id: id, isSchool: false, floor: 1, style: .lowPoly).build()
        #expect(upstairs.rootNode.childNode(withName: "queen", recursively: true) == nil)
        snapshot.castle.queenTargetBuildingID = nil
        let absent = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(absent.rootNode.childNode(withName: "queen", recursively: true) == nil)
    }

    @Test func everyWorkplaceHasMatchingFixturesAndFixedCamera() {
        var snapshot = MockWorldSnapshot.make()
        let id = snapshot.buildings[0].id
        let cases: [(BuildingType, String)] = [
            (.woodGathererOffice, "officeTool:woodGathererOffice"), (.ironGathererOffice, "officeTool:ironGathererOffice"),
            (.stoneGathererOffice, "officeTool:stoneGathererOffice"), (.huntingOffice, "officeTool:huntingOffice"),
            (.woodWorker, "chairInProgress"), (.stoneMasonry, "kiln"), (.forge, "anvil"),
            (.farmPlants, "cropRow"), (.farmAnimals, "barnExterior"), (.chickenCoop, "nest:3")
        ]
        for (type, feature) in cases {
            snapshot.buildings[0].type = type
            for style in VisualStyle.allCases {
                let scene = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: style).build()
                #expect(scene.rootNode.childNode(withName: feature, recursively: true) != nil)
                #expect(scene.rootNode.childNode(withName: "mapCamera", recursively: false)?.camera?.usesOrthographicProjection == true)
            }
        }
        snapshot.buildings[0].type = .farmAnimals
        let barn = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: true, style: .lowPoly).build()
        #expect(barn.rootNode.childNode(withName: "stableDivider", recursively: true) != nil)
        #expect(barn.rootNode.childNode(withName: "feedTrough", recursively: true) != nil)
        #expect(barn.rootNode.childNode(withName: "select:barn:outside", recursively: true) != nil)
        let pasture = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(pasture.rootNode.childNode(withName: "select:barn:inside", recursively: true) != nil)
    }

    @Test func coopOnlyShowsBirdsLocatedInsideThatCoop() throws {
        var snapshot = GameEngine(seed: 42).snapshot
        let coop = try #require(snapshot.coops.first)
        let id = coop.buildingID
        let building = try #require(snapshot.buildings.first { $0.id == id })
        let rooster = try #require(coop.animals.first { $0.isRooster })
        let roosterID = try #require(rooster.id)
        let expected = try coop.animals.map { "bird:\(try #require($0.id))" }
        #expect(snapshot.animals.allSatisfy { !expected.contains("bird:\($0.id)") })
        let night = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(night.rootNode.childNodes.compactMap(\.name).filter { $0.hasPrefix("bird:") } == expected)
        #expect(night.rootNode.childNode(withName: "roosterComb", recursively: true) != nil)

        var bird = try #require(snapshot.animals.first)
        bird.id = roosterID; bird.kind = .rooster; bird.position = building.position
        snapshot.animals.append(bird)
        let outside = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(outside.rootNode.childNodes.compactMap(\.name).filter { $0.hasPrefix("bird:") } ==
                expected.filter { $0 != "bird:\(roosterID)" })
        snapshot.animals.removeLast()
        let roosterIndex = try #require(coop.animals.firstIndex { $0.id == roosterID })
        snapshot.coops[0].animals[roosterIndex].id = 0
        let unknown = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(unknown.rootNode.childNodes.compactMap(\.name).filter { $0.hasPrefix("bird:") } ==
                expected.filter { $0 != "bird:\(roosterID)" })
    }

    @Test func treasuryDrawsChestsPileAndTwentyLooseCoins() throws {
        var snapshot = MockWorldSnapshot.make()
        let treasuryIndex = try #require(snapshot.castle.rooms.firstIndex { $0.room == .treasury })
        for count in [2, 3, 15, 20] {
            snapshot.castle.rooms[treasuryIndex].chestCount = count
            let scene = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: .treasury).build()
            let chests = scene.rootNode.childNodes.filter { $0.name == "treasuryChest" }
            #expect(chests.count == min(count, 15))
            #expect(chests.allSatisfy { $0.childNodes.count >= 5 })
            #expect(scene.rootNode.childNode(withName: "treasuryCoinPile", recursively: true)?.childNodes.count == 30)
            #expect(scene.rootNode.childNode(withName: "treasuryLooseCoins", recursively: true)?.childNodes.count == 20)
        }
    }

    @Test func castleQueenAndLightsFollowSnapshot() {
        var snapshot = MockWorldSnapshot.make()
        snapshot.dayProgress = 0.5
        let day = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: snapshot.castle.queenRoom).build()
        #expect(day.rootNode.childNode(withName: "queen", recursively: true) != nil)
        #expect(day.rootNode.childNode(withName: "nightLight", recursively: true) == nil)
        snapshot.dayProgress = 0
        snapshot.castle.queenTargetBuildingID = snapshot.buildings[0].id
        let night = CastleInteriorBuilder(snapshot: snapshot, style: .lowPoly, room: snapshot.castle.queenRoom).build()
        #expect(night.rootNode.childNode(withName: "queen", recursively: true) == nil)
        #expect(night.rootNode.childNode(withName: "nightLight", recursively: true) != nil)
    }

    @Test func lightsAndOccupantsFollowSnapshot() {
        var snapshot = MockWorldSnapshot.make()
        let id = snapshot.buildings[0].id
        snapshot.workers[0].position = nil; snapshot.workers[0].insideBuildingID = id
        snapshot.workers[1].insideBuildingID = id; snapshot.workers[1].isDead = true
        snapshot.dayProgress = 0.5
        let day = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(day.rootNode.childNode(withName: "occupant:\(snapshot.workers[0].id)", recursively: true) != nil)
        #expect(day.rootNode.childNode(withName: "occupant:\(snapshot.workers[1].id)", recursively: true) == nil)
        #expect(day.rootNode.childNode(withName: "nightLight", recursively: true) == nil)
        snapshot.dayProgress = 0
        let night = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(night.rootNode.childNode(withName: "nightLight", recursively: true) != nil)
        snapshot.workers[0].position = snapshot.buildings[0].position
        let outside = WorkplaceInteriorBuilder(snapshot: snapshot, id: id, barn: false, style: .lowPoly).build()
        #expect(outside.rootNode.childNode(withName: "occupant:\(snapshot.workers[0].id)", recursively: true) == nil)
    }

    @Test func castleExteriorAndAnimalsUseSnapshot() throws {
        var snapshot = MockWorldSnapshot.make()
        let castle = CastleExteriorBuilder(snapshot: snapshot, style: .lowPoly).build()
        #expect(castle.rootNode.childNode(withName: "select:__castle__", recursively: true) != nil)
        #expect(castle.rootNode.childNode(withName: "mapCamera", recursively: false)?.camera?.orthographicScale == 2)
        let animal = try #require(snapshot.animals.first)
        let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        let node = try #require(scene.rootNode.childNode(withName: "animalID:\(animal.id)", recursively: true))
        #expect(node.childNode(withName: "animalTail", recursively: true) != nil)
        #expect(node.childNode(withName: "animalEye", recursively: true) != nil)
        snapshot.animals[0].position = nil
        let absent = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
        #expect(absent.rootNode.childNode(withName: "animalID:\(animal.id)", recursively: true) == nil)
    }

    @Test func allAnimalsHaveDistinctFeaturesAndUseSuppliedStepTimes() throws {
        var snapshot = MockWorldSnapshot.make()
        let source = try #require(snapshot.animals.first)
        for kind in [AnimalKind.cat, .mouse, .hen, .chick, .rooster] {
            var animal = source; animal.kind = kind; snapshot.animals = [animal]
            let scene = SceneBuilder(snapshot: snapshot, style: .lowPoly).build()
            let node = try #require(scene.rootNode.childNode(withName: "animalID:\(animal.id)", recursively: true))
            #expect(node.childNode(withName: "animal:\(kind.rawValue)", recursively: true) != nil)
            if kind == .cat || kind == .mouse {
                #expect(node.childNode(withName: "animalTail", recursively: true) != nil)
            } else {
                #expect(node.childNode(withName: "birdWing", recursively: true) != nil)
                #expect((node.childNode(withName: "roosterComb", recursively: true) != nil) == (kind == .rooster))
            }
        }
        let start = snapshot.roads[0], end = snapshot.roads[1]
        let pose = WorkerRouteInterpolator.position(route: [start, end], progress: 0, stepMinutes: [4],
            elapsedRealSeconds: 2 * 300.0 / 1440, speed: 1, isPaused: false, isDelayed: false)
        #expect(pose?.x == (Double(start.x) + Double(end.x)) / 2)
        #expect(pose?.y == (Double(start.y) + Double(end.y)) / 2)
    }

    @Test func marketLookupUsesMatchingMarketAndFallback() throws {
        var snapshot = MockWorldSnapshot.make()
        let data = Data("""
        {"id":99,"buildingID":99,"prices":[],"workerIDs":[],"isOpen":true,"unusedDays":0,"stalls":[]}
        """.utf8)
        let first = try JSONDecoder().decode(MarketView.self, from: data)
        var second = first; second.id = 100; second.buildingID = 100
        snapshot.markets = [first, second]
        #expect(MarketInteriorPresentation.market(for: 100, in: snapshot)?.id == 100)
        #expect(MarketInteriorPresentation.market(for: 101, in: snapshot) == nil)
    }
}
