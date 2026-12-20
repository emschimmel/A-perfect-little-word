import Testing
@testable import APerfectLittleWorld

@Suite struct SkillProgressPresentationTests {
    @Test(arguments: [
        (0.0, 10, 0.0),
        (2.5, 10, 0.25),
        (9.0, 20, 0.45),
        (10.0, 10, 1.0),
        (-1.0, 10, 0.0),
        (15.0, 10, 1.0)
    ])
    func sharedVisitorAndWorkerBarFraction(current: Double, threshold: Int, expected: Double) {
        #expect(SkillProgressPresentation.fraction(currentXP: current, nextLevelXP: threshold) == expected)
    }

    @Test func maximumLevelDisplaysFullBarWithoutThreshold() {
        #expect(SkillProgressPresentation.fraction(currentXP: 0, nextLevelXP: nil) == 1)
    }
}
