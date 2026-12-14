import SwiftUI

/// Top bar (DESIGN §3): a 60 pt round back button replaces the hidden system navigation bar.
/// The center and trailing content are optional; both sides keep equal width so the center stays centered.
struct TopBar<Center: View, Trailing: View>: View {
    var showsBack = true
    var onBack: (() -> Void)?
    @ViewBuilder var center: () -> Center
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.dismiss) private var dismiss

    init(showsBack: Bool = true, onBack: (() -> Void)? = nil,
         @ViewBuilder center: @escaping () -> Center, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.showsBack = showsBack
        self.onBack = onBack
        self.center = center
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: Spacing.m) {
            Group {
                if showsBack {
                    RoundIconButton(systemName: "chevron.backward", label: "Back") {
                        if let onBack { onBack() } else { dismiss() }
                    }
                    .accessibilityIdentifier("button.back")
                } else {
                    Color.clear
                }
            }
            .frame(width: Metrics.minTouchTarget, height: Metrics.minTouchTarget)

            center()
                .frame(maxWidth: .infinity)

            trailing()
                .frame(minWidth: Metrics.minTouchTarget, minHeight: Metrics.minTouchTarget)
        }
        .frame(minHeight: Metrics.minTouchTarget)
    }
}

extension TopBar where Center == EmptyView, Trailing == EmptyView {
    init(showsBack: Bool = true) {
        self.init(showsBack: showsBack, center: { EmptyView() }, trailing: { EmptyView() })
    }
}

extension TopBar where Trailing == EmptyView {
    init(showsBack: Bool = true, onBack: (() -> Void)? = nil, @ViewBuilder center: @escaping () -> Center) {
        self.init(showsBack: showsBack, onBack: onBack, center: center, trailing: { EmptyView() })
    }
}

/// Screen title text in the top bar.
struct ScreenTitle: View {
    let text: LocalizedStringResource

    var body: some View {
        Text(text)
            .font(AppFont.screenTitle)
            .foregroundStyle(Color.ink)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
            .accessibilityAddTraits(.isHeader)
    }
}
