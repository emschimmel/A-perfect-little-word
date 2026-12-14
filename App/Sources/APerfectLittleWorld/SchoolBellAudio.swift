import AppKit

@MainActor
final class SchoolBellAudio {
    private var sounds: [NSSound] = []

    func play() {
        sounds.removeAll { !$0.isPlaying }
        guard let url = Bundle.module.url(forResource: "school-bell", withExtension: "wav") else {
            NSLog("School bell audio resource is missing.")
            return
        }
        guard let sound = NSSound(contentsOf: url, byReference: false) else {
            NSLog("School bell audio resource could not be loaded.")
            return
        }
        guard sound.play() else {
            NSLog("School bell audio playback could not be started.")
            return
        }
        sounds.append(sound)
    }

    func stop() {
        sounds.forEach { $0.stop() }
        sounds.removeAll()
    }
}
