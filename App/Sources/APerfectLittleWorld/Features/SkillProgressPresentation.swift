enum SkillProgressPresentation {
    static func fraction(currentXP: Double, nextLevelXP: Int?) -> Double {
        guard let nextLevelXP else { return 1 }
        return min(1, max(0, currentXP / Double(max(1, nextLevelXP))))
    }
}
