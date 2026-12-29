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
    private var feastMusic: NSSound?
    private var feastMusicRequested = false
    private(set) var isEnabled = true

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if !enabled {
            stopAll()
        } else if feastMusicRequested {
            startFeastMusic()
        }
    }

    func setFeastMusicActive(_ active: Bool) {
        feastMusicRequested = active
        if active {
            startFeastMusic()
        } else {
            stopFeastMusic()
        }
    }

    /// Autonomous ambient cues (no assets/setup). Inspired by OpenSC2K moving/ambient.rs
    /// condition+chance pattern, but purely presentational.
    func updateAmbient(snapshot: WorldSnapshot, isVisible: Bool) {
        guard isEnabled, isVisible, !snapshot.isPaused else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastAmbientPlayed >= 18 else { return }

        if snapshot.feast?.decorationsAndMusicActive == true {
            playAmbientSystemSound("Glass", volume: 0.12, now: now)
            return
        }
        if snapshot.fair?.isOpen == true {
            playAmbientSystemSound("Pop", volume: 0.10, now: now)
            return
        }
        if snapshot.season.weather == .sunny || snapshot.season.weather == .heatwave {
            playAmbientSystemSound("Purr", volume: 0.08, now: now)
        }
    }

    private var lastAmbientPlayed: TimeInterval = -.infinity

    private func playAmbientSystemSound(_ name: String, volume: Float, now: TimeInterval) {
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = volume
        if sound.play() {
            lastAmbientPlayed = now
        }
    }

    private func startFeastMusic() {
        guard isEnabled, feastMusic == nil else { return }
        guard let sound = NSSound(data: Self.feastMusicData) else {
            NSLog("Feast music could not be loaded.")
            return
        }
        sound.volume = 0.06
        sound.loops = true
        guard sound.play() else {
            NSLog("Feast music playback could not be started.")
            return
        }
        feastMusic = sound
    }

    private func stopFeastMusic() {
        feastMusic?.stop()
        feastMusic = nil
    }

    private static let feastMusicData: Data = {
        let sampleRate = 22_050
        let notes: [Double] = [261.63, 329.63, 392.00, 329.63, 293.66, 349.23, 440.00,
                               392.00, 261.63, 329.63, 392.00, 523.25, 440.00, 392.00,
                               329.63, 261.63]
        var pcm = Data()
        for frequency in notes {
            for sample in 0..<(sampleRate / 4) {
                let phase = Double(sample) / Double(sampleRate)
                let envelope = min(1, Double(sample) / 180) *
                    min(1, Double(sampleRate / 4 - sample) / 300)
                let tone = sin(2 * Double.pi * frequency * phase) +
                    0.18 * sin(4 * Double.pi * frequency * phase)
                var value = Int16(max(-1, min(1, tone * envelope * 0.35)) * Double(Int16.max))
                    .littleEndian
                withUnsafeBytes(of: &value) { pcm.append(contentsOf: $0) }
            }
        }
        var wave = Data("RIFF".utf8)
        func appendUInt32(_ value: UInt32) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { wave.append(contentsOf: $0) }
        }
        func appendUInt16(_ value: UInt16) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { wave.append(contentsOf: $0) }
        }
        appendUInt32(UInt32(36 + pcm.count))
        wave.append(Data("WAVEfmt ".utf8))
        appendUInt32(16)
        appendUInt16(1)
        appendUInt16(1)
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2))
        appendUInt16(2)
        appendUInt16(16)
        wave.append(Data("data".utf8))
        appendUInt32(UInt32(pcm.count))
        wave.append(pcm)
        return wave
    }()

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
        stopFeastMusic()
    }
}
