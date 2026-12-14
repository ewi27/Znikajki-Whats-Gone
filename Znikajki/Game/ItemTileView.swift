import SwiftUI

/// A square item tile (DESIGN §7 ItemTile).
struct ItemTileView: View {
    enum Style { case board, gap, correct, tray, rejected }

    let item: Item?
    var style: Style = .board
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: corner)
                .fill(fill)
            if style == .gap {
                Text(verbatim: "?")
                    .font(.system(size: size * 0.42, weight: .black, design: .rounded))
                    .foregroundStyle(Color.magic)
            } else if let item {
                Image(item.assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.07)
            }
            RoundedRectangle(cornerRadius: corner)
                .strokeBorder(stroke, lineWidth: style == .correct ? 5 : Metrics.outline)
            if style == .correct {
                Image(systemName: "checkmark")
                    .font(.system(size: max(12, size * 0.14), weight: .heavy))
                    .foregroundStyle(Color.success)
                    .frame(width: max(24, size * 0.28), height: max(24, size * 0.28))
                    .background(Circle().fill(Color.paper))
                    .overlay(Circle().strokeBorder(Color.ink, lineWidth: 2.5))
                    .offset(x: size * 0.44, y: -size * 0.44)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size, height: size)
        .background(
            RoundedRectangle(cornerRadius: corner)
                .fill(Color.ink.opacity(style == .tray || style == .rejected ? 0.12 : 0.22))
                .offset(y: 5)
        )
        .opacity(style == .rejected ? 0.35 : 1)
        .saturation(style == .rejected ? 0.4 : 1)
    }

    private var corner: CGFloat { min(Radius.tile, size * 0.22) }

    private var fill: Color {
        switch style {
        case .gap: .magicSoft
        case .correct: Color(red: 0.867, green: 0.953, blue: 0.937)
        case .tray, .rejected: Color(red: 1, green: 0.992, blue: 0.973)
        case .board: .paper
        }
    }

    private var stroke: Color {
        switch style {
        case .gap: .magic
        case .correct: .success
        case .tray, .rejected: .line
        case .board: .ink
        }
    }
}
