import Foundation
import Observation

/// State machine of one level (SPEC F-05, F-06; DESIGN S-07).
///
/// Time is driven from outside through `advance(by:)`: the view calls it from a ticking task,
/// tests call it directly, so no test has to sleep.
@Observable
final class GameViewModel {
    enum Phase: Equatable {
        /// Tiles appear.
        case showing
        /// The child memorizes; the sun track runs (unless paused or held for VoiceOver).
        case memorizing
        /// The board is covered so nobody can see which item vanishes.
        case covering
        /// Board with one item missing; the tray waits for an answer. No time limit.
        case answering
        /// Correct answer feedback, then the next round starts automatically.
        case correct
        /// All rounds done; the screen records the completion and shows the reward.
        case finished
    }

    static let showDuration = 0.6
    static let coverDuration = 1.0
    /// From this point of the cover phase the cover fully hides the board, so the board may switch to
    /// its revealed state (one item missing) underneath it. The cover's own slide-in takes less than this.
    /// 0.7 s leaves a wide margin after the cover's slide-in has finished (audit R-02).
    static let coverClosedAfter = 0.7
    static let correctDuration = 1.5

    let land: Land
    let level: LevelConfig

    private(set) var roundIndex = 0
    private(set) var round: Round
    private(set) var phase: Phase = .showing
    /// Options already tried in this round; dimmed and disabled (AC-06.2).
    private(set) var rejected: Set<String> = []
    /// After the first mistake in a round the "Look again" button appears (AC-06.3).
    private(set) var hasMistakeInRound = false
    /// Increments on every wrong answer; the view uses it to trigger the wiggle.
    private(set) var wrongAnswerCount = 0
    private(set) var lastWrongItemID: String?
    /// Wrong taps per option ID over the whole level. Only the tapped option's value changes,
    /// so only that tile wiggles (review R-01).
    private(set) var wrongTaps: [String: Int] = [:]
    private(set) var memorizeRemaining: Double
    /// Set while the app was interrupted during show/memorize (DESIGN S-06).
    private(set) var isPaused = false
    /// While VoiceOver runs, the memorize time doesn't advance (DESIGN §9, D-22).
    var isTimerHeld = false
    /// Increments every time tiles are shown (new round or "Look again"); drives the pop-in animation.
    private(set) var showCount = 0

    private var phaseElapsed = 0.0
    private var rng: SeededRandomNumberGenerator

    init(land: Land, level: LevelConfig, seed: UInt64) {
        self.land = land
        self.level = level
        var rng = SeededRandomNumberGenerator(seed: seed)
        self.round = RoundGenerator.makeRound(pool: land.items, level: level, using: &rng)
        self.rng = rng
        self.memorizeRemaining = Double(level.memorizeSeconds)
    }

    /// Remaining memorize time as a fraction (1 = full), for the sun track.
    var memorizeFraction: Double {
        max(0, memorizeRemaining / Double(level.memorizeSeconds))
    }

    var canFinishMemorizing: Bool { phase == .showing || phase == .memorizing }

    /// True while the cover completely hides the board. The board switches to the missing-item state
    /// only then, so the vanishing item is never visible while the cover opens again.
    var isCoverClosed: Bool {
        phase == .covering && phaseElapsed >= Self.coverClosedAfter
    }

    /// Whether the board shows the round after the item vanished (gap or reshuffle).
    var showsRevealedBoard: Bool {
        switch phase {
        case .covering: isCoverClosed
        case .answering, .correct, .finished: true
        case .showing, .memorizing: false
        }
    }

    func advance(by seconds: Double) {
        guard !isPaused, seconds > 0 else { return }
        switch phase {
        case .showing:
            phaseElapsed += seconds
            if phaseElapsed >= Self.showDuration { enter(.memorizing) }
        case .memorizing:
            guard !isTimerHeld else { return }
            memorizeRemaining -= seconds
            if memorizeRemaining <= 0 { enter(.covering) }
        case .covering:
            phaseElapsed += seconds
            if phaseElapsed >= Self.coverDuration { enter(.answering) }
        case .correct:
            phaseElapsed += seconds
            if phaseElapsed >= Self.correctDuration { nextRoundOrFinish() }
        case .answering, .finished:
            break
        }
    }

    /// "Gotowe!" ends memorizing immediately (AC-05.6).
    func finishMemorizing() {
        guard canFinishMemorizing else { return }
        isPaused = false
        enter(.covering)
    }

    /// Returns true for the missing item, false for a wrong option, nil when the tap is ignored.
    @discardableResult
    func choose(_ item: Item) -> Bool? {
        guard phase == .answering, !rejected.contains(item.id), round.options.contains(item) else { return nil }
        if item == round.missing {
            enter(.correct)
            return true
        }
        rejected.insert(item.id)
        hasMistakeInRound = true
        wrongAnswerCount += 1
        lastWrongItemID = item.id
        wrongTaps[item.id, default: 0] += 1
        return false
    }

    /// Replays show + memorize with the same board and the same missing item (AC-06.3).
    /// Rejected options stay rejected.
    func lookAgain() {
        guard phase == .answering, hasMistakeInRound else { return }
        memorizeRemaining = Double(level.memorizeSeconds)
        enter(.showing)
    }

    /// The app became inactive. Only show/memorize pause; the answer phase has no timer.
    func pause() {
        guard phase == .showing || phase == .memorizing else { return }
        isPaused = true
    }

    func resume() {
        isPaused = false
    }

    private func enter(_ next: Phase) {
        phase = next
        phaseElapsed = 0
        if next == .showing { showCount += 1 }
    }

    private func nextRoundOrFinish() {
        guard roundIndex + 1 < level.rounds else {
            enter(.finished)
            return
        }
        roundIndex += 1
        round = RoundGenerator.makeRound(pool: land.items, level: level, previousMissing: round.missing, using: &rng)
        rejected = []
        hasMistakeInRound = false
        lastWrongItemID = nil
        memorizeRemaining = Double(level.memorizeSeconds)
        enter(.showing)
    }
}
