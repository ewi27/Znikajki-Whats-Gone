import SwiftUI

/// Content of the full-screen game cover (D-27): the level, then its reward (S-08).
/// Completion is recorded and saved before the reward appears (AC-07.2).
struct GameFlowView: View {
    enum Exit { case levels, album, otherLands }

    let land: Land
    let roundSeed: UInt64?
    var onExit: (Exit) -> Void

    @Environment(AppModel.self) private var appModel
    @State private var game: GameViewModel?
    @State private var completion: LevelCompletion?

    /// The first level's model is created here, so the cover never shows an empty first frame (review R-09).
    init(land: Land, firstLevel: Int, roundSeed: UInt64?, onExit: @escaping (Exit) -> Void) {
        self.land = land
        self.roundSeed = roundSeed
        self.onExit = onExit
        _game = State(initialValue: Self.makeGame(land: land, level: firstLevel, roundSeed: roundSeed))
    }

    private static func makeGame(land: Land, level number: Int, roundSeed: UInt64?) -> GameViewModel? {
        guard let level = Catalog.levels.first(where: { $0.number == number }) else { return nil }
        let seed = roundSeed.map { $0 &+ UInt64(number) } ?? UInt64.random(in: .min ... .max)
        return GameViewModel(land: land, level: level, seed: seed)
    }

    var body: some View {
        Group {
            if let completion {
                RewardView(land: land, completion: completion,
                           onNext: { startLevel(completion.level + 1) },
                           onExit: onExit)
                    .transition(.opacity)
            } else if let game {
                GameScreen(model: game) { onExit(.levels) }
                    .id(ObjectIdentifier(game))
                    .onChange(of: game.phase) { _, phase in
                        if phase == .finished { Task { await finish(game) } }
                    }
            }
        }
        .background(Color.cream.ignoresSafeArea())
        .task { await appModel.markPlayed(land.id) }
    }

    private func startLevel(_ number: Int) {
        guard let next = Self.makeGame(land: land, level: number, roundSeed: roundSeed) else {
            onExit(.levels)
            return
        }
        withAnimation(.easeInOut(duration: 0.25)) {
            completion = nil
            game = next
        }
    }

    private func finish(_ finished: GameViewModel) async {
        let result = await appModel.completeLevel(finished.level.number, in: land)
        withAnimation(.easeInOut(duration: 0.3)) { completion = result }
    }
}

/// S-08 Reward: new sticker, replay, or land complete (DESIGN §6).
struct RewardView: View {
    let land: Land
    let completion: LevelCompletion
    var onNext: () -> Void
    var onExit: (GameFlowView.Exit) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.playSound) private var playSound
    @State private var appeared = false

    private var isLastLevel: Bool { completion.level >= Catalog.levelsPerLand }

    var body: some View {
        ZStack {
            Sunburst(rotates: !reduceMotion)
            // Scrolls only when large text doesn't fit; at normal sizes it looks static (DESIGN §10).
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: Spacing.xl) {
                        Spacer(minLength: 0)
                        hero
                        VStack(spacing: Spacing.s) {
                            Text(title)
                                .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            Text(subtitle)
                                .font(.system(.title3, design: .rounded).weight(.bold))
                                // Ink, not ink2: at accessibility sizes the text extends past the cream glow onto the
                                // rays, where ink2 fails contrast (app-wide QA audit).
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, Spacing.l)
                        .background(Ellipse().fill(Color.cream.opacity(0.85)).blur(radius: 24).padding(-24))
                        Spacer(minLength: 0)
                        buttons
                    }
                    .padding(.horizontal, Spacing.l)
                    .padding(.bottom, Spacing.l)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-08")
        // Success haptic when a sticker is earned (DESIGN §9).
        .sensoryFeedback(.success, trigger: appeared) { _, shown in shown && completion.awardedSticker != nil }
        .onAppear {
            playSound(.fanfare)
            withAnimation(reduceMotion ? .easeIn(duration: 0.3) : .spring(response: 0.6, dampingFraction: 0.6)) { appeared = true }
            // The game screen was replaced in place; move VoiceOver to the new screen (review R-03).
            AccessibilityNotification.ScreenChanged(nil).post()
        }
    }

    private var title: LocalizedStringKey {
        if completion.completedLand { return "Land complete!" }
        return completion.awardedSticker != nil ? "New sticker!" : "Great job!"
    }

    private var subtitle: LocalizedStringResource {
        if completion.completedLand { return "You've got every sticker from this land!" }
        if let sticker = completion.awardedSticker { return sticker.name }
        return "Level complete"
    }

    @ViewBuilder private var hero: some View {
        let size: CGFloat = typeSize.isAccessibilitySize ? 160 : (sizeClass == .regular ? 330 : 240)
        Group {
            if completion.completedLand {
                let columns = Array(repeating: GridItem(.fixed(size / 3.4), spacing: 8), count: 4)
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(land.stickers) { sticker in
                        Image(sticker.assetName).resizable().scaledToFit()
                            .accessibilityLabel(Text(sticker.name))
                    }
                }
                .frame(maxWidth: size * 1.3)
            } else if let sticker = completion.awardedSticker {
                Image(sticker.assetName)
                    .resizable().scaledToFit()
                    .frame(width: size)
                    .rotationEffect(.degrees(appeared ? -6 : (reduceMotion ? -6 : -30)))
                    .accessibilityLabel(Text(sticker.name))
            } else {
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.55))
                    .foregroundStyle(Color.sun)
                    .shadow(color: .ink, radius: 0, x: 0, y: 5)
                    .accessibilityHidden(true)
            }
        }
        .scaleEffect(appeared || reduceMotion ? 1 : 0.4)
        .offset(y: appeared || reduceMotion ? 0 : -120)
        .opacity(appeared ? 1 : 0)
    }

    private var buttons: some View {
        VStack(spacing: Spacing.l) {
            if completion.completedLand || isLastLevel {
                Button { onExit(.otherLands) } label: { Label("Other lands", systemImage: "map.fill") }
                    .buttonStyle(StickerButtonStyle(kind: .primary, height: 80))
                    .accessibilityIdentifier("button.otherLands")
            } else {
                Button(action: onNext) { Label("Next", systemImage: "arrow.right").labelStyle(TrailingIconLabelStyle()) }
                    .buttonStyle(StickerButtonStyle(kind: .primary, height: 80))
                    .accessibilityIdentifier("button.next")
            }
            // Side by side normally; stacked at accessibility text sizes so nothing truncates.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Spacing.l)) : AnyLayout(HStackLayout(spacing: Spacing.l))
            layout {
                Button { onExit(.album) } label: { Label("Album", systemImage: "book.fill") }
                    .buttonStyle(StickerButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("button.album")
                Button { onExit(.levels) } label: { Label("Levels", systemImage: "flag.fill") }
                    .buttonStyle(StickerButtonStyle(kind: .secondary))
                    .accessibilityIdentifier("button.levels")
            }
        }
        .frame(maxWidth: 420)
        .padding(.bottom, Metrics.base)
    }
}

private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.s) { configuration.title; configuration.icon }
    }
}

/// Warm rays behind the reward; slowly rotating unless Reduce Motion is on (DESIGN §9).
private struct Sunburst: View {
    let rotates: Bool
    @State private var angle = 0.0

    var body: some View {
        GeometryReader { proxy in
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height * 0.38)
            let radius = max(proxy.size.width, proxy.size.height) * 1.2
            ZStack {
                Color.cream
                Path { path in
                    for index in 0..<18 {
                        let start = Angle.degrees(Double(index) * 20)
                        path.move(to: center)
                        path.addArc(center: center, radius: radius, startAngle: start, endAngle: start + .degrees(10), clockwise: false)
                        path.closeSubpath()
                    }
                }
                .fill(Color.sun.opacity(0.22))
                .rotationEffect(.degrees(angle), anchor: UnitPoint(x: 0.5, y: 0.38))
                RadialGradient(colors: [Color(red: 1, green: 0.965, blue: 0.847), .clear],
                               center: UnitPoint(x: 0.5, y: 0.38), startRadius: 0, endRadius: proxy.size.width * 0.6)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .onAppear {
            guard rotates else { return }
            withAnimation(.linear(duration: 60).repeatForever(autoreverses: false)) { angle = 360 }
        }
    }
}
