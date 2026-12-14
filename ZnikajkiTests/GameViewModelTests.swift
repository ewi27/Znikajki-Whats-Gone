import Testing
@testable import Znikajki

/// SPEC F-05/F-06: phase flow, "Ready!", pause, VoiceOver hold, retries, "Look again", completion.
@Suite @MainActor struct GameViewModelTests {
    let forest = Catalog.land(.forest)!

    private func model(level number: Int = 1, seed: UInt64 = 1) -> GameViewModel {
        GameViewModel(land: forest, level: Catalog.levels[number - 1], seed: seed)
    }

    /// Moves a fresh round to the answering phase through the normal timers.
    private func toAnswering(_ game: GameViewModel) {
        game.advance(by: GameViewModel.showDuration)
        game.advance(by: Double(game.level.memorizeSeconds))
        game.advance(by: GameViewModel.coverDuration)
    }

    private func wrongOption(_ game: GameViewModel) -> Item {
        game.round.options.first { $0 != game.round.missing }!
    }

    @Test func phasesFollowTheirTimers() {
        let game = model()
        #expect(game.phase == .showing)
        game.advance(by: GameViewModel.showDuration)
        #expect(game.phase == .memorizing)
        game.advance(by: Double(game.level.memorizeSeconds) - 0.1)
        #expect(game.phase == .memorizing)
        #expect(game.memorizeFraction > 0)
        game.advance(by: 0.1)
        #expect(game.phase == .covering)
        game.advance(by: GameViewModel.coverDuration)
        #expect(game.phase == .answering)
        game.advance(by: 600)   // no time limit for answering
        #expect(game.phase == .answering)
    }

    @Test func readyEndsMemorizingImmediately() {
        let game = model()
        game.advance(by: GameViewModel.showDuration)
        game.finishMemorizing()
        #expect(game.phase == .covering)
    }

    @Test func pauseStopsTheTimerUntilResumed() {
        let game = model()
        game.advance(by: GameViewModel.showDuration)
        game.advance(by: 1)
        let before = game.memorizeRemaining
        game.pause()
        game.advance(by: 30)
        #expect(game.phase == .memorizing)
        #expect(game.memorizeRemaining == before)
        game.resume()
        game.advance(by: 1)
        #expect(game.memorizeRemaining == before - 1)
    }

    @Test func pauseIsIgnoredWhileAnswering() {
        let game = model()
        toAnswering(game)
        game.pause()
        #expect(!game.isPaused)
    }

    @Test func voiceOverHoldStopsMemorizeTime() {
        let game = model()
        game.isTimerHeld = true
        game.advance(by: GameViewModel.showDuration)
        game.advance(by: 120)
        #expect(game.phase == .memorizing)
        game.finishMemorizing()
        #expect(game.phase == .covering)
    }

    @Test func wrongAnswerDimsTheOptionAndNeverEndsTheLevel() {
        let game = model(level: 3)
        toAnswering(game)
        let wrong = wrongOption(game)
        #expect(game.choose(wrong) == false)
        #expect(game.rejected == [wrong.id])
        #expect(game.hasMistakeInRound)
        #expect(game.phase == .answering)
        #expect(game.choose(wrong) == nil)   // disabled for the rest of the round
        #expect(game.wrongAnswerCount == 1)
    }

    @Test func lookAgainReplaysTheSameBoardAndKeepsRejectedOptions() {
        let game = model(level: 3)
        toAnswering(game)
        let round = game.round
        let wrong = wrongOption(game)
        game.choose(wrong)
        game.lookAgain()
        #expect(game.phase == .showing)
        #expect(game.round == round)
        #expect(game.rejected == [wrong.id])
        #expect(game.memorizeRemaining == Double(game.level.memorizeSeconds))
        toAnswering(game)
        #expect(game.choose(game.round.missing) == true)
    }

    @Test func lookAgainNeedsAMistakeFirst() {
        let game = model()
        toAnswering(game)
        game.lookAgain()
        #expect(game.phase == .answering)
    }

    @Test func tapsOutsideTheAnswerPhaseAreIgnored() {
        let game = model()
        #expect(game.choose(game.round.missing) == nil)
        #expect(game.phase == .showing)
    }

    @Test func correctAnswersAdvanceRoundsUntilTheLevelIsFinished() {
        let game = model(level: 1, seed: 99)
        var missingItems: [Item] = []
        for round in 0..<game.level.rounds {
            #expect(game.roundIndex == round)
            toAnswering(game)
            missingItems.append(game.round.missing)
            #expect(game.choose(game.round.missing) == true)
            #expect(game.phase == .correct)
            game.advance(by: GameViewModel.correctDuration)
        }
        #expect(game.phase == .finished)
        for (previous, next) in zip(missingItems, missingItems.dropFirst()) {
            #expect(previous != next)
        }
    }

    @Test func newRoundStartsWithACleanSlate() {
        let game = model(level: 3)
        toAnswering(game)
        game.choose(wrongOption(game))
        game.choose(game.round.missing)
        game.advance(by: GameViewModel.correctDuration)
        #expect(game.roundIndex == 1)
        #expect(game.phase == .showing)
        #expect(game.rejected.isEmpty)
        #expect(!game.hasMistakeInRound)
    }

    @Test func onlyTheTappedWrongOptionChangesItsWiggleCounter() {
        let game = model(level: 3)
        toAnswering(game)
        let wrongs = game.round.options.filter { $0 != game.round.missing }
        game.choose(wrongs[0])
        #expect(game.wrongTaps == [wrongs[0].id: 1])
        game.choose(wrongs[1])
        #expect(game.wrongTaps == [wrongs[0].id: 1, wrongs[1].id: 1])   // the first stays at 1
    }

    @Test func aLongJumpDuringTheCoverOnlyReachesTheAnswerPhase() {
        let game = model()
        game.advance(by: GameViewModel.showDuration)
        game.finishMemorizing()
        game.advance(by: 3_600)
        #expect(game.phase == .answering)
    }

    @Test func aLongJumpAfterACorrectAnswerStartsOnlyTheNextRound() {
        let game = model(level: 1)
        toAnswering(game)
        game.choose(game.round.missing)
        game.advance(by: 3_600)
        #expect(game.roundIndex == 1)
        #expect(game.phase == .showing)
    }

    /// The board switches to the missing-item state only while the cover is fully closed,
    /// never while it is still sliding in or after it opens (user report: item visible as the cover left).
    @Test func boardSwitchesOnlyUnderTheClosedCover() {
        let game = model(level: 2)
        game.advance(by: GameViewModel.showDuration)
        #expect(!game.showsRevealedBoard)
        game.finishMemorizing()
        #expect(game.phase == .covering)
        #expect(!game.isCoverClosed)
        #expect(!game.showsRevealedBoard)          // cover still sliding in: board unchanged
        game.advance(by: GameViewModel.coverClosedAfter)
        #expect(game.isCoverClosed)
        #expect(game.showsRevealedBoard)           // switched underneath the closed cover
        game.advance(by: GameViewModel.coverDuration)
        #expect(game.phase == .answering)
        #expect(game.showsRevealedBoard)           // already revealed when the cover opens
        #expect(GameViewModel.coverClosedAfter < GameViewModel.coverDuration)
    }
}
