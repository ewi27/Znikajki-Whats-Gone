import Foundation

// Persisted user data (SPEC §6, F-11). No personal data, identifiers or age.
//
// Keys are plain strings, not `LandID`, on purpose: data written by a newer app version may
// contain land or sticker IDs this version doesn't know. They are kept and written back
// unchanged instead of being dropped (SPEC §7 "Unknown IDs … are ignored but not deleted").
//
// `nonisolated`: plain values encoded and decoded inside the persistence actor.

nonisolated struct ProgressData: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int = ProgressData.currentSchemaVersion
    /// Land ID → progress in that land.
    var lands: [String: LandProgress] = [:]
    /// Sticker ID → when it was earned and whether it has been viewed in the album.
    var stickers: [String: EarnedSticker] = [:]
    var settings: AppSettings = AppSettings()
    /// Last land the child played, highlighted on land selection (DESIGN S-04). Additive optional field:
    /// older files without it still decode.
    var lastPlayedLand: String?

    init() {}

    // Custom decoding so a file missing newer keys still loads with defaults
    // (synthesized decoding ignores property defaults).
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        lands = try container.decodeIfPresent([String: LandProgress].self, forKey: .lands) ?? [:]
        stickers = try container.decodeIfPresent([String: EarnedSticker].self, forKey: .stickers) ?? [:]
        settings = try container.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        lastPlayedLand = try container.decodeIfPresent(String.self, forKey: .lastPlayedLand)
    }
}

/// Result of finishing a level (SPEC F-07).
nonisolated struct LevelCompletion: Equatable, Sendable {
    let land: LandID
    let level: Int
    /// False when a completed level was replayed: no new sticker (AC-07.1).
    let isFirstCompletion: Bool
    /// The sticker awarded now, if any.
    let awardedSticker: Sticker?
    /// True when this completion finished every level of the land for the first time.
    let completedLand: Bool
}

// Progress rules (SPEC F-04, F-07, F-08).
extension ProgressData {
    func completedLevels(in land: LandID) -> Set<Int> {
        lands[land.rawValue]?.completedLevels ?? []
    }

    func isCompleted(level: Int, in land: LandID) -> Bool {
        completedLevels(in: land).contains(level)
    }

    /// Level 1 is always available; level n+1 unlocks when level n is completed (AC-04.1, AC-04.2).
    func isUnlocked(level: Int, in land: LandID) -> Bool {
        guard (1...Catalog.levelsPerLand).contains(level) else { return false }
        return level == 1 || isCompleted(level: level - 1, in: land)
    }

    /// The first unlocked level that is not completed yet, if any.
    func nextLevel(in land: LandID) -> Int? {
        (1...Catalog.levelsPerLand).first { isUnlocked(level: $0, in: land) && !isCompleted(level: $0, in: land) }
    }

    var unviewedStickerCount: Int {
        stickers.values.filter { !$0.viewed }.count
    }

    /// Marks a level as completed and awards its sticker exactly once.
    mutating func recordCompletion(of level: Int, in land: Land, at date: Date) -> LevelCompletion {
        let wasCompleted = isCompleted(level: level, in: land.id)
        let landWasComplete = completedLevels(in: land.id).count >= Catalog.levelsPerLand

        var landProgress = lands[land.id.rawValue] ?? LandProgress()
        landProgress.completedLevels.insert(level)
        lands[land.id.rawValue] = landProgress
        lastPlayedLand = land.id.rawValue

        var awarded: Sticker?
        if let sticker = land.stickers.first(where: { $0.level == level }), stickers[sticker.id] == nil {
            stickers[sticker.id] = EarnedSticker(earnedAt: date, viewed: false)
            awarded = sticker
        }

        let landIsComplete = completedLevels(in: land.id).count >= Catalog.levelsPerLand
        return LevelCompletion(
            land: land.id,
            level: level,
            isFirstCompletion: !wasCompleted,
            awardedSticker: awarded,
            completedLand: landIsComplete && !landWasComplete
        )
    }
}

nonisolated struct LandProgress: Codable, Equatable, Sendable {
    var completedLevels: Set<Int> = []
}

nonisolated struct EarnedSticker: Codable, Equatable, Sendable {
    var earnedAt: Date
    var viewed: Bool
}

nonisolated struct AppSettings: Codable, Equatable, Sendable {
    var soundEnabled: Bool = true

    init(soundEnabled: Bool = true) { self.soundEnabled = soundEnabled }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        soundEnabled = try container.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
    }
}

// Album (SPEC F-08): 7 slots per land, 42 in total, whether or not the land's art exists yet.
extension ProgressData {
    static var albumSlotCount: Int { Catalog.lands.count * Catalog.levelsPerLand }

    /// Earned stickers that belong to a land in the catalog (unknown IDs from newer versions are kept
    /// in the data but not counted here).
    func earnedStickerCount(in land: Land) -> Int {
        land.stickers.filter { stickers[$0.id] != nil }.count
    }

    var earnedStickerCount: Int {
        Catalog.lands.reduce(0) { $0 + earnedStickerCount(in: $1) }
    }
}
