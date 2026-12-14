import SwiftUI

/// S-09 Sticker album (SPEC F-08, DESIGN §6).
struct AlbumView: View {
    var onPlay: () -> Void

    @Environment(AppModel.self) private var appModel
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var seen: Set<String> = []
    @State private var detail: AlbumSlot?

    var body: some View {
        let progress = appModel.progress
        let earned = progress.earnedStickerCount
        let total = ProgressData.albumSlotCount
        VStack(spacing: Spacing.m) {
            TopBar { ScreenTitle(text: "Sticker album") }
                .padding(.horizontal, Spacing.l)
            meter(earned: earned, total: total)
                .padding(.horizontal, Spacing.l)
            if earned == 0 {
                emptyState
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.l) {
                        if earned == total {
                            // One line, scaled down if needed, so the closing star never wraps alone.
                            ToastView(text: "★ You've collected every sticker! ★", kind: .success)
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .frame(maxWidth: .infinity)
                        }
                        ForEach(Catalog.lands) { land in
                            section(land, progress: progress)
                        }
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, Spacing.xxl)
                }
            }
        }
        .background(Color.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-09")
        // "NEW" marks stay during this visit and clear when the album is left (AC-08.4).
        .onDisappear {
            let ids = seen
            Task { await appModel.markStickersViewed(ids) }
        }
        .fullScreenCover(item: $detail) { slot in
            StickerDetailView(slot: slot)
        }
    }

    private func meter(earned: Int, total: Int) -> some View {
        HStack(spacing: Spacing.m) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.paper)
                    Capsule().fill(Color.sun)
                        .frame(width: max(0, (proxy.size.width - 6) * CGFloat(earned) / CGFloat(max(total, 1))))
                        .padding(3)
                }
                .overlay(Capsule().strokeBorder(Color.ink, lineWidth: Metrics.outline))
            }
            .frame(height: 22)
            Text("\(earned) of \(total)")
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .foregroundStyle(Color.ink)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Stickers"))
        .accessibilityValue(Text("\(earned) of \(total)"))
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                HStack(spacing: Spacing.s) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle()
                            .strokeBorder(style: StrokeStyle(lineWidth: 3, dash: [7, 6]))
                            .foregroundStyle(Color.lockedIcon)
                            .frame(width: 70, height: 70)
                            .overlay(Text(verbatim: "?").font(.system(.title2, design: .rounded).weight(.black)).foregroundStyle(Color.lockedIcon))
                    }
                }
                .accessibilityHidden(true)
                Text("Your stickers will live here.")
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                Text("Finish a level to get your first one!")
                    .font(AppFont.body)
                    .foregroundStyle(Color.ink2)
                    .multilineTextAlignment(.center)
                Button(action: onPlay) { Label("Play", systemImage: "play.fill") }
                    .buttonStyle(StickerButtonStyle(kind: .primary))
                    .frame(maxWidth: 280)
                    .accessibilityIdentifier("album.play")
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.xxl)
        }
    }

    private func section(_ land: Land, progress: ProgressData) -> some View {
        let columns = sizeClass == .regular ? 7 : 4
        // At accessibility sizes the land name and its count stack, so a long name doesn't wrap around the count.
        let header = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        return VStack(alignment: .leading, spacing: Spacing.m) {
            header {
                Text(land.name)
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text("\(progress.earnedStickerCount(in: land)) of \(Catalog.levelsPerLand)")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Color.ink2)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.m), count: columns), spacing: Spacing.m) {
                ForEach(1...Catalog.levelsPerLand, id: \.self) { level in
                    let slot = AlbumSlot(land: land, level: level, progress: progress)
                    Button { detail = slot } label: { StickerSlotView(slot: slot) }
                        .buttonStyle(.plain)
                        .onAppear { if let id = slot.sticker?.id, slot.isEarned { seen.insert(id) } }
                        .accessibilityLabel(slot.accessibilityLabel)
                        .accessibilityIdentifier("slot.\(land.id.rawValue).\(level)")
                }
            }
        }
    }
}

/// One album slot: a land's level and its sticker, if defined and earned.
struct AlbumSlot: Identifiable {
    let land: Land
    let level: Int
    let sticker: Sticker?
    let isEarned: Bool
    let isNew: Bool

    init(land: Land, level: Int, progress: ProgressData) {
        self.land = land
        self.level = level
        sticker = land.stickers.first { $0.level == level }
        let earned = sticker.flatMap { progress.stickers[$0.id] }
        isEarned = earned != nil
        isNew = earned?.viewed == false
    }

    var id: String { "\(land.id.rawValue)-\(level)" }

    var accessibilityLabel: Text {
        if isEarned, let sticker {
            return isNew ? Text("\(Text(sticker.name)), new") : Text(sticker.name)
        }
        return Text("Sticker to earn, level \(level)")
    }
}

private struct StickerSlotView: View {
    let slot: AlbumSlot

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if slot.isEarned, let sticker = slot.sticker {
                Image(sticker.assetName).resizable().scaledToFit()
            } else {
                Circle()
                    .fill(Color.paper.opacity(0.6))
                    .overlay(Circle().strokeBorder(style: StrokeStyle(lineWidth: 3, dash: [7, 6])).foregroundStyle(Color.lockedIcon))
                    .overlay(
                        Text(verbatim: "\(slot.level)")
                            .font(.system(.title3, design: .rounded).weight(.black))
                            .foregroundStyle(Color.lockedIcon)
                    )
            }
            if slot.isNew {
                Text("NEW")
                    .font(.system(.caption2, design: .rounded).weight(.black))
                    // A decoration on a small slot; the slot's VoiceOver label already says "new".
                    // Capped so it never truncates to "N…" at accessibility sizes (app-wide QA audit).
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.danger))
                    .overlay(Capsule().strokeBorder(Color.paper, lineWidth: 2))
                    .offset(x: 4, y: -4)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(minWidth: Metrics.minTouchTarget, minHeight: Metrics.minTouchTarget)
    }
}

/// S-10 Sticker detail: earned (large view with name) or hidden (hint where to earn it).
struct StickerDetailView: View {
    let slot: AlbumSlot
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(red: 1, green: 0.965, blue: 0.847), .cream], center: .center, startRadius: 0, endRadius: 400)
                .ignoresSafeArea()
            VStack(spacing: Spacing.l) {
                HStack {
                    RoundIconButton(systemName: "xmark", label: "Close") { dismiss() }
                        .accessibilityIdentifier("button.close")
                    Spacer()
                }
                ScrollView {
                    VStack(spacing: Spacing.l) {
                        let size: CGFloat = typeSize.isAccessibilitySize ? 180 : 300
                        if slot.isEarned, let sticker = slot.sticker {
                            Image(sticker.assetName).resizable().scaledToFit().frame(width: size)
                                .accessibilityHidden(true)
                            Text(sticker.name)
                                .font(AppFont.screenTitle)
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.center)
                                .accessibilityAddTraits(.isHeader)
                        } else {
                            Circle()
                                .strokeBorder(style: StrokeStyle(lineWidth: 4, dash: [10, 8]))
                                .foregroundStyle(Color.lockedIcon)
                                .frame(width: size * 0.73, height: size * 0.73)
                                .overlay(Text(verbatim: "\(slot.level)").font(.system(size: 60, weight: .black, design: .rounded)).foregroundStyle(Color.lockedIcon))
                                .accessibilityHidden(true)
                            Text("Still hidden")
                                .font(AppFont.screenTitle)
                                .foregroundStyle(Color.ink)
                                .accessibilityAddTraits(.isHeader)
                        }
                        Text("\(Text(slot.land.name)) · level \(slot.level)")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(Color.ink2)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, Spacing.xxl)
                }
            }
            .padding(.horizontal, Spacing.l)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-10")
    }
}
