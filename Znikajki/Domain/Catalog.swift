import Foundation

// Static, bundled game content (SPEC F-15, §6, §7).
// IDs are permanent: saved progress refers to them, so an ID is never reused or removed once shipped.
//
// `nonisolated`: these are immutable value types read by the persistence actor and tests,
// so they must not inherit the module's default MainActor isolation.

nonisolated enum LandID: String, CaseIterable, Codable, Sendable {
    case forest, town, dino, ocean, garden, toys
}

nonisolated struct LevelConfig: Equatable, Sendable {
    let number: Int
    let itemsOnBoard: Int
    let answerOptions: Int
    let rounds: Int
    let memorizeSeconds: Int
    /// Levels 6–7: remaining items are reshuffled after the cover and no gap is shown.
    let reshufflesAfterCover: Bool
}

nonisolated struct Item: Identifiable, Hashable, Sendable {
    let id: String
    let land: LandID
    let name: LocalizedStringResource
    let assetName: String

    // Identity is the permanent ID.
    static func == (lhs: Item, rhs: Item) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

nonisolated struct Sticker: Identifiable, Equatable, Sendable {
    let id: String
    let land: LandID
    let level: Int
    let name: LocalizedStringResource
    let assetName: String

    static func == (lhs: Sticker, rhs: Sticker) -> Bool { lhs.id == rhs.id }
}

nonisolated struct Land: Identifiable, Sendable {
    let id: LandID
    let name: LocalizedStringResource
    let coverAssetName: String?
    /// Item pool: 12 per land.
    let items: [Item]
    /// One sticker per level (7).
    let stickers: [Sticker]
}

nonisolated enum Catalog {
    static let levelsPerLand = 7

    /// SPEC §7 difficulty curve (Claude Decided, to be tuned in playtesting).
    static let levels: [LevelConfig] = [
        LevelConfig(number: 1, itemsOnBoard: 3, answerOptions: 2, rounds: 3, memorizeSeconds: 6, reshufflesAfterCover: false),
        LevelConfig(number: 2, itemsOnBoard: 4, answerOptions: 3, rounds: 3, memorizeSeconds: 7, reshufflesAfterCover: false),
        LevelConfig(number: 3, itemsOnBoard: 5, answerOptions: 3, rounds: 4, memorizeSeconds: 7, reshufflesAfterCover: false),
        LevelConfig(number: 4, itemsOnBoard: 5, answerOptions: 4, rounds: 4, memorizeSeconds: 6, reshufflesAfterCover: false),
        LevelConfig(number: 5, itemsOnBoard: 6, answerOptions: 4, rounds: 4, memorizeSeconds: 7, reshufflesAfterCover: false),
        LevelConfig(number: 6, itemsOnBoard: 7, answerOptions: 5, rounds: 4, memorizeSeconds: 8, reshufflesAfterCover: true),
        LevelConfig(number: 7, itemsOnBoard: 8, answerOptions: 5, rounds: 4, memorizeSeconds: 8, reshufflesAfterCover: true),
    ]

    static let lands: [Land] = [
        forest,
        town,
        dino,
        ocean,
        garden,
        toys,
    ]

    static func land(_ id: LandID) -> Land? { lands.first { $0.id == id } }

    // MARK: Forest Glade (pilot set)

    private static func forestItem(_ key: String, _ name: LocalizedStringResource) -> Item {
        Item(id: "forest.\(key)", land: .forest, name: name, assetName: "item_forest_\(key)")
    }

    private static let forest = Land(
        id: .forest,
        name: "Forest Glade",
        coverAssetName: "land_forest_cover",
        items: [
            forestItem("fox", "fox"),
            forestItem("hedgehog", "hedgehog"),
            forestItem("squirrel", "squirrel"),
            forestItem("owl", "owl"),
            forestItem("bear", "bear"),
            forestItem("deer", "deer"),
            forestItem("rabbit", "rabbit"),
            forestItem("boar", "wild boar"),
            forestItem("frog", "frog"),
            forestItem("snail", "snail"),
            forestItem("woodpecker", "woodpecker"),
            forestItem("mouse", "mouse"),
        ],
        stickers: [
            Sticker(id: "forest.sticker01", land: .forest, level: 1, name: "Fox under a toadstool", assetName: "sticker_forest_01"),
            Sticker(id: "forest.sticker02", land: .forest, level: 2, name: "Owl on the moon", assetName: "sticker_forest_02"),
            Sticker(id: "forest.sticker03", land: .forest, level: 3, name: "Hedgehog with a leaf", assetName: "sticker_forest_03"),
            Sticker(id: "forest.sticker04", land: .forest, level: 4, name: "Squirrel's acorn stash", assetName: "sticker_forest_04"),
            Sticker(id: "forest.sticker05", land: .forest, level: 5, name: "Bear and honey", assetName: "sticker_forest_05"),
            Sticker(id: "forest.sticker06", land: .forest, level: 6, name: "Frog on a lily pad", assetName: "sticker_forest_06"),
            Sticker(id: "forest.sticker07", land: .forest, level: 7, name: "Fawn and butterfly", assetName: "sticker_forest_07"),
        ]
    )

    // MARK: Colorful Town (vehicles)

    private static func townItem(_ key: String, _ name: LocalizedStringResource) -> Item {
        Item(id: "town.\(key)", land: .town, name: name, assetName: "item_town_\(key)")
    }

    private static let town = Land(
        id: .town,
        name: "Colorful Town",
        coverAssetName: "land_town_cover",
        items: [
            townItem("car", "car"),
            townItem("bus", "bus"),
            townItem("fire_truck", "fire truck"),
            townItem("ambulance", "ambulance"),
            townItem("tram", "tram"),
            townItem("train", "train"),
            townItem("bicycle", "bicycle"),
            townItem("airplane", "airplane"),
            townItem("helicopter", "helicopter"),
            townItem("tractor", "tractor"),
            townItem("excavator", "excavator"),
            townItem("balloon", "hot-air balloon"),
        ],
        stickers: [
            Sticker(id: "town.sticker01", land: .town, level: 1, name: "Car on a road trip", assetName: "sticker_town_01"),
            Sticker(id: "town.sticker02", land: .town, level: 2, name: "Rabbit at the bus stop", assetName: "sticker_town_02"),
            Sticker(id: "town.sticker03", land: .town, level: 3, name: "Fire truck to the rescue", assetName: "sticker_town_03"),
            Sticker(id: "town.sticker04", land: .town, level: 4, name: "Train on a bridge", assetName: "sticker_town_04"),
            Sticker(id: "town.sticker05", land: .town, level: 5, name: "Plane in the clouds", assetName: "sticker_town_05"),
            Sticker(id: "town.sticker06", land: .town, level: 6, name: "Tractor in the field", assetName: "sticker_town_06"),
            Sticker(id: "town.sticker07", land: .town, level: 7, name: "Mouse in a balloon", assetName: "sticker_town_07"),
        ]
    )

    // MARK: Dino Island

    private static func dinoItem(_ key: String, _ name: LocalizedStringResource) -> Item {
        Item(id: "dino.\(key)", land: .dino, name: name, assetName: "item_dino_\(key)")
    }

    private static let dino = Land(
        id: .dino,
        name: "Dino Island",
        coverAssetName: "land_dino_cover",
        items: [
            dinoItem("tyrannosaurus", "tyrannosaurus"),
            dinoItem("triceratops", "triceratops"),
            dinoItem("stegosaurus", "stegosaurus"),
            dinoItem("brachiosaurus", "brachiosaurus"),
            dinoItem("pteranodon", "pteranodon"),
            dinoItem("ankylosaurus", "ankylosaurus"),
            dinoItem("parasaurolophus", "parasaurolophus"),
            dinoItem("spinosaurus", "spinosaurus"),
            dinoItem("egg", "dinosaur egg"),
            dinoItem("volcano", "volcano"),
            dinoItem("palm_tree", "palm tree"),
            dinoItem("footprint", "dinosaur footprint"),
        ],
        stickers: [
            Sticker(id: "dino.sticker01", land: .dino, level: 1, name: "Baby dino hatching", assetName: "sticker_dino_01"),
            Sticker(id: "dino.sticker02", land: .dino, level: 2, name: "Triceratops and fern", assetName: "sticker_dino_02"),
            Sticker(id: "dino.sticker03", land: .dino, level: 3, name: "Brachiosaurus and palm", assetName: "sticker_dino_03"),
            Sticker(id: "dino.sticker04", land: .dino, level: 4, name: "Pteranodon over the sea", assetName: "sticker_dino_04"),
            Sticker(id: "dino.sticker05", land: .dino, level: 5, name: "Stegosaurus and volcano", assetName: "sticker_dino_05"),
            Sticker(id: "dino.sticker06", land: .dino, level: 6, name: "Spinosaurus fishing", assetName: "sticker_dino_06"),
            Sticker(id: "dino.sticker07", land: .dino, level: 7, name: "T-rex and fox", assetName: "sticker_dino_07"),
        ]
    )

    // MARK: Deep Blue Sea

    private static func oceanItem(_ key: String, _ name: LocalizedStringResource) -> Item {
        Item(id: "ocean.\(key)", land: .ocean, name: name, assetName: "item_ocean_\(key)")
    }

    private static let ocean = Land(
        id: .ocean,
        name: "Deep Blue Sea",
        coverAssetName: "land_ocean_cover",
        items: [
            oceanItem("fish", "fish"),
            oceanItem("octopus", "octopus"),
            oceanItem("crab", "crab"),
            oceanItem("starfish", "starfish"),
            oceanItem("jellyfish", "jellyfish"),
            oceanItem("seahorse", "seahorse"),
            oceanItem("turtle", "sea turtle"),
            oceanItem("whale", "whale"),
            oceanItem("dolphin", "dolphin"),
            oceanItem("shark", "shark"),
            oceanItem("seashell", "seashell"),
            oceanItem("pufferfish", "pufferfish"),
        ],
        stickers: [
            Sticker(id: "ocean.sticker01", land: .ocean, level: 1, name: "Fish blowing bubbles", assetName: "sticker_ocean_01"),
            Sticker(id: "ocean.sticker02", land: .ocean, level: 2, name: "Crab on the beach", assetName: "sticker_ocean_02"),
            Sticker(id: "ocean.sticker03", land: .ocean, level: 3, name: "Octopus and seashells", assetName: "sticker_ocean_03"),
            Sticker(id: "ocean.sticker04", land: .ocean, level: 4, name: "Turtle on a journey", assetName: "sticker_ocean_04"),
            Sticker(id: "ocean.sticker05", land: .ocean, level: 5, name: "Jumping dolphin", assetName: "sticker_ocean_05"),
            Sticker(id: "ocean.sticker06", land: .ocean, level: 6, name: "Whale and rainbow", assetName: "sticker_ocean_06"),
            Sticker(id: "ocean.sticker07", land: .ocean, level: 7, name: "Mouse in a seashell boat", assetName: "sticker_ocean_07"),
        ]
    )

    // MARK: Fruit Garden

    private static func gardenItem(_ key: String, _ name: LocalizedStringResource) -> Item {
        Item(id: "garden.\(key)", land: .garden, name: name, assetName: "item_garden_\(key)")
    }

    private static let garden = Land(
        id: .garden,
        name: "Fruit Garden",
        coverAssetName: "land_garden_cover",
        items: [
            gardenItem("apple", "apple"),
            gardenItem("banana", "banana"),
            gardenItem("pear", "pear"),
            gardenItem("strawberry", "strawberry"),
            gardenItem("cherries", "cherries"),
            gardenItem("grapes", "grapes"),
            gardenItem("watermelon", "watermelon"),
            gardenItem("carrot", "carrot"),
            gardenItem("tomato", "tomato"),
            gardenItem("broccoli", "broccoli"),
            gardenItem("corn", "corn"),
            gardenItem("pumpkin", "pumpkin"),
        ],
        stickers: [
            Sticker(id: "garden.sticker01", land: .garden, level: 1, name: "Rabbit and carrot", assetName: "sticker_garden_01"),
            Sticker(id: "garden.sticker02", land: .garden, level: 2, name: "Bear with an apple basket", assetName: "sticker_garden_02"),
            Sticker(id: "garden.sticker03", land: .garden, level: 3, name: "Hedgehog carrying an apple", assetName: "sticker_garden_03"),
            Sticker(id: "garden.sticker04", land: .garden, level: 4, name: "Squirrel and cherries", assetName: "sticker_garden_04"),
            Sticker(id: "garden.sticker05", land: .garden, level: 5, name: "Mouse's watermelon picnic", assetName: "sticker_garden_05"),
            Sticker(id: "garden.sticker06", land: .garden, level: 6, name: "Frog on a pumpkin", assetName: "sticker_garden_06"),
            Sticker(id: "garden.sticker07", land: .garden, level: 7, name: "Fox and grapes", assetName: "sticker_garden_07"),
        ]
    )

    // MARK: Toyland

    private static func toysItem(_ key: String, _ name: LocalizedStringResource) -> Item {
        Item(id: "toys.\(key)", land: .toys, name: name, assetName: "item_toys_\(key)")
    }

    private static let toys = Land(
        id: .toys,
        name: "Toyland",
        coverAssetName: "land_toys_cover",
        items: [
            toysItem("teddy_bear", "teddy bear"),
            toysItem("ball", "ball"),
            toysItem("rocking_horse", "rocking horse"),
            toysItem("kite", "kite"),
            toysItem("drum", "drum"),
            toysItem("building_blocks", "building blocks"),
            toysItem("spinning_top", "spinning top"),
            toysItem("robot", "robot"),
            toysItem("rubber_duck", "rubber duck"),
            toysItem("xylophone", "xylophone"),
            toysItem("doll", "doll"),
            toysItem("yoyo", "yo-yo"),
        ],
        stickers: [
            Sticker(id: "toys.sticker01", land: .toys, level: 1, name: "Teddy bear with a balloon", assetName: "sticker_toys_01"),
            Sticker(id: "toys.sticker02", land: .toys, level: 2, name: "Owl flying a kite", assetName: "sticker_toys_02"),
            Sticker(id: "toys.sticker03", land: .toys, level: 3, name: "Rabbit playing the drum", assetName: "sticker_toys_03"),
            Sticker(id: "toys.sticker04", land: .toys, level: 4, name: "Robot building a tower", assetName: "sticker_toys_04"),
            Sticker(id: "toys.sticker05", land: .toys, level: 5, name: "Rubber duck in the bath", assetName: "sticker_toys_05"),
            Sticker(id: "toys.sticker06", land: .toys, level: 6, name: "Mouse on a rocking horse", assetName: "sticker_toys_06"),
            Sticker(id: "toys.sticker07", land: .toys, level: 7, name: "Bear playing the xylophone", assetName: "sticker_toys_07"),
        ]
    )
}
