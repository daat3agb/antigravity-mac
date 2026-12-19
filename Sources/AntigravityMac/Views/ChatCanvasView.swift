import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Official Antigravity 2.0 Center Workspace:
/// Minimal frameless top bar, centered document-style chronological stream,
/// and floating pill Composer with ghost menus & monochrome circular Send CTA.
struct ChatCanvasView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @StateObject private var voiceService = VoiceTranscriptionService()
    @State private var draftText: String = ""
    @State private var voiceBaseDraft: String = ""
    @State private var draftAttachments: [AttachmentItem] = []
    @State private var mentionFiles: [String] = []
    @State private var showSlashPopover: Bool = false
    @State private var showMentionPopover: Bool = false
    @State private var isDropTargeted: Bool = false

    private var isEngineeringLayout: Bool {
        appState.preferences.layoutMode == .softwareEngineering
    }

    private var streamMaxWidth: CGFloat {
        appState.preferences.conversationWidth.maxWidth
    }

    private var filteredSlashCommands: [SlashCommandInfo] {
        guard draftText.hasPrefix("/") else { return [] }
        let token = draftText.components(separatedBy: .whitespacesAndNewlines).first?.lowercased() ?? "/"
        return appState.availableSlashCommands.filter {
            token == "/" || $0.command.lowercased().hasPrefix(token)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            minimalTopBar
            Rectangle().fill(palette.hairline).frame(height: 1)

            // Pending Permission Approval Card(s)
            if !appState.pendingPermissions.isEmpty {
                VStack(spacing: 8) {
                    ForEach(appState.pendingPermissions) { req in
                        PermissionRequestCard(request: req) { optionId in
                            appState.resolvePermission(req, optionId: optionId)
                        }
                        .frame(maxWidth: streamMaxWidth)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(palette.amber.opacity(0.07))
                Rectangle().fill(palette.hairline).frame(height: 1)
            }

            // Document-Style Chronological Agent Stream
            if let conv = appState.activeConversation {
                if conv.messages.isEmpty {
                    emptyWelcomeView(for: conv)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 20) {
                                if !conv.planEntries.isEmpty {
                                    PlanChecklistCard(entries: conv.planEntries)
                                }

                                ForEach(conv.messages) { msg in
                                    DocumentStreamRow(
                                        message: msg,
                                        fontSize: appState.preferences.fontSize,
                                        showCodeReviewAnchor: isEngineeringLayout,
                                        onReviewChanges: {
                                            appState.openReviewForCurrentConversation(mode: .agentEdits)
                                        }
                                    )
                                    .id(msg.id)
                                }
                                Color.clear.frame(height: 16).id("BOTTOM_ANCHOR")
                            }
                            .frame(maxWidth: streamMaxWidth, alignment: .leading)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 22)
                            .frame(maxWidth: .infinity)
                        }
                        .onChange(of: conv.messages.count) { _ in
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo("BOTTOM_ANCHOR", anchor: .bottom)
                            }
                        }
                        .onChange(of: conv.messages.last?.text.count ?? 0) { _ in
                            proxy.scrollTo("BOTTOM_ANCHOR", anchor: .bottom)
                        }
                    }
                }
            }

            // Floating Centered Composer Container
            floatingComposerSection
        }
        .background(palette.canvasBg)
        .onChange(of: appState.composerInjectedText) { injected in
            if let text = injected, !text.isEmpty {
                draftText = draftText.isEmpty ? text : (draftText + "\n" + text)
                appState.composerInjectedText = nil
            }
        }
        .onChange(of: appState.composerInjectedAttachments) { injected in
            if !injected.isEmpty {
                draftAttachments.append(contentsOf: injected)
                appState.composerInjectedAttachments.removeAll()
            }
        }
        .onChange(of: voiceService.statusError) { err in
            if let err = err { appState.showToast(err) }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers)
        }
        .overlay(
            Group {
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [8]))
                        .background(palette.accent.opacity(0.06))
                        .overlay(
                            VStack(spacing: 8) {
                                Image(systemName: "arrow.down.doc")
                                    .font(.system(size: 28, weight: .light))
                                    .foregroundColor(palette.accent)
                                Text("松开以附加图片或文件")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(palette.textPrimary)
                            }
                        )
                        .padding(16)
                }
            }
        )
    }

    // MARK: - Minimalist Top Bar (Clean Title + Right Panel Quick Switchers)

    private var minimalTopBar: some View {
        HStack(spacing: 10) {
            if let conv = appState.activeConversation {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(conv.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                            .lineLimit(1)

                        if isEngineeringLayout, let wt = conv.worktreeInfo {
                            Menu {
                                Button("合并到主分支 (\(wt.baseBranch))") { appState.mergeActiveWorktree() }
                                Button("查看分支差异 (Branch Diff)") { appState.openReviewForCurrentConversation(mode: .branch) }
                                Divider()
                                Button("丢弃并清理 Worktree") { appState.discardActiveWorktree() }
                            } label: {
                                AgyPillLabel(icon: "arrow.triangle.branch", text: wt.branchName, showChevron: true, tint: palette.purple, active: true)
                            }
                            .menuStyle(.borderlessButton)
                        }
                    }

                    HStack(spacing: 5) {
                        Button(action: {
                            if let url = NativeFilePicker.chooseDirectory(title: "切换工作区目录") {
                                appState.updateActiveConversationSettings(workingDirectory: url.path)
                            }
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "folder").font(.system(size: 9.5))
                                Text(abbreviatedPath(conv.workingDirectory))
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                            }
                            .foregroundColor(palette.textMuted)
                        }
                        .buttonStyle(.plain)

                        if isEngineeringLayout && appState.isGitRepo && !appState.gitBranch.isEmpty && conv.worktreeInfo == nil {
                            Text("·").foregroundColor(palette.textMuted)
                            HStack(spacing: 2) {
                                Image(systemName: "arrow.triangle.branch").font(.system(size: 9))
                                Text(appState.gitBranch).font(.system(size: 10.5, design: .monospaced))
                            }
                            .foregroundColor(palette.textMuted)
                        }
                    }
                }

                Spacer()

                // Quick Auxiliary Pane Jump Buttons (Official Antigravity 2.0 right-top bar)
                HStack(spacing: 4) {
                    quickPaneButton(.overview)
                    quickPaneButton(.files)
                    if isEngineeringLayout {
                        quickPaneButton(.reviewChanges, badge: appState.gitChanges.count)
                    }
                    quickPaneButton(.liveBrowser)
                }

                Rectangle().fill(palette.hairline).frame(width: 1, height: 16).padding(.horizontal, 2)

                Button(action: { appState.showInspector.toggle() }) {
                    Image(systemName: "sidebar.right")
                        .font(.system(size: 13))
                        .foregroundColor(appState.showInspector ? palette.textPrimary : palette.textMuted)
                        .frame(width: 28, height: 28)
                        .background(appState.showInspector ? palette.surfaceHover : Color.clear)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .help("显示 / 隐藏右侧辅助面板 (⌘\\)")
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }

    private func quickPaneButton(_ tab: InspectorTab, badge: Int = 0) -> some View {
        let active = appState.showInspector && appState.selectedInspectorTab == tab
        return Button(action: {
            if active {
                appState.showInspector = false
            } else {
                appState.selectedInspectorTab = tab
                appState.showInspector = true
                if tab == .reviewChanges || tab == .overview {
                    Task { await appState.refreshInspector() }
                }
            }
        }) {
            HStack(spacing: 4) {
                Image(systemName: tab.icon)
                    .font(.system(size: 11))
                Text(tab.localizedTitle)
                    .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(palette.accent)
                        .padding(.horizontal, 4)
                        .background(palette.accent.opacity(0.14))
                        .cornerRadius(4)
                }
            }
            .foregroundColor(active ? palette.textPrimary : palette.textSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(active ? palette.surfaceSelected : Color.clear)
            .cornerRadius(7)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Clean Minimalist Antigravity 2.0 Welcome Canvas

    private func emptyWelcomeView(for conv: ConversationThread) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                Spacer(minLength: 48)
                if let appIcon = NSApp.applicationIconImage {
                    Image(nsImage: appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 56, height: 56)
                        .cornerRadius(13)
                }
                VStack(spacing: 6) {
                    Text("今天想一起构建什么？")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .tracking(-0.4)
                    Text("\(abbreviatedPath(conv.workingDirectory)) · \(appState.preferences.layoutMode.shortName)")
                        .font(.system(size: 12.5))
                        .foregroundColor(palette.textMuted)
                }

                // Minimalist Quick Action Cards
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    if isEngineeringLayout {
                        welcomeCard(icon: "person.3.sequence", title: "多智能体协同", subtitle: "/swarm 并行规划、编码与验证复杂任务") {
                            draftText = "/swarm 并行规划、实现并验证当前项目的核心目标"
                        }
                        welcomeCard(icon: "safari", title: "浏览器实时验证", subtitle: "/browser 启动预览并在右侧浏览器实时校验 UI") {
                            draftText = "/browser 启动本地服务并验证页面渲染与交互"
                        }
                        welcomeCard(icon: "map", title: "结构化架构计划", subtitle: "/plan 分析代码库并产出分步计划与 Walkthrough") {
                            draftText = "/plan 分析当前代码结构并制定优化实施方案"
                        }
                        welcomeCard(icon: "arrow.triangle.branch", title: "隔离 Worktree 线程", subtitle: "在独立分支中安全实验，完成后一键合并或清理") {
                            appState.createWorktreeConversation(title: "新功能实验")
                        }
                    } else {
                        welcomeCard(icon: "doc.text.magnifyingglass", title: "深度研究与报告", subtitle: "系统梳理主题并产出结构化 Markdown 文档") {
                            draftText = "帮我深入调研这个主题并输出清晰的结构化报告"
                        }
                        welcomeCard(icon: "safari", title: "网页核查与引用", subtitle: "/browser 浏览网页内容并整理要点") {
                            draftText = "/browser 帮我核查参考网页的核心内容并做总结"
                        }
                        welcomeCard(icon: "list.bullet.clipboard", title: "需求访谈梳理", subtitle: "/grill-me 交互式厘清目标与关键决策") {
                            draftText = "/grill-me 通过问答帮我明确这份方案的目标与细节"
                        }
                        welcomeCard(icon: "sparkles", title: "文档润色与重构", subtitle: "优化逻辑结构、精炼表达并输出可审阅产物") {
                            draftText = "帮我审阅并重构这份文档的结构与表达"
                        }
                    }
                }
                .frame(maxWidth: min(streamMaxWidth, 640))
                Spacer(minLength: 24)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 28)
        }
    }

    private func welcomeCard(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 13))
                        .foregroundColor(palette.textSecondary)
                    Text(title)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                }
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(13)
            .background(palette.surface)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Floating Centered Pill Composer (Antigravity 2.0 Signature Component)

    private var floatingComposerSection: some View {
        VStack(spacing: 8) {
            // Queued Inline Review Comments Banner
            if let conv = appState.activeConversation, !conv.pendingComments.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "text.bubble.fill").foregroundColor(palette.amber).font(.system(size: 12))
                    Text("有 \(conv.pendingComments.count) 条代码/产物审阅批注待发给 Agent")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                    Button(action: { appState.submitAllReviewCommentsToAgent() }) {
                        Text("一键发送批注")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(palette.ctaFg)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(palette.ctaBg)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.amber.opacity(0.10))
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.amber.opacity(0.28), lineWidth: 1))
                .frame(maxWidth: streamMaxWidth)
            }

            // Slash Autocomplete Popover
            if showSlashPopover && !filteredSlashCommands.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(filteredSlashCommands.prefix(10)) { cmd in
                            Button(action: {
                                draftText = cmd.command + " "
                                showSlashPopover = false
                            }) {
                                HStack {
                                    Text(cmd.command)
                                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                        .foregroundColor(palette.accent)
                                    Text(cmd.description)
                                        .font(.system(size: 12))
                                        .foregroundColor(palette.textSecondary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(cmd.category)
                                        .font(.system(size: 10))
                                        .foregroundColor(palette.textMuted)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .agyHoverRow(isSelected: false, cornerRadius: 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(5)
                }
                .frame(maxWidth: streamMaxWidth, maxHeight: 200)
                .background(palette.surfaceElevated)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderStrong, lineWidth: 1))
                .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.10), radius: 14, y: 4)
            }

            // @ Mention Popover
            if showMentionPopover && !mentionFiles.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(mentionFiles.prefix(10), id: \.self) { relPath in
                            Button(action: { insertMention(relPath) }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "doc.text").font(.system(size: 10.5)).foregroundColor(palette.accent)
                                    Text(relPath).font(.system(size: 11.5, design: .monospaced)).foregroundColor(palette.textPrimary).lineLimit(1)
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .agyHoverRow(isSelected: false, cornerRadius: 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(5)
                }
                .frame(maxWidth: streamMaxWidth, maxHeight: 180)
                .background(palette.surfaceElevated)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderStrong, lineWidth: 1))
                .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.10), radius: 14, y: 4)
            }

            // Main Elevated Composer Card
            VStack(alignment: .leading, spacing: 8) {
                // Attachment Chips
                if !draftAttachments.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(draftAttachments) { att in
                                HStack(spacing: 5) {
                                    Image(systemName: att.isImage ? "photo" : "doc")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(palette.accent)
                                    Text(att.name)
                                        .font(.system(size: 11))
                                        .foregroundColor(palette.textPrimary)
                                        .lineLimit(1)
                                    Button(action: { draftAttachments.removeAll { $0.id == att.id } }) {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(palette.textMuted)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(palette.surface)
                                .cornerRadius(7)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(palette.hairline, lineWidth: 1))
                            }
                        }
                    }
                }

                // Multi-line Input Area
                ZStack(alignment: .topLeading) {
                    if draftText.isEmpty {
                        Text(voiceService.isRecording ? "正在实时聆听并转写..." : "给 Antigravity 下达指令，输入 / 调用命令或 @ 引用文件...")
                            .font(.system(size: 13.5))
                            .foregroundColor(voiceService.isRecording ? palette.red : palette.textMuted)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 6)
                            .allowsHitTesting(false)
                    }
                    ComposerTextView(
                        text: $draftText,
                        sendWithReturn: appState.preferences.sendWithReturn,
                        onSubmit: { submitDraft() },
                        onPasteImage: { url in
                            draftAttachments.append(NativeFilePicker.makeAttachment(from: url))
                            appState.showToast("已粘贴剪贴板图片")
                        }
                    )
                    .frame(minHeight: 42, maxHeight: 140)
                }
                .onChange(of: draftText) { newVal in
                    updateAutocompletePopovers(for: newVal)
                }

                // Composer Bottom Control Bar (All Model / Effort / Mode / Voice / Send pills cleanly integrated!)
                if let conv = appState.activeConversation {
                    HStack(spacing: 6) {
                        // "+" Context Menu (Attach file / @ mention / / slash)
                        Menu {
                            Button(action: {
                                for u in NativeFilePicker.chooseFiles() {
                                    draftAttachments.append(NativeFilePicker.makeAttachment(from: u))
                                }
                            }) { Label("上传图片或文件...", systemImage: "paperclip") }
                            Button(action: {
                                draftText += "@"
                                updateAutocompletePopovers(for: draftText)
                            }) { Label("引用工作区文件 (@)", systemImage: "at") }
                            Button(action: {
                                if !draftText.hasPrefix("/") { draftText = "/" + draftText }
                                showSlashPopover = true
                            }) { Label("插入斜杠命令 (/)", systemImage: "command") }
                            if isEngineeringLayout {
                                Divider()
                                Button(action: { draftText = "/swarm " + draftText }) {
                                    Label("启动多智能体 /swarm", systemImage: "person.3.sequence")
                                }
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(palette.textSecondary)
                                .frame(width: 26, height: 26)
                                .background(palette.surfaceHover)
                                .cornerRadius(7)
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 26)
                        .help("添加附件、引用文件或命令")

                        // Model Ghost Pill Menu
                        Menu {
                            Button("跟随默认设置") { appState.updateActiveConversationSettings(model: "") }
                            Divider()
                            ForEach(appState.availableModels.filter { !$0.id.isEmpty }) { m in
                                Button(m.displayName) { appState.updateActiveConversationSettings(model: m.id) }
                            }
                        } label: {
                            AgyPillLabel(
                                icon: "sparkles",
                                text: currentModelShortName(conv.model),
                                showChevron: true
                            )
                        }
                        .menuStyle(.borderlessButton)

                        // Effort Ghost Pill Menu
                        Menu {
                            ForEach(ReasoningEffort.allCases) { eff in
                                Button(eff.displayName) { appState.updateActiveConversationSettings(effort: eff) }
                            }
                        } label: {
                            AgyPillLabel(text: conv.effort.displayName, showChevron: true)
                        }
                        .menuStyle(.borderlessButton)

                        // Execution Mode Ghost Pill Menu
                        Menu {
                            ForEach(AgentExecutionMode.allCases) { md in
                                Button(md.displayName) { appState.updateActiveConversationSettings(mode: md) }
                            }
                        } label: {
                            AgyPillLabel(icon: conv.mode.icon, text: conv.mode.displayName, showChevron: true)
                        }
                        .menuStyle(.borderlessButton)

                        if isEngineeringLayout {
                            Button(action: {
                                appState.updateActiveConversationSettings(sandbox: !conv.sandboxEnabled)
                            }) {
                                Image(systemName: conv.sandboxEnabled ? "lock.shield.fill" : "lock.open")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(conv.sandboxEnabled ? palette.green : palette.amber)
                                    .frame(width: 26, height: 26)
                                    .background(palette.surfaceHover)
                                    .cornerRadius(7)
                            }
                            .buttonStyle(.plain)
                            .help(conv.sandboxEnabled ? "沙箱保护已开启（点击关闭）" : "沙箱已关闭（点击开启）")
                        }

                        Spacer()

                        // Live Voice Mic Button
                        Button(action: {
                            if !voiceService.isRecording { voiceBaseDraft = draftText }
                            voiceService.toggleRecording { transcript in
                                draftText = voiceBaseDraft.isEmpty ? transcript : (voiceBaseDraft + " " + transcript)
                            }
                        }) {
                            Image(systemName: voiceService.isRecording ? "waveform" : "mic")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(voiceService.isRecording ? .white : palette.textSecondary)
                                .frame(width: 28, height: 28)
                                .background(voiceService.isRecording ? palette.red : palette.surfaceHover)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(voiceService.isRecording ? "停止实时语音听写" : "实时语音听写")

                        // High-Contrast Circular Send / Stop CTA (Antigravity 2.0 signature button)
                        if appState.isCurrentConversationRunning {
                            Button(action: { appState.stopCurrentGeneration() }) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 28, height: 28)
                                    .background(palette.red)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .help("停止生成")
                        } else {
                            let canSend = !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !draftAttachments.isEmpty
                            Button(action: { submitDraft() }) {
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(canSend ? palette.ctaFg : palette.textMuted)
                                    .frame(width: 28, height: 28)
                                    .background(canSend ? palette.ctaBg : palette.surfaceHover)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(!canSend)
                            .help(appState.preferences.sendWithReturn ? "发送 (Enter)" : "发送 (⌘Enter)")
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(palette.surfaceElevated)
            .cornerRadius(16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(voiceService.isRecording ? palette.red.opacity(0.6) : palette.borderStrong, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(palette.isDark ? 0.35 : 0.06), radius: 14, y: 3)
            .frame(maxWidth: streamMaxWidth)
        }
        .padding(.horizontal, 24)
        .padding(.top, 6)
        .padding(.bottom, 16)
    }

    private func currentModelShortName(_ modelId: String) -> String {
        if modelId.isEmpty { return "默认模型" }
        if let found = appState.availableModels.first(where: { $0.id == modelId }) {
            return found.displayName
        }
        return modelId
    }

    // MARK: - Helpers

    private func submitDraft() {
        if voiceService.isRecording { voiceService.stopRecording() }
        let text = draftText
        let atts = draftAttachments
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !atts.isEmpty else { return }
        draftText = ""
        draftAttachments = []
        showSlashPopover = false
        showMentionPopover = false
        appState.sendMessage(text: text, attachments: atts)
    }

    private func updateAutocompletePopovers(for text: String) {
        showSlashPopover = text.hasPrefix("/") && !text.contains(" ") && !text.contains("\n")
        if let atRange = text.range(of: "@", options: .backwards) {
            let afterAt = String(text[atRange.upperBound...])
            if !afterAt.contains(" ") && !afterAt.contains("\n") && afterAt.count <= 40 {
                mentionFiles = appState.cliService.listWorkspaceFiles(in: appState.activeWorkingDirectory, query: afterAt, limit: 15)
                showMentionPopover = !mentionFiles.isEmpty
                return
            }
        }
        showMentionPopover = false
    }

    private func insertMention(_ relPath: String) {
        if let atRange = draftText.range(of: "@", options: .backwards) {
            draftText = String(draftText[..<atRange.lowerBound]) + "@\(relPath) "
        } else {
            draftText += "@\(relPath) "
        }
        showMentionPopover = false
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        DispatchQueue.main.async { draftAttachments.append(NativeFilePicker.makeAttachment(from: url)) }
                    } else if let url = item as? URL {
                        DispatchQueue.main.async { draftAttachments.append(NativeFilePicker.makeAttachment(from: url)) }
                    }
                }
            }
        }
        return handled
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home) ? ("~" + path.dropFirst(home.count)) : path
    }
}

// MARK: - Document-Style Stream Row (User Pill + Borderless Assistant Flow)

struct DocumentStreamRow: View {
    @Environment(\.agyPalette) var palette
    let message: ChatMessage
    let fontSize: Double
    var showCodeReviewAnchor: Bool = true
    var onReviewChanges: (() -> Void)? = nil
    @State private var expandThinking = false
    @State private var isHovering = false

    var body: some View {
        Group {
            switch message.role {
            case .user:
                HStack {
                    Spacer(minLength: 60)
                    VStack(alignment: .trailing, spacing: 6) {
                        if !message.attachments.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(message.attachments) { att in
                                    HStack(spacing: 4) {
                                        Image(systemName: att.isImage ? "photo" : "doc.fill").font(.system(size: 10))
                                        Text(att.name).font(.system(size: 11))
                                    }
                                    .foregroundColor(palette.textSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(palette.surface)
                                    .cornerRadius(6)
                                }
                            }
                        }
                        if !message.text.isEmpty {
                            Text(message.text)
                                .font(.system(size: fontSize))
                                .foregroundColor(palette.textPrimary)
                                .lineSpacing(4)
                                .textSelection(.enabled)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(palette.userBubbleBg)
                                .cornerRadius(14)
                        }
                    }
                }

            case .system:
                HStack(spacing: 8) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textMuted)
                    MarkdownContentView(markdown: message.text, fontSize: max(12, fontSize - 1.5))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.surface)
                .cornerRadius(9)

            case .assistant:
                VStack(alignment: .leading, spacing: 10) {
                    // Minimalist Thought Accordion (borderless subtle Google style)
                    if !message.thinking.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Button(action: { expandThinking.toggle() }) {
                                HStack(spacing: 5) {
                                    Image(systemName: expandThinking ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 9.5, weight: .semibold))
                                    Text("思考过程 · \(message.thinking.count) 字符")
                                        .font(.system(size: 12, weight: .medium))
                                }
                                .foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)

                            if expandThinking {
                                Text(message.thinking)
                                    .font(.system(size: max(12, fontSize - 1.5)))
                                    .foregroundColor(palette.textSecondary)
                                    .lineSpacing(3.5)
                                    .textSelection(.enabled)
                                    .padding(.leading, 12)
                                    .overlay(
                                        Rectangle()
                                            .fill(palette.hairline)
                                            .frame(width: 2),
                                        alignment: .leading
                                    )
                            }
                        }
                    }

                    // Minimal Execution Timeline Rows (Tool Calls & Subagents)
                    if !message.toolCalls.isEmpty {
                        VStack(spacing: 5) {
                            ForEach(message.toolCalls) { tool in
                                ToolCallRowCard(tool: tool)
                            }
                        }
                    }

                    // Borderless Document-Quality Markdown Response
                    if !message.text.isEmpty {
                        MarkdownContentView(markdown: message.text, fontSize: fontSize)
                    } else if message.isStreaming && message.toolCalls.isEmpty && message.thinking.isEmpty {
                        HStack(spacing: 7) {
                            ProgressView().scaleEffect(0.55).frame(width: 14, height: 14)
                            Text("Antigravity 正在思考...")
                                .font(.system(size: 12.5))
                                .foregroundColor(palette.textMuted)
                        }
                    }

                    // Antigravity 2.0 "X files changed · Review" Bar
                    if showCodeReviewAnchor && !message.editedFiles.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "doc.badge.gearshape")
                                .foregroundColor(palette.textSecondary)
                                .font(.system(size: 12))
                            Text("\(message.editedFiles.count) 个文件已变更")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(palette.textPrimary)
                            Text(message.editedFiles.prefix(2).map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ", "))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.textMuted)
                                .lineLimit(1)
                            Spacer()
                            Button(action: { onReviewChanges?() }) {
                                HStack(spacing: 4) {
                                    Text("Review")
                                    Image(systemName: "arrow.right").font(.system(size: 9.5))
                                }
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(palette.ctaFg)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .background(palette.ctaBg)
                                .cornerRadius(7)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(palette.surface)
                        .cornerRadius(10)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
                    }

                    // Error Callout
                    if let err = message.errorMessage, !err.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(palette.red)
                            MarkdownContentView(markdown: err, fontSize: 12.5)
                        }
                        .padding(11)
                        .background(palette.red.opacity(0.08))
                        .cornerRadius(9)
                    }

                    // Subtle Action / Metadata Footer (hover copy + token info)
                    HStack(spacing: 10) {
                        if message.isStreaming {
                            ProgressView().scaleEffect(0.5).frame(width: 12, height: 12)
                        }
                        if let tokenInfo = message.tokenInfo, !tokenInfo.isEmpty {
                            Text(tokenInfo)
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.textMuted)
                        }
                        Spacer()
                        if !message.text.isEmpty && isHovering {
                            Button(action: {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(message.text, forType: .string)
                            }) {
                                HStack(spacing: 3) {
                                    Image(systemName: "doc.on.doc").font(.system(size: 10.5))
                                    Text("复制").font(.system(size: 10.5))
                                }
                                .foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(minHeight: 16)
                }
                .onHover { hovering in isHovering = hovering }
            }
        }
    }
}

struct ToolCallRowCard: View {
    @Environment(\.agyPalette) var palette
    let tool: ToolCallItem
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { expanded.toggle() }) {
                HStack(spacing: 7) {
                    Image(systemName: tool.kindIcon)
                        .font(.system(size: 11))
                        .foregroundColor(tool.isSubagentOrSwarm ? palette.purple : palette.textSecondary)
                        .frame(width: 15)
                    if tool.isSubagentOrSwarm {
                        Text("Subagent")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(palette.purple)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(palette.purple.opacity(0.14))
                            .cornerRadius(4)
                    }
                    Text(tool.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    if !tool.locations.isEmpty {
                        Text(tool.locations.first ?? "")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(palette.textMuted)
                            .lineLimit(1)
                    }
                    Circle()
                        .fill(tool.status.color)
                        .frame(width: 6.5, height: 6.5)
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9))
                        .foregroundColor(palette.textMuted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Rectangle().fill(palette.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    if !tool.inputSummary.isEmpty {
                        Text("参数").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                        Text(tool.inputSummary)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.textSecondary)
                            .textSelection(.enabled)
                    }
                    if !tool.output.isEmpty {
                        Text("输出").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                        ScrollView {
                            Text(tool.output)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.textPrimary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 160)
                    }
                }
                .padding(10)
                .background(palette.codeBg)
            }
        }
        .background(palette.surface)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(tool.isSubagentOrSwarm ? palette.purple.opacity(0.28) : palette.hairline, lineWidth: 1)
        )
    }
}

struct PlanChecklistCard: View {
    @Environment(\.agyPalette) var palette
    let entries: [PlanEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "checklist").foregroundColor(palette.accent).font(.system(size: 12))
                Text("执行计划").font(.system(size: 12, weight: .semibold)).foregroundColor(palette.textPrimary)
                Spacer()
                let done = entries.filter { $0.status == "completed" }.count
                Text("\(done)/\(entries.count)")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(palette.textMuted)
            }
            ForEach(entries) { entry in
                HStack(spacing: 7) {
                    Image(systemName: iconFor(entry.status))
                        .font(.system(size: 11))
                        .foregroundColor(colorFor(entry.status))
                    Text(entry.content)
                        .font(.system(size: 12))
                        .strikethrough(entry.status == "completed")
                        .foregroundColor(entry.status == "completed" ? palette.textMuted : palette.textPrimary)
                }
            }
        }
        .padding(12)
        .background(palette.surface)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
    }

    private func iconFor(_ status: String) -> String {
        switch status {
        case "completed": return "checkmark.circle.fill"
        case "in_progress": return "arrow.right.circle.fill"
        default: return "circle"
        }
    }

    private func colorFor(_ status: String) -> Color {
        switch status {
        case "completed": return palette.green
        case "in_progress": return palette.accent
        default: return palette.textMuted
        }
    }
}

struct PermissionRequestCard: View {
    @Environment(\.agyPalette) var palette
    let request: PermissionRequest
    let onRespond: (String?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "hand.raised.fill").foregroundColor(palette.amber)
                Text("需要权限审批").font(.system(size: 12.5, weight: .semibold)).foregroundColor(palette.textPrimary)
                Text(request.title).font(.system(size: 12)).foregroundColor(palette.textSecondary).lineLimit(1)
                Spacer()
            }
            if !request.details.isEmpty {
                Text(request.details)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
            HStack(spacing: 8) {
                ForEach(request.options) { opt in
                    let isReject = opt.kind.contains("reject")
                    Button(opt.name) { onRespond(opt.id) }
                        .buttonStyle(.borderedProminent)
                        .tint(isReject ? .red : .accentColor)
                        .controlSize(.small)
                }
                Spacer()
                Button("取消") { onRespond(nil) }.controlSize(.small)
            }
        }
        .padding(12)
        .background(palette.surfaceElevated)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.amber.opacity(0.5), lineWidth: 1))
    }
}
