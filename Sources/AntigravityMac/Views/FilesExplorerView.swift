import SwiftUI
import AppKit

struct WorkspaceFileNode: Identifiable, Hashable {
    var id: String { path }
    let name: String
    let path: String
    let relativePath: String
    let isDirectory: Bool
    var children: [WorkspaceFileNode]?
}

/// Official Antigravity 2.0 "Files" panel: expandable project file tree + live preview + quick @mention.
struct FilesExplorerView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var searchQuery: String = ""
    @State private var rootNodes: [WorkspaceFileNode] = []
    @State private var selectedFile: WorkspaceFileNode?
    @State private var previewContent: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // Compact search & refresh header
            HStack(spacing: 6) {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 10.5))
                        .foregroundColor(palette.textMuted)
                    TextField("筛选项目文件...", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                    if !searchQuery.isEmpty {
                        Button(action: { searchQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(palette.surface)
                .cornerRadius(7)

                Button(action: { reloadTree() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .foregroundColor(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .help("刷新文件树")

                Button(action: {
                    NSWorkspace.shared.open(URL(fileURLWithPath: appState.activeWorkingDirectory))
                }) {
                    Image(systemName: "folder")
                        .font(.system(size: 11))
                        .foregroundColor(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .help("在 Finder 中打开当前目录")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            Rectangle().fill(palette.hairline).frame(height: 1)

            VSplitView {
                // File Tree
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 1) {
                        if searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                            ForEach(rootNodes) { node in
                                FileTreeRow(
                                    node: node,
                                    depth: 0,
                                    selectedPath: selectedFile?.path,
                                    onSelectFile: { selectNode($0) },
                                    onMentionFile: { mentionNode($0) }
                                )
                            }
                        } else {
                            let matches = appState.cliService.listWorkspaceFiles(
                                in: appState.activeWorkingDirectory,
                                query: searchQuery,
                                limit: 40
                            )
                            ForEach(matches, id: \.self) { rel in
                                let full = URL(fileURLWithPath: appState.activeWorkingDirectory).appendingPathComponent(rel).path
                                let node = WorkspaceFileNode(
                                    name: URL(fileURLWithPath: rel).lastPathComponent,
                                    path: full,
                                    relativePath: rel,
                                    isDirectory: false,
                                    children: nil
                                )
                                HStack(spacing: 6) {
                                    Image(systemName: iconForFile(rel))
                                        .font(.system(size: 11))
                                        .foregroundColor(palette.textSecondary)
                                    Text(rel)
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundColor(palette.textPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    Button(action: { mentionNode(node) }) {
                                        Text("@")
                                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(palette.accent)
                                    }
                                    .buttonStyle(.plain)
                                    .help("引用到对话框")
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .agyHoverRow(isSelected: selectedFile?.path == full, cornerRadius: 6)
                                .contentShape(Rectangle())
                                .onTapGesture { selectNode(node) }
                            }
                        }
                    }
                    .padding(6)
                }
                .frame(minHeight: 150)

                // File Preview Pane
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6) {
                        Text(selectedFile?.relativePath ?? "点击文件预览内容")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(palette.textSecondary)
                            .lineLimit(1)
                        Spacer()
                        if let file = selectedFile {
                            Button(action: { mentionNode(file) }) {
                                AgyPillLabel(text: "@ 引用", tint: palette.accent, active: true)
                            }
                            .buttonStyle(.plain)
                            Button(action: {
                                NSWorkspace.shared.open(URL(fileURLWithPath: file.path))
                            }) {
                                Image(systemName: "arrow.up.right.square")
                                    .font(.system(size: 11))
                                    .foregroundColor(palette.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .help("使用默认编辑器打开")
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.surface)

                    Rectangle().fill(palette.hairline).frame(height: 1)

                    ScrollView([.horizontal, .vertical]) {
                        if let file = selectedFile, file.name.lowercased().hasSuffix(".png") || file.name.lowercased().hasSuffix(".jpg") {
                            if let img = NSImage(contentsOfFile: file.path) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .padding(10)
                            }
                        } else if !previewContent.isEmpty {
                            Text(SyntaxHighlighter.highlight(code: previewContent, isDark: palette.isDark))
                                .font(.system(size: 11.5, design: .monospaced))
                                .lineSpacing(3)
                                .textSelection(.enabled)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text("选择左侧文件即可快速预览代码或插入 @ 引用")
                                .font(.system(size: 11.5))
                                .foregroundColor(palette.textMuted)
                                .padding(14)
                        }
                    }
                    .background(palette.codeBg)
                }
                .frame(minHeight: 160)
            }
        }
        .onAppear { reloadTree() }
        .onChange(of: appState.activeWorkingDirectory) { _ in reloadTree() }
    }

    private func reloadTree() {
        rootNodes = loadChildren(at: appState.activeWorkingDirectory, base: appState.activeWorkingDirectory, depth: 0)
    }

    private func loadChildren(at dirPath: String, base: String, depth: Int) -> [WorkspaceFileNode] {
        guard depth < 3 else { return [] }
        let fm = FileManager.default
        let ignored: Set<String> = [".git", "node_modules", ".build", "DerivedData", ".DS_Store", "__pycache__", ".venv", "dist"]
        guard let names = try? fm.contentsOfDirectory(atPath: dirPath) else { return [] }

        var dirs: [WorkspaceFileNode] = []
        var files: [WorkspaceFileNode] = []
        let basePrefix = base.hasSuffix("/") ? base : base + "/"

        for name in names.sorted() {
            if name.hasPrefix(".") && name != ".github" && name != ".agents" { continue }
            if ignored.contains(name) { continue }
            let full = (dirPath as NSString).appendingPathComponent(name)
            let rel = full.hasPrefix(basePrefix) ? String(full.dropFirst(basePrefix.count)) : name
            var isDir: ObjCBool = false
            fm.fileExists(atPath: full, isDirectory: &isDir)
            if isDir.boolValue {
                let kids = loadChildren(at: full, base: base, depth: depth + 1)
                dirs.append(WorkspaceFileNode(name: name, path: full, relativePath: rel, isDirectory: true, children: kids))
            } else {
                files.append(WorkspaceFileNode(name: name, path: full, relativePath: rel, isDirectory: false, children: nil))
            }
        }
        return (dirs + files).prefix(120).map { $0 }
    }

    private func selectNode(_ node: WorkspaceFileNode) {
        selectedFile = node
        if let text = try? String(contentsOfFile: node.path, encoding: .utf8) {
            previewContent = String(text.prefix(15000))
        } else {
            previewContent = "（二进制文件或无法读取文本预览）"
        }
    }

    private func mentionNode(_ node: WorkspaceFileNode) {
        appState.composerInjectedText = "@\(node.relativePath) "
        appState.showToast("已引用 @\(node.relativePath)")
    }

    private func iconForFile(_ name: String) -> String {
        let lower = name.lowercased()
        if lower.hasSuffix(".swift") { return "swift" }
        if lower.hasSuffix(".md") { return "doc.richtext" }
        if lower.hasSuffix(".json") || lower.hasSuffix(".yaml") || lower.hasSuffix(".yml") { return "curlybraces" }
        if lower.hasSuffix(".sh") || lower.hasSuffix(".zsh") { return "terminal" }
        if lower.hasSuffix(".png") || lower.hasSuffix(".jpg") || lower.hasSuffix(".svg") { return "photo" }
        return "doc.text"
    }
}

private struct FileTreeRow: View {
    @Environment(\.agyPalette) var palette
    let node: WorkspaceFileNode
    let depth: Int
    let selectedPath: String?
    let onSelectFile: (WorkspaceFileNode) -> Void
    let onMentionFile: (WorkspaceFileNode) -> Void
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 5) {
                if node.isDirectory {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(palette.textMuted)
                        .frame(width: 10)
                    Image(systemName: isExpanded ? "folder.fill" : "folder")
                        .font(.system(size: 11))
                        .foregroundColor(palette.accent)
                } else {
                    Spacer().frame(width: 10)
                    Image(systemName: "doc.text")
                        .font(.system(size: 10.5))
                        .foregroundColor(palette.textSecondary)
                }
                Text(node.name)
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer()
                if !node.isDirectory {
                    Button(action: { onMentionFile(node) }) {
                        Text("@")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(palette.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("插入 @\(node.relativePath)")
                }
            }
            .padding(.leading, CGFloat(depth * 14 + 6))
            .padding(.trailing, 8)
            .padding(.vertical, 4)
            .agyHoverRow(isSelected: selectedPath == node.path, cornerRadius: 6)
            .contentShape(Rectangle())
            .onTapGesture {
                if node.isDirectory {
                    isExpanded.toggle()
                } else {
                    onSelectFile(node)
                }
            }
            .contextMenu {
                Button("引用到对话框 (@\(node.relativePath))") { onMentionFile(node) }
                Button("在 Finder 中显示") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: node.path)])
                }
            }

            if node.isDirectory && isExpanded, let children = node.children {
                ForEach(children) { child in
                    FileTreeRow(
                        node: child,
                        depth: depth + 1,
                        selectedPath: selectedPath,
                        onSelectFile: onSelectFile,
                        onMentionFile: onMentionFile
                    )
                }
            }
        }
    }
}
