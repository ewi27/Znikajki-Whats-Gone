import SwiftUI

/// S-04 Land selection (DESIGN §6). Lands whose art isn't finished show a placeholder cover and
/// can't be entered yet (development-only state, approved for slice 1).
struct LandSelectionView: View {
    var onOpen: (LandID) -> Void

    @Environment(AppModel.self) private var appModel

    var body: some View {
        GeometryReader { proxy in
            let columns = proxy.size.width >= 1000 ? 3 : (proxy.size.width >= 600 ? 2 : 1)
            VStack(spacing: Spacing.m) {
                TopBar { ScreenTitle(text: "Choose a land") }
                    .padding(.horizontal, Spacing.l)
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xl), count: columns), spacing: Spacing.xl) {
                            ForEach(Catalog.lands) { land in
                                LandCard(land: land,
                                         completed: appModel.progress.completedLevels(in: land.id).count,
                                         isLastPlayed: appModel.progress.lastPlayedLand == land.id.rawValue,
                                         isPlayable: land.isPlayable) {
                                    onOpen(land.id)
                                }
                                .id(land.id)
                            }
                        }
                        .padding(.horizontal, Spacing.l)
                        .padding(.bottom, Spacing.xl)
                        .padding(.top, Spacing.s)
                    }
                    .onAppear {
                        if let last = appModel.progress.lastPlayedLand.flatMap(LandID.init(rawValue:)) {
                            reader.scrollTo(last, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(Color.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-04")
    }
}

private struct LandCard: View {
    let land: Land
    let completed: Int
    let isLastPlayed: Bool
    let isPlayable: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Group {
                    if let cover = land.coverAssetName {
                        Image(cover).resizable().scaledToFill()
                    } else {
                        Color.lockedFill
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(5 / 3, contentMode: .fit)
                .clipped()
                .overlay(alignment: .bottom) { Rectangle().fill(Color.ink).frame(height: Metrics.outline) }

                VStack(alignment: .leading, spacing: Spacing.s) {
                    Text(land.name)
                        .font(AppFont.button)
                        .foregroundStyle(Color.ink)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: Spacing.m) {
                        HStack(spacing: 6) {
                            ForEach(0..<Catalog.levelsPerLand, id: \.self) { index in
                                Circle()
                                    .fill(index < completed ? Color.sun : Color.paper)
                                    .overlay(Circle().strokeBorder(Color.ink, lineWidth: 2.5))
                                    .frame(width: 14, height: 14)
                            }
                        }
                        Spacer(minLength: 0)
                        Text(completed == Catalog.levelsPerLand ? "\(completed) of \(Catalog.levelsPerLand) ✓" : "\(completed) of \(Catalog.levelsPerLand)")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(Color.ink2)
                    }
                }
                .padding(.horizontal, Spacing.l)
                .padding(.vertical, Spacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color.paper)
            .clipShape(RoundedRectangle(cornerRadius: Radius.panel))
            .overlay(RoundedRectangle(cornerRadius: Radius.panel)
                .strokeBorder(isLastPlayed ? Color.magic : Color.ink, lineWidth: isLastPlayed ? 5 : Metrics.outline))
            .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Color.ink).offset(y: Metrics.base))
        }
        .buttonStyle(.plain)
        .disabled(!isPlayable)
        .opacity(isPlayable ? 1 : 0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(land.name))
        .accessibilityValue(Text(isPlayable ? "\(completed) of \(Catalog.levelsPerLand)" : "Coming soon"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("open.levels.\(land.id.rawValue)")
    }
}

extension Land {
    /// A land can be played once its item pool covers the hardest level.
    var isPlayable: Bool {
        guard let hardest = Catalog.levels.last else { return false }
        return items.count >= hardest.itemsOnBoard + hardest.answerOptions - 1
    }
}
