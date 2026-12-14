import SwiftUI

// Design tokens (DESIGN §7). Colors live in Assets.xcassets/Colors with their Increase Contrast
// variants; Xcode generates the `Color.cream`, `Color.ink`, … symbols from them.

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum Radius {
    static let tile: CGFloat = 22
    static let button: CGFloat = 24
    static let panel: CGFloat = 30
}

enum Metrics {
    /// Minimum size of child-facing controls (SPEC F-13).
    static let minTouchTarget: CGFloat = 60
    static let outline: CGFloat = 3
    /// Solid "sticker base" under buttons and tiles.
    static let base: CGFloat = 6
}

/// Type roles (DESIGN §7). System font, rounded design, scaled with Dynamic Type through text styles.
enum AppFont {
    static let wordmark = Font.system(.largeTitle, design: .rounded).weight(.black)
    static let screenTitle = Font.system(.title, design: .rounded).weight(.heavy)
    static let prompt = Font.system(.title2, design: .rounded).weight(.heavy)
    /// Land names on cards (title3 role).
    static let button = Font.system(.title3, design: .rounded).weight(.heavy)
    static let body = Font.system(.body, design: .rounded).weight(.semibold)
    static let small = Font.system(.footnote, design: .rounded)
}
