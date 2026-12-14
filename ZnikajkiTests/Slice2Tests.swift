import Foundation
import Testing
@testable import Znikajki

/// Album counting (SPEC F-08, AC-08.1).
@Suite struct AlbumTests {
    let forest = Catalog.land(.forest)!

    @Test func albumHasSevenSlotsPerLand() {
        #expect(ProgressData.albumSlotCount == 42)
    }

    @Test func earnedCountsPerLandAndTotal() {
        var progress = ProgressData()
        #expect(progress.earnedStickerCount == 0)
        _ = progress.recordCompletion(of: 1, in: forest, at: .now)
        _ = progress.recordCompletion(of: 2, in: forest, at: .now)
        progress.stickers["space.sticker01"] = EarnedSticker(earnedAt: .now, viewed: false)   // unknown ID: kept, not counted
        #expect(progress.earnedStickerCount(in: forest) == 2)
        #expect(progress.earnedStickerCount == 2)
    }

    @Test func slotStates() {
        var progress = ProgressData()
        _ = progress.recordCompletion(of: 1, in: forest, at: .now)
        let earned = AlbumSlot(land: forest, level: 1, progress: progress)
        let hidden = AlbumSlot(land: forest, level: 2, progress: progress)
        #expect(earned.isEarned && earned.isNew)
        #expect(!hidden.isEarned && !hidden.isNew)
        #expect(hidden.sticker?.id == "forest.sticker02")   // known sticker, art not revealed until earned (AC-08.2)
    }
}

/// Reset and "new" marks through AppModel with a temporary store (SPEC F-10, AC-10.2, AC-08.4).
@Suite struct ResetAndViewedTests {
    let directory: URL
    let forest = Catalog.land(.forest)!

    init() {
        directory = URL.temporaryDirectory.appending(path: "Slice2Tests-\(UUID().uuidString)", directoryHint: .isDirectory)
    }

    private func cleanUp() { try? FileManager.default.removeItem(at: directory) }

    @Test @MainActor func resetClearsProgressAndKeepsSettings() async throws {
        defer { cleanUp() }
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()
        _ = await model.completeLevel(1, in: forest)
        await model.setSoundEnabled(false)

        try await model.resetProgress()

        #expect(model.progress.lands.isEmpty)
        #expect(model.progress.stickers.isEmpty)
        #expect(model.progress.lastPlayedLand == nil)
        #expect(model.progress.settings.soundEnabled == false)
        #expect(model.showsResetConfirmation)
        let onDisk = await ProgressStore(directory: directory).load().data
        #expect(onDisk == model.progress)
    }

    @Test @MainActor func resetAlsoDeletesQuarantinedCopies() async throws {
        defer { cleanUp() }
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()
        _ = await model.completeLevel(1, in: forest)
        // Simulate quarantined copies left by earlier unreadable files, plus an unrelated file.
        for name in ["progress.corrupt-1.json", "progress.backup.corrupt-2.json", "notes.txt"] {
            try Data("old".utf8).write(to: directory.appending(path: name))
        }

        try await model.resetProgress()

        let remaining = Set(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)))
        #expect(remaining == [ProgressStore.fileName, ProgressStore.backupFileName, "notes.txt"])
    }

    /// A change made before the launch load finished must not overwrite the saved progress (audit R-01).
    @Test @MainActor func changeBeforeLoadKeepsSavedProgress() async throws {
        defer { cleanUp() }
        let first = AppModel(store: ProgressStore(directory: directory))
        await first.start()
        _ = await first.completeLevel(1, in: forest)

        let relaunched = AppModel(store: ProgressStore(directory: directory))
        await relaunched.setSoundEnabled(false)   // no start() yet: the change waits for the load

        #expect(relaunched.progress.isCompleted(level: 1, in: .forest))
        #expect(relaunched.progress.settings.soundEnabled == false)
        let onDisk = await ProgressStore(directory: directory).load().data
        #expect(onDisk.isCompleted(level: 1, in: .forest))
        #expect(onDisk.settings.soundEnabled == false)
    }

    @Test @MainActor func failedResetLeavesEverythingUnchanged() async throws {
        defer { cleanUp() }
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()
        _ = await model.completeLevel(1, in: forest)
        let before = model.progress

        // Replace the store directory with a file so every save fails.
        try FileManager.default.removeItem(at: directory)
        try Data("blocker".utf8).write(to: directory)

        await #expect(throws: (any Error).self) { try await model.resetProgress() }
        #expect(model.progress == before)
        #expect(!model.showsResetConfirmation)
    }

    @Test @MainActor func viewedStickersLoseTheirNewMark() async {
        defer { cleanUp() }
        let model = AppModel(store: ProgressStore(directory: directory))
        await model.start()
        _ = await model.completeLevel(1, in: forest)
        #expect(model.progress.unviewedStickerCount == 1)
        await model.markStickersViewed(["forest.sticker01"])
        #expect(model.progress.unviewedStickerCount == 0)
        #expect(await ProgressStore(directory: directory).load().data.stickers["forest.sticker01"]?.viewed == true)
    }
}

/// Local legal documents (SPEC F-10a).
@Suite struct LegalDocumentTests {
    @Test(arguments: LegalDocument.allCases)
    func bothLanguagesShipWithTheApp(document: LegalDocument) throws {
        let polish = try #require(document.markdown(localization: "pl"))
        let english = try #require(document.markdown(localization: "en"))
        #expect(polish != english)
        // The public portfolio copy ships sample texts instead of the real documents.
        #expect(polish.contains("**Przykładowy tekst.**"))
        #expect(english.contains("**Sample text.**"))
    }

    @Test func parserReadsTheSupportedSubset() {
        let markdown = """
        <!-- comment -->
        # Title shown in the top bar

        First line
        continues here.

        ## Section
        ### Detail
        - one
        * two
        """
        #expect(DocumentParser.blocks(from: markdown) == [
            .paragraph("First line continues here."),
            .heading("Section"),
            .subheading("Detail"),
            .listItem("one"),
            .listItem("two"),
        ])
    }

    @Test func linksBecomePlainText() {
        let text = DocumentParser.inlineText("See [our page](https://example.com) and **this**.")
        #expect(text.runs.allSatisfy { $0.link == nil })
        #expect(String(text.characters) == "See our page and this.")
    }
}
