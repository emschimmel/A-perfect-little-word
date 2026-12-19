import GameCore
import Testing
@testable import APerfectLittleWorld

@MainActor
struct WalkConfirmedInstructionTests {
    @Test(arguments: [
        ResidentWorkInstructionOption(task: .student, skillLevel: 1, workplaceID: 105,
                                      workplaceType: .school, studySkill: .woodWorking),
        ResidentWorkInstructionOption(task: .wood, skillLevel: 10, workplaceID: 106,
                                      workplaceType: .woodGathererOffice)
    ])
    func selectedWorkIsHandedToHostOnceAfterDismissal(option: ResidentWorkInstructionOption) throws {
        let snapshot = MockWorldSnapshot.make()
        let id = try #require(snapshot.workers.first?.id)
        var closed = false
        var finishes = 0
        var forwarded: ResidentWorkInstructionOption?
        let backend = WalkAroundConversationBackend(
            begin: { $0 == id },
            finish: { residentID, order in
                #expect(closed)
                #expect(residentID == id)
                finishes += 1
                if case .work(let selected) = order { forwarded = selected }
                return .init(clockResumed: true, order: .workOrdered)
            })
        let session = WalkAroundConversationSession(
            snapshot: snapshot, residentID: id, visitorName: "Visitor", language: .en,
            backend: backend, provider: nil, onFinished: { _ in },
            close: { closed = true })
        session.begin()
        session.order = .work(option: option)
        #expect(finishes == 0)
        session.finish()
        session.finish()
        #expect(finishes == 1)
        #expect(forwarded == option)
    }

    @Test
    func goHomeIsHandedToHostOnceAfterDismissal() throws {
        let snapshot = MockWorldSnapshot.make()
        let id = try #require(snapshot.workers.first?.id)
        var closed = false
        var finishes = 0
        let backend = WalkAroundConversationBackend(
            begin: { $0 == id },
            finish: { residentID, order in
                #expect(closed)
                #expect(residentID == id)
                if case .goHome = order {} else { Issue.record("Expected go-home instruction") }
                finishes += 1
                return .init(clockResumed: true, order: .applied)
            })
        let session = WalkAroundConversationSession(
            snapshot: snapshot, residentID: id, visitorName: "Visitor", language: .en,
            backend: backend, provider: nil, onFinished: { _ in },
            close: { closed = true })
        session.begin()
        session.order = .goHome
        #expect(finishes == 0)
        session.finish()
        session.finish()
        #expect(finishes == 1)
    }
}
