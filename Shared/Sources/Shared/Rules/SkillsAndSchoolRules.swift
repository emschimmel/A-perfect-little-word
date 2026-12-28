import Foundation

public struct SkillsAndSchoolSchoolConfig: Codable, Sendable, Equatable {
    public var moodHappyTeacherBonus: Double
    public var moodHappyTeacherSkill10Bonus: Double
    public var schoolEndMinute: Int
    public var studentsPerTeacher: Int
    public var schoolProgressPerLevel: Int
    public var schoolProgressPerBuildingLevel: Int
    public var pencilSkillChance: Double
    public var shovelPencilMinimumSkill: Int
    public var queenEconomicRemainingSchoolDayWeight: Int

    public init(moodHappyTeacherBonus: Double = 0.05, moodHappyTeacherSkill10Bonus: Double = 0.1, schoolEndMinute: Int = 855, studentsPerTeacher: Int = 10, schoolProgressPerLevel: Int = 40, schoolProgressPerBuildingLevel: Int = 2, pencilSkillChance: Double = 0.01, shovelPencilMinimumSkill: Int = 10, queenEconomicRemainingSchoolDayWeight: Int = 1) {
        self.moodHappyTeacherBonus = moodHappyTeacherBonus
        self.moodHappyTeacherSkill10Bonus = moodHappyTeacherSkill10Bonus
        self.schoolEndMinute = schoolEndMinute
        self.studentsPerTeacher = studentsPerTeacher
        self.schoolProgressPerLevel = schoolProgressPerLevel
        self.schoolProgressPerBuildingLevel = schoolProgressPerBuildingLevel
        self.pencilSkillChance = pencilSkillChance
        self.shovelPencilMinimumSkill = shovelPencilMinimumSkill
        self.queenEconomicRemainingSchoolDayWeight = queenEconomicRemainingSchoolDayWeight
    }
    public static let defaults = SkillsAndSchoolSchoolConfig()
}

public struct SkillsAndSchoolXpConfig: Codable, Sendable, Equatable {
    public var skillXPBase: Int
    public var skillXPIncrement: Int
    public var residentFullDayXP: Double
    public var residentWorkdayXP: Double
    public var homeDinnerCookingXP: Double
    public var residentXPRoundingTolerance: Double
    public var housingTaxPerAdult: Int

    public init(skillXPBase: Int = 90, skillXPIncrement: Int = 10, residentFullDayXP: Double = 90.0, residentWorkdayXP: Double = 45.0, homeDinnerCookingXP: Double = 9.0, residentXPRoundingTolerance: Double = 1e-09, housingTaxPerAdult: Int = 1) {
        self.skillXPBase = skillXPBase
        self.skillXPIncrement = skillXPIncrement
        self.residentFullDayXP = residentFullDayXP
        self.residentWorkdayXP = residentWorkdayXP
        self.homeDinnerCookingXP = homeDinnerCookingXP
        self.residentXPRoundingTolerance = residentXPRoundingTolerance
        self.housingTaxPerAdult = housingTaxPerAdult
    }
    public static let defaults = SkillsAndSchoolXpConfig()
}

public struct SkillsAndSchoolSkillsRiskConfig: Codable, Sendable, Equatable {
    public var riskBuildSkillMarginPerLevel: Double

    public init(riskBuildSkillMarginPerLevel: Double = 1.0) {
        self.riskBuildSkillMarginPerLevel = riskBuildSkillMarginPerLevel
    }
    public static let defaults = SkillsAndSchoolSkillsRiskConfig()
}

public struct SkillsAndSchoolSkillsConfig: Codable, Sendable, Equatable {
    public var adulthoodSkillLevel: Int
    public var minimumWorkSkill: Int
    public var maximumWorkSkill: Int
    public var sightSkillDivisor: Double
    public var workSkillChance: Double
    public var toolSkillBonus: Int
    public var furnitureMinimumSkill: Int
    public var pickaxeMinimumSkill: Int
    public var gunMinimumSkill: Int
    public var nailsMinimumSkill: Int
    public var brickCraftMinimumSkill: Int
    public var fenceCraftMinimumSkill: Int
    public var grindingStoneCraftMinimumSkill: Int
    public var immigrantAdultSkillLevel: Int
    public var risk: SkillsAndSchoolSkillsRiskConfig

    public init(adulthoodSkillLevel: Int = 10, minimumWorkSkill: Int = 1, maximumWorkSkill: Int = 40, sightSkillDivisor: Double = 13.0, workSkillChance: Double = 0.01, toolSkillBonus: Int = 1, furnitureMinimumSkill: Int = 6, pickaxeMinimumSkill: Int = 14, gunMinimumSkill: Int = 16, nailsMinimumSkill: Int = 6, brickCraftMinimumSkill: Int = 6, fenceCraftMinimumSkill: Int = 12, grindingStoneCraftMinimumSkill: Int = 14, immigrantAdultSkillLevel: Int = 10, risk: SkillsAndSchoolSkillsRiskConfig = .defaults) {
        self.adulthoodSkillLevel = adulthoodSkillLevel
        self.minimumWorkSkill = minimumWorkSkill
        self.maximumWorkSkill = maximumWorkSkill
        self.sightSkillDivisor = sightSkillDivisor
        self.workSkillChance = workSkillChance
        self.toolSkillBonus = toolSkillBonus
        self.furnitureMinimumSkill = furnitureMinimumSkill
        self.pickaxeMinimumSkill = pickaxeMinimumSkill
        self.gunMinimumSkill = gunMinimumSkill
        self.nailsMinimumSkill = nailsMinimumSkill
        self.brickCraftMinimumSkill = brickCraftMinimumSkill
        self.fenceCraftMinimumSkill = fenceCraftMinimumSkill
        self.grindingStoneCraftMinimumSkill = grindingStoneCraftMinimumSkill
        self.immigrantAdultSkillLevel = immigrantAdultSkillLevel
        self.risk = risk
    }
    public static let defaults = SkillsAndSchoolSkillsConfig()
}

public struct SkillsAndSchoolConfig: Codable, Sendable, Equatable {
    public var school: SkillsAndSchoolSchoolConfig
    public var xp: SkillsAndSchoolXpConfig
    public var skills: SkillsAndSchoolSkillsConfig

    public init(school: SkillsAndSchoolSchoolConfig = .defaults, xp: SkillsAndSchoolXpConfig = .defaults, skills: SkillsAndSchoolSkillsConfig = .defaults) {
        self.school = school
        self.xp = xp
        self.skills = skills
    }
    public static let defaults = SkillsAndSchoolConfig()
}
