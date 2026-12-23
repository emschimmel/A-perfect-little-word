import Foundation
import Testing
@testable import GameCore

@Suite struct VillageBalanceBenchmarks {
    private struct Outcome: Sendable {
        let world: World
        let starterHouseIDs: Set<ID>
        let farmWorkDaysByID: [ID: Set<Int>]
        let settingsValid: Bool
    }

    private final class OutcomeBox: @unchecked Sendable {
        private let condition = NSCondition()
        private var value: Outcome?

        func store(_ outcome: Outcome) {
            condition.lock()
            value = outcome
            condition.signal()
            condition.unlock()
        }

        func wait() -> Outcome {
            condition.lock()
            defer { condition.unlock() }
            while true {
                if let value { return value }
                condition.wait()
            }
        }
    }

    struct Scenario: Sendable, CustomStringConvertible {
        let risk: Int
        let seed: UInt64
        var description: String { "risk=\(risk), seed=\(seed)" }
        var birthDeadline: Int { risk == 3 ? 50 : 30 }
        var birthMinimum: Int { risk == 0 ? 1 : 2 }
        var survivalDeadline: Int { risk == 0 ? 80 : (risk == 3 ? 50 : 20) }
        var homeDeadline: Int { risk == 0 ? 60 : (risk == 3 ? 50 : 40) }
        var finalDay: Int { max(survivalDeadline, homeDeadline) }
    }

    @Test func low101() throws { try run(.init(risk: 0, seed: 101)) }
    @Test func low102() throws { try run(.init(risk: 0, seed: 102)) }
    @Test func low103() throws { try run(.init(risk: 0, seed: 103)) }
    @Test func low104() throws { try run(.init(risk: 0, seed: 104)) }
    @Test func low105() throws { try run(.init(risk: 0, seed: 105)) }
    @Test func medium101() throws { try run(.init(risk: 3, seed: 101)) }
    @Test func medium102() throws { try run(.init(risk: 3, seed: 102)) }
    @Test func medium103() throws { try run(.init(risk: 3, seed: 103)) }
    @Test func medium104() throws { try run(.init(risk: 3, seed: 104)) }
    @Test func medium105() throws { try run(.init(risk: 3, seed: 105)) }
    @Test func high101() throws { try run(.init(risk: 6, seed: 101)) }
    @Test func high102() throws { try run(.init(risk: 6, seed: 102)) }
    @Test func high103() throws { try run(.init(risk: 6, seed: 103)) }
    @Test func high104() throws { try run(.init(risk: 6, seed: 104)) }
    @Test func high105() throws { try run(.init(risk: 6, seed: 105)) }

    private func run(_ scenario: Scenario) throws {
        let box = OutcomeBox()
        // The minute engine's debug work planner needs more stack than a Swift
        // Testing cooperative worker provides; each village still runs separately.
        let worker = Thread {
            box.store(Self.simulate(scenario))
        }
        worker.stackSize = 8 * 1024 * 1024
        worker.start()
        let outcome = box.wait()
        let world = outcome.world
        let starterHouseIDs = outcome.starterHouseIDs
        #expect(outcome.settingsValid, "\(scenario): household settings did not remain at the scenario risk")

        let events = world.events
        func id(_ event: GameEventView, _ key: String) -> ID? {
            event.facts.first(where: { $0.key == key })?.entityID
        }
        func occurred(_ first: GameEventView, before second: GameEventView) -> Bool {
            (first.day, first.minuteOfDay, first.id) < (second.day, second.minuteOfDay, second.id)
        }
        let farmWorkedThreeDaysByDay20 = events.contains { event in
            guard event.kind == .buildingCompleted, event.day <= 20,
                  let farmID = id(event, "building"),
                  event.facts.contains(where: {
                      $0.key == "buildingType" &&
                          ($0.text == BuildingType.farmPlants.rawValue || $0.text == BuildingType.farmAnimals.rawValue)
                  }) else { return false }
            return (outcome.farmWorkDaysByID[farmID]?.count ?? 0) >= 3
        }
        let births = events.filter { $0.kind == .birth && $0.day <= scenario.birthDeadline }
        let deaths = events.filter { $0.kind == .villagerDeath && $0.day <= scenario.survivalDeadline }
        let completed = events.filter { $0.kind == .buildingCompleted && $0.day <= 60 }
        let houses = completed.filter {
            $0.facts.contains { $0.key == "buildingType" && $0.text == BuildingType.house.rawValue } &&
                id($0, "building").map { !starterHouseIDs.contains($0) } == true
        }
        let grownAndMoved = events.contains { adult in
            guard adult.kind == .adulthood, adult.day <= scenario.homeDeadline,
                  let person = id(adult, "subject"),
                  events.contains(where: { $0.kind == .birth && id($0, "subject") == person }) else { return false }
            return events.contains { move in
                guard move.kind == .move, move.day <= scenario.homeDeadline,
                      id(move, "subject") == person, let destination = id(move, "to"),
                      occurred(adult, before: move) else { return false }
                return houses.contains {
                    id($0, "building") == destination && occurred($0, before: move)
                }
            }
        }
        print("BALANCE \(scenario) reachedDay=\(world.day) births=\(births.count) deaths=\(deaths.count) completed=\(completed.count) grownMoved=\(grownAndMoved) farmThreeDays=\(farmWorkedThreeDaysByDay20) failure=\(world.failure ?? "none")")
        #expect(world.failure == nil, "\(scenario): simulation failure")
        #expect(!world.gameOver, "\(scenario): game over before completion")
        #expect(world.day > scenario.finalDay, "\(scenario): did not reach the deadline")
        #expect(births.count >= scenario.birthMinimum, "\(scenario): insufficient births by day \(scenario.birthDeadline)")
        #expect(deaths.isEmpty, "\(scenario): deaths by day \(scenario.survivalDeadline)")
        if scenario.risk == 0 {
            #expect(completed.count >= 2, "\(scenario): fewer than two new buildings by day 60")
        }
        #expect(grownAndMoved, "\(scenario): no child grew up and moved into a newly built house by day \(scenario.homeDeadline)")
        #expect(farmWorkedThreeDaysByDay20, "\(scenario): no newly built farm worked on three different days by day 20")
    }

    private static func simulate(_ scenario: Scenario) -> Outcome {
        let engine = GameEngine(seed: scenario.seed)
        engine.setQueenStrictness(.friendly)
        let immigrationSet = engine.setImmigrationEnabled(false)
        let generalRiskSet = engine.setGeneralRisk(scenario.risk)
        var settingsValid = immigrationSet && generalRiskSet
        let starterHouseIDs = Set(engine.world.houses.map(\.id))
        var farmWorkDaysByID: [ID: Set<Int>] = [:]
        for day in 1...scenario.finalDay {
            for house in engine.world.houses {
                let applied = engine.setHouseholdRisk(houseID: house.id, scenario.risk)
                settingsValid = applied && settingsValid
            }
            engine.advance(minutes: Balance.dinnerMinute)
            if day <= 20 {
                for farm in engine.world.buildings where
                    (farm.type == .farmPlants || farm.type == .farmAnimals) && farm.farmWorkedDay == day {
                    farmWorkDaysByID[farm.id, default: []].insert(day)
                }
            }
            engine.advance(minutes: Balance.minutesPerDay - Balance.dinnerMinute)
            settingsValid = engine.world.houses.allSatisfy {
                ($0.riskLevel ?? 0) == scenario.risk
            } && settingsValid
            if engine.world.failure != nil || engine.world.gameOver { break }
        }
        return Outcome(world: engine.world, starterHouseIDs: starterHouseIDs,
                       farmWorkDaysByID: farmWorkDaysByID, settingsValid: settingsValid)
    }
}
