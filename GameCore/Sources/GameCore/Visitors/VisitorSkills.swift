/// Saved separately from residents (D-629/D-631).
public struct VisitorSkillProgress: Codable, Sendable {
    /// Retained for compatibility with the earlier, unshipped roll prototype.
    public struct Work: Codable, Sendable {
        public var skill: Skill
        public var workplaceID: ID?
    }

    public struct Experience: Codable, Sendable {
        public var skill: Skill
        public var amount: Double
    }

    public var levels: [SkillLevel]
    public var workDay: Int?
    public var worked: [Work]
    /// Nil in earlier saves means no XP was recorded.
    public var experience: [Experience]? = nil

    public init() {
        levels = Self.skills.map { SkillLevel(skill: $0, level: Balance.minimumWorkSkill) }
        workDay = nil
        worked = []
    }

    static let skills: [Skill] = [
        .woodGathering, .ironGathering, .stoneGathering,
        .woodWorking, .ironWorking, .stoneWorking
    ]

    func level(_ skill: Skill) -> Int {
        levels.first(where: { $0.skill == skill })?.level ?? Balance.minimumWorkSkill
    }

    func xp(_ skill: Skill) -> Double {
        experience?.first(where: { $0.skill == skill })?.amount ?? 0
    }

    /// Awards whole item XP and carries the remainder through levels, without
    /// multiplying unbounded quantities or storing XP beyond the skill cap.
    mutating func award(skill: Skill, items: Int, xpPerItem: Int) -> Bool {
        guard Self.skills.contains(skill), items >= 0, xpPerItem > 0,
              levels.count == Self.skills.count,
              Set(levels.map(\.skill)).count == Self.skills.count,
              Set(levels.map(\.skill)) == Set(Self.skills),
              levels.allSatisfy({ (Balance.minimumWorkSkill...Balance.maximumWorkSkill).contains($0.level) }),
              let index = levels.firstIndex(where: { $0.skill == skill }) else { return false }
        var savedXP = experience ?? []
        guard Set(savedXP.map(\.skill)).count == savedXP.count,
              savedXP.allSatisfy({ Self.skills.contains($0.skill) && $0.amount.isFinite && $0.amount >= 0 }),
              let level = levels.first(where: { $0.skill == skill })?.level else { return false }
        let current = xp(skill)
        guard (level == Balance.maximumWorkSkill && current == 0) ||
              (level < Balance.maximumWorkSkill && current < Double(Balance.visitorXPThreshold(level: level)))
        else { return false }
        if level == Balance.maximumWorkSkill { return true }
        let (earned, overflow) = items.multipliedReportingOverflow(by: xpPerItem)
        guard !overflow else { return false }
        var remaining = Double(earned) * 9
        var accumulated = current
        while levels[index].level < Balance.maximumWorkSkill {
            let needed = Double(Balance.visitorXPThreshold(level: levels[index].level)) - accumulated
            if remaining < needed {
                accumulated += remaining
                break
            }
            remaining -= needed
            levels[index].level += 1
            accumulated = 0
        }
        if let xpIndex = savedXP.firstIndex(where: { $0.skill == skill }) {
            savedXP[xpIndex].amount = accumulated
        } else {
            savedXP.append(.init(skill: skill, amount: accumulated))
        }
        experience = savedXP
        return true
    }

    var views: [VisitorSkillView] {
        Self.skills.map { skill in
            let currentLevel = level(skill)
            return VisitorSkillView(skill: skill, level: currentLevel, currentXP: xp(skill),
                nextLevelXP: currentLevel >= Balance.maximumWorkSkill
                    ? nil : Balance.visitorXPThreshold(level: currentLevel))
        }
    }
}

/// Read-only UI projection; nil nextLevelXP denotes the maximum level.
public struct VisitorSkillView: Codable, Equatable, Sendable, Identifiable {
    public let skill: Skill
    public let level: Int
    public let currentXP: Double
    public let nextLevelXP: Int?
    public var id: Skill { skill }
}

extension VisitorCraftingProduct {
    var visitorSkill: Skill {
        switch self {
        case .woodDecoration, .furniture, .fence, .chair, .table, .cupboard, .bed, .planks: return .woodWorking
        case .ironDecoration, .nails, .shovel, .pencil, .pickaxe, .gun, .bucket, .bathtub: return .ironWorking
        case .stoneDecoration, .bricks, .grindingStone, .fireplace, .countertop, .fountain: return .stoneWorking
        }
    }
    public var minimumSkill: Int {
        switch self {
        case .woodDecoration, .ironDecoration, .stoneDecoration, .planks, .fireplace, .countertop,
             .fountain, .bucket, .bathtub: return Balance.minimumWorkSkill
        case .furniture, .chair, .table, .cupboard, .bed: return Balance.furnitureMinimumSkill
        case .fence: return Balance.fenceCraftMinimumSkill
        case .nails: return Balance.nailsMinimumSkill
        case .shovel, .pencil: return Balance.shovelPencilMinimumSkill
        case .pickaxe: return Balance.pickaxeMinimumSkill
        case .gun: return Balance.gunMinimumSkill
        case .bricks: return Balance.brickCraftMinimumSkill
        case .grindingStone: return Balance.grindingStoneCraftMinimumSkill
        }
    }
}
