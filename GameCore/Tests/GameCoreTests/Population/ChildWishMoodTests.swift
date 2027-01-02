import Foundation
import Testing
@testable import GameCore

@Suite struct ChildWishMoodTests {
    private func separateAdults(seed: UInt64 = 9) throws -> (World, Int, Int) {
        var world = World(seed: seed)
        let woman = try #require(world.people.indices.first { world.people[$0].sex == .female })
        let man = try #require(world.people.indices.first {
            world.people[$0].sex == .male && world.people[$0].homeID != world.people[woman].homeID
        })
        for i in world.people.indices where i != woman && i != man {
            world.people[i].isDead = true
        }
        for i in world.houses.indices {
            world.houses[i].level = 3
            world.houses[i].food = 100
        }
        return (world, woman, man)
    }

    @Test func wishTracksEligibilityAndResetsWithoutPartner() throws {
        var (world, woman, _) = try separateAdults()
        world.refreshChildWishTracking()
        #expect(world.people[woman].childWishSinceMinute == world.absoluteMinute)
        world.day += 5
        world.refreshChildWishTracking()
        #expect(world.people[woman].childWishSinceMinute == 0)
        let house = try #require(world.houses.firstIndex { $0.id == world.people[woman].homeID })
        world.houses[house].food = 0
        world.refreshChildWishTracking()
        #expect(world.people[woman].childWishSinceMinute == nil)
        world.houses[house].food = 100
        world.refreshChildWishTracking()
        #expect(world.people[woman].childWishSinceMinute == world.absoluteMinute)
        world.people[woman].pregnancyDueDay = world.day + 1
        world.refreshChildWishTracking()
        #expect(world.people[woman].childWishSinceMinute == nil)
    }

    @Test func waitingMoodAndInfluenceRespectBoundariesAndSave() throws {
        var (world, woman, _) = try separateAdults()
        let house = try #require(world.houses.firstIndex { $0.id == world.people[woman].homeID })
        world.people[woman].childWishSinceMinute = 0
        world.people[woman].moodBoostUntilMinute = 100 * Balance.minutesPerDay
        for (days, mood, maximum, minimum) in [
            (0, MoodView.happy, 0.02, 0.0),
            (10, .neutral, 0.02, 0.0),
            (11, .neutral, 0.10, 0.0),
            (20, .angry, 0.10, 0.0),
            (21, .angry, 0.20, 0.0),
            (30, .angry, 0.20, 0.0),
            (31, .angry, 0.33, 0.05)
        ] {
            world.day = days + 1
            #expect(world.resolvedMood(for: world.people[woman]) == mood)
            world.houses[house].riskLevel = 6
            #expect(abs(world.childWishInfluence(for: world.people[woman], house: world.houses[house]) - maximum) < 0.000001)
            world.houses[house].riskLevel = 0
            #expect(abs(world.childWishInfluence(for: world.people[woman], house: world.houses[house]) - minimum) < 0.000001)
            world.houses[house].riskLevel = 3
            #expect(abs(world.childWishInfluence(for: world.people[woman], house: world.houses[house]) - (minimum + maximum) / 2) < 0.000001)
        }
        let restored = try JSONDecoder().decode(World.self, from: JSONEncoder().encode(world))
        #expect(restored.people[woman].childWishSinceMinute == 0)
        #expect(restored.resolvedMood(for: restored.people[woman]) == .angry)
    }

    @Test func independenceSuppressesPlansAndStaleInvitations() throws {
        let (world, woman, man) = try separateAdults()
        let engine = GameEngine(world: world)
        let home = try #require(engine.world.houses.first { $0.id == engine.world.people[woman].homeID })
        let manHome = engine.world.people[man].homeID
        let context = World.ChildWishPlan.Context(
            homeID: home.id, homeLevel: home.level, freeSlots: 1, hasPartner: false,
            eligiblePartnerIDs: [engine.world.people[man].id], influence: 1,
            riskInfluence: engine.world.riskInfluence(for: home))
        engine.world.people[woman].wantsOwnHome = false
        engine.world.people[woman].independenceMood = .init(
            existingHouseIDs: engine.world.houses.map(\.id), firstMoveCompleted: true)
        engine.world.people[woman].childWishPlan = .init(context: context, personalInterestLeads: true)
        #expect(!engine.childWishNeedsUpgrade(home))
        engine.resolveAdultMoves()
        #expect(engine.world.people[man].homeID == manHome)
        engine.prepareChildWishPlans()
        #expect(engine.world.people[woman].childWishSinceMinute != nil)
        #expect(engine.world.people[woman].childWishPlan == nil)

        engine.world.people[woman].independenceMood = nil
        engine.world.people[woman].childWishPlan = .init(context: context, personalInterestLeads: true)
        engine.resolveAdultMoves()
        #expect(engine.world.people[man].homeID == home.id)
    }

    @Test func wishMoodDoesNotLowerPregnancyChance() throws {
        var pregnancies = 0
        for seed in UInt64(0)..<32 {
            var (world, woman, man) = try separateAdults(seed: seed)
            world.people[man].homeID = world.people[woman].homeID
            world.strictness = .medium
            world.day = 40
            world.people[woman].moodBoostUntilMinute = 100 * Balance.minutesPerDay
            var waiting = world
            waiting.people[woman].childWishSinceMinute = 0
            let baseline = GameEngine(world: world)
            let withWish = GameEngine(world: waiting)
            baseline.checkBirths()
            withWish.checkBirths()
            let baseDue = baseline.world.people[woman].pregnancyDueDay
            let wishDue = withWish.world.people[woman].pregnancyDueDay
            #expect(baseDue == wishDue)
            if wishDue != nil {
                pregnancies += 1
                #expect(withWish.world.people[woman].childWishSinceMinute == nil)
            }
        }
        #expect(pregnancies > 0)
    }

    @Test func unrelatedUnhappyMoodStillLowersBirthChance() throws {
        var observedPenalty = false
        for seed in UInt64(0)..<128 {
            var (world, woman, man) = try separateAdults(seed: seed)
            world.people[man].homeID = world.people[woman].homeID
            world.strictness = .medium
            world.day = 40
            world.minute = 1
            world.people[woman].childWishSinceMinute = 0
            world.people[woman].notHappySinceMinute = 0
            world.people[woman].notHappyWithoutChildWishSinceMinute = 0
            var happy = world
            happy.people[woman].moodBoostUntilMinute = 100 * Balance.minutesPerDay
            let ordinaryUnhappy = GameEngine(world: world)
            let ordinaryHappy = GameEngine(world: happy)
            ordinaryUnhappy.checkBirths()
            ordinaryHappy.checkBirths()
            let unhappyPregnant = ordinaryUnhappy.world.people[woman].pregnancyDueDay != nil
            let happyPregnant = ordinaryHappy.world.people[woman].pregnancyDueDay != nil
            #expect(!unhappyPregnant || happyPregnant)
            if happyPregnant && !unhappyPregnant {
                observedPenalty = true
                break
            }
        }
        #expect(observedPenalty)
    }

    private func youngAdultWithParent(seed: UInt64 = 9) throws -> (World, Int, Int, Int) {
        var (world, woman, man) = try separateAdults(seed: seed)
        let sourceID = world.people[man].homeID
        let parent = try #require(world.people.indices.first {
            $0 != woman && world.people[$0].sex == .female && world.people[$0].homeID == sourceID
        })
        world.people[parent].isDead = false
        world.people[man].biologicalMotherID = world.people[parent].id
        world.people[man].wantsOwnHome = true
        world.people[man].independenceMood = .init(
            existingHouseIDs: world.houses.map(\.id), firstMoveCompleted: true)
        world.people[woman].childWishSinceMinute = 0
        world.day = 32
        let house = try #require(world.houses.firstIndex { $0.id == world.people[woman].homeID })
        world.houses[house].riskLevel = 6
        return (world, woman, man, parent)
    }

    @Test func childWishCanInviteYoungAdultAwayFromParent() throws {
        var successful = false
        for seed in UInt64(0)..<128 {
            let (world, woman, man, _) = try youngAdultWithParent(seed: seed)
            let engine = GameEngine(world: world)
            #expect(engine.childWishPartners(for: engine.world.people[woman]).contains {
                $0.id == engine.world.people[man].id
            })
            engine.prepareChildWishPlans()
            guard engine.world.people[woman].childWishPlan?.personalInterestLeads == true else { continue }
            let saved = try JSONEncoder().encode(engine.world)
            let restored = GameEngine(world: try JSONDecoder().decode(World.self, from: saved))
            engine.resolveAdultMoves()
            restored.resolveAdultMoves()
            #expect(engine.world.people[man].homeID == engine.world.people[woman].homeID)
            #expect(engine.world.people[woman].knownPartnerIDs?.contains(engine.world.people[man].id) == true)
            #expect(engine.world.people[man].independenceMood == nil)
            #expect(restored.world.people[man].homeID == engine.world.people[man].homeID)
            #expect(restored.world.people[woman].knownPartnerIDs == engine.world.people[woman].knownPartnerIDs)
            #expect(restored.world.people[man].independenceMood == nil)
            successful = true
            break
        }
        #expect(successful)
    }

    @Test func youngAdultInvitationRetainsFamilyAndHousingSafeguards() throws {
        let (world, woman, man, parent) = try youngAdultWithParent()
        let engine = GameEngine(world: world)
        let manID = engine.world.people[man].id
        func eligible() -> Bool {
            engine.childWishPartners(for: engine.world.people[woman]).contains { $0.id == manID }
        }
        #expect(eligible())

        // A biological sibling cannot be selected as a father (D-899).
        engine.world.people[woman].biologicalMotherID = engine.world.people[parent].id
        #expect(!eligible())
        engine.world.people[woman].biologicalMotherID = nil

        // A young adult cannot leave a child without an adult (D-37).
        engine.world.people[parent].isDead = true
        let childID = engine.world.nextID
        engine.world.nextID += 1
        engine.world.people.append(.init(id: childID, name: "Child", sex: .female,
            kind: .child, homeID: engine.world.people[man].homeID, skills: []))
        #expect(!eligible())
        engine.world.people[engine.world.people.count - 1].isDead = true
        #expect(eligible())

        // D-963: a destination containing a known couple is also unsuitable.
        let partnerID = engine.world.nextID
        engine.world.nextID += 1
        engine.world.people.append(.init(id: partnerID, name: "Partner", sex: .male,
            kind: .adult, homeID: engine.world.people[woman].homeID, skills: []))
        engine.world.people[woman].knownPartnerIDs = [partnerID]
        #expect(!eligible())
        engine.world.people[engine.world.people.count - 1].isDead = true
        engine.world.people[woman].knownPartnerIDs = nil
        #expect(eligible())

        // D-957: no move into a house containing anyone's known parent.
        let targetParentID = engine.world.nextID
        engine.world.nextID += 1
        engine.world.people.append(.init(id: targetParentID, name: "Parent", sex: .female,
            kind: .adult, homeID: engine.world.people[woman].homeID, skills: []))
        engine.world.people[woman].familyParentIDs = [targetParentID]
        #expect(!eligible())
        engine.world.people[engine.world.people.count - 1].isDead = true
        #expect(eligible())

        // The pre-existing restriction remains for men without a housing wish.
        engine.world.people[parent].isDead = false
        engine.world.people[man].wantsOwnHome = false
        engine.world.people[man].independenceMood = nil
        #expect(!eligible())
    }
}
