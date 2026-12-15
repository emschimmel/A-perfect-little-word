import Foundation
import Testing
@testable import GameCore

struct SnapshotDetailDataTests {
    @Test func newWorldReportsKnownZerosForDetailData() {
        let snapshot = World(seed: 123).snapshot()

        #expect(snapshot.houses.allSatisfy {
            $0.catCount == 1 && $0.catNames?.count == 1 && $0.occupiedDays == 0 &&
                $0.emptyDays == nil && $0.collectedToday == []
        })
        #expect(snapshot.workers.allSatisfy {
            $0.earnedToday == 0 && $0.earnedYesterday == nil && $0.productionToday == []
        })
        #expect(snapshot.coops.allSatisfy {
            $0.eggsLaidToday == 0 && $0.eggsIncubating == 0 && $0.animals.allSatisfy { $0.id != nil }
        })
    }

    @Test func snapshotAggregatesSalesProductionCatsAndBuildingUse() throws {
        var world = World(seed: 124)
        let house = try #require(world.houses.first)
        let residentIndices = world.people.indices.filter { world.people[$0].homeID == house.id }
        let first = try #require(residentIndices.first)
        let second = try #require(residentIndices.dropFirst().first)
        let office = try #require(world.buildings.first { $0.type == .woodGathererOffice })

        world.cats = [
            .init(id: world.nextID, name: "Mino", homeID: house.id, position: house.position),
        ]
        world.people[first].job = .init(kind: .wood, buildingID: office.id, skill: 10)
        world.people[first].workedToday = true
        let engine = GameEngine(world: world)
        engine.recordSellerEarnings(sellerID: world.people[first].id, amount: 12)
        engine.recordDailyProduction(for: first, resource: .wood, amount: 3)
        engine.recordDailyProduction(for: first, resource: .wood, amount: 2)
        engine.recordDailyProduction(for: second, resource: .iron, amount: 4)
        engine.finishBuildingUseDay()

        let snapshot = engine.snapshot
        let houseView = try #require(snapshot.houses.first { $0.id == house.id })
        let workerView = try #require(snapshot.workers.first { $0.id == world.people[first].id })
        let buildingView = try #require(snapshot.buildings.first { $0.id == office.id })
        #expect(houseView.catCount == 1 && houseView.catNames == ["Mino"])
        #expect(houseView.collectedToday == [
            ResourceAmount(resource: .wood, amount: 5),
            ResourceAmount(resource: .iron, amount: 4),
        ])
        #expect(workerView.earnedToday == 12)
        #expect(workerView.productionToday == [ResourceAmount(resource: .wood, amount: 5)])
        #expect(buildingView.hasWorkedToday == true)
        #expect(buildingView.consecutiveActiveDays == 1)
        #expect(buildingView.consecutiveIdleDays == 0)
        #expect(buildingView.producedToday == [ResourceAmount(resource: .wood, amount: 5)])
    }

    @Test func olderWorldDataIsUnavailableUntilTheNextTrackedDay() throws {
        var object = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(World(seed: 125))) as? [String: Any]
        )
        object.removeValue(forKey: "dailyDataDay")
        object.removeValue(forKey: "workStateDay")
        var people = try #require(object["people"] as? [[String: Any]])
        for index in people.indices {
            people[index].removeValue(forKey: "earnedToday")
            people[index].removeValue(forKey: "earnedYesterday")
            people[index].removeValue(forKey: "productionToday")
            people[index].removeValue(forKey: "schoolAttendedToday")
        }
        object["people"] = people
        var houses = try #require(object["houses"] as? [[String: Any]])
        for index in houses.indices { houses[index].removeValue(forKey: "occupiedSince") }
        object["houses"] = houses
        var buildings = try #require(object["buildings"] as? [[String: Any]])
        for index in buildings.indices {
            buildings[index].removeValue(forKey: "consecutiveIdleDays")
            buildings[index].removeValue(forKey: "consecutiveActiveDays")
        }
        object["buildings"] = buildings

        var legacy = try JSONDecoder().decode(
            World.self, from: JSONSerialization.data(withJSONObject: object)
        )
        let oldSnapshot = legacy.snapshot()
        #expect(oldSnapshot.workers.allSatisfy { $0.earnedToday == nil && $0.productionToday == nil })
        #expect(oldSnapshot.houses.allSatisfy { $0.occupiedDays == nil })
        #expect(oldSnapshot.buildings.allSatisfy {
            $0.hasWorkedToday == nil && $0.consecutiveIdleDays == nil &&
                $0.consecutiveActiveDays == nil && $0.producedToday == nil
        })

        legacy.minute = Balance.minutesPerDay - 1
        let engine = GameEngine(world: legacy)
        let nextDay = engine.advance(minutes: 1)
        #expect(nextDay.day == 2)
        #expect(nextDay.workers.allSatisfy {
            $0.earnedToday == 0 && $0.earnedYesterday == nil && $0.productionToday == []
        })
    }

    @Test func houseAndWorkplaceDurationsFollowTrackedState() throws {
        var world = World(seed: 126)
        let occupied = try #require(world.houses.first)
        let emptyIndex = try #require(world.houses.indices.dropFirst().first)
        world.houses[emptyIndex].vacantSince = 0
        world.houses[emptyIndex].occupiedSince = nil
        for index in world.people.indices where world.people[index].homeID == world.houses[emptyIndex].id {
            world.people[index].homeID = nil
        }
        world.day = 2
        world.dailyDataDay = world.day
        let snapshot = world.snapshot()
        #expect(snapshot.houses.first { $0.id == occupied.id }?.occupiedDays == 1)
        #expect(snapshot.houses.first { $0.id == world.houses[emptyIndex].id }?.emptyDays == 1)

        let office = try #require(world.buildings.first { $0.type == .woodGathererOffice })
        let workerIndex = try #require(world.people.indices.first { world.people[$0].homeID == occupied.id })
        world.people[workerIndex].job = .init(kind: .wood, buildingID: office.id, skill: 10)
        world.people[workerIndex].workedToday = true
        world.workStateDay = world.day
        let engine = GameEngine(world: world)
        engine.finishBuildingUseDay()
        let active = try #require(engine.snapshot.buildings.first { $0.id == office.id })
        #expect(active.hasWorkedToday == true && active.consecutiveActiveDays == 1)

        let index = try #require(engine.world.people.firstIndex { $0.id == world.people[workerIndex].id })
        engine.world.people[index].workedToday = false
        engine.finishBuildingUseDay()
        let idle = try #require(engine.snapshot.buildings.first { $0.id == office.id })
        #expect(idle.hasWorkedToday == false)
        #expect(idle.consecutiveActiveDays == 0 && idle.consecutiveIdleDays == 1)
    }
}
