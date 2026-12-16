import AppKit
import GameCore

enum CarriageArrivalCue {
    static func occurred(from previous: CastleView, to current: CastleView) -> Bool {
        previous.carriageRoute != nil &&
            current.carriageRoute == nil &&
            previous.carriagePosition != previous.position &&
            current.carriagePosition == current.position
    }
}

@MainActor
final class GameAudio {
    enum Effect: String, Hashable {
        case schoolBell = "school-bell"
        case cat = "cat-meow"
        case chicken = "chicken-cluck"
        case mouse = "mouse-squeak"
        case horse = "horse-whinny"
        case pig = "pig-grunt"
        case sheep = "sheep-bleat"
        case carriageArrival = "carriage-hoofbeats"

        var volume: Float {
            switch self {
            case .schoolBell: 0.55
            case .cat: 0.2
            case .chicken: 0.18
            case .mouse: 0.14
            case .horse: 0.18
            case .pig, .sheep: 0.18
            case .carriageArrival: 0.2
            }
        }

        var cooldown: TimeInterval {
            switch self {
            case .schoolBell: 0.2
            case .carriageArrival: 0.5
            case .cat, .chicken, .mouse, .horse, .pig, .sheep: 1.0
            }
        }

        var isAnimalCue: Bool {
            switch self {
            case .cat, .chicken, .mouse, .horse, .pig, .sheep: true
            case .schoolBell, .carriageArrival: false
            }
        }
    }

    private var sounds: [UUID: (effect: Effect, sound: NSSound)] = [:]
    private var lastPlayed: [Effect: TimeInterval] = [:]
    private var lastAnimalPlayed: TimeInterval = -.infinity
    private(set) var isEnabled = true

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled { stopAll() }
    }

    @discardableResult
    func play(_ effect: Effect) -> UUID? {
        guard isEnabled else { return nil }
        let now = ProcessInfo.processInfo.systemUptime
        let lastPlayedAt = effect.isAnimalCue
            ? lastAnimalPlayed
            : (lastPlayed[effect] ?? -.infinity)
        guard now - lastPlayedAt >= effect.cooldown else { return nil }

        sounds = sounds.filter { $0.value.sound.isPlaying }
        guard !sounds.values.contains(where: { $0.effect == effect }) else { return nil }
        guard !effect.isAnimalCue || !sounds.values.contains(where: { $0.effect.isAnimalCue }) else { return nil }
        guard let url = AppResources.bundle.url(forResource: effect.rawValue, withExtension: "wav") else {
            NSLog("Audio resource %@ is missing.", effect.rawValue)
            return nil
        }
        guard let sound = NSSound(contentsOf: url, byReference: false) else {
            NSLog("Audio resource %@ could not be loaded.", effect.rawValue)
            return nil
        }
        sound.volume = effect.volume
        guard sound.play() else {
            NSLog("Audio playback %@ could not be started.", effect.rawValue)
            return nil
        }
        lastPlayed[effect] = now
        if effect.isAnimalCue { lastAnimalPlayed = now }
        let playbackID = UUID()
        sounds[playbackID] = (effect, sound)
        return playbackID
    }

    @discardableResult
    func playAnimalClick(_ kind: AnimalKind) -> UUID? {
        switch kind {
        case .cat: return play(.cat)
        case .mouse: return play(.mouse)
        case .rooster, .hen, .chick: return play(.chicken)
        }
    }

    func stop(_ playbackID: UUID?) {
        guard let playbackID, let playback = sounds.removeValue(forKey: playbackID) else { return }
        playback.sound.stop()
    }

    private func stopAll() {
        sounds.values.forEach { $0.sound.stop() }
        sounds.removeAll()
    }
}
