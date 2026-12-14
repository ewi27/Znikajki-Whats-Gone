import Foundation
import os

/// Owns the progress file on disk (SPEC F-11).
///
/// - Saves are atomic; after every successful save the same data is also written as the backup
///   ("last good copy").
/// - An unreadable file is never deleted or silently replaced: it is renamed to
///   `progress.corrupt-<timestamp>.json` and kept for diagnosis, and the backup is used instead.
/// - An actor, so all file access is serialized and runs off the main actor.
actor ProgressStore {
    // `nonisolated` value types: returned from the actor to MainActor callers.
    nonisolated enum LoadOutcome: Equatable, Sendable {
        /// No saved data yet (first launch).
        case fresh
        case loaded
        /// The main file was missing or unreadable; the backup was used.
        case recoveredFromBackup
        /// Neither file was readable; both were kept aside and the app starts fresh.
        case unreadable
    }

    nonisolated struct LoadResult: Sendable {
        let data: ProgressData
        let outcome: LoadOutcome
    }

    static let fileName = "progress.json"
    static let backupFileName = "progress.backup.json"

    private let directory: URL
    private let logger = Logger(subsystem: "com.ewi27.znikajki", category: "ProgressStore")

    init(directory: URL) {
        self.directory = directory
    }

    /// `Application Support/Progress` inside the app container (included in device backups).
    static func defaultDirectory() throws -> URL {
        try FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appending(path: "Progress", directoryHint: .isDirectory)
    }

    private var primaryURL: URL { directory.appending(path: Self.fileName) }
    private var backupURL: URL { directory.appending(path: Self.backupFileName) }

    func load() -> LoadResult {
        let fileManager = FileManager.default
        let primaryExists = fileManager.fileExists(atPath: primaryURL.path(percentEncoded: false))
        let backupExists = fileManager.fileExists(atPath: backupURL.path(percentEncoded: false))

        if !primaryExists && !backupExists {
            return LoadResult(data: ProgressData(), outcome: .fresh)
        }

        if primaryExists {
            do {
                return LoadResult(data: try decode(primaryURL), outcome: .loaded)
            } catch let error as DecodingError {
                logger.error("Progress file unreadable: \(error.localizedDescription, privacy: .public)")
                quarantine(primaryURL)
            } catch {
                // A read error (I/O, file protection) doesn't mean the file is bad: leave it in place (audit R-03).
                logger.error("Progress file could not be read: \(error.localizedDescription, privacy: .public)")
            }
        }

        if backupExists {
            do {
                return LoadResult(data: try decode(backupURL), outcome: .recoveredFromBackup)
            } catch let error as DecodingError {
                logger.error("Backup progress file unreadable: \(error.localizedDescription, privacy: .public)")
                quarantine(backupURL)
            } catch {
                logger.error("Backup progress file could not be read: \(error.localizedDescription, privacy: .public)")
            }
        }

        return LoadResult(data: ProgressData(), outcome: .unreadable)
    }

    func save(_ data: ProgressData) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let encoded = try encoder.encode(data)
        try encoded.write(to: primaryURL, options: .atomic)
        try encoded.write(to: backupURL, options: .atomic)
    }

    /// Deletes the quarantined copies of unreadable files (they may hold old progress).
    /// Used by "Delete all progress" (D-44). Best effort: returns how many files could not be removed.
    @discardableResult
    func removeQuarantinedFiles() -> Int {
        let fileManager = FileManager.default
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path(percentEncoded: false))) ?? []
        var failures = 0
        for name in names where name.hasPrefix("progress") && name.contains(".corrupt-") && name.hasSuffix(".json") {
            do {
                try fileManager.removeItem(at: directory.appending(path: name))
            } catch {
                failures += 1
                logger.error("Could not remove a quarantined file: \(error.localizedDescription, privacy: .public)")
            }
        }
        return failures
    }

    private func decode(_ url: URL) throws -> ProgressData {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(ProgressData.self, from: Data(contentsOf: url))
    }

    /// Moves an unreadable file aside so it is kept for diagnosis and never overwritten.
    private func quarantine(_ url: URL) {
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let base = url.deletingPathExtension().lastPathComponent
        let target = directory.appending(path: "\(base).corrupt-\(stamp).json")
        do {
            try FileManager.default.moveItem(at: url, to: target)
        } catch {
            logger.error("Could not move unreadable file aside: \(error.localizedDescription, privacy: .public)")
        }
    }
}
