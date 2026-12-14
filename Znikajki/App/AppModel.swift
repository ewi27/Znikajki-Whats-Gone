import Foundation
import Observation
import os

/// App-wide state shared by all screens: the loaded progress and its store.
/// Created once in the composition root (`ZnikajkiApp`); tests create it with a temporary store.
@Observable
final class AppModel {
    private(set) var progress = ProgressData()
    private(set) var loadOutcome: ProgressStore.LoadOutcome?
    /// True until Home has played its cold-launch start animation once (SPEC F-01).
    var startAnimationPending = true
    /// Seed for deterministic rounds in the UI-test mode; nil in normal use.
    let roundSeed: UInt64?

    private let store: ProgressStore
    private let sounds: SoundOutput
    private var loadTask: Task<Void, Never>?
    /// Set when the last save failed; the next save (or the app going to the background) retries.
    private(set) var hasUnsavedChanges = false
    /// Increments per save request; an older save finishing late must not clear a newer failure (review R-04).
    private var saveGeneration = 0
    private let logger = Logger(subsystem: "com.ewi27.znikajki", category: "AppModel")

    init(store: ProgressStore, roundSeed: UInt64? = nil, sounds: SoundOutput = SoundPlayer()) {
        self.store = store
        self.roundSeed = roundSeed
        self.sounds = sounds
    }

    /// Plays a sound effect unless sounds are off (SPEC F-09, AC-09.1).
    func play(_ effect: SoundEffect) {
        guard progress.settings.soundEnabled else { return }
        sounds.play(effect)
    }

    /// Loads saved progress once at launch. Safe to call repeatedly: later callers wait for the same load.
    func start() async {
        if loadTask == nil {
            loadTask = Task {
                let result = await store.load()
                progress = result.data
                loadOutcome = result.outcome
            }
        }
        await loadTask?.value
    }

    /// Every change waits for the saved progress first; otherwise a change made in the first moments after
    /// launch would be saved over the real file, and the late load would then overwrite the change (audit R-01).
    private func ensureLoaded() async {
        await start()
    }

    /// Loads the sound effects ahead of their first use, so the first sound (the cover's "poof")
    /// doesn't stall the main thread at the moment the cover animation starts (audit R-08, R-02).
    func prepareSounds() {
        sounds.prepare()
    }

    /// Records a finished level and saves before returning, so the reward screen only appears
    /// after the progress is on disk (AC-07.2). A failed save keeps the progress in memory and is
    /// retried later; the child never sees an error (SPEC §8).
    func completeLevel(_ level: Int, in land: Land, at date: Date = .now) async -> LevelCompletion {
        await ensureLoaded()
        let completion = progress.recordCompletion(of: level, in: land, at: date)
        await save()
        return completion
    }

    /// Remembers the land being played (highlighted on land selection).
    func markPlayed(_ land: LandID) async {
        await ensureLoaded()
        guard progress.lastPlayedLand != land.rawValue else { return }
        progress.lastPlayedLand = land.rawValue
        await save()
    }

    func setSoundEnabled(_ enabled: Bool) async {
        await ensureLoaded()
        guard progress.settings.soundEnabled != enabled else { return }
        progress.settings.soundEnabled = enabled
        await save()
    }

    // MARK: Album (SPEC F-08)

    /// Marks stickers as viewed (clears their "NEW" mark) and saves once. Called when the album is left,
    /// so the mark stays visible during the visit in which the child sees the sticker.
    func markStickersViewed(_ ids: Set<String>) async {
        await ensureLoaded()
        var changed = false
        for id in ids where progress.stickers[id]?.viewed == false {
            progress.stickers[id]?.viewed = true
            changed = true
        }
        if changed { await save() }
    }

    // MARK: Reset (SPEC F-10)

    /// Set after a successful reset; Home shows "Progress deleted" once and clears it.
    var showsResetConfirmation = false

    /// Deletes all progress in every land (levels, stickers, last played land) and keeps settings.
    /// All or nothing (AC-10.2): the in-memory state changes only after the new state is on disk.
    /// If saving fails, the previous state is written back (best effort) and the error is rethrown.
    func resetProgress() async throws {
        await ensureLoaded()
        let previous = progress
        var fresh = ProgressData()
        fresh.settings = previous.settings
        do {
            try await store.save(fresh)
        } catch {
            // Put the previous state back on disk. If even that fails, the disk may hold a partial
            // reset while memory still has the previous progress: flag it so the next save (or the
            // app going to the background) writes memory back (review R-01).
            do {
                try await store.save(previous)
            } catch {
                hasUnsavedChanges = true
            }
            logger.error("Reset failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }
        // The reset itself has succeeded; old quarantined copies are removed best effort (D-44).
        await store.removeQuarantinedFiles()
        saveGeneration += 1
        hasUnsavedChanges = false
        progress = fresh
        showsResetConfirmation = true
    }

    /// Retries a failed save; called when the app moves to the background.
    func saveIfNeeded() async {
        guard hasUnsavedChanges else { return }
        await save()
    }

    private func save() async {
        saveGeneration += 1
        let generation = saveGeneration
        do {
            try await store.save(progress)
            if generation == saveGeneration { hasUnsavedChanges = false }
        } catch {
            hasUnsavedChanges = true
            logger.error("Saving progress failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
