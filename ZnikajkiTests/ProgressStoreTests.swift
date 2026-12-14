import Foundation
import Testing
@testable import Znikajki

/// Persistence behavior required by SPEC F-11 (AC-11.1, AC-11.3) and §7 (unknown IDs kept).
/// Each test uses its own temporary directory, removed afterwards: the user's real store is never touched.
@Suite struct ProgressStoreTests {
    let directory: URL

    init() throws {
        directory = URL.temporaryDirectory.appending(path: "ProgressStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func cleanUp() { try? FileManager.default.removeItem(at: directory) }

    private var primary: URL { directory.appending(path: ProgressStore.fileName) }
    private var backup: URL { directory.appending(path: ProgressStore.backupFileName) }

    private func files() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)).sorted()
    }

    private func sample() -> ProgressData {
        var data = ProgressData()
        data.lands["forest"] = LandProgress(completedLevels: [1, 2])
        data.stickers["forest.sticker01"] = EarnedSticker(earnedAt: Date(timeIntervalSince1970: 1_764_500_000), viewed: false)
        data.settings.soundEnabled = false
        return data
    }

    @Test func firstLaunchIsFreshAndWritesNothing() async throws {
        defer { cleanUp() }
        let result = await ProgressStore(directory: directory).load()
        #expect(result.outcome == .fresh)
        #expect(result.data == ProgressData())
        #expect(try files().isEmpty)
    }

    /// A file that can't be read (for example, file protection) is not treated as corrupt: it stays in
    /// place, the backup is used, and nothing is quarantined (audit R-03).
    @Test func unreadableButValidFileIsNotQuarantined() async throws {
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: primary.path(percentEncoded: false))
            cleanUp()
        }
        try await ProgressStore(directory: directory).save(sample())
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: primary.path(percentEncoded: false))

        let result = await ProgressStore(directory: directory).load()

        #expect(result.outcome == .recoveredFromBackup)
        #expect(result.data == sample())
        #expect(try files() == [ProgressStore.backupFileName, ProgressStore.fileName].sorted())
    }

    @Test func savedProgressSurvivesRelaunch() async throws {
        defer { cleanUp() }
        try await ProgressStore(directory: directory).save(sample())

        // A new store instance stands for a relaunch.
        let result = await ProgressStore(directory: directory).load()
        #expect(result.outcome == .loaded)
        #expect(result.data == sample())
        #expect(try files() == [ProgressStore.backupFileName, ProgressStore.fileName].sorted())
    }

    @Test func savedFileCarriesSchemaVersion() async throws {
        defer { cleanUp() }
        try await ProgressStore(directory: directory).save(sample())
        let json = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: primary)) as? [String: Any])
        #expect(json["schemaVersion"] as? Int == ProgressData.currentSchemaVersion)
    }

    @Test func corruptMainFileFallsBackToBackupAndIsKept() async throws {
        defer { cleanUp() }
        try await ProgressStore(directory: directory).save(sample())
        try Data("{ not json".utf8).write(to: primary)

        let result = await ProgressStore(directory: directory).load()
        #expect(result.outcome == .recoveredFromBackup)
        #expect(result.data == sample())
        let names = try files()
        #expect(names.contains(ProgressStore.backupFileName))
        #expect(!names.contains(ProgressStore.fileName))
        #expect(names.filter { $0.hasPrefix("progress.corrupt-") }.count == 1)
    }

    @Test func bothFilesCorruptStartsFreshWithoutDeletingThem() async throws {
        defer { cleanUp() }
        try Data("garbage".utf8).write(to: primary)
        try Data("garbage".utf8).write(to: backup)

        let store = ProgressStore(directory: directory)
        let result = await store.load()
        #expect(result.outcome == .unreadable)
        #expect(result.data == ProgressData())
        #expect(try files().filter { $0.contains(".corrupt-") }.count == 2)

        // A later save must not overwrite the kept copies.
        try await store.save(sample())
        #expect(try files().filter { $0.contains(".corrupt-") }.count == 2)
    }

    @Test func unknownIDsFromNewerVersionsAreKept() async throws {
        defer { cleanUp() }
        let json = """
        {"schemaVersion":1,
         "lands":{"forest":{"completedLevels":[1]},"space":{"completedLevels":[1,2,3]}},
         "stickers":{"space.sticker01":{"earnedAt":"2026-11-30T10:00:00Z","viewed":true}},
         "settings":{"soundEnabled":true}}
        """
        try Data(json.utf8).write(to: primary)

        let store = ProgressStore(directory: directory)
        let loaded = await store.load()
        #expect(loaded.outcome == .loaded)
        try await store.save(loaded.data)

        let reloaded = await ProgressStore(directory: directory).load().data
        #expect(reloaded.lands["space"]?.completedLevels == [1, 2, 3])
        #expect(reloaded.stickers["space.sticker01"]?.viewed == true)
    }

    @Test func fileWithoutOptionalSectionsLoadsWithDefaults() async throws {
        defer { cleanUp() }
        try Data(#"{"schemaVersion":1}"#.utf8).write(to: primary)
        let result = await ProgressStore(directory: directory).load()
        #expect(result.outcome == .loaded)
        #expect(result.data == ProgressData())
        #expect(result.data.settings.soundEnabled)
    }

    @Test @MainActor func appModelLoadsSavedProgressAtStart() async throws {
        defer { cleanUp() }
        let store = ProgressStore(directory: directory)
        try await store.save(sample())
        let model = AppModel(store: store)
        await model.start()
        #expect(model.loadOutcome == .loaded)
        #expect(model.progress == sample())
    }
}

/// The real store lives in `Library/Application Support/Progress`: the space must not break loading.
/// `URL.path()` percent-encodes it ("Application%20Support"), so file checks must use the plain path
/// (device bug, TestFlight 1.0 (1): progress lost after relaunch).
@Suite struct ProgressStorePathTests {
    @Test func reloadsFromADirectoryWithASpaceInItsPath() async throws {
        let root = URL.temporaryDirectory.appending(path: "Path Tests \(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        let directory = root.appending(path: "Application Support/Progress", directoryHint: .isDirectory)
        var data = ProgressData()
        data.lands["forest"] = LandProgress(completedLevels: [1])

        try await ProgressStore(directory: directory).save(data)
        let result = await ProgressStore(directory: directory).load()

        #expect(result.outcome == .loaded)
        #expect(result.data == data)
    }

    @Test func removesQuarantinedFilesFromADirectoryWithASpaceInItsPath() async throws {
        let root = URL.temporaryDirectory.appending(path: "Path Tests \(UUID().uuidString)", directoryHint: .isDirectory)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let quarantined = root.appending(path: "progress.corrupt-1.json")
        try Data("x".utf8).write(to: quarantined)

        let failures = await ProgressStore(directory: root).removeQuarantinedFiles()

        #expect(failures == 0)
        #expect(!FileManager.default.fileExists(atPath: quarantined.path(percentEncoded: false)))
    }
}
