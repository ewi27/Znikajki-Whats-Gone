#if DEBUG
import SwiftUI

/// Debug-only gallery used to verify that the vector illustrations render correctly from the
/// asset catalog (scaffold check). Opened with the `-assetGallery` launch argument; not in Release.
struct AssetGalleryView: View {
    private var names: [String] {
        let forest = Catalog.land(.forest)
        return (forest?.items.map(\.assetName) ?? []) + (forest?.stickers.map(\.assetName) ?? [])
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(verbatim: "Asset gallery (Debug)").font(AppFont.screenTitle)
                HStack(spacing: Spacing.m) {
                    ForEach(Catalog.land(.forest)?.stickers ?? []) { sticker in
                        Image(sticker.assetName).resizable().scaledToFit().frame(height: 150)
                    }
                }
                if let cover = Catalog.land(.forest)?.coverAssetName {
                    Image(cover).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Radius.tile))
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: Spacing.m)], spacing: Spacing.m) {
                    ForEach(names, id: \.self) { name in
                        Image(name).resizable().scaledToFit()
                            .padding(Spacing.s)
                            .background(RoundedRectangle(cornerRadius: Radius.tile).fill(Color.paper))
                            .overlay(RoundedRectangle(cornerRadius: Radius.tile).strokeBorder(Color.ink, lineWidth: Metrics.outline))
                    }
                }
                HStack(spacing: Spacing.s) {
                    ForEach(names.prefix(4), id: \.self) { name in
                        Image(name).resizable().scaledToFit().frame(width: 70, height: 70)
                    }
                }
            }
            .padding(Spacing.l)
        }
        .background(Color.cream.ignoresSafeArea())
    }
}
#endif
