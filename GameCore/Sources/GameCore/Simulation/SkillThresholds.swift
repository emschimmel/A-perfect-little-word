/// Single definition of the XP needed to leave a level, for the two decided
/// progressions. Callers still decide what happens at the maximum level.
extension Balance {
    /// D-632: residents; level 0 costs the same as the minimum work skill.
    static func residentXPThreshold(level: Int) -> Int {
        residentXPPerLevel * max(minimumWorkSkill, level)
    }

    /// D-631: visitors; multiplied by the current level.
    static func visitorXPThreshold(level: Int) -> Int {
        level * visitorXPPerLevel
    }
}
