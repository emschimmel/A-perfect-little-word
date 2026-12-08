import Foundation

extension World {
    enum ToolKind: String, Codable, Sendable, CaseIterable { case shovel, pencil, pickaxe, gun
        var minimumSkill: Int {
            switch self {
            case .shovel, .pencil: return Balance.shovelPencilMinimumSkill
            case .pickaxe: return Balance.pickaxeMinimumSkill
            case .gun: return Balance.gunMinimumSkill
            }
        }
    }
    struct Tool: Codable, Sendable {
        var kind: ToolKind
        var firstUseDay: Int? = nil
    }
}

extension GameEngine {
    func expireTools() {
        let today = world.day
        for i in world.people.indices {
            world.people[i].tools.removeAll { tool in
                guard let day = tool.firstUseDay else { return false }
                return today - day >= Balance.toolDurationDays
            }
        }
    }

    func toolKind(for job: World.WorkKind) -> World.ToolKind? {
        switch job {
        case .farm, .plant: return .shovel
        case .stone, .iron: return .pickaxe
        case .hunting: return .gun
        case .teacher, .student: return .pencil
        default: return nil
        }
    }

    // TODO(design): how should competing household/workplace demands be ranked?
    // This placeholder allocates by worker ID.
    // TODO(design): choose the first needed eligible product in catalogue order.
    func needsTool(_ tool: World.ToolKind, person: World.Person) -> Bool {
            let needed: Bool
            switch tool {
            case .shovel: needed = skill(person, .farming) > 0
            case .pencil: needed = person.kind == .child || skill(person, .teaching) > 0
            case .pickaxe: needed = skill(person, .ironGathering) > 0 || skill(person, .stoneGathering) > 0
            case .gun: needed = skill(person, .hunting) > 0
            }
            return needed && !person.tools.contains(where: { $0.kind == tool })
    }

    func demandedTool(for person: World.Person) -> World.ToolKind? {
        let house = world.houses.first { $0.id == person.homeID }
        return World.ToolKind.allCases.first { needsTool($0, person: person) && !(house?.tools.contains($0) ?? false) }
    }

    func householdToolDemand(for person: World.Person) -> World.ToolKind? {
        if let own = demandedTool(for: person) { return own }
        return world.people.filter { !$0.isDead && $0.homeID == person.homeID }.sorted { $0.id < $1.id }.compactMap { demandedTool(for: $0) }.first
    }

    func allocateTool(_ i: Int, for kind: World.WorkKind) {
        guard let tool = toolKind(for: kind),
              !world.people[i].tools.contains(where: { $0.kind == tool }),
              let h = world.houses.firstIndex(where: { $0.id == world.people[i].homeID }),
              let index = world.houses[h].tools.firstIndex(of: tool) else { return }
        world.houses[h].tools.remove(at: index)
        world.people[i].tools.append(.init(kind: tool))
    }

    /// Allocate only to workers physically at their workplace (D-254/D-396).
    func allocateWorkplaceTools() {
        guard world.minute >= Balance.workStartMinute else { return }
        let today = world.day
        let eligible = world.people.indices.filter { i in
            guard !world.people[i].isDead, world.people[i].toolAllocationDay != today,
                  let job = world.people[i].job, !job.finished, toolKind(for: job.kind) != nil,
                  world.people[i].journey == nil, let position = world.people[i].position else { return false }
            if let id = job.buildingID { return world.buildings.contains { $0.id == id && $0.position == position } }
            return job.kind == .plant
        }.sorted { a, b in
            func priority(_ i: Int) -> Int {
                guard world.people[i].job?.kind == .teacher else { return 1 }
                return skill(world.people[i], .teaching) < Balance.maximumWorkSkill ? 0 : 2
            }
            let x = priority(a), y = priority(b)
            return x == y ? world.people[a].id < world.people[b].id : x < y
        }
        for i in eligible {
            guard let job = world.people[i].job else { continue }
            if job.kind == .student, world.people.contains(where: { teacher in
                !teacher.isDead && teacher.homeID == world.people[i].homeID &&
                teacher.job?.kind == .teacher && teacher.job?.buildingID == job.buildingID &&
                teacher.job?.finished == false && teacher.toolAllocationDay != today &&
                skill(teacher, .teaching) < Balance.maximumWorkSkill &&
                !teacher.tools.contains(where: { $0.kind == .pencil })
            }) { continue }
            if job.kind == .teacher && skill(world.people[i], .teaching) >= Balance.maximumWorkSkill,
               world.people.contains(where: { pupil in
                   !pupil.isDead && pupil.homeID == world.people[i].homeID &&
                   pupil.job?.kind == .student && pupil.job?.buildingID == job.buildingID &&
                   pupil.job?.finished == false && pupil.toolAllocationDay != today &&
                   !pupil.tools.contains(where: { $0.kind == .pencil })
               }) { continue }
            allocateTool(i, for: job.kind)
            let level = effectiveSkill(i, job: job.kind, actual: job.skill)
            world.people[i].job?.skill = level
            world.people[i].toolAllocationDay = today
            if job.kind == .farm, let building = world.buildings.first(where: { $0.id == job.buildingID }),
               let output = WorkRules.output(.farm, effectiveSkill: level, buildingLevel: building.level, mainBuildingLevel: world.mainLevel) {
                world.people[i].job?.output = output
            }
        }
    }

    func useTool(_ i: Int, kind: World.ToolKind) {
        guard let t = world.people[i].tools.firstIndex(where: { $0.kind == kind }),
              world.people[i].tools[t].firstUseDay == nil else { return }
        world.people[i].tools[t].firstUseDay = world.day
    }

    func effectiveSkill(_ i: Int, job: World.WorkKind, actual: Int) -> Int {
        guard let tool = toolKind(for: job), tool != .pencil,
              world.people[i].tools.contains(where: { $0.kind == tool }) else { return actual }
        return min(Balance.maximumWorkSkill, actual + Balance.toolSkillBonus)
    }

    func pencilRoll(_ i: Int, skill target: Skill) {
        guard world.people[i].tools.contains(where: { $0.kind == .pencil }) else { return }
        useTool(i, kind: .pencil)
        if !world.people[i].skills.contains(where: { $0.skill == target }) {
            world.people[i].skills.append(.init(skill: target, level: 0))
        }
        guard let level = world.people[i].skills.firstIndex(where: { $0.skill == target }),
              world.people[i].skills[level].level < Balance.maximumWorkSkill,
              world.rng.nextUnit() < Balance.pencilSkillChance else { return }
        world.people[i].skills[level].level += 1
        let newLevel = world.people[i].skills[level].level
        emit(.skillLevelUp, severity: .normal, person: world.people[i], count: newLevel, skill: target)
        if world.people[i].kind == .child && newLevel >= Balance.adulthoodSkillLevel {
            world.people[i].kind = .adult
            world.people[i].wantsOwnHome = true // D-416; moves resolve at midnight (D-397).
            emit(.adulthood, severity: .normal, person: world.people[i])
        }
    }
}
