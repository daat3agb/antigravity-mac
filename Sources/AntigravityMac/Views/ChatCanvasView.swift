import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ChatCanvasView: View {
    @EnvironmentObject var appState: AppState
    @State private var draftText: String = ""
    @State private var draftAttachments: [AttachmentItem] = []
    @State private var mentionFiles: [String] = []
    @State private var showSlashPopover: Bool = false
    @State private var showMentionPopover: Bool = false
    @State private var isDropTargeted: Bool = false

    private var filteredSlashCommands: [SlashCommandInfo] {
        guard draftText.hasPrefix("/") else { return [] }
        let token = draftText.components(separatedBy: .whitespacesAndNewlines).first?.lowercased() ?? "/"
        return appState.availableSlashCommands.filter {
            token == "/" || $0.command.lowercased().hasPrefix(token)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            Divider()

            // Pending Permission Approval Banner(s)
            if !appState.pendingPermissions.isEmpty {
                VStack(spacing: 8) {
                    ForEach(appState.pendingPermissions) { req in
                        PermissionRequestCard(request: req) { optionId in
                            appState.resolvePermission(req, optionId: optionId)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.orange.opacity(0.08))
                Divider()
            }

            // Messages Stream
            if let conv = appState.activeConversation {
                if conv.messages.isEmpty {
                    emptyWelcomeView(for: conv)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 14) {
                                // Live Plan Card if present
                                if !conv.planEntries.isEmpty {
                                    PlanChecklistCard(entries: conv.planEntries)
                                }

                                ForEach(conv.messages) { msg in
                                    MessageBubbleView(
                                        message: msg,
                                        fontSize: appState.preferences.fontSize
                                    )
                                    .id(msg.id)
                                }
                                Color.clear.frame(height: 8).id("BOTTOM_ANCHOR")
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 16)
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

            Divider()
            composerArea
        }
        .background(Color(NSColor.windowBackgroundColor))
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers)
        }
        .overlay(
            Group {
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2.5, dash: [8]))
                        .background(Color.accentColor.opacity(0.08))
                        .overlay(
                            VStack(spacing: 6) {
                                Image(systemName: "arrow.down.doc.fill")
                                    .font(.system(size: 30))
                                    .foregroundColor(.accentColor)
                                Text("松开以添加图片或文件附件")
                                    .font(.headline)
                            }
                        )
                        .padding(12)
                }
            }
        )
    }

    // MARK: - Top Toolbar

    private var topToolbar: some View {
        HStack(spacing: 10) {
            if let conv = appState.activeConversation {
                VStack(alignment: .leading, spacing: 2) {
                    Text(conv.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        Button(action: {
                            if let url = NativeFilePicker.chooseDirectory(title: "切换当前对话工作区目录") {
                                appState.updateActiveConversationSettings(workingDirectory: url.path)
                            }
                        }) {
                            HStack(spacing: 3) {
                                Image(systemName: "folder")
                                    .font(.system(size: 10))
                                Text(abbreviatedPath(conv.workingDirectory))
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                            }
                            .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("点击切换当前对话工作区目录")

                        if appState.isGitRepo && !appState.gitBranch.isEmpty {
                            Text("·")
                                .foregroundColor(.secondary)
                            HStack(spacing: 2) {
                                Image(systemName: "arrow.triangle.branch")
                                    .font(.system(size: 9.5))
                                Text(appState.gitBranch)
                                    .font(.system(size: 10.5))
                            }
                            .foregroundColor(.secondary)
                        }
                    }
                }

                Spacer()

                // Model Selector
                Picker("", selection: Binding(
                    get: { conv.model },
                    set: { appState.updateActiveConversationSettings(model: $0) }
                )) {
                    Text("默认模型").tag("")
                    ForEach(appState.availableModels.filter { !$0.id.isEmpty }) { m in
                        Text(m.displayName).tag(m.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 165)
                .help("选择推理模型")

                // Reasoning Effort Selector
                Picker("", selection: Binding(
                    get: { conv.effort },
                    set: { appState.updateActiveConversationSettings(effort: $0) }
                )) {
                    ForEach(ReasoningEffort.allCases) { eff in
                        Text("深度: \(eff.displayName)").tag(eff)
                    }
                }
                .labelsHidden()
                .frame(width: 115)
                .help("思考深度 (effort)")

                // Execution Mode Selector
                Picker("", selection: Binding(
                    get: { conv.mode },
                    set: { appState.updateActiveConversationSettings(mode: $0) }
                )) {
                    ForEach(AgentExecutionMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 112)
                .help("执行模式 (auto / accept-edits / plan)")

                // Sandbox Toggle
                Toggle(isOn: Binding(
                    get: { conv.sandboxEnabled },
                    set: { appState.updateActiveConversationSettings(sandbox: $0) }
                )) {
                    Image(systemName: conv.sandboxEnabled ? "lock.shield.fill" : "lock.open")
                        .foregroundColor(conv.sandboxEnabled ? .green : .orange)
                }
                .toggleStyle(.button)
                .help(conv.sandboxEnabled ? "终端沙箱已开启（点击关闭）" : "终端沙箱已关闭（点击开启）")

                // Inspector Toggle
                Button(action: { appState.showInspector.toggle() }) {
                    Image(systemName: "sidebar.right")
                        .foregroundColor(appState.showInspector ? .accentColor : .secondary)
                }
                .buttonStyle(.borderless)
                .help("显示/隐藏右侧辅助面板 (⌘\\)")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    // MARK: - Empty Welcome State

    private func emptyWelcomeView(for conv: ConversationThread) -> some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer(minLength: 40)
                if let appIcon = NSApp.applicationIconImage {
                    Image(nsImage: appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 64, height: 64)
                } else {
                    Image(systemName: "sparkles")
                        .font(.system(size: 42))
                        .foregroundColor(.accentColor)
                }
                VStack(spacing: 6) {
                    Text("Antigravity for macOS 12")
                        .font(.system(size: 22, weight: .bold))
                    Text("当前工作区：\(conv.workingDirectory)")
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    quickPromptCard(icon: "map", title: "制定架构计划", prompt: "/plan 分析当前项目结构并给出优化建议")
                    quickPromptCard(icon: "magnifyingglass", title: "代码审查与排错", prompt: "帮我检查当前工作区最近修改的代码是否存在潜在 Bug")
                    quickPromptCard(icon: "terminal", title: "运行测试与构建", prompt: "帮我检查项目构建配置并运行现有测试")
                    quickPromptCard(icon: "doc.text", title: "生成文档说明", prompt: "帮我梳理这个项目的核心模块并生成清晰的 README 文档")
                }
                .frame(maxWidth: 620)
                Spacer(minLength: 40)
            }
            .frame(maxWidth: .infinity)
            .padding(24)
        }
    }

    private func quickPromptCard(icon: String, title: String, prompt: String) -> some View {
        Button(action: {
            draftText = prompt
        }) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(.accentColor)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(prompt)
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(12)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Composer Area

    private var composerArea: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Slash Command Autocomplete Popup
            if showSlashPopover && !filteredSlashCommands.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(filteredSlashCommands.prefix(8)) { cmd in
                            Button(action: {
                                draftText = cmd.command + " "
                                showSlashPopover = false
                            }) {
                                HStack {
                                    Text(cmd.command)
                                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.accentColor)
                                    Text(cmd.description)
                                        .font(.system(size: 12))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(cmd.category)
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.secondary.opacity(0.12))
                                        .cornerRadius(4)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 190)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
                .padding(.horizontal, 16)
            }

            // @ Mention Workspace File Autocomplete Popup
            if showMentionPopover && !mentionFiles.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(mentionFiles.prefix(10), id: \.self) { relPath in
                            Button(action: {
                                insertMention(relPath)
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "doc.text")
                                        .font(.system(size: 11))
                                        .foregroundColor(.accentColor)
                                    Text(relPath)
                                        .font(.system(size: 12, design: .monospaced))
                                        .lineLimit(1)
                                    Spacer()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 180)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 1))
                .padding(.horizontal, 16)
            }

            // Attachment Chips
            if !draftAttachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(draftAttachments) { att in
                            HStack(spacing: 5) {
                                Image(systemName: att.isImage ? "photo" : "doc")
                                    .font(.system(size: 11))
                                    .foregroundColor(.accentColor)
                                Text(att.name)
                                    .font(.system(size: 11.5))
                                    .lineLimit(1)
                                Button(action: {
                                    draftAttachments.removeAll { $0.id == att.id }
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.12))
                            .cornerRadius(6)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }

            // Input Box Container
            VStack(spacing: 6) {
                ZStack(alignment: .topLeading) {
                    if draftText.isEmpty {
                        Text("输入消息... 支持 / 斜杠命令、@ 引用工作区文件、拖拽或粘贴截图")
                            .font(.system(size: 13.5))
                            .foregroundColor(.secondary.opacity(0.75))
                            .padding(.horizontal, 8)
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
                    .frame(minHeight: 46, maxHeight: 130)
                }
                .onChange(of: draftText) { newVal in
                    updateAutocompletePopovers(for: newVal)
                }

                HStack(spacing: 10) {
                    Button(action: {
                        let urls = NativeFilePicker.chooseFiles()
                        for u in urls {
                            draftAttachments.append(NativeFilePicker.makeAttachment(from: u))
                        }
                    }) {
                        Image(systemName: "paperclip")
                            .font(.system(size: 13.5))
                    }
                    .buttonStyle(.borderless)
                    .help("添加图片或文件附件")

                    Button(action: {
                        if !draftText.hasPrefix("/") {
                            draftText = "/" + draftText
                        }
                        showSlashPopover = true
                    }) {
                        Text("/")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .frame(width: 20, height: 20)
                            .background(Color.primary.opacity(0.07))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                    .help("插入斜杠命令")

                    Button(action: {
                        draftText += "@"
                        updateAutocompletePopovers(for: draftText)
                    }) {
                        Text("@")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .frame(width: 20, height: 20)
                            .background(Color.primary.opacity(0.07))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                    .help("提及工作区文件")

                    Spacer()

                    Text(appState.preferences.sendWithReturn ? "Enter 发送 · Shift+Enter 换行" : "⌘Enter 发送")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)

                    if appState.isCurrentConversationRunning {
                        Button(action: { appState.stopCurrentGeneration() }) {
                            HStack(spacing: 4) {
                                Image(systemName: "stop.fill")
                                Text("停止")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color.red)
                            .cornerRadius(7)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button(action: { submitDraft() }) {
                            HStack(spacing: 4) {
                                Image(systemName: "paperplane.fill")
                                Text("发送")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && draftAttachments.isEmpty ? Color.secondary.opacity(0.4) : Color.accentColor)
                            .cornerRadius(7)
                        }
                        .buttonStyle(.plain)
                        .disabled(draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && draftAttachments.isEmpty)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 4)
            }
            .padding(8)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    // MARK: - Helpers

    private func submitDraft() {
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
        // Slash command detection
        if text.hasPrefix("/") && !text.contains(" ") && !text.contains("\n") {
            showSlashPopover = true
        } else {
            showSlashPopover = false
        }

        // @ Mention detection
        if let atRange = text.range(of: "@", options: .backwards) {
            let afterAt = String(text[atRange.upperBound...])
            if !afterAt.contains(" ") && !afterAt.contains("\n") && afterAt.count <= 40 {
                let cwd = appState.activeWorkingDirectory
                mentionFiles = appState.cliService.listWorkspaceFiles(in: cwd, query: afterAt, limit: 15)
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
                        DispatchQueue.main.async {
                            draftAttachments.append(NativeFilePicker.makeAttachment(from: url))
                        }
                    } else if let url = item as? URL {
                        DispatchQueue.main.async {
                            draftAttachments.append(NativeFilePicker.makeAttachment(from: url))
                        }
                    }
                }
            }
        }
        return handled
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

// MARK: - Message Bubble, Thinking, Tool Calls, Plan, Permissions

struct MessageBubbleView: View {
    let message: ChatMessage
    let fontSize: Double
    @State private var expandThinking = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            avatarIcon
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(roleLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(message.role == .user ? .primary : .accentColor)
                    Text(timeString(message.timestamp))
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                    if message.isStreaming {
                        ProgressView()
                            .scaleEffect(0.55)
                            .frame(width: 14, height: 14)
                    }
                    Spacer()
                    if !message.text.isEmpty {
                        Button(action: {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(message.text, forType: .string)
                        }) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                        .help("复制消息全文")
                    }
                }

                // Attachments on user message
                if !message.attachments.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(message.attachments) { att in
                            HStack(spacing: 4) {
                                Image(systemName: att.isImage ? "photo" : "doc.fill")
                                    .font(.system(size: 10.5))
                                Text(att.name)
                                    .font(.system(size: 11))
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.secondary.opacity(0.14))
                            .cornerRadius(5)
                        }
                    }
                }

                // Thinking / Reasoning Accordion
                if !message.thinking.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    DisclosureGroup(isExpanded: $expandThinking) {
                        Text(message.thinking)
                            .font(.system(size: max(11.5, fontSize - 1.5)))
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(Color.primary.opacity(0.03))
                            .cornerRadius(6)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "brain")
                                .font(.system(size: 11))
                                .foregroundColor(.purple)
                            Text("思考过程 (\(message.thinking.count) 字符)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(8)
                    .background(Color.purple.opacity(0.06))
                    .cornerRadius(8)
                }

                // Tool Calls Timeline
                if !message.toolCalls.isEmpty {
                    VStack(spacing: 6) {
                        ForEach(message.toolCalls) { tool in
                            ToolCallRowCard(tool: tool)
                        }
                    }
                }

                // Markdown Main Body
                if !message.text.isEmpty {
                    MarkdownContentView(markdown: message.text, fontSize: fontSize)
                } else if message.isStreaming && message.toolCalls.isEmpty && message.thinking.isEmpty {
                    Text("正在思考与连接 agy...")
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                }

                // Error box
                if let err = message.errorMessage, !err.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.red)
                        MarkdownContentView(markdown: err, fontSize: 12.5)
                    }
                    .padding(10)
                    .background(Color.red.opacity(0.09))
                    .cornerRadius(8)
                }

                if let tokenInfo = message.tokenInfo, !tokenInfo.isEmpty {
                    Text(tokenInfo)
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }
            .padding(12)
            .background(bubbleBackground)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.secondary.opacity(message.role == .user ? 0.16 : 0.12), lineWidth: 1)
            )
        }
    }

    private var avatarIcon: some View {
        ZStack {
            Circle()
                .fill(message.role == .user ? Color.secondary.opacity(0.2) : Color.accentColor.opacity(0.18))
                .frame(width: 28, height: 28)
            Image(systemName: message.role == .user ? "person.fill" : (message.role == .system ? "info.circle.fill" : "sparkles"))
                .font(.system(size: 13))
                .foregroundColor(message.role == .user ? .primary : .accentColor)
        }
    }

    private var roleLabel: String {
        switch message.role {
        case .user: return "你"
        case .assistant: return "Antigravity"
        case .system: return "系统提示"
        }
    }

    private var bubbleBackground: Color {
        switch message.role {
        case .user: return Color.accentColor.opacity(0.07)
        case .assistant: return Color(NSColor.controlBackgroundColor).opacity(0.75)
        case .system: return Color.secondary.opacity(0.07)
        }
    }

    private func timeString(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df.string(from: date)
    }
}

struct ToolCallRowCard: View {
    let tool: ToolCallItem
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { expanded.toggle() }) {
                HStack(spacing: 7) {
                    Image(systemName: tool.kindIcon)
                        .font(.system(size: 11))
                        .foregroundColor(.accentColor)
                        .frame(width: 15)
                    Text(tool.title)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    Spacer()
                    if !tool.locations.isEmpty {
                        Text(tool.locations.first ?? "")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Image(systemName: tool.status.icon)
                        .font(.system(size: 11.5))
                        .foregroundColor(tool.status.color)
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9.5))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    if !tool.inputSummary.isEmpty {
                        Text("参数")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.secondary)
                        Text(tool.inputSummary)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    if !tool.output.isEmpty {
                        Text("输出")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.secondary)
                        ScrollView {
                            Text(tool.output)
                                .font(.system(size: 11, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 160)
                    }
                }
                .padding(10)
                .background(Color(NSColor.textBackgroundColor).opacity(0.6))
            }
        }
        .background(Color.primary.opacity(0.035))
        .cornerRadius(7)
        .overlay(
            RoundedRectangle(cornerRadius: 7)
                .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
        )
    }
}

struct PlanChecklistCard: View {
    let entries: [PlanEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "checklist")
                    .foregroundColor(.accentColor)
                Text("执行计划")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                let done = entries.filter { $0.status == "completed" }.count
                Text("\(done)/\(entries.count)")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            ForEach(entries) { entry in
                HStack(spacing: 7) {
                    Image(systemName: iconFor(entry.status))
                        .font(.system(size: 11.5))
                        .foregroundColor(colorFor(entry.status))
                    Text(entry.content)
                        .font(.system(size: 12))
                        .strikethrough(entry.status == "completed")
                        .foregroundColor(entry.status == "completed" ? .secondary : .primary)
                }
            }
        }
        .padding(12)
        .background(Color.accentColor.opacity(0.06))
        .cornerRadius(9)
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.accentColor.opacity(0.22), lineWidth: 1))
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
        case "completed": return .green
        case "in_progress": return .blue
        default: return .secondary
        }
    }
}

struct PermissionRequestCard: View {
    let request: PermissionRequest
    let onRespond: (String?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "hand.raised.fill")
                    .foregroundColor(.orange)
                Text("需要权限审批")
                    .font(.system(size: 12.5, weight: .bold))
                Text(request.title)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Spacer()
            }
            if !request.details.isEmpty {
                Text(request.details)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(.secondary)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
            HStack(spacing: 8) {
                ForEach(request.options) { opt in
                    let isReject = opt.kind.contains("reject")
                    Button(opt.name) {
                        onRespond(opt.id)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isReject ? .red : .accentColor)
                    .controlSize(.small)
                }
                Spacer()
                Button("取消") {
                    onRespond(nil)
                }
                .controlSize(.small)
            }
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(9)
        .overlay(
            RoundedRectangle(cornerRadius: 9)
                .stroke(Color.orange.opacity(0.6), lineWidth: 1.2)
        )
    }
}
