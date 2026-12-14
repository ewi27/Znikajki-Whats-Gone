import Foundation

/// Local legal documents (SPEC F-10a). The text ships in the app as Markdown in
/// `Resources/Legal/<lang>.lproj/`; the bundle picks the app's current language (Polish or English,
/// English as the fallback). The app never loads them from the network.
nonisolated enum LegalDocument: String, CaseIterable, Hashable, Sendable {
    case privacyPolicy = "privacy-policy"
    case termsOfUse = "terms-of-use"

    var title: LocalizedStringResource {
        switch self {
        case .privacyPolicy: "Privacy Policy"
        case .termsOfUse: "Terms of Use"
        }
    }

    /// Text of the document in the given bundle's current localization, or nil if the file is missing.
    func markdown(in bundle: Bundle = .main, localization: String? = nil) -> String? {
        let url = localization.map { bundle.url(forResource: rawValue, withExtension: "md", subdirectory: nil, localization: $0) }
            ?? bundle.url(forResource: rawValue, withExtension: "md")
        guard let url else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}

/// A block of a legal document, from a small Markdown subset (DESIGN S-15).
nonisolated enum DocumentBlock: Equatable, Sendable {
    case heading(String)
    case subheading(String)
    case paragraph(String)
    case listItem(String)
}

nonisolated enum DocumentParser {
    /// Parses `##`, `###`, `-` list items and paragraphs (consecutive lines join with a space).
    /// A `#` title is skipped: the screen shows the title in its top bar. HTML comments are ignored.
    static func blocks(from markdown: String) -> [DocumentBlock] {
        var blocks: [DocumentBlock] = []
        var paragraph: [String] = []

        func flush() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(paragraph.joined(separator: " ")))
                paragraph.removeAll()
            }
        }

        for rawLine in markdown.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || (line.hasPrefix("<!--") && line.hasSuffix("-->")) {
                flush()
            } else if line.hasPrefix("### ") {
                flush(); blocks.append(.subheading(String(line.dropFirst(4))))
            } else if line.hasPrefix("## ") {
                flush(); blocks.append(.heading(String(line.dropFirst(3))))
            } else if line.hasPrefix("# ") {
                flush()
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                flush(); blocks.append(.listItem(String(line.dropFirst(2))))
            } else {
                paragraph.append(line)
            }
        }
        flush()
        return blocks
    }

    /// Inline Markdown (bold, italic) with links turned into plain text, so nothing in a document can
    /// open Safari or leave the app (SPEC F-10a, AC-10a.2).
    static func inlineText(_ text: String) -> AttributedString {
        var attributed = (try? AttributedString(
            markdown: text,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
        for run in attributed.runs where run.link != nil {
            attributed[run.range].link = nil
        }
        return attributed
    }
}
