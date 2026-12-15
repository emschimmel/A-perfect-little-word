import Testing
import GameCore
@testable import APerfectLittleWorld

struct SchoolBellScheduleTests {
    @Test
    func ringsAtSchoolStartAndEnd() {
        #expect(crossings(from: 419, to: 420) == [.schoolStarts])
        #expect(crossings(from: 854, to: 855) == [.schoolEnds])
        #expect(crossings(from: 420, to: 854).isEmpty)
        #expect(crossings(from: 855, to: 419).isEmpty)
    }

    @Test
    func detectsBoundariesAcrossDayAndLargeTimeSteps() {
        #expect(crossings(from: 419, to: 855) == [.schoolStarts, .schoolEnds])
        #expect(crossings(from: 1_439, to: 1_860) == [.schoolStarts])
    }

    @Test
    func doesNotRingWhilePausedOrAfterGameOver() {
        var previous = MockWorldSnapshot.make()
        var current = MockWorldSnapshot.make()
        previous.dayProgress = 419.0 / 1_440
        current.dayProgress = 420.0 / 1_440
        previous.isPaused = true
        #expect(SchoolBellSchedule.crossings(from: previous, to: current).isEmpty)

        previous.isPaused = false
        current.isGameOver = true
        #expect(SchoolBellSchedule.crossings(from: previous, to: current).isEmpty)
    }

    private func crossings(from start: Int, to end: Int) -> [SchoolBellSchedule.Event] {
        var previous = MockWorldSnapshot.make()
        var current = MockWorldSnapshot.make()
        previous.day = start / 1_440 + 1
        previous.dayProgress = Double(start % 1_440) / 1_440
        current.day = end / 1_440 + 1
        current.dayProgress = Double(end % 1_440) / 1_440
        return SchoolBellSchedule.crossings(from: previous, to: current)
    }
}
