import Foundation
import Testing
@testable import GameCore

@Suite struct WorkDayTests {
    @Test func experiencedAdultsCompareTheirTradeWithCookingStudy() throws {
        var observed = false
        for seed in 1...20 {
            var world = World(seed: UInt64(seed))
            world.firstMarketEligibleDay = nil
            for h in world.houses.indices {
                world.houses[h].food = 1_000
                world.houses[h].level = 10
                world.houses[h].budget = h == 0 ? 0 : 1_000
            }
            world.people[0].skills = [.init(skill: .teaching, level: 20)]
            for i in [2, 3] {
                world.people[i].skills = [.init(skill: .woodGathering, level: 8),
                                          .init(skill: .cooking, level: 1)]
            }
            let replay = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world)))
            let engine = GameEngine(world: world)
            engine.assignJobs()
            replay.assignJobs()
            #expect(engine.world.people.map(\.job?.studySkill) == replay.world.people.map(\.job?.studySkill))
            for person in engine.world.people[2...3]
                where person.job?.kind == .student && person.educationPlan?.interest == .household {
                observed = true
                #expect(person.job?.studySkill == .woodGathering)
            }
            if observed {
                for i in [2, 3] {
                    world.people[i].skills = [.init(skill: .woodGathering, level: 1),
                                              .init(skill: .cooking, level: 8)]
                }
                let cooking = GameEngine(world: world)
                cooking.assignJobs()
                let students = cooking.world.people[2...3].filter {
                    $0.job?.kind == .student && $0.educationPlan?.interest == .household
                }
                #expect(!students.isEmpty)
                #expect(students.allSatisfy { $0.job?.studySkill == .cooking })
                break
            }
        }
        #expect(observed)
    }

    @Test func assignmentTravelAndDeliveries() {
        var world = World(seed: 12)
        world.firstMarketEligibleDay = nil
        world.buildings.removeAll { $0.type == .market }
        for h in world.houses.indices {
            let members = world.people.filter { !$0.isDead && $0.homeID == world.houses[h].id }.count
            world.houses[h].budget = members * Balance.restaurantMealPricePerPerson - 1
        }
        for (type, position) in [
            (BuildingType.ironGathererOffice, GridPoint(x: 11, y: 11)),
            (.stoneGathererOffice, GridPoint(x: 14, y: 11)),
            (.huntingOffice, GridPoint(x: 15, y: 12))
        ] {
            if let index = world.buildings.firstIndex(where: { $0.type == type }) {
                world.buildings[index].position = position
            }
        }
        world.people[0].skills = [.init(skill: .woodGathering, level: 2)]
        world.people[1].skills = [.init(skill: .ironGathering, level: 2)]
        world.people[2].skills = [.init(skill: .stoneGathering, level: 2)]
        world.people[3].skills = [.init(skill: .hunting, level: 2)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.breakfastMinute)
        let foodAfterBreakfast = engine.world.houses.reduce(0) { $0 + $1.food }
        #expect(engine.snapshot.workers.filter { $0.workplaceID != nil }.count == 4)
        #expect(engine.snapshot.buildings.filter { $0.status == .active }.count == 4)
        engine.advance(minutes: Balance.departureMinute - Balance.breakfastMinute + 1)
        #expect(engine.snapshot.workers.contains { $0.position != nil && $0.destination != nil })
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        let houses = engine.world.houses
        #expect(houses.reduce(0) { $0 + $1.wood } > 0)
        #expect(houses.reduce(0) { $0 + $1.iron } > 0)
        #expect(houses.reduce(0) { $0 + $1.stone } > 0)
        #expect(houses.reduce(0) { $0 + $1.food } > foodAfterBreakfast)
        #expect(engine.snapshot.resourceTotals.first { $0.resource == .wood }?.amount == houses.reduce(0) { $0 + $1.wood })
    }

    @Test func dayEndReplenishmentAndMidTravelRestore() throws {
        let first = GameEngine(seed: 19)
        first.advance(minutes: Balance.departureMinute + 2)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(first.world)))
        first.advance(minutes: 200)
        for _ in 0..<200 { restored.advance(minutes: 1) }
        let a = first.world, b = restored.world
        #expect(a.gatherables.map(\.id) == b.gatherables.map(\.id))
        #expect(a.houses.map(\.food) == b.houses.map(\.food))
        #expect(a.houses.map(\.wood) == b.houses.map(\.wood))
        #expect(a.rng == b.rng)
        first.advance(minutes: Balance.minutesPerDay - first.world.minute)
        #expect(first.world.gatherables.allSatisfy { $0.id < first.world.nextID })
        for kind in WorkRules.ObjectKind.allCases {
            #expect(first.world.gatherables.filter { $0.kind == kind }.count <= Balance.maximumObjectsPerKind)
        }
    }

    @Test func craftAndFarmUseInputsAndDelivery() {
        var world = World(seed: 5)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.buildings = []
        world.gatherables = []
        world.people[0].skills = [SkillLevel(skill: .woodWorking, level: 1)]
        world.people[1].skills = [SkillLevel(skill: .farming, level: 1)]
        world.people[2].isDead = true
        world.people[3].isDead = true
        world.houses[0].level = 3
        world.houses[0].wood = 10
        world.buildings = [
            World.Building(id: world.nextID, name: "Mill", type: .woodWorker, position: GridPoint(x: 4, y: 1)),
            World.Building(id: world.nextID + 1, name: "Farm", type: .farmPlants, position: GridPoint(x: 5, y: 1))
        ]
        world.nextID += 2
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.breakfastMinute)
        #expect(engine.world.houses[0].wood == 0)
        #expect(engine.world.people[0].job?.kind == .craftWood)
        #expect(engine.world.people[1].job?.kind == .farm)
        engine.advance(minutes: Balance.dinnerMinute - Balance.breakfastMinute)
        #expect(engine.world.houses[0].goods == 10)
        #expect(engine.world.buildings.first { $0.type == .farmPlants }?.farmProductionAmount == 70)
        #expect(engine.world.houses[0].food == 30 - 20 + 70)
    }

    @Test func wagePriorityAndFullPortions() {
        var world = World(seed: 5)
        for i in world.houses.indices { world.houses[i].food = 30 } // fixture: independent of the D-429 start food
        world.queenFood = 20
        world.people[0].job = World.Job(kind: .teacher, buildingID: nil, skill: 0)
        world.people[0].workedToday = true
        let engine = GameEngine(world: world)
        engine.payWagesAndQueenDinner()
        #expect(engine.world.houses[0].food == 45)
        #expect(engine.world.queenFood == 0)
        world.strictness = .veryStrict
        let strict = GameEngine(world: world)
        strict.payWagesAndQueenDinner()
        #expect(strict.world.houses[0].food == 30)
        #expect(strict.world.queenFood == 10)
    }
    @Test func hungryHouseholdDoesNotStudyAndSeeksFood() {
        var world = World(seed: 88)
        world.firstMarketEligibleDay = nil
        world.houses[0].food = 100; world.houses[1].food = 10
        world.people[2].skills = [SkillLevel(skill: .farming, level: 1)]
        world.people[3].kind = .child
        let engine = GameEngine(world: world)
        engine.assignJobs()
        #expect(engine.world.people[2].job?.kind == .plant)
        #expect(engine.world.people[3].job?.kind != .student)
    }

    @Test func hungryHunterDoesNotSellMaterialsInsteadOfProducingFood() {
        var world = World(seed: 88)
        world.firstMarketEligibleDay = nil
        world.buildings.append(.init(id: world.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        world.houses[0].food = 0; world.houses[1].food = 0
        world.houses[0].iron = 100
        world.people[0].skills = [.init(skill: .hunting, level: 10)]
        world.people[1].kind = .child
        // Keep this assignment-only fixture within the ordinary commute window.
        if let h = world.buildings.firstIndex(where: { $0.type == .huntingOffice }) {
            world.buildings[h].position = GridPoint(x: 11, y: 11)
        }
        let engine = GameEngine(world: world)
        engine.assignJobs()
        #expect(engine.world.people[0].job?.kind == .hunting)
    }



    @Test func adultLearningDoesNotEmitAdulthood() throws {
        var world = World(seed: 88)
        world.houses[1].level = 3
        world.generalRiskLevel = 6; world.houses[1].riskLevel = 6
        world.buildings.append(.init(id: world.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        world.nextID += 1
        world.houses[0].food = 100; world.houses[1].food = 100
        world.people[0].skills = [.init(skill: .teaching, level: 1), .init(skill: .stoneWorking, level: 6), .init(skill: .farming, level: 1)]
        world.people[1].skills = [.init(skill: .stoneWorking, level: 6)]
        for i in [2, 3] {
            world.people[i].skills = [.init(skill: .stoneWorking, level: 0), .init(skill: .farming, level: 1)]
            world.people[i].schoolProgress = []
        }
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.breakfastMinute)
        let learner = try #require(engine.world.people.first { $0.job?.studySkill == .stoneWorking })
        let learnerIndex = try #require(engine.world.people.firstIndex { $0.id == learner.id })
        let skillIndex = try #require(engine.world.people[learnerIndex].skills.firstIndex { $0.skill == .stoneWorking })
        engine.world.people[learnerIndex].skills[skillIndex].level = 9
        engine.world.people[learnerIndex].schoolProgress = [
            .init(skill: .stoneWorking, progress: Balance.schoolProgressPerLevel - 1)
        ]
        engine.advance(minutes: Balance.schoolEndMinute - engine.world.minute)
        let student = try #require(engine.world.people.first { $0.id == learner.id })
        #expect(engine.world.failure == nil)
        #expect(engine.skill(student, .stoneWorking) >= 10)
        #expect(!engine.world.events.contains { $0.kind == .adulthood })
        #expect(!(engine.snapshot.school?.playgroundIDs.contains(learner.id) ?? false))
        let levels = engine.world.events.filter { $0.kind == .skillLevelUp && $0.facts.contains { $0.key == "subject" && $0.entityID == learner.id } }.compactMap { $0.facts.first { $0.key == "level" }?.number }
        #expect(levels == [10])
    }

    @Test func teacherAndPupilAttendAndWageIsPaid() throws {
        var world = World(seed: 77)
        for i in world.houses.indices {
            world.houses[i].food = 30
            world.houses[i].foodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: 30)])
        }
        world.queenFoodInventory = FoodInventory(amounts: [.init(kind: .bread, quantity: world.queenFood)])
        world.people[1].kind = .child
        // Keep this existing wood-learning check focused under D-735.
        world.people[1].skills = [SkillLevel(skill: .woodGathering, level: 3),
                                  SkillLevel(skill: .cooking, level: 4)]
        let engine = GameEngine(world: world)
        engine.advance(minutes: Balance.workStartMinute + 5)
        #expect(engine.snapshot.school?.isInSession == true)
        #expect(engine.snapshot.workers.contains { $0.activity == .studying })
        engine.advance(minutes: Balance.schoolEndMinute - engine.world.minute)
        #expect(engine.world.people[1].skills.first?.level == 3)
        let progress = try #require(engine.world.people[1].skillExperience?.first { $0.skill == .woodGathering })
        let lessons = try #require(engine.world.people[1].schoolLessonAttendance)
        let earned = lessons.filter { $0.pupilID == engine.world.people[1].id && $0.studySkill == .woodGathering }
            .reduce(0.0) { result, lesson in
                let rate = Double(Balance.schoolProgressPerLevel + lesson.teacherSkill +
                                  Balance.schoolProgressPerBuildingLevel * (lesson.schoolLevel - 1))
                return result + Balance.residentFullDayXP * rate / Double(Balance.schoolProgressPerLevel) *
                    lesson.minutes / Double(Balance.schoolEndMinute - Balance.workStartMinute)
            }
        #expect(earned > 0)
        #expect(abs(progress.xp - earned) < 1e-8)
        #expect(engine.world.people[0].workedToday)
        let childID = world.people[1].id
        #expect(engine.snapshot.school?.playgroundIDs == [childID])
        #expect(engine.snapshot.workers.first { $0.id == childID }?.activity == .playing)
        let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(engine.world)))
        #expect(restored.snapshot.school?.playgroundIDs == [childID])
        engine.advance(minutes: Balance.dinnerMinute - engine.world.minute)
        restored.advance(minutes: Balance.dinnerMinute - restored.world.minute)
        #expect(engine.snapshot.school?.playgroundIDs.isEmpty == true)
        #expect(engine.world.people[1].position == nil)
        #expect(engine.world.people[1].journey == nil)
        #expect(engine.world.people[1].skills.first?.level == 3)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(try encoder.encode(engine.world) == encoder.encode(restored.world))
        let houseID = world.houses[0].id
        #expect(engine.world.foodWagePaidIDs?.contains(world.people[0].id) == true)
        #expect(engine.world.foodWageCredits?.first { $0.houseID == houseID }?.amount == Balance.foodWage)
        #expect(engine.world.queenFood == 65)
    }

    @Test func upgradeHouseholdStudiesStoneWorkingAtSchool() throws {
        var w = World(seed: 55)
        for i in w.houses.indices { w.houses[i].level = 3; w.houses[i].riskLevel = 6 }
        w.generalRiskLevel = 6
        w.buildings.append(.init(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        w.nextID += 1
        w.houses[0].food = 200; w.houses[1].food = 200
        w.people[0].skills.append(.init(skill: .farming, level: 1))
        w.people[2].skills.append(.init(skill: .farming, level: 1))
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.breakfastMinute)
        let learner = try #require(e.world.people.first { $0.job?.studySkill == .stoneWorking })
        #expect(learner.kind == .adult)
        #expect(e.world.people.contains { $0.job?.kind == .teacher })
        e.advance(minutes: Balance.schoolEndMinute - e.world.minute)
        let student = try #require(e.world.people.first { $0.id == learner.id })
        #expect(e.skill(student, .stoneWorking) >= 1)
    }

    @Test func trainedBrickmakerUsesStoneAndCraftsForHouseholdUpgrade() throws {
        var w = World(seed: 55)
        w.houses[0].level = 3; w.houses[0].riskLevel = 6; w.generalRiskLevel = 6
        let position = try #require(w.newBuildingPosition())
        w.buildings.append(.init(id: w.nextID, name: "Masonry", type: .stoneMasonry, position: position))
        w.nextID += 1
        w.houses[0].food = 200; w.houses[1].food = 200
        w.houses[0].stone = Balance.craftingInputPerWorker
        w.houses[0].bricks = 15
        w.people[0].skills = [.init(skill: .stoneWorking, level: Balance.brickCraftMinimumSkill)]
        w.people[1].skills.append(.init(skill: .farming, level: 1))
        w.people[2].skills.append(.init(skill: .stoneWorking, level: Balance.brickCraftMinimumSkill))
        let e = GameEngine(world: w)
        e.advance(minutes: Balance.breakfastMinute)
        #expect(e.world.people[0].job?.kind == .craftStone)
        #expect(e.world.houses[0].stone == 0)
        let plannedOutput = try #require(e.world.people[0].job?.output)
        #expect(plannedOutput > 0)
        e.advance(minutes: Balance.dinnerMinute - e.world.minute)
        let expected = try #require(e.world.people[0].productionToday?.first { $0.resource == .luxury }?.amount)
        #expect(expected > 0)
        #expect(e.world.houses[0].bricks == 15 + expected)
        e.world.houses[0].food = 30
        let needed = try #require(e.upgradeRequirements(e.world.houses[0])).bricks
        let offer = try #require(e.marketOfferResource(0))
        #expect(offer.0 == .luxury && offer.1 == 15 + expected - needed)
        #expect(offer.1 > 0)
    }

    @Test func fedBrickLearnerCanStudyWhenAnotherHungryHouseCanProduceFood() {
        var w = World(seed: 55)
        w.houses[1].level = 3; w.houses[1].riskLevel = 6; w.generalRiskLevel = 6
        w.buildings.append(.init(id: w.nextID, name: "Market", type: .market, position: GridPoint(x: 4, y: 4)))
        w.houses[0].food = 0; w.houses[1].food = 100
        w.houses[1].budget = 0
        w.houses[0].iron = 20
        w.people[0].skills = [.init(skill: .farming, level: 1)]
        w.people[1].skills = [.init(skill: .stoneWorking, level: 6)]
        w.people[2].skills = [.init(skill: .hunting, level: 10), .init(skill: .teaching, level: 10)]
        w.people[3].skills = []
        // A separate seller lets both the teacher and learner attend school.
        var seller = w.people[3]
        seller.id = w.nextID
        w.nextID += 1
        seller.skills = [.init(skill: .trading, level: 10)]
        w.people.append(seller)
        if let school = w.buildings.firstIndex(where: { $0.type == .school }) {
            w.buildings[school].position = GridPoint(x: 14, y: 11)
        }
        let e = GameEngine(world: w)
        e.assignJobs()
        #expect(e.world.people[2...3].contains { $0.job?.studySkill == .stoneWorking })
    }

    @Test func brickLearnerIsDrawnAnewEachDaySeeded() throws {
        var selected = Set<ID>()
        for seed in UInt64(1)...12 {
            var w = World(seed: seed)
            w.houses[1].level = 3; w.houses[1].riskLevel = 6; w.generalRiskLevel = 6
            w.houses[0].food = 100; w.houses[1].food = 100
            w.houses.indices.forEach { w.houses[$0].budget = 0 }
            w.people[0].skills = [.init(skill: .teaching, level: 10), .init(skill: .stoneWorking, level: 6), .init(skill: .farming, level: 1)]
            w.people[1].skills = [.init(skill: .stoneWorking, level: 6)]
            w.people[2].skills = [.init(skill: .farming, level: 1)]; w.people[3].skills = []
            let a = GameEngine(world: w)
            let b = GameEngine(world: try JSONDecoder().decode(World.self, from: JSONEncoder().encode(w)))
            a.assignJobs(); b.assignJobs()
            let choice = try #require(a.world.people.first { $0.job?.studySkill == .stoneWorking }?.id)
            #expect(choice == b.world.people.first { $0.job?.studySkill == .stoneWorking }?.id)
            #expect(a.world.rng == b.world.rng)
            selected.insert(choice)
        }
        #expect(selected.count == 2)
    }

    @Test func woodGathererPrioritizesOwnUpgradeOverVillageBuild() {
        var w = World(seed: 55)
        w.buildings.removeAll { $0.type == .school }
        w.houses[0].food = 100; w.houses[0].wood = 0
        w.people[0].skills = [.init(skill: .woodGathering, level: 1), .init(skill: .buildingEfficiency, level: 5)]
        w.people[0].skills.append(.init(skill: .farming, level: 1))
        w.queenWood = 100; w.queenIron = 100; w.queenStone = 100
        if let office = w.buildings.firstIndex(where: { $0.type == .woodGathererOffice }) {
            w.buildings[office].position = GridPoint(x: 11, y: 11)
        }
        let e = GameEngine(world: w)
        e.assignJobs()
        #expect(e.world.people[0].job?.kind == .wood)
        #expect(e.world.constructionProject?.payerHouseID != w.houses[0].id)
    }
}
