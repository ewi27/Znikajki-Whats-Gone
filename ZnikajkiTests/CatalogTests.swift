import Testing
import UIKit
@testable import Znikajki

/// Structural invariants of the bundled content catalog (SPEC F-03, F-04, F-15, §7).
@Suite struct CatalogTests {
    @Test func landsMatchSpecOrder() {
        #expect(Catalog.lands.map(\.id) == [.forest, .town, .dino, .ocean, .garden, .toys])
    }

    @Test func levelTableMatchesSpec() {
        let table = Catalog.levels.map { [$0.number, $0.itemsOnBoard, $0.answerOptions, $0.rounds, $0.memorizeSeconds] }
        #expect(table == [
            [1, 3, 2, 3, 6], [2, 4, 3, 3, 7], [3, 5, 3, 4, 7], [4, 5, 4, 4, 6],
            [5, 6, 4, 4, 7], [6, 7, 5, 4, 8], [7, 8, 5, 4, 8],
        ])
        #expect(Catalog.levels.map(\.reshufflesAfterCover) == [false, false, false, false, false, true, true])
        #expect(Catalog.levels.count == Catalog.levelsPerLand)
    }

    @Test(arguments: Catalog.levels)
    func memorizeTimeNeverBelowOneSecondPerItem(level: LevelConfig) {
        #expect(level.memorizeSeconds >= level.itemsOnBoard)
    }

    @Test func idsAreUniqueAcrossTheCatalog() {
        let ids = Catalog.lands.flatMap { $0.items.map(\.id) + $0.stickers.map(\.id) }
        #expect(Set(ids).count == ids.count)
    }

    /// Lands with finished content: each pool covers the hardest level and each level awards one sticker.
    @Test(arguments: LandID.allCases)
    func finishedLandIsComplete(id: LandID) throws {
        let land = try #require(Catalog.land(id))
        let hardest = try #require(Catalog.levels.last)
        // Board items plus distractors (options minus the missing one) must come from distinct pool items.
        #expect(land.items.count >= hardest.itemsOnBoard + hardest.answerOptions - 1)
        #expect(land.items.count == 12)
        #expect(land.stickers.map(\.level) == Array(1...Catalog.levelsPerLand))
        #expect(land.isPlayable)
        #expect(land.items.allSatisfy { $0.id.hasPrefix("\(id.rawValue).") && $0.land == id })
        #expect(land.stickers.allSatisfy { $0.id.hasPrefix("\(id.rawValue).") && $0.land == id })
    }

    @Test func everyReferencedAssetExistsInTheAppBundle() {
        let names = Catalog.lands.flatMap { land in
            land.items.map(\.assetName) + land.stickers.map(\.assetName) + [land.coverAssetName].compactMap { $0 }
        }
        #expect(!names.isEmpty)
        for name in names {
            #expect(UIImage(named: name) != nil, "Missing asset: \(name)")
        }
    }
}
