import SwiftUI

/// S-05 Level selection: a path of 7 stones (DESIGN §6).
struct LevelPathView: View {
    let land: Land
    var onExit: (GameFlowView.Exit) -> Void

    @Environment(AppModel.self) private var appModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.playSound) private var playSound
    @State private var game: GameLaunch?
    @State private var lockWiggle: [Int: Int] = [:]

    // Normalized positions from the approved mockups: level 1 at the bottom (portrait) or left (landscape).
    private static let portrait: [CGPoint] = [(0.28, 0.88), (0.64, 0.76), (0.36, 0.62), (0.70, 0.48), (0.34, 0.34), (0.66, 0.21), (0.40, 0.09)].map { CGPoint(x: $0.0, y: $0.1) }
    private static let landscape: [CGPoint] = [(0.08, 0.74), (0.22, 0.42), (0.36, 0.68), (0.50, 0.36), (0.64, 0.62), (0.78, 0.30), (0.92, 0.54)].map { CGPoint(x: $0.0, y: $0.1) }

    var body: some View {
        let progress = appModel.progress
        let done = progress.completedLevels(in: land.id).count
        ZStack {
            LandBackdrop()
            VStack(spacing: Spacing.m) {
                TopBar {
                    ScreenTitle(text: land.name)
                } trailing: {
                    Text(verbatim: "\(done)/\(Catalog.levelsPerLand)")
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(Color.ink)
                        .frame(minWidth: 72, minHeight: Metrics.minTouchTarget)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Color.paper))
                        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.ink, lineWidth: Metrics.outline))
                        .accessibilityLabel(Text("\(done) of \(Catalog.levelsPerLand)"))
                }
                GeometryReader { proxy in
                    let points = (proxy.size.width > proxy.size.height ? Self.landscape : Self.portrait)
                        .map { CGPoint(x: $0.x * proxy.size.width, y: $0.y * proxy.size.height) }
                    ZStack {
                        trail(points)
                        ForEach(1...Catalog.levelsPerLand, id: \.self) { level in
                            node(level, progress: progress)
                                .position(points[level - 1])
                        }
                    }
                }
                .padding(.vertical, Spacing.xl)
            }
            .padding(.horizontal, Spacing.l)
        }
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-05")
        .fullScreenCover(item: $game) { launch in
            GameFlowView(land: land, firstLevel: launch.level, roundSeed: appModel.roundSeed) { exit in
                game = nil
                if exit != .levels { onExit(exit) }
            }
            .environment(appModel)
        }
    }

    private func trail(_ points: [CGPoint]) -> some View {
        ZStack {
            Path { $0.addLines(points) }
                .stroke(Color(red: 0.914, green: 0.827, blue: 0.651), style: StrokeStyle(lineWidth: 22, lineCap: .round, lineJoin: .round))
            Path { $0.addLines(points) }
                .stroke(Color(red: 0.788, green: 0.659, blue: 0.416), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round, dash: [2, 12]))
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func node(_ level: Int, progress: ProgressData) -> some View {
        let completed = progress.isCompleted(level: level, in: land.id)
        let unlocked = progress.isUnlocked(level: level, in: land.id)
        let isNext = progress.nextLevel(in: land.id) == level
        Button {
            if unlocked {
                game = GameLaunch(land: land.id, level: level)
            } else {
                lockWiggle[level, default: 0] += 1
                playSound(.lockTick)
            }
        } label: {
            LevelStone(level: level, completed: completed, unlocked: unlocked, isNext: isNext,
                       wiggle: lockWiggle[level, default: 0], reduceMotion: reduceMotion)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Level \(level)"))
        .accessibilityValue(Text(completed ? "Completed" : (unlocked ? "Next to play" : "Locked")))
        .accessibilityIdentifier("level.\(level)")
    }
}

private struct LevelStone: View {
    let level: Int
    let completed: Bool
    let unlocked: Bool
    let isNext: Bool
    let wiggle: Int
    let reduceMotion: Bool
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(completed ? Color.sun : (unlocked ? Color.paper : Color.lockedFill))
                .overlay(Circle().strokeBorder(unlocked ? Color.ink : Color.lockedIcon, lineWidth: 4))
                .background(Circle().fill(unlocked ? Color.ink : Color.clear).offset(y: 6))
            if unlocked {
                Text(verbatim: "\(level)")
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(Color.ink)
            } else {
                Image(systemName: "lock.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.lockedIcon)
                    .keyframeAnimator(initialValue: 0.0, trigger: wiggle) { view, angle in
                        view.rotationEffect(.degrees(reduceMotion ? 0 : angle))
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(-14, duration: 0.07)
                            LinearKeyframe(14, duration: 0.08)
                            LinearKeyframe(-10, duration: 0.08)
                            LinearKeyframe(10, duration: 0.08)
                            LinearKeyframe(0, duration: 0.07)
                        }
                    }
            }
            if completed {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.success))
                    .overlay(Circle().strokeBorder(Color.ink, lineWidth: 3))
                    .offset(x: 30, y: 30)
            }
        }
        .frame(width: 84, height: 84)
        .background(
            Circle()
                .stroke(Color.magic.opacity(isNext ? 0.35 : 0), lineWidth: 6)
                .padding(-10)
        )
        .scaleEffect(isNext && pulse && !reduceMotion ? 1.06 : 1)
        .onAppear {
            guard isNext, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}
