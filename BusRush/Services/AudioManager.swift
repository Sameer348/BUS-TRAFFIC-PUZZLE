import AVFoundation
import UIKit

enum Sound: String, CaseIterable {
    case tap, move, bump, board, depart, win, fail, booster, coin
}

/// Plays the bundled, locally generated sounds. Uses the "ambient" audio session so it
/// respects the silent switch and mixes politely with the player's own music.
@MainActor
final class AudioManager {
    static let shared = AudioManager()

    private var pools: [Sound: [AVAudioPlayer]] = [:]
    private var music: AVAudioPlayer?
    private var lastPlayed: [Sound: TimeInterval] = [:]
    private(set) var settings = GameSettings()

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        for s in Sound.allCases {
            guard let url = Bundle.main.url(forResource: s.rawValue, withExtension: "wav") else { continue }
            let copies = (s == .board || s == .tap) ? 4 : 2
            pools[s] = (0..<copies).compactMap { _ in
                let p = try? AVAudioPlayer(contentsOf: url)
                p?.prepareToPlay()
                return p
            }
        }
        if let url = Bundle.main.url(forResource: "music", withExtension: "m4a") {
            music = try? AVAudioPlayer(contentsOf: url)
            music?.numberOfLoops = -1
            music?.prepareToPlay()
        }
    }

    func apply(_ settings: GameSettings) {
        self.settings = settings
        music?.volume = Float(settings.musicVolume)
        if settings.musicOn && settings.musicVolume > 0.01 {
            if music?.isPlaying == false {
                try? AVAudioSession.sharedInstance().setActive(true)
                music?.play()
            }
        } else {
            music?.pause()
        }
    }

    func play(_ sound: Sound, volume: Float = 1) {
        guard settings.soundOn, settings.soundVolume > 0.01, let pool = pools[sound] else { return }
        let now = Date().timeIntervalSinceReferenceDate
        // Rapid repeats of the same sound (a burst of boarding riders) are thinned out.
        if let last = lastPlayed[sound], now - last < 0.035 { return }
        lastPlayed[sound] = now
        guard let player = pool.first(where: { !$0.isPlaying }) ?? pool.first else { return }
        player.volume = Float(settings.soundVolume) * volume
        player.currentTime = 0
        player.play()
    }

    func pauseMusic() { music?.pause() }

    func resumeMusic() { apply(settings) }
}

/// Optional haptic feedback.
@MainActor
enum Haptics {
    static var enabled = true

    static func light() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func error() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    static func success() {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
