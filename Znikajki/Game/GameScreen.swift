import SwiftUI

/// S-07 Game round (DESIGN §6) with the S-06 pause overlay.
struct GameScreen: View {
    let model: GameViewModel
    var onExit: () -> Void

    @Namespace private var flight
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.playSound) private var playSound
    @State private var toast: ToastMessage?
    @State private var screenWidth: CGFloat = 390

    private struct ToastMessage: Equatable {
        let text: LocalizedStringKey
        let announcement: String
        let kind: ToastView.Kind
        let id = UUID()
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    }

    var body: some View {
        ZStack {
            LandBackdrop()
            VStack(spacing: Spacing.m) {
                topBar
                if model.canFinishMemorizing {
                    MemorizeTrack(fraction: model.phase == .showing ? 1 : model.memorizeFraction)
                        .padding(.horizontal, Spacing.xs)
                        .transition(.opacity)
                }
                boardArea
                toastSlot
                bottomArea
            }
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.s)
            .animation(animation, value: model.phase)
            .accessibilityHidden(model.isPaused)

            if model.isPaused {
                PauseOverlay(onResume: { model.resume() }, onExit: onExit)
                    .transition(.opacity)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-07")
        .task(id: ObjectIdentifier(model)) { await runTicker() }
        .onAppear {
            model.isTimerHeld = voiceOverEnabled
            playSound(.appear)
        }
        // Tiles appear again for every new round and "Look again" (DESIGN §9).
        .onChange(of: model.showCount) { playSound(.appear) }
        // Haptics: success on a correct answer, a light tap on a wrong one (DESIGN §9).
        .sensoryFeedback(.success, trigger: model.phase) { _, phase in phase == .correct }
        .sensoryFeedback(.impact(weight: .light), trigger: model.wrongAnswerCount)
        .onChange(of: voiceOverEnabled) { _, enabled in model.isTimerHeld = enabled }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { withAnimation { model.pause() } }
        }
        .onChange(of: model.phase) { _, phase in
            if phase == .covering { playSound(.poof) }
            if phase == .answering, model.rejected.isEmpty {
                AccessibilityNotification.Announcement(String(localized: "One picture disappeared. What's missing?")).post()
            }
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        TopBar(onBack: onExit) {
            RoundDots(total: model.level.rounds, current: model.roundIndex)
        } trailing: {
            if model.hasMistakeInRound && model.phase == .answering {
                RoundIconButton(systemName: "eye", label: "Look again", kind: .magic) {
                    withAnimation(animation) { model.lookAgain() }
                }
                .accessibilityIdentifier("button.lookAgain")
                .transition(.scale.combined(with: .opacity))
            } else {
                Text(verbatim: "\(model.level.number)")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.ink)
                    .frame(width: Metrics.minTouchTarget, height: Metrics.minTouchTarget)
                    .background(RoundedRectangle(cornerRadius: 20).fill(Color.paper))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.ink, lineWidth: Metrics.outline))
                    .accessibilityLabel(Text("Level \(model.level.number)"))
            }
        }
    }

    // MARK: Board

    private var boardArea: some View {
        GeometryReader { proxy in
            let isPad = sizeClass == .regular
            let spacing: CGFloat = isPad ? 14 : 10
            let entries = boardEntries
            // The grid is fitted to the round's full board, so it keeps one size for the whole round, even
            // when a reshuffled board shows one tile fewer. The cover has exactly the panel's size, so it
            // looks the same on every level (it used to fill the whole board area, which is taller when
            // the tray has one row, as on level 1).
            let count = model.round.board.count
            let fit = GridFit.fit(count: count,
                                  in: CGSize(width: proxy.size.width - 24, height: proxy.size.height - 24),
                                  spacing: spacing, maxTile: isPad ? 172 : 150)
            let rows = (count + fit.columns - 1) / max(fit.columns, 1)
            let panel = CGSize(width: CGFloat(fit.columns) * fit.tile + CGFloat(fit.columns - 1) * spacing + 24,
                               height: CGFloat(rows) * fit.tile + CGFloat(max(rows - 1, 0)) * spacing + 24)
            ZStack {
                CenteredRows(items: entries, columns: fit.columns, spacing: spacing) { entry, index in
                    tile(for: entry, index: index, size: fit.tile)
                }
                .frame(width: panel.width - 24, height: panel.height - 24)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Color.white.opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: Radius.panel).strokeBorder(Color.ink.opacity(0.12), lineWidth: Metrics.outline))
                .id(model.showCount)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("Board with pictures: \(entries.count)"))

                if model.phase == .covering {
                    // zIndex keeps the leaving cover above the tiles; without it SwiftUI draws a view that is
                    // being removed under its siblings, so the board showed through the lifting cover.
                    CoverView()
                        .frame(width: panel.width, height: panel.height)
                        .zIndex(1)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// A fixed slot between the board and the bottom area for the „Brawo!” / „Spróbuj jeszcze raz!” toast.
    /// It is always laid out (an invisible toast holds its height, so it follows Dynamic Type), so the toast
    /// never covers tiles or the tray, whatever the board's size, and the board doesn't move when it appears.
    private var toastSlot: some View {
        ZStack {
            ToastView(text: "★ Great job! ★", kind: .success)
                .hidden()
            if let toast {
                ToastView(text: toast.text, kind: toast.kind)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .padding(.vertical, -Spacing.xs)
        .allowsHitTesting(false)
    }

    private struct BoardEntry: Identifiable {
        enum Kind { case item(Item), gap, returned(Item) }
        let id: String
        let kind: Kind
    }

    private var boardEntries: [BoardEntry] {
        // The board changes to the missing-item state only while the cover fully hides it.
        guard model.showsRevealedBoard else {
            return model.round.board.map { BoardEntry(id: $0.id, kind: .item($0)) }
        }
        let solved = model.phase == .correct || model.phase == .finished
        var entries = model.round.revealed.enumerated().map { index, item -> BoardEntry in
            if let item { return BoardEntry(id: item.id, kind: .item(item)) }
            return solved
                ? BoardEntry(id: model.round.missing.id, kind: .returned(model.round.missing))
                : BoardEntry(id: "gap-\(index)", kind: .gap)
        }
        if model.level.reshufflesAfterCover, solved {
            entries.append(BoardEntry(id: model.round.missing.id, kind: .returned(model.round.missing)))
        }
        return entries
    }

    @ViewBuilder
    private func tile(for entry: BoardEntry, index: Int, size: CGFloat) -> some View {
        switch entry.kind {
        case .item(let item):
            PopInTile(delay: model.phase == .showing ? Double(index) * 0.06 : 0, reduceMotion: reduceMotion) {
                ItemTileView(item: item, style: .board, size: size)
            }
            .accessibilityElement()
            .accessibilityLabel(Text(item.name))
        case .gap:
            ItemTileView(item: nil, style: .gap, size: size)
                .accessibilityElement()
                .accessibilityLabel(Text("Missing picture"))
        case .returned(let item):
            ItemTileView(item: item, style: .correct, size: size)
                .matchedGeometryEffect(id: item.id, in: flight)
                .overlay { if !reduceMotion { SparkleBurst(size: size) } }
                .accessibilityElement()
                .accessibilityLabel(Text(item.name))
        }
    }

    // MARK: Bottom

    @ViewBuilder private var bottomArea: some View {
        switch model.phase {
        // From the moment the cover starts, the tray is laid out invisibly: the board shrinks once, while the
        // cover slides in over the unchanged board, the cover keeps one size, and nothing on the board moves
        // when the cover lifts (QA, D-51).
        case .covering, .answering, .correct, .finished:
            let hidden = model.phase == .covering
            tray
                .opacity(hidden ? 0 : 1)
                .allowsHitTesting(!hidden)
                .accessibilityHidden(hidden)
        case .showing, .memorizing:
            Button {
                withAnimation(animation) { model.finishMemorizing() }
            } label: {
                Label("Ready!", systemImage: "checkmark")
            }
            .buttonStyle(StickerButtonStyle(kind: .primary))
            .frame(maxWidth: sizeClass == .regular ? 360 : .infinity)
            .accessibilityIdentifier("button.ready")
            .padding(.bottom, Metrics.base)
        }
    }

    private var tray: some View {
        let isPad = sizeClass == .regular
        let options = model.round.options
        let spacing: CGFloat = isPad ? 16 : 12
        let width = min(isPad ? 760 : 420, screenWidth - 2 * Spacing.l) - 2 * 14
        let fit = GridFit.fit(count: options.count, in: CGSize(width: width, height: 2 * 140 + spacing),
                              spacing: spacing, maxTile: isPad ? 128 : 112, maxRows: 2)
        return VStack(spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                Text(verbatim: "?")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.magic))
                    .accessibilityHidden(true)
                Text("What's missing?")
                    .font(AppFont.prompt)
                    .foregroundStyle(Color.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            CenteredRows(items: options, columns: fit.columns, spacing: spacing) { item, _ in
                optionTile(item, size: fit.tile)
            }
        }
        .padding(14)
        .frame(maxWidth: isPad ? 800 : .infinity)
        .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Color.paper))
        .overlay(RoundedRectangle(cornerRadius: Radius.panel).strokeBorder(Color.ink, lineWidth: Metrics.outline))
        .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Color.ink.opacity(0.18)).offset(y: Metrics.base))
        .padding(.bottom, Metrics.base)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ViewBuilder
    private func optionTile(_ item: Item, size: CGFloat) -> some View {
        let isChosenCorrect = (model.phase == .correct || model.phase == .finished) && item == model.round.missing
        if isChosenCorrect {
            Color.clear.frame(width: size, height: size)
        } else {
            let rejected = model.rejected.contains(item.id) || model.phase != .answering
            Button {
                choose(item)
            } label: {
                ItemTileView(item: item, style: rejected ? .rejected : .tray, size: size)
                    .matchedGeometryEffect(id: item.id, in: flight)
                    .modifier(Wiggle(trigger: model.wrongTaps[item.id, default: 0], enabled: !reduceMotion))
            }
            .buttonStyle(.plain)
            .disabled(rejected)
            .accessibilityLabel(Text(item.name))
            .accessibilityIdentifier("option.\(item.id)")
        }
    }

    // MARK: Actions

    private var animation: Animation? {
        reduceMotion ? .easeInOut(duration: 0.25) : .spring(response: 0.45, dampingFraction: 0.8)
    }

    private func choose(_ item: Item) {
        var result: Bool?
        withAnimation(animation) { result = model.choose(item) }
        switch result {
        case true?:
            playSound(.correct)
            show(ToastMessage(text: "★ Great job! ★", announcement: String(localized: "Great job!"), kind: .success))
        case false?:
            playSound(.tryAgain)
            show(ToastMessage(text: "Try again!", announcement: String(localized: "Try again!"), kind: .neutral))
        case nil: break
        }
    }

    private func show(_ message: ToastMessage) {
        withAnimation(.easeOut(duration: 0.2)) { toast = message }
        AccessibilityNotification.Announcement(message.announcement).post()
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if toast == message { withAnimation(.easeIn(duration: 0.2)) { toast = nil } }
        }
    }

    /// Drives the model's timers in real time; cancelled with the view.
    private func runTicker() async {
        let clock = ContinuousClock()
        var last = clock.now
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(33))
            let now = clock.now
            let elapsed = now - last
            last = now
            let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            // At most 0.1 s per tick: after a main-thread stall the game time can't jump ahead of the
            // animations, so the board never changes before the cover has had time to close (audit R-02).
            model.advance(by: min(seconds, 0.1))
        }
    }
}

/// Sun track without digits (DESIGN S-07 memorize).
private struct MemorizeTrack: View {
    let fraction: Double

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Color.paper)
                Capsule().fill(Color.sun)
                    .frame(width: max(20, (width - 6) * fraction))
                    .padding(3)
                Image(systemName: "sun.max.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Color.sun, Color.ink)
                    .symbolRenderingMode(.palette)
                    .offset(x: min(width - 32, max(0, (width - 6) * fraction - 15)))
            }
            .overlay(Capsule().strokeBorder(Color.ink, lineWidth: Metrics.outline))
            .animation(.linear(duration: 0.1), value: fraction)
        }
        .frame(height: 26)
        .accessibilityElement()
        .accessibilityLabel(Text("Time to remember"))
        .accessibilityValue(Text(fraction, format: .percent.precision(.fractionLength(0))))
    }
}

/// Opaque lilac cover with a cloud: nobody can see which item vanishes (DESIGN D-04).
private struct CoverView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Radius.panel)
            .fill(Color.magicSoft)
            .overlay(
                Image(systemName: "cloud.fill")
                    .font(.system(size: 150))
                    .foregroundStyle(Color.paper)
                    .shadow(color: Color.ink, radius: 0, x: 0, y: 4)
            )
            .accessibilityHidden(true)
    }
}

/// Tile pop-in: scale 0.6 → 1 with a stagger, or a fade under Reduce Motion.
private struct PopInTile<Content: View>: View {
    let delay: Double
    let reduceMotion: Bool
    @ViewBuilder let content: () -> Content
    @State private var visible = false

    var body: some View {
        content()
            .scaleEffect(visible || reduceMotion ? 1 : 0.6)
            .opacity(visible ? 1 : 0)
            .onAppear {
                withAnimation(reduceMotion ? .easeIn(duration: 0.25) : .spring(response: 0.4, dampingFraction: 0.65).delay(delay)) {
                    visible = true
                }
            }
    }
}

/// Gentle "not this one" wiggle on a wrong option (DESIGN §9).
private struct Wiggle: ViewModifier {
    let trigger: Int
    let enabled: Bool

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { view, angle in
            view.rotationEffect(.degrees(enabled ? angle : 0))
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(6, duration: 0.05)
                LinearKeyframe(-6, duration: 0.1)
                LinearKeyframe(6, duration: 0.1)
                LinearKeyframe(0, duration: 0.05)
            }
        }
    }
}

/// S-06: shown after the app was interrupted during show/memorize.
private struct PauseOverlay: View {
    let onResume: () -> Void
    let onExit: () -> Void

    var body: some View {
        ZStack {
            Color.magicSoft.ignoresSafeArea()
            // The back button stays reachable while paused (DESIGN S-06).
            VStack {
                TopBar(onBack: onExit) { EmptyView() }
                Spacer()
            }
            .padding(.horizontal, Spacing.l)
            VStack(spacing: Spacing.xl) {
                Image("item_forest_owl").resizable().scaledToFit().frame(width: 170)
                    .accessibilityHidden(true)
                Text("Keep playing?")
                    .font(AppFont.screenTitle)
                    .foregroundStyle(Color.ink)
                Button(action: onResume) {
                    Label("Let's go!", systemImage: "play.fill")
                }
                .buttonStyle(StickerButtonStyle(kind: .primary, height: 80))
                .frame(maxWidth: 300)
                .accessibilityIdentifier("button.resume")
            }
            .padding(Spacing.xxl)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("screen.S-06")
    }
}

/// Sparkle burst when the correct item lands in its gap (DESIGN §9). Plays once; not used with Reduce Motion.
private struct SparkleBurst: View {
    let size: CGFloat
    /// Waits for the flying tile to land, then bursts outward and fades.
    static let delay = 0.3
    static let duration = 0.7
    private let count = 8
    @State private var start = Date.now

    var body: some View {
        let colors = [Color.sun, Color.magic]
        TimelineView(.animation) { context in
            let elapsed = context.date.timeIntervalSince(start) - Self.delay
            let p = elapsed / Self.duration
            ZStack {
                if p >= 0, p < 1 {
                    ForEach(0..<count, id: \.self) { index in
                        let angle = Double(index) / Double(count) * 2 * .pi
                        let radius = size * (0.35 + 0.4 * (1 - pow(1 - p, 2)))
                        Image(systemName: "sparkle")
                            .font(.system(size: size * 0.16, weight: .bold))
                            .foregroundStyle(colors[index % 2])
                            .offset(x: cos(angle) * radius, y: sin(angle) * radius)
                            .scaleEffect(1 - 0.5 * p)
                            .opacity(1 - p)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
