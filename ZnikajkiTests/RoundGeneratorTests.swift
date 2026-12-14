import Testing
@testable import Znikajki

/// SPEC F-05: AC-05.1, AC-05.2, AC-05.3, AC-05.4.
@Suite struct RoundGeneratorTests {
    let pool = Catalog.land(.forest)!.items

    @Test(arguments: Catalog.levels)
    func roundRespectsLevelRules(level: LevelConfig) {
        for seed in UInt64(0)..<200 {
            var rng = SeededRandomNumberGenerator(seed: seed)
            let round = RoundGenerator.makeRound(pool: pool, level: level, using: &rng)

            #expect(round.board.count == level.itemsOnBoard)
            #expect(Set(round.board).count == level.itemsOnBoard)
            #expect(round.board.contains(round.missing))

            // Exactly one item is missing after the cover (AC-05.2).
            let shown = round.revealed.compactMap { $0 }
            #expect(shown.count == level.itemsOnBoard - 1)
            #expect(Set(shown) == Set(round.board).subtracting([round.missing]))
            if level.reshufflesAfterCover {
                #expect(round.revealed.count == level.itemsOnBoard - 1)
            } else {
                #expect(round.revealed.count == level.itemsOnBoard)
                let gap = round.revealed.firstIndex(where: { $0 == nil })
                #expect(gap == round.board.firstIndex(of: round.missing))
                for (index, item) in round.revealed.enumerated() where item != nil {
                    #expect(item == round.board[index])
                }
            }

            // Options: the missing item once plus distractors not on the board (AC-05.3).
            #expect(round.options.count == level.answerOptions)
            #expect(round.options.filter { $0 == round.missing }.count == 1)
            #expect(Set(round.options).count == level.answerOptions)
            for option in round.options where option != round.missing {
                #expect(!round.board.contains(option))
            }
        }
    }

    @Test(arguments: Catalog.levels)
    func sameItemNeverGoesMissingTwiceInARow(level: LevelConfig) {
        var rng = SeededRandomNumberGenerator(seed: 7)
        var previous: Item?
        for _ in 0..<300 {
            let round = RoundGenerator.makeRound(pool: pool, level: level, previousMissing: previous, using: &rng)
            #expect(round.missing != previous)
            previous = round.missing
        }
    }

    @Test func sameSeedGivesSameRound() {
        var first = SeededRandomNumberGenerator(seed: 42)
        var second = SeededRandomNumberGenerator(seed: 42)
        let level = Catalog.levels[4]
        #expect(RoundGenerator.makeRound(pool: pool, level: level, using: &first)
                == RoundGenerator.makeRound(pool: pool, level: level, using: &second))
    }
}
