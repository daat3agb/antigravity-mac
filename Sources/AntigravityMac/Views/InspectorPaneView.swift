import SwiftUI
import AppKit

struct InspectorPaneView: View {
    @EnvironmentObject var appState: AppState
    @State private var terminalInput: String = ""
    @State private var showProtocolLogs: Bool = false
    @State private var selectedArtifact: ArtifactFileItem?
    @State private var selectedArtifactText: String = ""

    // Inline Review Comment Sheets
    @State private var commentingDiffLine: (file: String, lineNumber: Int, lineText: String)?
    @State private var commentDraft: String = ""
    @State private var showArtifactCommentSheet: Bool = false
    @State private var artifactQuoteDraft: String = ""
    @State private var artifactCommentDraft: String = ""

    private var visibleTabs: [InspectorTab] {
        if appState.preferences.layoutMode == .knowledgeWork {
            return InspectorTab.allCases.filter { !$0.isEngineeringOnly }
        }
        return InspectorTab.allCases
    }

    var body: some View {
        VStack(spacing: 0) {
            // Inspector Tab Bar (adapts dynamically to Software Engineering vs Knowledge Work)
            HStack(spacing: 3) {
                ForEach(visibleTabs) { tab in
                    Button(action: {
                        appState.selectedInspectorTab = tab
                        if tab == .reviewChanges || tab == .artifacts {
                            Task { await appState.refreshInspector() }
                        }
                    }) {
                        VStack(spacing: 3) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 11.5))
                            Text(tab.rawValue)
                                .font(.system(size: 9.5))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(appState.selectedInspectorTab == tab ? Color.accentColor.opacity(0.14) : Color.clear)
                        .foregroundColor(appState.selectedInspectorTab == tab ? .accentColor : .secondary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(7)

            Divider()

            Group {
                switch appState.selectedInspectorTab {
                case .reviewChanges:
                    reviewChangesTab
                case .liveBrowser:
                    LiveBrowserPanelView()
                case .artifacts:
                    artifactsTab
                case .activity:
                    activityTab
                case .terminal:
                    terminalTab
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor).opacity(0.45))
        .sheet(isPresented: Binding(
            get: { commentingDiffLine != nil },
            set: { if !$0 { commentingDiffLine = nil } }
        )) {
            if let target = commentingDiffLine {
                VStack(alignment: .leading, spacing: 12) {
                    Text("添加行内代码审阅批注").font(.headline)
                    Text("\(target.file) · 第 \(target.lineNumber) 行")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(.secondary)
                    Text(target.lineText)
                        .font(.system(size: 11.5, design: .monospaced))
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(6)
                    TextEditor(text: $commentDraft)
                        .font(.system(size: 13))
                        .frame(height: 85)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
                    HStack {
                        Spacer()
                        Button("取消") { commentingDiffLine = nil }
                        Button("添加批注") {
                            let c = ReviewComment(
                                targetKind: .diffLine,
                                targetPath: target.file,
                                lineNumber: target.lineNumber,
                                quotedText: target.lineText,
                                commentText: commentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                            )
                            appState.addReviewComment(c)
                            commentDraft = ""
                            commentingDiffLine = nil
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(commentDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(18)
                .frame(width: 440)
            }
        }
        .sheet(isPresented: $showArtifactCommentSheet) {
            VStack(alignment: .leading, spacing: 12) {
                Text("对产物文档添加批注（Google Docs 式反馈）").font(.headline)
                if let art = selectedArtifact {
                    Text(art.name)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                TextField("引用的段落或关键词（可选）", text: $artifactQuoteDraft)
                    .textFieldStyle(.roundedBorder)
                TextEditor(text: $artifactCommentDraft)
                    .font(.system(size: 13))
                    .frame(height: 90)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
                HStack {
                    Spacer()
                    Button("取消") { showArtifactCommentSheet = false }
                    Button("添加批注") {
                        let c = ReviewComment(
                            targetKind: .artifact,
                            targetPath: selectedArtifact?.name ?? "Artifact",
                            lineNumber: nil,
                            quotedText: artifactQuoteDraft,
                            commentText: artifactCommentDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        appState.addReviewComment(c)
                        artifactQuoteDraft = ""
                        artifactCommentDraft = ""
                        showArtifactCommentSheet = false
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(artifactCommentDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(18)
            .frame(width: 440)
        }
    }

    // MARK: - Tab 1: Review Changes (3-Way Diff + Inline Comments)

    private var reviewChangesTab: some View {
        VStack(spacing: 0) {
            // Three-Way Filter Bar (Uncommitted / Branch / Agent Edits)
            HStack(spacing: 6) {
                Picker("", selection: $appState.diffFilterMode) {
                    ForEach(DiffFilterMode.allCases) { m in
                        Text(m.displayName).tag(m)
                    }
                }
                .labelsHidden()
                .onChange(of: appState.diffFilterMode) { _ in
                    Task { await appState.refreshInspector() }
                }

                Button(action: { Task { await appState.refreshInspector() } }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
                .help("刷新变更列表")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)

            // Worktree Quick Action Strip if active conversation uses a Worktree
            if let wt = appState.activeConversation?.worktreeInfo {
                Divider()
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.branch")
                        .font(.system(size: 10.5))
                        .foregroundColor(.purple)
                    Text(wt.branchName)
                        .font(.system(size: 10.5, design: .monospaced))
                        .lineLimit(1)
                    Spacer()
                    Button("合并回主分支") { appState.mergeActiveWorktree() }
                        .controlSize(.mini)
                        .buttonStyle(.borderedProminent)
                    Button("清理") { appState.discardActiveWorktree() }
                        .controlSize(.mini)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.purple.opacity(0.08))
            }

            Divider()

            if appState.gitChanges.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 26))
                        .foregroundColor(.secondary)
                    Text(emptyDiffHint)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(16)
            } else {
                VSplitView {
                    List(appState.gitChanges) { change in
                        Button(action: {
                            Task { await appState.loadDiff(for: change.path) }
                        }) {
                            HStack(spacing: 6) {
                                Text(change.statusLabel)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(change.statusColor)
                                    .cornerRadius(4)
                                Text(change.path)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("在 Finder 中显示") {
                                let full = URL(fileURLWithPath: appState.activeWorkingDirectory).appendingPathComponent(change.path)
                                NSWorkspace.shared.activateFileViewerSelecting([full])
                            }
                        }
                    }
                    .frame(minHeight: 110)

                    // Interactive Diff Viewer (Click any line to add Google Docs-style inline comment!)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(appState.selectedDiffFile ?? "点击上方文件审查 Diff")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            Spacer()
                            if appState.selectedDiffFile != nil {
                                Text("点击行首 + 添加批注")
                                    .font(.system(size: 10))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(NSColor.controlBackgroundColor))

                        Divider()

                        ScrollView([.horizontal, .vertical]) {
                            LazyVStack(alignment: .leading, spacing: 1) {
                                let lines = appState.selectedDiffContent.components(separatedBy: "\n")
                                ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                                    HStack(alignment: .top, spacing: 4) {
                                        Button(action: {
                                            if let file = appState.selectedDiffFile {
                                                commentDraft = ""
                                                commentingDiffLine = (file: file, lineNumber: idx + 1, lineText: line)
                                            }
                                        }) {
                                            Image(systemName: "plus.bubble")
                                                .font(.system(size: 9.5))
                                                .foregroundColor(.accentColor.opacity(0.75))
                                        }
                                        .buttonStyle(.plain)
                                        .help("对此行添加审阅批注")

                                        Text("\(idx + 1)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundColor(.secondary.opacity(0.6))
                                            .frame(width: 28, alignment: .trailing)

                                        Text(line.isEmpty ? " " : line)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundColor(diffLineColor(line))
                                            .textSelection(.enabled)
                                    }
                                    .padding(.horizontal, 4)
                                    .background(diffLineBackground(line))
                                }
                            }
                            .padding(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .background(Color(NSColor.textBackgroundColor))
                    }
                    .frame(minHeight: 160)
                }
            }

            // Inline Review Comments Drawer
            if let comments = appState.activeConversation?.pendingComments, !comments.isEmpty {
                Divider()
                reviewCommentsDrawer(comments: comments)
            }
        }
    }

    private var emptyDiffHint: String {
        switch appState.diffFilterMode {
        case .uncommitted:
            return appState.isGitRepo ? "当前工作区干净，暂无未提交变更" : "当前目录非 Git 仓库"
        case .branch:
            return "当前分支相对主分支暂无提交差异"
        case .agentEdits:
            return "本线程尚未记录到 Agent 修改的文件"
        }
    }

    private func reviewCommentsDrawer(comments: [ReviewComment]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("待发审阅批注 (\(comments.count))", systemImage: "text.bubble.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.orange)
                Spacer()
                Button("全部发给 Agent") {
                    appState.submitAllReviewCommentsToAgent()
                }
                .controlSize(.mini)
                .buttonStyle(.borderedProminent)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(comments) { c in
                        HStack(alignment: .top, spacing: 6) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(c.targetPath)\(c.lineNumber != nil ? ":L\(c.lineNumber!)" : "")")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundColor(.secondary)
                                Text(c.commentText)
                                    .font(.system(size: 11))
                                    .lineLimit(2)
                            }
                            Spacer()
                            Button(action: { appState.removeReviewComment(c.id) }) {
                                Image(systemName: "xmark.circle").font(.system(size: 11)).foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(6)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(5)
                    }
                }
            }
            .frame(maxHeight: 110)
        }
        .padding(8)
        .background(Color.orange.opacity(0.06))
    }

    private func diffLineColor(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return .green }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return .red }
        if line.hasPrefix("@@") { return .blue }
        return .primary
    }

    private func diffLineBackground(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return Color.green.opacity(0.1) }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return Color.red.opacity(0.1) }
        return .clear
    }

    // MARK: - Tab 3: Artifacts & Walkthrough + Comments

    private var artifactsTab: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Walkthrough 与产物 (\(appState.artifacts.count))")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()
                if selectedArtifact != nil {
                    Button(action: { showArtifactCommentSheet = true }) {
                        Label("批注", systemImage: "text.bubble")
                            .font(.system(size: 11))
                    }
                    .controlSize(.small)
                }
                Button(action: { Task { await appState.refreshInspector() } }) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            Divider()

            if appState.artifacts.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 26))
                        .foregroundColor(.secondary)
                    Text("暂无会话产物（Walkthrough / 计划文档 / 截图）")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(16)
            } else {
                VSplitView {
                    List(appState.artifacts) { item in
                        Button(action: {
                            selectedArtifact = item
                            selectedArtifactText = (try? String(contentsOfFile: item.path, encoding: .utf8)) ?? "（无法预览此文件）"
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: item.isWalkthrough ? "checkmark.seal.fill" : (item.name.hasSuffix(".png") ? "photo" : "doc.text"))
                                    .foregroundColor(item.isWalkthrough ? .green : .accentColor)
                                Text(item.name)
                                    .font(.system(size: 11.5, weight: item.isWalkthrough ? .semibold : .regular))
                                    .lineLimit(1)
                                Spacer()
                                if item.isWalkthrough {
                                    Text("Walkthrough")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(.green)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.green.opacity(0.14))
                                        .cornerRadius(3)
                                } else if item.isPlan {
                                    Text("Plan")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(.blue)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(Color.blue.opacity(0.14))
                                        .cornerRadius(3)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("在 Finder 中显示") {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
                            }
                        }
                    }
                    .frame(minHeight: 110)

                    ScrollView {
                        if let art = selectedArtifact {
                            if art.path.lowercased().hasSuffix(".png"), let img = NSImage(contentsOfFile: art.path) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .padding(10)
                            } else {
                                MarkdownContentView(markdown: selectedArtifactText, fontSize: 12)
                                    .padding(10)
                            }
                        } else {
                            Text("点击上方 Walkthrough 或产物文件预览，可点击右上角「批注」直接向 Agent 提出修改意见。")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                                .padding(16)
                        }
                    }
                    .frame(minHeight: 160)
                }
            }

            if let comments = appState.activeConversation?.pendingComments, !comments.isEmpty {
                Divider()
                reviewCommentsDrawer(comments: comments)
            }
        }
    }

    // MARK: - Tab 4: Activity, Plan, Subagents & Telemetry

    private var activityTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let conv = appState.activeConversation {
                    // Telemetry / Context Summary Card (Sidecar-style)
                    HStack(spacing: 10) {
                        telemetryPill(title: "对话轮次", value: "\(conv.messages.filter { $0.role == .user }.count)")
                        telemetryPill(title: "已编辑文件", value: "\(conv.editedFiles.count)")
                        telemetryPill(title: "工具调用", value: "\(conv.messages.flatMap { $0.toolCalls }.count)")
                    }

                    if !conv.planEntries.isEmpty {
                        PlanChecklistCard(entries: conv.planEntries)
                    }

                    let allTools = conv.messages.flatMap { $0.toolCalls }
                    let subagents = allTools.filter { $0.isSubagentOrSwarm }
                    let regularTools = allTools.filter { !$0.isSubagentOrSwarm }

                    if !subagents.isEmpty {
                        Text("子智能体与 Swarm (\(subagents.count))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.purple)
                        ForEach(subagents) { sa in
                            ToolCallRowCard(tool: sa)
                        }
                    }

                    Text("工具调用时间线 (\(regularTools.count))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.secondary)

                    if regularTools.isEmpty && subagents.isEmpty {
                        Text("本线程暂无工具或子智能体活动。运行任务、使用 `/swarm` 或 `/browser` 时，实时进度将汇总于此。")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    } else {
                        ForEach(regularTools) { tool in
                            ToolCallRowCard(tool: tool)
                        }
                    }
                }
            }
            .padding(12)
        }
    }

    private func telemetryPill(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(.accentColor)
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(Color(NSColor.textBackgroundColor).opacity(0.8))
        .cornerRadius(7)
    }

    // MARK: - Tab 5: Terminal & Protocol Logs

    private var terminalTab: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("", selection: $showProtocolLogs) {
                    Text("工作区终端").tag(false)
                    Text("协议日志").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Button(action: {
                    if showProtocolLogs {
                        appState.protocolLogs.removeAll()
                    } else {
                        appState.terminalOutput = ""
                    }
                }) {
                    Image(systemName: "trash").font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
                .help("清空输出")
            }
            .padding(8)

            Divider()

            if showProtocolLogs {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(appState.protocolLogs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Color(NSColor.textBackgroundColor))
            } else {
                ScrollView {
                    Text(appState.terminalOutput)
                        .font(.system(size: 11.5, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .background(Color(NSColor.textBackgroundColor))

                Divider()

                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(.accentColor)
                    TextField("在当前工作区执行 Shell 命令...", text: $terminalInput, onCommit: {
                        let cmd = terminalInput
                        terminalInput = ""
                        appState.runTerminalCommand(cmd)
                    })
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    if appState.isTerminalRunning {
                        ProgressView().scaleEffect(0.55).frame(width: 14, height: 14)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
        }
    }
}
