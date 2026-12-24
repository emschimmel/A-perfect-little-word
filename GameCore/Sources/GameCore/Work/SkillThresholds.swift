/// Single definition of the XP needed to leave a level, for the two decided
/// progressions. Callers still decide what happens at the maximum level.
extension Balance {
    /// D-778: the same linear thresholds apply to residents and visitors.
    static func residentXPThreshold(level: Int) -> Int {
        skillXPBase + skillXPIncrement * level
    }

    static func visitorXPThreshold(level: Int) -> Int {
        residentXPThreshold(level: level)
    }
}
