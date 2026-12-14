import Foundation

/// One round of the game (SPEC F-05).
nonisolated struct Round: Equatable, Sendable {
    /// Items shown during show/memorize, in board order.
    let board: [Item]
    /// The item that disappears.
    let missing: Item
    /// Board after the cover. Levels 1–5: same positions with `nil` at the gap.
    /// Levels 6–7: remaining items reshuffled, no gap.
    let revealed: [Item?]
    /// Answer options: the missing item once plus distractors that were not on the board, shuffled.
    let options: [Item]
}

nonisolated enum RoundGenerator {
    /// Builds a round from a land's item pool.
    /// - Parameter previousMissing: the item that went missing in the previous round of the same level;
    ///   it may appear on the board but won't go missing again (AC-05.4).
    static func makeRound<R: RandomNumberGenerator>(
        pool: [Item],
        level: LevelConfig,
        previousMissing: Item? = nil,
        using rng: inout R
    ) -> Round {
        precondition(pool.count >= level.itemsOnBoard + level.answerOptions - 1, "Item pool too small for level \(level.number)")

        let board = Array(pool.shuffled(using: &rng).prefix(level.itemsOnBoard))
        let candidates = board.filter { $0 != previousMissing }
        let missing = candidates.randomElement(using: &rng) ?? board[0]

        let revealed: [Item?]
        if level.reshufflesAfterCover {
            revealed = board.filter { $0 != missing }.shuffled(using: &rng)
        } else {
            revealed = board.map { $0 == missing ? nil : $0 }
        }

        let distractors = pool
            .filter { !board.contains($0) }
            .shuffled(using: &rng)
            .prefix(level.answerOptions - 1)
        let options = ([missing] + distractors).shuffled(using: &rng)

        return Round(board: board, missing: missing, revealed: revealed, options: options)
    }
}

/// Small deterministic generator (SplitMix64) for tests and the UI-test mode.
nonisolated struct SeededRandomNumberGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
