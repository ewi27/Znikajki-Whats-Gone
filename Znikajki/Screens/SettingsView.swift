import SwiftUI

/// S-11 Settings (SPEC F-09, F-10; DESIGN §6).
struct SettingsView: View {
    var onAbout: () -> Void
    var onResetDone: () -> Void

    @Environment(AppModel.self) private var appModel
    @State private var showsReset = false

    var body: some View {
        VStack(spacing: Spacing.l) {
            TopBar { ScreenTitle(text: "Settings") }
            ScrollView {
                VStack(spacing: Spacing.l) {
                    soundRow
                    Button(action: onAbout) {
                        SettingsRow(systemName: "info.circle.fill", tint: .magic, tintBackground: .magicSoft) {
                            Text("About & privacy")
                            Spacer(minLength: Spacing.s)
                            Image(systemName: "chevron.forward").foregroundStyle(Color.ink2)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("open.about")
                }
                .padding(.top, Spacing.s)
            }
            Button { showsReset = true } label: { Label("Reset progress", systemImage: "trash") }
                .buttonStyle(StickerButtonStyle(kind: .danger))
                .accessibilityIdentifier("button.reset")
            Text("Version \(Self.version)")
                .font(AppFont.small)
                .foregroundStyle(Color.ink2)
                .padding(.bottom, Spacing.s)
        }
        .padding(.horizontal, Spacing.l)
        .background(Color.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-11")
        .sheet(isPresented: $showsReset) {
            ResetSheet {
                showsReset = false
                onResetDone()
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    private var soundRow: some View {
        SettingsRow(systemName: "speaker.wave.2.fill", tint: .ink, tintBackground: Color(red: 1, green: 0.945, blue: 0.788)) {
            Toggle(isOn: Binding(get: { appModel.progress.settings.soundEnabled },
                                 set: { value in Task { await appModel.setSoundEnabled(value) } })) {
                Text("Sounds")
            }
            .tint(Color.success)
            .accessibilityIdentifier("toggle.sound.settings")
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}

/// A settings card row: icon tile + content, at least 68 pt high.
struct SettingsRow<Content: View>: View {
    let systemName: String
    let tint: Color
    let tintBackground: Color
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 12).fill(tintBackground))
                .accessibilityHidden(true)
            content()
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(Color.ink)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.m)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22).fill(Color.paper))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.line, lineWidth: Metrics.outline))
        .contentShape(RoundedRectangle(cornerRadius: 22))
    }
}

/// S-12 Reset confirmation (SPEC F-10, AC-10.1, AC-10.2): Cancel first; delete only after a ~3 s hold.
/// VoiceOver users get a custom action followed by a system confirmation alert instead of the hold.
struct ResetSheet: View {
    var onDone: () -> Void

    @Environment(AppModel.self) private var appModel
    @Environment(\.dismiss) private var dismiss
    @State private var failed = false
    @State private var isResetting = false
    @State private var confirmsForVoiceOver = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                Text("Delete all progress?")
                    .font(AppFont.screenTitle)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("All completed levels and stickers in every land will be removed. Your settings will stay.")
                    .font(AppFont.body)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Cancel") { dismiss() }
                    .buttonStyle(StickerButtonStyle(kind: .primary))
                    .accessibilityIdentifier("button.cancelReset")
                HoldToConfirmButton(title: "Hold to delete", holdingTitle: "Keep holding…", isEnabled: !isResetting) {
                    Task { await reset() }
                }
                .accessibilityIdentifier("button.holdToDelete")
                .accessibilityAction(named: Text("Delete progress")) { confirmsForVoiceOver = true }
                .accessibilityHint(Text("Hold for 3 seconds, or use the Delete progress action."))
                if failed {
                    Text("Couldn't delete progress. Please try again.")
                        .font(AppFont.body)
                        .foregroundStyle(Color.danger)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("reset.error")
                }
            }
            .padding(Spacing.xl)
            .padding(.top, Spacing.l)
        }
        .background(Color.cream.ignoresSafeArea())
        .accessibilityIdentifier("screen.S-12")
        .alert("Delete all progress?", isPresented: $confirmsForVoiceOver) {
            Button("Cancel", role: .cancel) {}
            Button("Delete progress", role: .destructive) { Task { await reset() } }
        } message: {
            Text("All completed levels and stickers in every land will be removed. Your settings will stay.")
        }
    }

    private func reset() async {
        guard !isResetting else { return }   // hold and VoiceOver alert can't run two resets (review R-02)
        isResetting = true
        defer { isResetting = false }
        do {
            try await appModel.resetProgress()
            onDone()
        } catch {
            failed = true
            AccessibilityNotification.Announcement(String(localized: "Couldn't delete progress. Please try again.")).post()
        }
    }
}

/// Danger button that fires only after being held for `duration` seconds, with a visible fill.
/// Releasing early drains the fill and does nothing. Light ticks at 1 s and 2 s, success at the end.
struct HoldToConfirmButton: View {
    let title: LocalizedStringKey
    let holdingTitle: LocalizedStringKey
    var duration: Double = 3
    var isEnabled = true
    let action: () -> Void

    @State private var progress = 0.0
    @State private var isHolding = false
    @State private var holdTask: Task<Void, Never>?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var ticks = 0
    @State private var completions = 0

    var body: some View {
        Label(isHolding ? holdingTitle : title, systemImage: "trash")
            .font(.system(.title3, design: .rounded).weight(.heavy))
            .foregroundStyle(Color.danger)
            .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.7)
            .padding(.vertical, typeSize.isAccessibilitySize ? Spacing.s : 0)
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.horizontal, Spacing.l)
            .background(
                GeometryReader { proxy in
                    Rectangle()
                        .fill(Color.danger.opacity(0.18))
                        .frame(width: proxy.size.width * progress)
                }
            )
            .background(Color.paper)
            .clipShape(RoundedRectangle(cornerRadius: Radius.button))
            .overlay(RoundedRectangle(cornerRadius: Radius.button).strokeBorder(Color.danger, lineWidth: Metrics.outline))
            .background(RoundedRectangle(cornerRadius: Radius.button).fill(Color.danger).offset(y: Metrics.base))
            .contentShape(RoundedRectangle(cornerRadius: Radius.button))
            .opacity(isEnabled ? 1 : 0.4)
            .onLongPressGesture(minimumDuration: duration, maximumDistance: 40) {
                // Completed hold.
                guard isEnabled else { return }
                holdTask?.cancel()
                isHolding = false
                completions += 1
                action()
                withAnimation(.easeOut(duration: 0.3)) { progress = 0 }
            } onPressingChanged: { pressing in
                // A release always cancels, even if the button was disabled mid-hold (review R-05).
                if pressing, isEnabled { startHold() } else if !pressing { cancelHold() }
            }
            .sensoryFeedback(.selection, trigger: ticks)
            .sensoryFeedback(.success, trigger: completions)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(title))
            .accessibilityAddTraits(.isButton)
    }

    private func startHold() {
        isHolding = true
        withAnimation(.linear(duration: duration)) { progress = 1 }
        holdTask = Task {
            for _ in 1..<Int(duration) {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                ticks += 1
            }
        }
    }

    private func cancelHold() {
        holdTask?.cancel()
        guard isHolding else { return }
        isHolding = false
        withAnimation(.easeOut(duration: 0.3)) { progress = 0 }
    }
}
