import Foundation
import Combine
import GameCore

@MainActor
final class EngineController: ObservableObject {
    @Published private(set) var snapshot: WorldSnapshot
    @Published private(set) var failure: String?
    @Published private(set) var events: [GameEventView] = []
    @Published private(set) var notification: GameEventView?
    private var knownEventIDs: Set<ID> = []
    private var queuedNotifications: [GameEventView] = []
    let isMock: Bool
    private let engine: GameEngine?
    private var paused = false
    private var speed = 1.0
    private var pendingMinutes = 0.0
    private var lastTick: UInt64?

    init(useMock: Bool = false, seed: UInt64 = 42) {
        isMock = useMock
        if useMock {
            engine = nil
            snapshot = MockWorldSnapshot.make()
        } else {
            let engine = GameEngine(seed: seed)
            self.engine = engine
            snapshot = engine.snapshot
        }
        ingest(snapshot.newEvents)
        publishState()
    }

    func ingest(_ incoming: [GameEventView]) {
        for event in incoming where knownEventIDs.insert(event.id).inserted {
            events.insert(event, at: 0)
            queuedNotifications.append(event)
        }
        showNextNotification()
    }
    func dismissNotification() {
        notification = nil
        showNextNotification()
    }
    private func showNextNotification() {
        if notification == nil && !queuedNotifications.isEmpty {
            notification = queuedNotifications.removeFirst()
        }
    }

    func startClock() { lastTick = DispatchTime.now().uptimeNanoseconds }
    func tick() {
        let now = DispatchTime.now().uptimeNanoseconds
        defer { lastTick = now }
        guard let lastTick, now >= lastTick else { return }
        advanceElapsed(Double(now - lastTick) / 1_000_000_000)
    }
    func advanceElapsed(_ seconds: Double) {
        guard seconds.isFinite, seconds > 0, !paused, !snapshot.isGameOver, failure == nil else { return }
        pendingMinutes += seconds * speed * 1440 / 300
        let minutes = Int(pendingMinutes)
        guard minutes > 0 else { return }
        pendingMinutes -= Double(minutes)
        if let engine {
            snapshot = engine.advance(minutes: minutes)
            failure = engine.world.failure
            ingest(snapshot.newEvents)
        } else {
            let total = Int(snapshot.dayProgress * 1440) + minutes
            snapshot.day += total / 1440
            snapshot.dayProgress = Double(total % 1440) / 1440
        }
        publishState()
    }
    func togglePause() {
        tick()
        paused.toggle()
        publishState()
    }
    func setSpeed(_ value: Double) {
        guard [1.0, 2.0, 5.0, 60.0].contains(value) else { return }
        tick()
        speed = value
        publishState()
    }
    private func publishState() {
        snapshot.isPaused = paused
        snapshot.speed = speed
    }
}
