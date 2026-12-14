import AVFoundation
import Foundation
import Testing
@testable import Znikajki

/// Sound effects (SPEC F-09, DESIGN §9, D-26).
@Suite struct SoundTests {
    /// Records requested effects instead of playing them.
    final class RecordingOutput: SoundOutput {
        var played: [SoundEffect] = []
        func play(_ effect: SoundEffect) { played.append(effect) }
    }

    @Test(arguments: SoundEffect.allCases)
    func everyEffectShipsAndIsPlayable(effect: SoundEffect) throws {
        let url = try #require(effect.url())
        let player = try AVAudioPlayer(contentsOf: url)
        #expect(player.duration > 0.02)
        #expect(player.duration <= 2.0)   // fanfare ≤ 2 s; the others are shorter
    }

    @Test @MainActor func soundsPlayOnlyWhenEnabled() async {
        let directory = URL.temporaryDirectory.appending(path: "Slice3Tests-\(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: directory) }
        let output = RecordingOutput()
        let model = AppModel(store: ProgressStore(directory: directory), sounds: output)
        await model.start()

        model.play(.correct)
        await model.setSoundEnabled(false)
        model.play(.tryAgain)
        await model.setSoundEnabled(true)
        model.play(.fanfare)

        #expect(output.played == [.correct, .fanfare])   // AC-09.1
    }
}
