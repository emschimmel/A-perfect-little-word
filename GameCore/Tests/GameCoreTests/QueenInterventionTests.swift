import Testing
@testable import GameCore

@Suite struct QueenInterventionTests {
    private func worldWithChildren() -> World {
        var w = World(seed: 70)
        w.houses[0].level = 5
        for level in [3, 1, 2] {
            w.people.append(.init(id: w.nextID, name: "Child", sex: .female, kind: .child, homeID: w.houses[0].id, skills: [.init(skill: .farming, level: level)]))
            w.nextID += 1
        }
        return w
    }
    @Test func strictTransferSelectsLowestSkillAndCompletesAtMidnight() {
        var w = worldWithChildren()
        w.houses[1].level = 3
        let e = GameEngine(world: w)
        e.setQueenStrictness(.veryStrict)
        #expect(e.world.pendingChildMoves.count == 1)
        let child = e.world.pendingChildMoves[0].childID
        #expect(e.world.people.first { $0.id == child }?.skills[0].level == 1)
        #expect(e.world.people.first { $0.id == child }?.homeID == w.houses[0].id)
        e.advance(minutes: Balance.minutesPerDay - 1)
        #expect(e.world.people.first { $0.id == child }?.homeID == w.houses[0].id)
        e.advance(minutes: 1)
        #expect(e.world.people.first { $0.id == child }?.homeID == w.houses[1].id)
    }
    @Test func childWithoutTransferSpaceFocusesHighestSkill() {
        var w = worldWithChildren()
        w.houses[0].level = 7
        let kids = w.people.indices.filter { w.people[$0].kind == .child }
        w.people[kids[0]].skills = [.init(skill: .farming, level: 7)]
        w.people[kids[1]].skills = [.init(skill: .hunting, level: 8), .init(skill: .farming, level: 3)]
        w.people[kids[2]].skills = [.init(skill: .hunting, level: 8), .init(skill: .farming, level: 3)]
        let e = GameEngine(world: w)
        e.setQueenStrictness(.veryStrict)
        #expect(e.world.pendingChildMoves.isEmpty)
        e.advance(minutes: Balance.schoolEndMinute)
        #expect(e.world.people[kids[0]].skills.first { $0.skill == .farming }?.level == 8)
    }
    @Test func extremeWithoutSpaceChargesOnlyAvailableFunds() {
        var w = worldWithChildren()
        w.houses[0].budget = 25
        let e = GameEngine(world: w)
        e.setQueenStrictness(.extremelyStrict)
        #expect(e.world.people.filter { $0.kind == .child && $0.isDead }.count == 1)
        #expect(e.world.houses[0].budget == 0)
        #expect(e.world.queenEarned == 25)
    }
}
