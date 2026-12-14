import SwiftUI

/// S-13 About & privacy (SPEC F-10, F-14; DESIGN §6 rev. B4).
struct AboutView: View {
    var onOpen: (LegalDocument) -> Void

    var body: some View {
        VStack(spacing: Spacing.l) {
            TopBar { ScreenTitle(text: "About") }
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    card(title: "app.wordmark", body: "A memory game for children: remember the pictures and find the one that disappeared.")
                    card(title: "Privacy", body: "The game doesn't collect any data. Progress is saved only on this device.")
                    Text("Documents")
                        .font(.system(.title3, design: .rounded).weight(.heavy))
                        .foregroundStyle(Color.ink)
                        .padding(.top, Spacing.s)
                        .accessibilityAddTraits(.isHeader)
                    documentRow(.privacyPolicy, systemName: "hand.raised.fill", tint: .success, background: Color(red: 0.867, green: 0.953, blue: 0.937))
                    documentRow(.termsOfUse, systemName: "doc.text.fill", tint: .magic, background: .magicSoft)
                }
                .padding(.bottom, Spacing.xl)
            }
        }
        .padding(.horizontal, Spacing.l)
        .background(Color.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-13")
    }

    private func card(title: LocalizedStringKey, body: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .accessibilityAddTraits(.isHeader)
            Text(body)
                .font(.system(.body, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.ink)
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 24).fill(Color.paper))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color.line, lineWidth: Metrics.outline))
    }

    private func documentRow(_ document: LegalDocument, systemName: String, tint: Color, background: Color) -> some View {
        Button { onOpen(document) } label: {
            SettingsRow(systemName: systemName, tint: tint, tintBackground: background) {
                Text(document.title)
                Spacer(minLength: Spacing.s)
                Image(systemName: "chevron.forward").foregroundStyle(Color.ink2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("open.document.\(document.rawValue)")
    }
}

/// S-15 Document view: local text, native SwiftUI, offline, no links (SPEC F-10a, DESIGN §6 rev. B4).
struct DocumentView: View {
    let document: LegalDocument
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let blocks = DocumentParser.blocks(from: document.markdown() ?? "")
        let isPad = sizeClass == .regular
        VStack(spacing: Spacing.m) {
            TopBar { ScreenTitle(text: document.title) }
                .padding(.horizontal, Spacing.l)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                        blockView(block)
                    }
                }
                .textSelection(.enabled)
                .foregroundStyle(Color.ink)
                .padding(isPad ? 32 : 20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Radius.panel).fill(Color.paper))
                .overlay(RoundedRectangle(cornerRadius: Radius.panel).strokeBorder(Color.line, lineWidth: Metrics.outline))
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.l)
                .padding(.bottom, Spacing.xl)
            }
        }
        .background(Color.cream.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.S-15")
    }

    @ViewBuilder
    private func blockView(_ block: DocumentBlock) -> some View {
        switch block {
        case .heading(let text):
            Text(DocumentParser.inlineText(text))
                .font(.system(.title3, design: .rounded).weight(.heavy))
                .padding(.top, 12)
                .accessibilityAddTraits(.isHeader)
        case .subheading(let text):
            Text(DocumentParser.inlineText(text))
                .font(.system(.headline, design: .rounded).weight(.semibold))
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(DocumentParser.inlineText(text))
                .font(.system(.body, design: .rounded))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        case .listItem(let text):
            HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                Circle().fill(Color.ink2).frame(width: 6, height: 6)
                    .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                    .accessibilityHidden(true)
                Text(DocumentParser.inlineText(text))
                    .font(.system(.body, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, Spacing.s)
        }
    }
}
