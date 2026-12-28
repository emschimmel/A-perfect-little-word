import Shared

enum SkillsRulesApplier {
    static func apply(_ config: SkillsAndSchoolConfig) {
        Balance.moodHappyTeacherBonus = config.school.moodHappyTeacherBonus
        Balance.moodHappyTeacherSkill10Bonus = config.school.moodHappyTeacherSkill10Bonus
        Balance.schoolEndMinute = config.school.schoolEndMinute
        Balance.studentsPerTeacher = config.school.studentsPerTeacher
        Balance.schoolProgressPerLevel = config.school.schoolProgressPerLevel
        Balance.schoolProgressPerBuildingLevel = config.school.schoolProgressPerBuildingLevel
        Balance.pencilSkillChance = config.school.pencilSkillChance
        Balance.shovelPencilMinimumSkill = config.school.shovelPencilMinimumSkill
        Balance.queenEconomicRemainingSchoolDayWeight = config.school.queenEconomicRemainingSchoolDayWeight
        Balance.skillXPBase = config.xp.skillXPBase
        Balance.skillXPIncrement = config.xp.skillXPIncrement
        Balance.residentFullDayXP = config.xp.residentFullDayXP
        Balance.residentWorkdayXP = config.xp.residentWorkdayXP
        Balance.homeDinnerCookingXP = config.xp.homeDinnerCookingXP
        Balance.residentXPRoundingTolerance = config.xp.residentXPRoundingTolerance
        Balance.housingTaxPerAdult = config.xp.housingTaxPerAdult
        Balance.adulthoodSkillLevel = config.skills.adulthoodSkillLevel
        Balance.minimumWorkSkill = config.skills.minimumWorkSkill
        Balance.maximumWorkSkill = config.skills.maximumWorkSkill
        Balance.sightSkillDivisor = config.skills.sightSkillDivisor
        Balance.workSkillChance = config.skills.workSkillChance
        Balance.toolSkillBonus = config.skills.toolSkillBonus
        Balance.furnitureMinimumSkill = config.skills.furnitureMinimumSkill
        Balance.pickaxeMinimumSkill = config.skills.pickaxeMinimumSkill
        Balance.gunMinimumSkill = config.skills.gunMinimumSkill
        Balance.nailsMinimumSkill = config.skills.nailsMinimumSkill
        Balance.brickCraftMinimumSkill = config.skills.brickCraftMinimumSkill
        Balance.fenceCraftMinimumSkill = config.skills.fenceCraftMinimumSkill
        Balance.grindingStoneCraftMinimumSkill = config.skills.grindingStoneCraftMinimumSkill
        Balance.immigrantAdultSkillLevel = config.skills.immigrantAdultSkillLevel
        Balance.riskBuildSkillMarginPerLevel = config.skills.risk.riskBuildSkillMarginPerLevel
    }
}
