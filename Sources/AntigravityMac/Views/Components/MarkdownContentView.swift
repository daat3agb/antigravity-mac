import SwiftUI
import AppKit

/// Clean, document-grade Markdown renderer with real syntax-highlighted fenced code blocks.
struct MarkdownContentView: View {
    @Environment(\.agyPalette) var palette
    let markdown: String
    var fontSize: Double = 14.0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(parseBlocks(markdown).enumerated()), id: \.offset) { _, block in
                switch block {
                case .code(let language, let code):
                    CodeBlockCard(language: language, code: code, fontSize: max(12.0, fontSize - 1.5))
                case .heading(let level, let text):
                    inlineMarkdownText(text)
                        .font(.system(size: headingSize(level), weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .padding(.top, level == 1 ? 8 : 4)
                        .textSelection(.enabled)
                case .quote(let text):
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(palette.accent.opacity(0.55))
                            .frame(width: 2.5)
                        inlineMarkdownText(text)
                            .font(.system(size: fontSize))
                            .foregroundColor(palette.textSecondary)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 3)
                case .listItem(let bullet, let text):
                    HStack(alignment: .top, spacing: 8) {
                        Text(bullet)
                            .font(.system(size: fontSize, weight: .semibold))
                            .foregroundColor(palette.textMuted)
                            .frame(minWidth: 16, alignment: .trailing)
                        inlineMarkdownText(text)
                            .font(.system(size: fontSize))
                            .foregroundColor(palette.textPrimary)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                    }
                case .divider:
                    Rectangle()
                        .fill(palette.hairline)
                        .frame(height: 1)
                        .padding(.vertical, 6)
                case .paragraph(let text):
                    inlineMarkdownText(text)
                        .font(.system(size: fontSize))
                        .foregroundColor(palette.textPrimary)
                        .lineSpacing(4.5)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: return CGFloat(fontSize + 7)
        case 2: return CGFloat(fontSize + 4.5)
        case 3: return CGFloat(fontSize + 2)
        default: return CGFloat(fontSize + 1)
        }
    }

    private func inlineMarkdownText(_ raw: String) -> Text {
        if let attr = try? AttributedString(
            markdown: raw,
            options: AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attr)
        }
        return Text(raw)
    }

    private enum MarkdownBlock {
        case paragraph(String)
        case heading(Int, String)
        case code(String, String)
        case quote(String)
        case listItem(String, String)
        case divider
    }

    private func parseBlocks(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        let lines = text.components(separatedBy: "\n")
        var i = 0
        var paragraphBuffer: [String] = []

        func flushParagraph() {
            let joined = paragraphBuffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                blocks.append(.paragraph(joined))
            }
            paragraphBuffer.removeAll()
        }

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                flushParagraph()
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        i += 1
                        break
                    }
                    codeLines.append(lines[i])
                    i += 1
                }
                blocks.append(.code(lang, codeLines.joined(separator: "\n")))
                continue
            }

            if trimmed.isEmpty {
                flushParagraph()
                i += 1
                continue
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                flushParagraph()
                blocks.append(.divider)
                i += 1
                continue
            }

            if trimmed.hasPrefix("#") {
                let hashes = trimmed.prefix { $0 == "#" }
                let level = hashes.count
                if level >= 1 && level <= 6 {
                    let rest = trimmed.dropFirst(level)
                    if rest.hasPrefix(" ") {
                        flushParagraph()
                        blocks.append(.heading(level, String(rest.dropFirst())))
                        i += 1
                        continue
                    }
                }
            }

            if trimmed.hasPrefix("> ") || trimmed == ">" {
                flushParagraph()
                var qLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if t.hasPrefix("> ") {
                        qLines.append(String(t.dropFirst(2)))
                        i += 1
                    } else if t == ">" {
                        qLines.append("")
                        i += 1
                    } else {
                        break
                    }
                }
                blocks.append(.quote(qLines.joined(separator: "\n")))
                continue
            }

            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                flushParagraph()
                blocks.append(.listItem("•", String(trimmed.dropFirst(2))))
                i += 1
                continue
            }

            if let dotIdx = trimmed.firstIndex(of: "."),
               dotIdx != trimmed.startIndex,
               trimmed[..<dotIdx].allSatisfy({ $0.isNumber }),
               trimmed.index(after: dotIdx) < trimmed.endIndex,
               trimmed[trimmed.index(after: dotIdx)] == " " {
                flushParagraph()
                let num = String(trimmed[...dotIdx])
                let content = String(trimmed[trimmed.index(dotIdx, offsetBy: 2)...])
                blocks.append(.listItem(num, content))
                i += 1
                continue
            }

            paragraphBuffer.append(line)
            i += 1
        }
        flushParagraph()
        return blocks
    }
}

struct CodeBlockCard: View {
    @Environment(\.agyPalette) var palette
    let language: String
    let code: String
    var fontSize: Double = 12.5
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language.lowercased())
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(palette.textSecondary)
                Spacer()
                Button(action: {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(copied ? "已复制" : "复制")
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(copied ? palette.green : palette.textSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(palette.codeHeaderBg)

            Rectangle().fill(palette.hairline).frame(height: 1)

            ScrollView(.horizontal, showsIndicators: true) {
                Text(SyntaxHighlighter.highlight(code: code, isDark: palette.isDark))
                    .font(.system(size: fontSize, design: .monospaced))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(palette.codeBg)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(palette.hairline, lineWidth: 1)
        )
    }
}

/// Fast regex-based syntax highlighter producing AttributedString for SwiftUI on macOS 12+.
enum SyntaxHighlighter {
    private static let keywordsPattern = "\\b(func|var|let|struct|class|enum|protocol|extension|import|return|if|else|guard|switch|case|default|for|while|in|async|await|try|catch|throw|throws|private|public|internal|static|final|def|from|as|with|yield|lambda|None|True|False|const|function|export|interface|type|package|go|defer|select|chan|fn|pub|mut|impl|match|use|mod|true|false|null|nil|self|this|super|new)\\b"
    private static let stringPattern = "\"([^\"\\\\]|\\\\.)*\"|'([^'\\\\]|\\\\.)*'"
    private static let commentPattern = "(//.*$|#.*$|/\\*[\\s\\S]*?\\*/)"
    private static let numberPattern = "\\b\\d+(\\.\\d+)?\\b"
    private static let typePattern = "\\b[A-Z][A-Za-z0-9_]*\\b"

    static func highlight(code: String, isDark: Bool) -> AttributedString {
        // Keep highlighting fast on very large outputs
        if code.count > 12000 {
            return AttributedString(code)
        }

        let ns = NSMutableAttributedString(string: code)
        let fullRange = NSRange(location: 0, length: ns.length)

        let baseColor = isDark ? NSColor(calibratedRed: 0.90, green: 0.92, blue: 0.96, alpha: 1) : NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.20, alpha: 1)
        let kwColor = isDark ? NSColor(calibratedRed: 0.77, green: 0.52, blue: 0.98, alpha: 1) : NSColor(calibratedRed: 0.62, green: 0.14, blue: 0.68, alpha: 1)
        let typeColor = isDark ? NSColor(calibratedRed: 0.42, green: 0.76, blue: 0.99, alpha: 1) : NSColor(calibratedRed: 0.05, green: 0.42, blue: 0.74, alpha: 1)
        let numColor = isDark ? NSColor(calibratedRed: 0.98, green: 0.72, blue: 0.42, alpha: 1) : NSColor(calibratedRed: 0.75, green: 0.36, blue: 0.04, alpha: 1)
        let strColor = isDark ? NSColor(calibratedRed: 0.56, green: 0.87, blue: 0.56, alpha: 1) : NSColor(calibratedRed: 0.12, green: 0.52, blue: 0.24, alpha: 1)
        let cmtColor = isDark ? NSColor(calibratedRed: 0.48, green: 0.52, blue: 0.60, alpha: 1) : NSColor(calibratedRed: 0.45, green: 0.49, blue: 0.55, alpha: 1)

        ns.addAttribute(.foregroundColor, value: baseColor, range: fullRange)

        apply(pattern: typePattern, color: typeColor, to: ns, range: fullRange)
        apply(pattern: numberPattern, color: numColor, to: ns, range: fullRange)
        apply(pattern: keywordsPattern, color: kwColor, to: ns, range: fullRange)
        apply(pattern: stringPattern, color: strColor, to: ns, range: fullRange)
        apply(pattern: commentPattern, color: cmtColor, to: ns, range: fullRange, options: [.anchorsMatchLines])

        return AttributedString(ns)
    }

    private static func apply(
        pattern: String,
        color: NSColor,
        to target: NSMutableAttributedString,
        range: NSRange,
        options: NSRegularExpression.Options = []
    ) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return }
        for match in regex.matches(in: target.string, options: [], range: range) {
            target.addAttribute(.foregroundColor, value: color, range: match.range)
        }
    }
}
