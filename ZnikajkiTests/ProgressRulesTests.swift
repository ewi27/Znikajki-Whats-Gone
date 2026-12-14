import Foundation
import Testing
@testable import Znikajki

/// SPEC F-04 (AC-04.1, AC-04.2), F-07 (AC-07.1), F-08 counters.
@Suite struct ProgressRulesTests {
    let forest = Catalog.land(.forest)!
    let date = Date(timeIntervalSince1970: 1_764_500_000)

    @Test func freshInstallUnlocksOnlyLevelOneInEveryLand() {
        let progress = ProgressData()
        for land in LandID.allCases {
            #expect(progress.isUnlocked(level: 1, in: land))
            for level in 2...7 { #expect(!progress.isUnlocked(level: level, in: land)) }
            #expect(progress.nextLevel(in: land) == 1)
        }
    }

    @Test func completingALevelUnlocksOnlyTheNextOneInThatLand() {
        var progress = ProgressData()
        _ = progress.recordCompletion(of: 1, in: forest, at: date)
        #expect(progress.isUnlocked(level: 2, in: .forest))
        #expect(!progress.isUnlocked(level: 3, in: .forest))
        #expect(!progress.isUnlocked(level: 2, in: .town))
        #expect(progress.nextLevel(in: .forest) == 2)
        #expect(progress.lastPlayedLand == "forest")
    }

    @Test func stickerIsAwardedOnlyOnFirstCompletion() {
        var progress = ProgressData()
        let first = progress.recordCompletion(of: 1, in: forest, at: date)
        #expect(first.isFirstCompletion)
        #expect(first.awardedSticker?.id == "forest.sticker01")
        #expect(progress.stickers["forest.sticker01"] == EarnedSticker(earnedAt: date, viewed: false))
        #expect(progress.unviewedStickerCount == 1)

        let replay = progress.recordCompletion(of: 1, in: forest, at: date.addingTimeInterval(60))
        #expect(!replay.isFirstCompletion)
        #expect(replay.awardedSticker == nil)
        #expect(progress.stickers.count == 1)
        #expect(progress.stickers["forest.sticker01"]?.earnedAt == date)
    }

    @Test func landCompletionIsReportedOnceAfterTheLastLevel() {
        var progress = ProgressData()
        var completions: [LevelCompletion] = []
        for level in 1...7 { completions.append(progress.recordCompletion(of: level, in: forest, at: date)) }
        #expect(completions.map(\.completedLand) == [false, false, false, false, false, false, true])
        #expect(progress.nextLevel(in: .forest) == nil)
        #expect(progress.recordCompletion(of: 7, in: forest, at: date).completedLand == false)
    }

    @Test func outOfRangeLevelsAreNeverUnlocked() {
        let progress = ProgressData()
        #expect(!progress.isUnlocked(level: 0, in: .forest))
        #expect(!progress.isUnlocked(level: 8, in: .forest))
    }
}

/// AppModel saving (AC-07.2, AC-11.1, SPEC §8 failed save).
@Suite struct AppModelSavingTests {
    let directory: URL
    let forest = Catalog.land(.forest)!

    init() throws {
        directory = URL.temporaryDirectory.appending(path: "AppModelSavingTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private func cleanUp() { try? FileManager.default.removeItem(at: directory) }

    @Test @MainActor func completionIsOnDiskBeforeItReturns() async {
        defer { cleanUp() }
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()
        let completion = await model.completeLevel(1, in: forest)
        #expect(completion.awardedSticker != nil)

        // A new store instance stands for a relaunch right after the reward appeared.
        let reloaded = await ProgressStore(directory: directory).load()
        #expect(reloaded.outcome == .loaded)
        #expect(reloaded.data.isCompleted(level: 1, in: .forest))
        #expect(reloaded.data.stickers["forest.sticker01"] != nil)
        #expect(!model.hasUnsavedChanges)
    }

    @Test @MainActor func failedSaveKeepsProgressAndRetriesLater() async throws {
        defer { cleanUp() }
        // A file where the directory should be makes every save fail.
        try Data("blocker".utf8).write(to: directory)
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()

        let completion = await model.completeLevel(1, in: forest)
        #expect(completion.isFirstCompletion)
        #expect(model.progress.isCompleted(level: 1, in: .forest))
        #expect(model.hasUnsavedChanges)

        try FileManager.default.removeItem(at: directory)
        await model.saveIfNeeded()
        #expect(!model.hasUnsavedChanges)
        #expect(await ProgressStore(directory: directory).load().data.isCompleted(level: 1, in: .forest))
    }

    @Test @MainActor func soundSettingSurvivesRelaunch() async {
        defer { cleanUp() }
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()
        await model.setSoundEnabled(false)
        #expect(await ProgressStore(directory: directory).load().data.settings.soundEnabled == false)
    }
}
