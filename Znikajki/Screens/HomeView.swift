import SwiftUI

/// S-03 Home with the cold-launch start animation (SPEC F-01, F-02; DESIGN §6).
struct HomeView: View {
    var onPlay: () -> Void
    var onAlbum: () -> Void
    var onSettings: () -> Void

    @Environment(AppModel.self) private var appModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Wordmark 54 pt (iPad 72 pt), scaled with Dynamic Type (DESIGN §7); shrinks to fit one line.
    @ScaledMetric(relativeTo: .largeTitle) private var wordmarkSize: CGFloat = 54

    @State private var resetToastVisible = false

    /// After a reset, Home shows "Progress deleted" for 2.5 s and announces it (DESIGN S-03).
    private func showResetConfirmationIfNeeded() {
        guard appModel.showsResetConfirmation else { return }
        appModel.showsResetConfirmation = false
        withAnimation(.easeOut(duration: 0.25)) { resetToastVisible = true }
        AccessibilityNotification.Announcement(String(localized: "Progress deleted")).post()
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation(.easeIn(duration: 0.25)) { resetToastVisible = false }
        }
    }

    /// Single trigger for the start animation. Each element animates with its own delay through
    /// `.animation(_:value:)`, so one state change drives the whole sequence.
    @State private var started = false
    /// Cold launch intro (SPEC F-01 rev. 5, DESIGN S-01, D-53): the launch-screen fox covers Home's first
    /// frame, the localized name pops in above it, both glide onto Home's own fox and name, then swap for them.
    @State private var launchLogoRemoved = false
    @State private var introMoved = false
    @State private var homeLogoVisible = false
    @State private var homeFoxFrame: CGRect = .zero
    @State private var homeNameFrame: CGRect = .zero
    @State private var introNameHeight: CGFloat = 0
    private var showHills: Bool { started }
    private var showButtons: Bool { started }

    var body: some View {
        let isPad = sizeClass == .regular
        ZStack {
            Color.cream.ignoresSafeArea()
            HomeHills(visible: showHills)
                .animation(stage(0.5, duration: 0.4), value: started)

            VStack(spacing: Spacing.l) {
                HStack {
                    RoundIconButton(systemName: "gearshape.fill", label: "Settings", kind: .quiet, action: onSettings)
                        .accessibilityIdentifier("open.settings")
                    Spacer()
                    soundToggle
                }
                .opacity(showButtons ? 1 : 0)
                .animation(stage(0.8, duration: 0.35), value: started)

                Spacer(minLength: 0)
                Text("app.wordmark")
                    .font(.system(size: isPad ? wordmarkSize * 72 / 54 : wordmarkSize, weight: .black, design: .rounded))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { homeNameFrame = $0 }
                    // Room for the sparkle on both sides, so a long name ("What's Gone?") shrinks instead of
                    // pushing the sparkle against the screen edge; the name stays centered.
                    .padding(.horizontal, isPad ? 36 : 28)
                    .overlay(alignment: .topTrailing) {
                        SparkleShape()
                            .fill(Color.magic)
                            .frame(width: isPad ? 30 : 23, height: isPad ? 30 : 23)
                            .offset(x: isPad ? -6 : -6, y: -4)
                            .accessibilityHidden(true)
                    }
                    .opacity(homeLogoVisible ? 1 : 0)
                    .accessibilityAddTraits(.isHeader)
                Image("item_forest_fox")
                    .resizable().scaledToFit()
                    .frame(maxWidth: isPad ? 300 : 240, maxHeight: isPad ? 300 : 240)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { homeFoxFrame = $0 }
                    .opacity(homeLogoVisible ? 1 : 0)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)

                VStack(spacing: Spacing.l) {
                    Button(action: onPlay) { Label("Play", systemImage: "play.fill") }
                        .buttonStyle(StickerButtonStyle(kind: .primary, height: 80))
                        .accessibilityIdentifier("open.lands")
                    Button(action: onAlbum) { Label("Album", systemImage: "book.fill") }
                        .buttonStyle(StickerButtonStyle(kind: .secondary))
                        .overlay(alignment: .topTrailing) { newBadge }
                        .accessibilityIdentifier("open.album")
                }
                .frame(maxWidth: isPad ? 420 : .infinity)
                .padding(.bottom, Metrics.base + Spacing.s)
                .opacity(showButtons ? 1 : 0)
                .animation(stage(0.8, duration: 0.35), value: started)
            }
            .padding(.horizontal, Spacing.l)
        }
        .overlay {
            if !launchLogoRemoved {
                launchIntro
            }
        }
        .overlay(alignment: .top) {
            if resetToastVisible {
                ToastView(text: "Progress deleted")
                    .padding(.top, Metrics.minTouchTarget + Spacing.l)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .accessibilityIdentifier("toast.resetDone")
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-03")
        .onAppear(perform: runStartAnimation)
        .onAppear(perform: showResetConfirmationIfNeeded)
    }

    /// The fox starts at its natural size, centered in the full screen: exactly where the launch screen draws
    /// it. The name is in the app's language (the launch screen itself can't be localized, D-53).
    private var launchIntro: some View {
        GeometryReader { proxy in
            let box = proxy.frame(in: .global)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let canMove = introMoved && homeFoxFrame.height > 0 && homeNameFrame.height > 0 && introNameHeight > 0
            let foxTarget = CGPoint(x: homeFoxFrame.midX - box.minX, y: homeFoxFrame.midY - box.minY)
            let nameTarget = CGPoint(x: homeNameFrame.midX - box.minX, y: homeNameFrame.midY - box.minY)
            ZStack {
                Image("LaunchFox")
                    .scaleEffect(canMove ? homeFoxFrame.height / 200 : 1)
                    .position(canMove ? foxTarget : center)
                Text("app.wordmark")
                    .font(.system(size: 46, weight: .black, design: .rounded))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { introNameHeight = $0 }
                    .overlay(alignment: .topTrailing) {
                        SparkleShape()
                            .fill(Color.magic)
                            .frame(width: 19, height: 19)
                            .offset(x: 19, y: -3)
                    }
                    .scaleEffect(started || reduceMotion ? 1 : 0.8)
                    .opacity(started ? 1 : 0)
                    .animation(reduceMotion ? .easeIn(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.6), value: started)
                    .scaleEffect(canMove ? homeNameFrame.height / introNameHeight : 1)
                    .position(canMove ? nameTarget : CGPoint(x: center.x, y: center.y - 130))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var newBadge: some View {
        let count = appModel.progress.unviewedStickerCount
        if count > 0 {
            Text(verbatim: "\(count)")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .frame(minWidth: 30, minHeight: 30)
                .background(Capsule().fill(Color.danger))
                .overlay(Capsule().strokeBorder(Color.paper, lineWidth: 3))
                .offset(x: 8, y: -8)
                .accessibilityLabel(Text("New stickers: \(count)"))
        }
    }

    private var soundToggle: some View {
        let enabled = appModel.progress.settings.soundEnabled
        return RoundIconButton(systemName: enabled ? "speaker.wave.2.fill" : "speaker.slash.fill", label: "Sounds") {
            Task { await appModel.setSoundEnabled(!enabled) }
        }
        .accessibilityValue(Text(enabled ? "On" : "Off"))
        .accessibilityIdentifier("toggle.sound")
    }

    /// Cold launch: the first frame is the launch screen (cream + fox). The name pops in, fox and name glide
    /// to their places while hills and buttons come in, all within ~1.15 s; buttons are usable as soon as
    /// they appear (AC-01.3). Reduce Motion: a 0.3 s cross-fade instead of the glide.
    /// Later visits are static.
    private func runStartAnimation() {
        guard appModel.startAnimationPending else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                started = true
                homeLogoVisible = true
                launchLogoRemoved = true
            }
            return
        }
        appModel.startAnimationPending = false
        started = true
        Task {
            try? await Task.sleep(for: .seconds(0.45))
            if reduceMotion {
                withAnimation(.easeInOut(duration: 0.3)) {
                    homeLogoVisible = true
                    launchLogoRemoved = true
                }
                return
            }
            withAnimation(.easeInOut(duration: 0.45)) { introMoved = true }
            try? await Task.sleep(for: .seconds(0.5))
            // The intro now sits exactly on Home's fox and name: swap without any visible change.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                homeLogoVisible = true
                launchLogoRemoved = true
            }
        }
    }

    /// Reduce Motion: everything cross-fades together in 0.3 s.
    private func stage(_ delay: Double, duration: Double) -> Animation {
        reduceMotion ? .easeIn(duration: 0.3) : .easeOut(duration: duration).delay(delay)
    }
}

private struct HomeHills: View {
    let visible: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Ellipse().fill(Color(red: 0.749, green: 0.890, blue: 0.659))
                    .frame(width: size.width * 1.3, height: size.height * 0.30)
                    .position(x: size.width * 0.9, y: size.height * 1.05)
                Ellipse().fill(Color(red: 0.651, green: 0.835, blue: 0.549))
                    .frame(width: size.width * 1.3, height: size.height * 0.32)
                    .position(x: size.width * 0.15, y: size.height * 1.07)
            }
            .offset(y: visible ? 0 : size.height * 0.2)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
