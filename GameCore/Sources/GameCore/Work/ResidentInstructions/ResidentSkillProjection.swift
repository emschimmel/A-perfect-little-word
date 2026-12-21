extension World.Person {
    /// Project saved XP without mutating state. Unmigrated D-259 progress
    /// retains its fraction of the current level threshold.
    var skillProgressViews: [SkillProgressView] {
        Skill.allCases.compactMap { skill in
            guard let item = skills.first(where: { $0.skill == skill }) else { return nil }
            let threshold = SkillProgressView.threshold(for: item.level)
            let current: Double
            if let threshold {
                if let saved = skillExperience?.first(where: { $0.skill == skill }) {
                    current = saved.xp
                } else {
                    let old = schoolProgress.first(where: { $0.skill == skill })?.progress ?? 0
                    current = Double(old) * Double(threshold) / Double(Balance.schoolProgressPerLevel)
                }
            } else {
                current = 0
            }
            return SkillProgressView(skill: skill, level: item.level,
                                     currentXP: current, nextLevelXP: threshold)
        }
    }
}
