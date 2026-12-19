import SwiftUI
import AppKit

/// Lightweight, macOS 12-native Markdown renderer with fenced code blocks and copy support.
struct MarkdownContentView: View {
    let markdown: String
    var fontSize: Double = 13.5

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(parseBlocks(markdown).enumerated()), id: \.offset) { _, block in
                switch block {
                case .code(let language, let code):
                    CodeBlockCard(language: language, code: code, fontSize: max(11.5, fontSize - 1))
                case .heading(let level, let text):
                    inlineMarkdownText(text)
                        .font(.system(size: headingSize(level), weight: .semibold))
                        .padding(.top, level == 1 ? 6 : 3)
                        .textSelection(.enabled)
                case .quote(let text):
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Color.accentColor.opacity(0.65))
                            .frame(width: 3)
                        inlineMarkdownText(text)
                            .font(.system(size: fontSize))
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)
                case .listItem(let bullet, let text):
                    HStack(alignment: .top, spacing: 6) {
                        Text(bullet)
                            .font(.system(size: fontSize, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(minWidth: 14, alignment: .trailing)
                        inlineMarkdownText(text)
                            .font(.system(size: fontSize))
                            .textSelection(.enabled)
                    }
                case .divider:
                    Divider().padding(.vertical, 4)
                case .paragraph(let text):
                    inlineMarkdownText(text)
                        .font(.system(size: fontSize))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: return CGFloat(fontSize + 6)
        case 2: return CGFloat(fontSize + 4)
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

            // Fenced code block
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

            // Headings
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

            // Blockquote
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

            // Unordered list
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                flushParagraph()
                blocks.append(.listItem("•", String(trimmed.dropFirst(2))))
                i += 1
                continue
            }

            // Ordered list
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
    let language: String
    let code: String
    var fontSize: Double = 12.5
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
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
                    .font(.system(size: 11))
                    .foregroundColor(copied ? .green : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(NSColor.controlBackgroundColor).opacity(0.8))

            Divider()

            ScrollView(.horizontal, showsIndicators: true) {
                Text(code)
                    .font(.system(size: fontSize, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(NSColor.textBackgroundColor).opacity(0.85))
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.22), lineWidth: 1)
        )
    }
}
