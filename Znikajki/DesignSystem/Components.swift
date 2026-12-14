import SwiftUI

// Shared "sticker" components (DESIGN §7): 3 pt ink outline plus a solid ink base below.

/// Large sticker button. Pressed: the base collapses and the button moves down.
struct StickerButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger, magic }
    var kind: Kind = .primary
    var height: CGFloat = 64

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        StickerButtonLabel(big: height >= 80) { configuration.label }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.horizontal, Spacing.l)
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: Radius.button).strokeBorder(stroke, lineWidth: Metrics.outline))
            .background(
                RoundedRectangle(cornerRadius: Radius.button)
                    .fill(stroke)
                    .offset(y: pressed ? 1 : Metrics.base)
            )
            .offset(y: pressed ? Metrics.base - 1 : 0)
            .contentShape(RoundedRectangle(cornerRadius: Radius.button))
            .modifier(TapSound(isPressed: pressed))
    }

    private var fill: Color {
        switch kind {
        case .primary: .sun
        case .secondary, .danger: .paper
        case .magic: .magic
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary, .secondary: .ink
        case .danger: .danger
        case .magic: .white
        }
    }

    private var stroke: Color { kind == .danger ? .danger : .ink }
}

/// Button text at 24 pt (big buttons 30 pt), scaled with Dynamic Type (DESIGN §7).
private struct StickerButtonLabel<Content: View>: View {
    let big: Bool
    @ViewBuilder let content: () -> Content
    @ScaledMetric(relativeTo: .title2) private var size: CGFloat = 24
    @ScaledMetric(relativeTo: .title) private var bigSize: CGFloat = 30
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        content()
            .font(.system(size: big ? bigSize : size, weight: .heavy, design: .rounded))
            // One line normally; at accessibility sizes wrap instead of truncating (AC-12.2).
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
    }
}

/// Plays the tap sound when a button is pressed down (DESIGN §9).
private struct TapSound: ViewModifier {
    let isPressed: Bool
    @Environment(\.playSound) private var playSound

    func body(content: Content) -> some View {
        content.onChange(of: isPressed) { _, pressed in
            if pressed { playSound(.tap) }
        }
    }
}

/// 60 pt round icon button used in top bars.
struct RoundIconButton: View {
    enum Kind { case normal, quiet, magic }
    let systemName: String
    let label: LocalizedStringKey
    var kind: Kind = .normal
    let action: () -> Void
    @Environment(\.playSound) private var playSound

    var body: some View {
        Button {
            playSound(.tap)
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(kind == .magic ? Color.white : Color.ink)
                .frame(width: Metrics.minTouchTarget, height: Metrics.minTouchTarget)
                .background(Circle().fill(kind == .magic ? Color.magic : Color.paper.opacity(kind == .quiet ? 0.8 : 1)))
                .overlay(Circle().strokeBorder(Color.ink, lineWidth: Metrics.outline))
                .background(
                    Circle().fill(Color.ink).offset(y: kind == .quiet ? 0 : 4)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

/// Small pill message (DESIGN §7 Toast).
struct ToastView: View {
    enum Kind { case neutral, success }
    let text: LocalizedStringKey
    var kind: Kind = .neutral

    var body: some View {
        Text(text)
            .font(AppFont.prompt)
            .foregroundStyle(kind == .success ? Color.white : Color.ink)
            .padding(.horizontal, Spacing.xl)
            .padding(.vertical, Spacing.m)
            .background(Capsule().fill(kind == .success ? Color.success : Color.paper))
            .overlay(Capsule().strokeBorder(Color.ink, lineWidth: Metrics.outline))
    }
}

/// Round progress dots (done = teal, current = sun, upcoming = white).
struct RoundDots: View {
    let total: Int
    let current: Int

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<total, id: \.self) { index in
                Circle()
                    .fill(index < current ? Color.success : (index == current ? Color.sun : Color.paper))
                    .overlay(Circle().strokeBorder(Color.ink, lineWidth: Metrics.outline))
                    .frame(width: index == current ? 22 : 16, height: index == current ? 22 : 16)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Round \(current + 1) of \(total)"))
    }
}

/// Soft land backdrop: sky gradient with two low hills (content layer, decorative).
struct LandBackdrop: View {
    var sky: Color = Color(red: 0.875, green: 0.953, blue: 0.925)
    var hillBack: Color = Color(red: 0.749, green: 0.890, blue: 0.659)
    var hillFront: Color = Color(red: 0.651, green: 0.835, blue: 0.549)

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(colors: [sky, Color(red: 0.953, green: 0.980, blue: 0.949)], startPoint: .top, endPoint: .bottom)
                Ellipse()
                    .fill(hillBack)
                    .frame(width: size.width * 1.3, height: size.height * 0.32)
                    .position(x: size.width * 0.85, y: size.height * 1.04)
                Ellipse()
                    .fill(hillFront)
                    .frame(width: size.width * 1.3, height: size.height * 0.34)
                    .position(x: size.width * 0.15, y: size.height * 1.06)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Fits `count` square tiles into `size`, choosing the column count that gives the largest tile.
/// Rows are centered by the caller, so an incomplete last row sits in the middle (DESIGN S-07).
enum GridFit {
    static func fit(count: Int, in size: CGSize, spacing: CGFloat, maxTile: CGFloat, maxRows: Int = .max) -> (columns: Int, tile: CGFloat) {
        guard count > 0, size.width > 0, size.height > 0 else { return (1, 0) }
        var best = (columns: count, tile: CGFloat(0))
        for columns in 1...count {
            let rows = Int((Double(count) / Double(columns)).rounded(.up))
            guard rows <= maxRows else { continue }
            let byWidth = (size.width - spacing * CGFloat(columns - 1)) / CGFloat(columns)
            let byHeight = (size.height - spacing * CGFloat(rows - 1)) / CGFloat(rows)
            let tile = min(byWidth, byHeight, maxTile).rounded(.down)
            // Ties prefer more columns (fewer rows).
            if tile >= best.tile { best = (columns, tile) }
        }
        return best
    }
}

/// Lays out items as centered rows of `columns`.
///
/// One `ForEach` inside a custom layout, not nested stacks per row: an item that moves to another row
/// (the column count changes when the cover starts) keeps its identity and slides to its new place.
/// With per-row stacks it was removed and inserted again, and its fading copy showed below the cover
/// (device report, TestFlight).
struct CenteredRows<Element: Identifiable, Cell: View>: View {
    let items: [Element]
    let columns: Int
    let spacing: CGFloat
    @ViewBuilder let cell: (Element, Int) -> Cell

    var body: some View {
        CenteredRowsLayout(columns: max(columns, 1), spacing: spacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, element in
                cell(element, index)
            }
        }
    }
}

/// Places subviews row by row, `columns` per row, each row centered horizontally.
struct CenteredRowsLayout: Layout {
    let columns: Int
    let spacing: CGFloat

    private func rows(_ sizes: [CGSize]) -> [Range<Int>] {
        stride(from: 0, to: sizes.count, by: columns).map { $0..<min($0 + columns, sizes.count) }
    }

    private func rowSize(_ sizes: [CGSize], _ row: Range<Int>) -> CGSize {
        let width = row.reduce(0) { $0 + sizes[$1].width } + spacing * CGFloat(max(row.count - 1, 0))
        let height = row.map { sizes[$0].height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let rowSizes = rows(sizes).map { rowSize(sizes, $0) }
        let width = rowSizes.map(\.width).max() ?? 0
        let height = rowSizes.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rowSizes.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let rowRanges = rows(sizes)
        let rowSizes = rowRanges.map { rowSize(sizes, $0) }
        let totalHeight = rowSizes.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rowSizes.count - 1, 0))
        var y = bounds.midY - totalHeight / 2
        for (row, size) in zip(rowRanges, rowSizes) {
            var x = bounds.midX - size.width / 2
            for index in row {
                let itemSize = sizes[index]
                subviews[index].place(at: CGPoint(x: x, y: y + (size.height - itemSize.height) / 2),
                                      proposal: ProposedViewSize(itemSize))
                x += itemSize.width + spacing
            }
            y += size.height + spacing
        }
    }
}

/// The app's own four-point sparkle, drawn like the stars in the illustrations (`star4` in the art generators).
/// Used next to the app name instead of an SF Symbol: Apple's SF Symbols terms don't allow symbols in logos.
struct SparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let rx = rect.width / 2, ry = rect.height / 2
        let kx = rx * 0.3, ky = ry * 0.3
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - ry))
        p.addQuadCurve(to: CGPoint(x: c.x + rx, y: c.y), control: CGPoint(x: c.x + kx, y: c.y - ky))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + ry), control: CGPoint(x: c.x + kx, y: c.y + ky))
        p.addQuadCurve(to: CGPoint(x: c.x - rx, y: c.y), control: CGPoint(x: c.x - kx, y: c.y + ky))
        p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - ry), control: CGPoint(x: c.x - kx, y: c.y - ky))
        p.closeSubpath()
        return p
    }
}
