import SwiftUI
import AppKit

/// Official Antigravity 2.0 Auxiliary Panel: Overview | Files | Review | Browser | Terminal
struct InspectorPaneView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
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
            // Minimalist Antigravity 2.0 Top Segmented Strip
            HStack(spacing: 4) {
                ForEach(visibleTabs) { tab in
                    let isSelected = appState.selectedInspectorTab == tab
                    Button(action: {
                        appState.selectedInspectorTab = tab
                        if tab == .reviewChanges || tab == .overview {
                            Task { await appState.refreshInspector() }
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 10.5, weight: .medium))
                            Text(tab.localizedTitle)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                        .background(isSelected ? palette.surfaceElevated : Color.clear)
                        .foregroundColor(isSelected ? palette.textPrimary : palette.textSecondary)
                        .cornerRadius(7)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(isSelected ? palette.hairline : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(palette.surface)
            .cornerRadius(9)
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 8)

            Rectangle().fill(palette.hairline).frame(height: 1)

            Group {
                switch appState.selectedInspectorTab {
                case .overview:
                    overviewTab
                case .files:
                    FilesExplorerView()
                case .reviewChanges:
                    reviewChangesTab
                case .liveBrowser:
                    LiveBrowserPanelView()
                case .terminal:
                    terminalTab
                }
            }
        }
        .background(palette.panelBg)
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
                Text("对产物文档添加批注").font(.headline)
                if let art = selectedArtifact {
                    Text(art.name)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(.secondary)
                }
                TextField("引用段落或关键词（可选）", text: $artifactQuoteDraft)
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

    // MARK: - Tab 1: Overview (Session Summary, Plan, Subagents, Walkthrough & Artifacts)

    private var overviewTab: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let conv = appState.activeConversation {
                        // Session Telemetry Strip
                        HStack(spacing: 8) {
                            statCard(title: "对话轮次", value: "\(conv.messages.filter { $0.role == .user }.count)")
                            statCard(title: "改动文件", value: "\(conv.editedFiles.count)")
                            statCard(title: "工具调用", value: "\(conv.messages.flatMap { $0.toolCalls }.count)")
                        }

                        // Execution Plan
                        if !conv.planEntries.isEmpty {
                            PlanChecklistCard(entries: conv.planEntries)
                        }

                        // Subagents / Swarm Section
                        let allTools = conv.messages.flatMap { $0.toolCalls }
                        let subagents = allTools.filter { $0.isSubagentOrSwarm }
                        if !subagents.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("SUBAGENTS & SWARM")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(palette.textMuted)
                                    .tracking(0.6)
                                ForEach(subagents) { sa in
                                    ToolCallRowCard(tool: sa)
                                }
                            }
                        }

                        // Walkthrough & Artifacts Section
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("WALKTHROUGH 与产物 (\(appState.artifacts.count))")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(palette.textMuted)
                                    .tracking(0.6)
                                Spacer()
                                if selectedArtifact != nil {
                                    Button(action: { showArtifactCommentSheet = true }) {
                                        AgyPillLabel(icon: "text.bubble", text: "批注", tint: palette.accent, active: true)
                                    }
                                    .buttonStyle(.plain)
                                }
                                Button(action: { Task { await appState.refreshInspector() } }) {
                                    Image(systemName: "arrow.clockwise")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(palette.textMuted)
                                }
                                .buttonStyle(.plain)
                            }

                            if appState.artifacts.isEmpty {
                                Text("本线程生成的 Walkthrough、计划文档与截图产物会汇总于此。")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(palette.textMuted)
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(palette.surface)
                                    .cornerRadius(8)
                            } else {
                                ForEach(appState.artifacts.prefix(12)) { item in
                                    Button(action: {
                                        if selectedArtifact?.id == item.id {
                                            selectedArtifact = nil
                                        } else {
                                            selectedArtifact = item
                                            selectedArtifactText = (try? String(contentsOfFile: item.path, encoding: .utf8)) ?? "（无法预览文本）"
                                        }
                                    }) {
                                        HStack(spacing: 7) {
                                            Image(systemName: item.isWalkthrough ? "checkmark.seal.fill" : (item.name.hasSuffix(".png") ? "photo" : "doc.text"))
                                                .font(.system(size: 11.5))
                                                .foregroundColor(item.isWalkthrough ? palette.green : palette.accent)
                                            Text(item.name)
                                                .font(.system(size: 12, weight: item.isWalkthrough ? .semibold : .regular))
                                                .foregroundColor(palette.textPrimary)
                                                .lineLimit(1)
                                            Spacer()
                                            if item.isWalkthrough {
                                                Text("Walkthrough")
                                                    .font(.system(size: 9.5, weight: .medium))
                                                    .foregroundColor(palette.green)
                                            }
                                            Image(systemName: selectedArtifact?.id == item.id ? "chevron.down" : "chevron.right")
                                                .font(.system(size: 9))
                                                .foregroundColor(palette.textMuted)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .agyHoverRow(isSelected: selectedArtifact?.id == item.id, cornerRadius: 7)
                                    }
                                    .buttonStyle(.plain)

                                    if selectedArtifact?.id == item.id {
                                        VStack(alignment: .leading, spacing: 6) {
                                            if item.path.lowercased().hasSuffix(".png"), let img = NSImage(contentsOfFile: item.path) {
                                                Image(nsImage: img).resizable().scaledToFit().cornerRadius(6)
                                            } else {
                                                MarkdownContentView(markdown: selectedArtifactText, fontSize: 12)
                                            }
                                        }
                                        .padding(10)
                                        .background(palette.surfaceElevated)
                                        .cornerRadius(8)
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 1))
                                    }
                                }
                            }
                        }

                        // Recent Tool Calls
                        let regularTools = allTools.filter { !$0.isSubagentOrSwarm }
                        if !regularTools.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("执行活动 (\(regularTools.count))")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(palette.textMuted)
                                    .tracking(0.6)
                                ForEach(regularTools) { tool in
                                    ToolCallRowCard(tool: tool)
                                }
                            }
                        }
                    }
                }
                .padding(12)
            }

            if let comments = appState.activeConversation?.pendingComments, !comments.isEmpty {
                Rectangle().fill(palette.hairline).frame(height: 1)
                reviewCommentsDrawer(comments: comments)
            }
        }
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(palette.textPrimary)
            Text(title)
                .font(.system(size: 10))
                .foregroundColor(palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(palette.surface)
        .cornerRadius(8)
    }

    // MARK: - Tab 3: Review Changes (3-Way Diff + Inline Comments)

    private var reviewChangesTab: some View {
        VStack(spacing: 0) {
            reviewFilterHeader
            reviewWorktreeBanner
            Rectangle().fill(palette.hairline).frame(height: 1)

            if appState.gitChanges.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 26, weight: .light))
                        .foregroundColor(palette.textMuted)
                    Text(emptyDiffHint)
                        .font(.system(size: 12))
                        .foregroundColor(palette.textMuted)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(16)
            } else {
                VSplitView {
                    reviewFileListView
                        .frame(minHeight: 110)
                    reviewDiffContentView
                        .frame(minHeight: 160)
                }
            }

            if let comments = appState.activeConversation?.pendingComments, !comments.isEmpty {
                Rectangle().fill(palette.hairline).frame(height: 1)
                reviewCommentsDrawer(comments: comments)
            }
        }
    }

    private var reviewFilterHeader: some View {
        HStack(spacing: 6) {
            Menu {
                ForEach(DiffFilterMode.allCases) { m in
                    Button(action: {
                        appState.diffFilterMode = m
                        Task { await appState.refreshInspector() }
                    }) {
                        Label(m.displayName, systemImage: appState.diffFilterMode == m ? "checkmark" : "")
                    }
                }
            } label: {
                AgyPillLabel(icon: "line.3.horizontal.decrease", text: appState.diffFilterMode.displayName, showChevron: true)
            }
            .menuStyle(.borderlessButton)

            Spacer()

            Button(action: { Task { await appState.refreshInspector() } }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11))
                    .foregroundColor(palette.textSecondary)
            }
            .buttonStyle(.plain)
            .help("刷新变更")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var reviewWorktreeBanner: some View {
        if let wt = appState.activeConversation?.worktreeInfo {
            Rectangle().fill(palette.hairline).frame(height: 1)
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.purple)
                Text(wt.branchName)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer()
                Button("合并回主分支") { appState.mergeActiveWorktree() }
                    .controlSize(.mini)
                    .buttonStyle(.borderedProminent)
                Button("清理") { appState.discardActiveWorktree() }
                    .controlSize(.mini)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(palette.purple.opacity(0.08))
        }
    }

    private var reviewFileListView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(appState.gitChanges) { change in
                    reviewFileRow(change)
                }
            }
            .padding(6)
        }
    }

    private func reviewFileRow(_ change: GitFileChange) -> some View {
        let isSelected = appState.selectedDiffFile == change.path
        return Button(action: {
            Task { await appState.loadDiff(for: change.path) }
        }) {
            HStack(spacing: 7) {
                Text(change.statusLabel)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(change.statusColor)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(change.statusColor.opacity(0.14))
                    .cornerRadius(4)
                Text(change.path)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .agyHoverRow(isSelected: isSelected, cornerRadius: 6)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("在 Finder 中显示") {
                let full = URL(fileURLWithPath: appState.activeWorkingDirectory).appendingPathComponent(change.path)
                NSWorkspace.shared.activateFileViewerSelecting([full])
            }
        }
    }

    private var reviewDiffContentView: some View {
        let diffLines = appState.selectedDiffContent.components(separatedBy: "\n")
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(appState.selectedDiffFile ?? "点击上方文件审查 Diff")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(1)
                Spacer()
                if appState.selectedDiffFile != nil {
                    Text("点击行首 + 添加批注")
                        .font(.system(size: 10))
                        .foregroundColor(palette.textMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(palette.surface)

            Rectangle().fill(palette.hairline).frame(height: 1)

            ScrollView([.horizontal, .vertical]) {
                LazyVStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(diffLines.enumerated()), id: \.offset) { idx, line in
                        diffLineRow(index: idx, line: line)
                    }
                }
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(palette.codeBg)
        }
    }

    private func diffLineRow(index: Int, line: String) -> some View {
        HStack(alignment: .top, spacing: 5) {
            Button(action: {
                if let file = appState.selectedDiffFile {
                    commentDraft = ""
                    commentingDiffLine = (file: file, lineNumber: index + 1, lineText: line)
                }
            }) {
                Image(systemName: "plus.bubble")
                    .font(.system(size: 9.5))
                    .foregroundColor(palette.accent.opacity(0.7))
            }
            .buttonStyle(.plain)
            .help("对此行添加审阅批注")

            Text("\(index + 1)")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(palette.textMuted)
                .frame(width: 28, alignment: .trailing)

            Text(line.isEmpty ? " " : line)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(diffLineColor(line))
                .textSelection(.enabled)
        }
        .padding(.horizontal, 4)
        .background(diffLineBackground(line))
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
                Label("待发批注 (\(comments.count))", systemImage: "text.bubble.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(palette.amber)
                Spacer()
                Button(action: { appState.submitAllReviewCommentsToAgent() }) {
                    Text("发送给 Agent")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(palette.ctaFg)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(palette.ctaBg)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(comments) { c in
                        HStack(alignment: .top, spacing: 6) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(c.targetPath)\(c.lineNumber != nil ? ":L\(c.lineNumber!)" : "")")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundColor(palette.textSecondary)
                                Text(c.commentText)
                                    .font(.system(size: 11))
                                    .foregroundColor(palette.textPrimary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            Button(action: { appState.removeReviewComment(c.id) }) {
                                Image(systemName: "xmark.circle").font(.system(size: 11)).foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(6)
                        .background(palette.surfaceElevated)
                        .cornerRadius(6)
                    }
                }
            }
            .frame(maxHeight: 110)
        }
        .padding(10)
        .background(palette.amber.opacity(0.07))
    }

    private func diffLineColor(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return palette.green }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return palette.red }
        if line.hasPrefix("@@") { return palette.accent }
        return palette.textPrimary
    }

    private func diffLineBackground(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return palette.green.opacity(0.11) }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return palette.red.opacity(0.11) }
        return .clear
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
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundColor(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .help("清空输出")
            }
            .padding(8)

            Rectangle().fill(palette.hairline).frame(height: 1)

            if showProtocolLogs {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(appState.protocolLogs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(palette.textSecondary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(palette.codeBg)
            } else {
                ScrollView {
                    Text(appState.terminalOutput)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .background(palette.codeBg)

                Rectangle().fill(palette.hairline).frame(height: 1)

                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.accent)
                    TextField("在当前工作区执行命令...", text: $terminalInput, onCommit: {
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
                .background(palette.surface)
            }
        }
    }
}
