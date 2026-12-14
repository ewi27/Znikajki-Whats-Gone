import AVFoundation
import SwiftUI
import os

/// The app's seven sound effects (DESIGN §9). Files are synthesized by
/// `docs/design/assets/sounds/generate_sounds.py` (D-26) and ship in `Resources/Sounds`.
enum SoundEffect: String, CaseIterable, Sendable {
    case tap
    case appear
    case poof
    case correct
    case tryAgain = "try-again"
    case fanfare
    case lockTick = "lock-tick"

    func url(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: rawValue, withExtension: "wav")
    }
}

/// Plays a sound effect. The app uses `SoundPlayer`; UI tests and unit tests use silent or recording outputs.
protocol SoundOutput: AnyObject {
    func play(_ effect: SoundEffect)
    /// Loads everything needed to play without delay. Optional.
    func prepare()
}

extension SoundOutput {
    func prepare() {}
}

/// Short effects through `AVAudioPlayer` in the `.ambient` session: they respect the silent switch and
/// mix with other audio, so a parent's music keeps playing (SPEC F-09, AC-09.2).
/// The session and players are set up on first use, so launching the app touches no audio.
final class SoundPlayer: SoundOutput {
    private let bundle: Bundle
    private var players: [SoundEffect: AVAudioPlayer] = [:]
    private var isConfigured = false
    private let logger = Logger(subsystem: "com.ewi27.znikajki", category: "Sound")

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    func prepare() {
        configureIfNeeded()
    }

    func play(_ effect: SoundEffect) {
        configureIfNeeded()
        guard let player = players[effect] else { return }
        player.currentTime = 0
        player.play()
    }

    private func configureIfNeeded() {
        guard !isConfigured else { return }
        isConfigured = true
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            logger.error("Audio session setup failed: \(error.localizedDescription, privacy: .public)")
        }
        for effect in SoundEffect.allCases {
            guard let url = effect.url(in: bundle) else {
                logger.error("Missing sound \(effect.rawValue, privacy: .public)")
                continue
            }
            do {
                let player = try AVAudioPlayer(contentsOf: url)
                player.prepareToPlay()
                players[effect] = player
            } catch {
                logger.error("Unreadable sound \(effect.rawValue, privacy: .public)")
            }
        }
    }
}

/// Output that plays nothing (UI tests, previews).
final class SilentSoundOutput: SoundOutput {
    func play(_ effect: SoundEffect) {}
}

/// Environment action so any view, including shared button styles, can request a sound.
/// The root injects one that goes through `AppModel.play(_:)`, which honors the sound setting.
struct PlaySoundAction: Sendable {
    var action: @MainActor @Sendable (SoundEffect) -> Void = { _ in }

    @MainActor func callAsFunction(_ effect: SoundEffect) { action(effect) }
}

extension EnvironmentValues {
    @Entry var playSound = PlaySoundAction()
}
