import Foundation
import SwiftUI
import AppKit
import UserNotifications

@MainActor
final class AppState: ObservableObject {
    // Navigation
    @Published var selectedSection: SidebarSection = .conversations
    @Published var selectedInspectorTab: InspectorTab = .overview
    @Published var showSidebar: Bool = true
    @Published var showInspector: Bool = false
    @Published var showQuickSearch: Bool = false
    @Published var showSettingsModal: Bool = false
    @Published var activeSettingsTab: SettingsModalTab = .general
    @Published var searchText: String = ""
    @Published var executionTarget: ExecutionTargetKind = .localCheckout
    @Published var navHistory: [SidebarSection] = [.conversations]
    @Published var navHistoryIndex: Int = 0

    // Antigravity 2.0 Diff Review, Live Browser, Composer Bridge
    @Published var diffFilterMode: DiffFilterMode = .uncommitted
    @Published var liveBrowserURL: String = "http://localhost:3000"
    @Published var composerInjectedText: String?
    @Published var composerInjectedAttachments: [AttachmentItem] = []

    // Core data
    @Published var preferences: AppPreferences = AppPreferences()
    @Published var agySettings: AgySettingsFile = AgySettingsFile()
    @Published var projects: [WorkspaceProject] = []
    @Published var activeProjectId: UUID?
    @Published var conversations: [ConversationThread] = []
    @Published var selectedConversationId: UUID?
    @Published var cliConversations: [CLIConversationSummary] = []

    // Dynamic CLI data
    @Published var availableModels: [AgyModelInfo] = AgyCLIService.fallbackModels
    @Published var availableSlashCommands: [SlashCommandInfo] = SlashCommandInfo.builtIn
    @Published var mcpServers: [MCPServerConfig] = []
    @Published var rawMCPConfigJSON: String = "{}"
    @Published var plugins: [AgyPluginInfo] = []
    @Published var customAgentsOutput: String = ""
    @Published var localCustomizations: [LocalCustomizationFile] = []
    @Published var usageReport: UsageReport = UsageReport()
    @Published var serverStatusText: String = "点击刷新检查本地服务状态"
    @Published var remoteControlStatusText: String = "点击刷新检查远程控制状态"

    // Scheduled Tasks
    @Published var scheduledTasks: [ScheduledTaskItem] = []

    // Active runtime state
    @Published var runStates: [UUID: ConversationRunState] = [:]
    @Published var pendingPermissions: [PermissionRequest] = []
    @Published var protocolLogs: [String] = []
    @Published var toastMessage: String?

    // Hub state
    @Published var isHubRunning: Bool = false

    // Inspector state
    @Published var isGitRepo: Bool = false
    @Published var gitBranch: String = ""
    @Published var gitChanges: [GitFileChange] = []
    @Published var selectedDiffFile: String?
    @Published var selectedDiffContent: String = ""
    @Published var artifacts: [ArtifactFileItem] = []
    @Published var terminalOutput: String = "欢迎使用 AntigravityMac 工作区终端。\n输入命令并按回车执行。\n"
    @Published var isTerminalRunning: Bool = false

    // Services
    let cliService = AgyCLIService()
    private let acpClient = ACPClient()
    private let streamRunner = StreamJSONRunner()
    private var sessionToConversationMap: [String: UUID] = [:]
    private var turnStartTimes: [UUID: Date] = [:]
    private var activeACPTask: Task<Void, Never>?
    private var activeStreamTask: Task<Void, Never>?
    private var schedulerTimer: Timer?

    private let storeDir: URL = {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = appSupport.appendingPathComponent("AntigravityMac", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    init() {
        loadPersistedState()
        setupACPHandlers()
        bootstrapDefaultsIfNeeded()
        startSchedulerTimer()
        Task {
            await initialRefresh()
        }
    }

    var resolvedAgyBinary: String {
        ShellRunner.resolveAgyBinary(customPath: preferences.agyBinaryPath)
    }

    var isUsingBundledCLI: Bool {
        preferences.agyBinaryPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && ShellRunner.bundledAgyBinary != nil
    }

    func installBundledCLIToShellPath() {
        guard let bundled = ShellRunner.bundledAgyBinary else {
            showToast("当前未检测到内置 agy，请在设置中确认路径")
            return
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let localBinDir = "\(home)/.local/bin"
        let symlinkPath = "\(localBinDir)/agy"
        do {
            try FileManager.default.createDirectory(atPath: localBinDir, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: symlinkPath) {
                try FileManager.default.removeItem(atPath: symlinkPath)
            }
            try FileManager.default.createSymbolicLink(atPath: symlinkPath, withDestinationPath: bundled)

            // Ensure ~/.local/bin is exported in ~/.zshrc if missing
            let zshrcPath = "\(home)/.zshrc"
            let exportLine = "export PATH=\"$HOME/.local/bin:$PATH\""
            let current = (try? String(contentsOfFile: zshrcPath, encoding: .utf8)) ?? ""
            if !current.contains(".local/bin") {
                let updated = current + (current.hasSuffix("\n") || current.isEmpty ? "" : "\n") + "\n# Antigravity CLI\n\(exportLine)\n"
                try updated.write(toFile: zshrcPath, atomically: true, encoding: .utf8)
            }
            showToast("已将 agy 安装到 ~/.local/bin/agy（新终端窗口可直接运行 agy）")
        } catch {
            showToast("安装终端命令失败: \(error.localizedDescription)")
        }
    }

    var activeProject: WorkspaceProject? {
        if let id = activeProjectId, let p = projects.first(where: { $0.id == id }) {
            return p
        }
        return projects.first
    }

    var activeConversationIndex: Int? {
        guard let id = selectedConversationId else { return nil }
        return conversations.firstIndex(where: { $0.id == id })
    }

    var activeConversation: ConversationThread? {
        guard let idx = activeConversationIndex else { return nil }
        return conversations[idx]
    }

    var activeWorkingDirectory: String {
        activeConversation?.workingDirectory
            ?? activeProject?.path
            ?? FileManager.default.homeDirectoryForCurrentUser.path
    }

    var isCurrentConversationRunning: Bool {
        guard let id = selectedConversationId else { return false }
        let s = runStates[id] ?? .idle
        return s == .running || s == .waitingPermission
    }

    // MARK: - Initialization & Refresh

    private func bootstrapDefaultsIfNeeded() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if projects.isEmpty {
            let defaultProj = WorkspaceProject(name: "主目录", path: home)
            projects = [defaultProj]
            activeProjectId = defaultProj.id
        }
        if conversations.isEmpty {
            createNewConversation()
        } else if selectedConversationId == nil {
            selectedConversationId = conversations.first?.id
        }
    }

    func initialRefresh() async {
        agySettings = cliService.loadAgySettings()
        async let modelsTask = cliService.fetchModels(agyBinary: resolvedAgyBinary)
        async let cliConvsTask = cliService.fetchCLIConversations(agyBinary: resolvedAgyBinary)
        let (models, cliConvs) = await (modelsTask, cliConvsTask)
        self.availableModels = models
        self.cliConversations = cliConvs
        await refreshInspector()
    }

    func refreshCustomizations() async {
        async let mcpTask = cliService.fetchMCPServers(agyBinary: resolvedAgyBinary)
        async let pluginsTask = cliService.fetchPlugins(agyBinary: resolvedAgyBinary)
        async let agentsTask = cliService.fetchCustomAgents(agyBinary: resolvedAgyBinary)
        let ((servers, rawMCP), pluginList, agentsOut) = await (mcpTask, pluginsTask, agentsTask)
        self.mcpServers = servers
        self.rawMCPConfigJSON = rawMCP
        self.plugins = pluginList
        self.customAgentsOutput = agentsOut
        self.localCustomizations = cliService.scanLocalCustomizations(workspacePath: activeWorkingDirectory)
    }

    func refreshUsageAndServer() async {
        async let usageTask = cliService.fetchUsage(agyBinary: resolvedAgyBinary)
        async let srvTask = cliService.runServerCommand(agyBinary: resolvedAgyBinary, action: "status")
        async let rcTask = cliService.runRemoteControlCommand(agyBinary: resolvedAgyBinary, action: "status")
        let (u, srv, rc) = await (usageTask, srvTask, rcTask)
        self.usageReport = u
        self.serverStatusText = srv.stdout.isEmpty ? srv.stderr : srv.stdout
        self.remoteControlStatusText = rc.stdout.isEmpty ? rc.stderr : rc.stdout
    }

    func refreshInspector() async {
        let cwd = activeWorkingDirectory
        let edited = activeConversation?.editedFiles ?? []
        let baseBranch = activeConversation?.worktreeInfo?.baseBranch
        let git = await cliService.fetchGitChanges(
            in: cwd,
            mode: diffFilterMode,
            agentEditedFiles: edited,
            baseBranch: baseBranch
        )
        self.isGitRepo = git.isGitRepo
        self.gitBranch = git.branch
        self.gitChanges = git.changes
        self.artifacts = cliService.listArtifacts(conversationId: activeConversation?.cliConversationId)
    }

    func loadDiff(for file: String) async {
        selectedDiffFile = file
        selectedDiffContent = await cliService.fetchGitDiff(
            in: activeWorkingDirectory,
            filePath: file,
            mode: diffFilterMode,
            baseBranch: activeConversation?.worktreeInfo?.baseBranch
        )
    }

    // MARK: - Navigation History & Open IDE

    func openSettings(_ tab: SettingsModalTab = .general) {
        activeSettingsTab = tab
        showSettingsModal = true
        if tab == .modelsUsage || tab == .environments || tab == .account {
            Task { await refreshUsageAndServer() }
        }
    }

    func startChatWithPrompt(_ prompt: String) {
        createNewConversation()
        composerInjectedText = prompt
    }

    func setMessageFeedback(messageId: UUID, feedback: Int?) {
        guard let cIdx = activeConversationIndex,
              let mIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == messageId }) else { return }
        conversations[cIdx].messages[mIdx].feedback = feedback
        savePersistedState()
    }

    func navigateTo(_ section: SidebarSection) {
        if section == .settings {
            openSettings(.general)
            return
        }
        if selectedSection != section {
            if navHistoryIndex < navHistory.count - 1 {
                navHistory.removeSubrange((navHistoryIndex + 1)...)
            }
            navHistory.append(section)
            navHistoryIndex = navHistory.count - 1
            selectedSection = section
        }
        if section == .plugins {
            Task { await refreshCustomizations() }
        } else if section == .powertools {
            Task { await refreshUsageAndServer() }
        }
    }

    var canGoBack: Bool { navHistoryIndex > 0 }
    var canGoForward: Bool { navHistoryIndex < navHistory.count - 1 }

    func goBack() {
        guard canGoBack else { return }
        navHistoryIndex -= 1
        selectedSection = navHistory[navHistoryIndex]
    }

    func goForward() {
        guard canGoForward else { return }
        navHistoryIndex += 1
        selectedSection = navHistory[navHistoryIndex]
    }

    func openCurrentWorkspaceInIDE() {
        let cwd = activeWorkingDirectory
        let folderURL = URL(fileURLWithPath: cwd)
        let ideCandidates = [
            "/Applications/Antigravity IDE.app",
            "/Applications/Visual Studio Code.app",
            "/Applications/Cursor.app",
            "/Applications/Zed.app"
        ]
        for appPath in ideCandidates where FileManager.default.fileExists(atPath: appPath) {
            let appURL = URL(fileURLWithPath: appPath)
            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([folderURL], withApplicationAt: appURL, configuration: config) { _, _ in }
            showToast("已在 \(appURL.deletingPathExtension().lastPathComponent) 中打开工作区")
            return
        }
        NSWorkspace.shared.open(folderURL)
    }

    // MARK: - Antigravity 2.0 Layout, Worktrees, Review Comments & Browser Bridge

    func setLayoutMode(_ mode: InterfaceLayoutMode) {
        preferences.layoutMode = mode
        if mode == .knowledgeWork && selectedInspectorTab.isEngineeringOnly {
            selectedInspectorTab = .overview
        }
        savePersistedState()
    }

    func openReviewForCurrentConversation(mode: DiffFilterMode = .agentEdits) {
        if preferences.layoutMode == .knowledgeWork {
            preferences.layoutMode = .softwareEngineering
        }
        diffFilterMode = mode
        selectedInspectorTab = .reviewChanges
        showInspector = true
        Task {
            await refreshInspector()
            if let first = gitChanges.first {
                await loadDiff(for: first.path)
            }
        }
    }

    func createWorktreeConversation(in project: WorkspaceProject? = nil, title: String = "Worktree 线程") {
        let targetProject = project ?? activeProject
        let repoPath = targetProject?.path ?? activeWorkingDirectory
        showToast("正在创建隔离 Git Worktree...")
        Task {
            let result = await cliService.createGitWorktree(from: repoPath, label: title)
            switch result {
            case .success(let wt):
                let conv = ConversationThread(
                    title: title,
                    projectId: targetProject?.id,
                    workingDirectory: wt.worktreePath,
                    worktreeInfo: wt,
                    model: targetProject?.overrideModel ?? preferences.defaultModel,
                    effort: targetProject?.overrideEffort ?? preferences.defaultEffort,
                    mode: targetProject?.overrideMode ?? preferences.defaultMode,
                    sandboxEnabled: targetProject?.overrideSandbox ?? preferences.defaultSandbox,
                    messages: [
                        ChatMessage(
                            role: .system,
                            text: "已在独立 Git Worktree 分支 `\(wt.branchName)` 中启动隔离线程（基于 `\(wt.baseBranch)`），主工作区不会受到任何影响。"
                        )
                    ]
                )
                conversations.insert(conv, at: 0)
                selectedConversationId = conv.id
                selectedSection = .conversations
                savePersistedState()
                showToast("已创建隔离 Worktree 分支 \(wt.branchName)")
                await refreshInspector()
            case .failure(let err):
                showToast(err.localizedDescription)
            }
        }
    }

    func forkConversationInWorktree(_ id: UUID) {
        guard let source = conversations.first(where: { $0.id == id }) else { return }
        let baseRepo = source.worktreeInfo?.sourceRepoPath ?? source.workingDirectory
        showToast("正在为对话分叉独立 Git Worktree...")
        Task {
            let result = await cliService.createGitWorktree(from: baseRepo, label: source.title)
            switch result {
            case .success(let wt):
                var forked = source
                forked.id = UUID()
                forked.cliConversationId = nil
                forked.title = "\(source.title) (Worktree)"
                forked.workingDirectory = wt.worktreePath
                forked.worktreeInfo = wt
                forked.updatedAt = Date()
                forked.messages.append(ChatMessage(
                    role: .system,
                    text: "已分叉到隔离 Git Worktree：`\(wt.branchName)`（路径：`\(wt.worktreePath)`）。"
                ))
                conversations.insert(forked, at: 0)
                selectedConversationId = forked.id
                selectedSection = .conversations
                savePersistedState()
                showToast("已分叉到 Worktree \(wt.branchName)")
                await refreshInspector()
            case .failure(let err):
                showToast(err.localizedDescription)
            }
        }
    }

    func mergeActiveWorktree() {
        guard let conv = activeConversation, let wt = conv.worktreeInfo else { return }
        Task {
            let res = await cliService.mergeGitWorktree(wt)
            if res.exitCode == 0 {
                showToast("已合并分支 \(wt.branchName) 到主仓库")
            } else {
                showToast("合并失败：\(res.stderr.isEmpty ? res.stdout : res.stderr)")
            }
            await refreshInspector()
        }
    }

    func discardActiveWorktree() {
        guard let idx = activeConversationIndex, let wt = conversations[idx].worktreeInfo else { return }
        Task {
            let res = await cliService.removeGitWorktree(wt)
            if res.exitCode == 0 {
                conversations[idx].workingDirectory = wt.sourceRepoPath
                conversations[idx].worktreeInfo = nil
                savePersistedState()
                showToast("已移除并清理 Worktree 分支 \(wt.branchName)")
            } else {
                showToast("清理失败：\(res.stderr)")
            }
            await refreshInspector()
        }
    }

    func addReviewComment(_ comment: ReviewComment) {
        guard let idx = activeConversationIndex else { return }
        conversations[idx].pendingComments.append(comment)
        savePersistedState()
        showToast("已添加批注（共 \(conversations[idx].pendingComments.count) 条待发送）")
    }

    func removeReviewComment(_ commentId: UUID) {
        guard let idx = activeConversationIndex else { return }
        conversations[idx].pendingComments.removeAll { $0.id == commentId }
        savePersistedState()
    }

    func submitAllReviewCommentsToAgent() {
        guard let idx = activeConversationIndex else { return }
        let comments = conversations[idx].pendingComments
        guard !comments.isEmpty else { return }

        var lines: [String] = ["请根据以下审阅批注逐条修改并验证：\n"]
        for (i, c) in comments.enumerated() {
            let loc = c.lineNumber != nil ? "\(c.targetPath):L\(c.lineNumber!)" : c.targetPath
            lines.append("\(i + 1). [\(c.targetKind.rawValue)] `\(loc)`")
            if !c.quotedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                lines.append("   > \(c.quotedText.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
            lines.append("   批注意见：\(c.commentText)\n")
        }
        conversations[idx].pendingComments.removeAll()
        savePersistedState()
        sendMessage(text: lines.joined(separator: "\n"), attachments: [])
    }

    func quoteFromBrowserToComposer(url: String, selection: String) {
        let trimmed = selection.trimmingCharacters(in: .whitespacesAndNewlines)
        let block = trimmed.isEmpty
            ? "参考页面 \(url)：\n"
            : "引用自页面 \(url)：\n> \(trimmed.replacingOccurrences(of: "\n", with: "\n> "))\n\n"
        composerInjectedText = block
        showToast("已将网页内容引用至输入框")
    }

    func attachScreenshotToComposer(_ attachment: AttachmentItem) {
        composerInjectedAttachments.append(attachment)
        showToast("已截取浏览器画面并附入对话框")
    }

    // MARK: - Conversations Management

    func createNewConversation(in project: WorkspaceProject? = nil) {
        let targetProject = project ?? activeProject
        let cwd = targetProject?.path ?? FileManager.default.homeDirectoryForCurrentUser.path
        let conv = ConversationThread(
            title: "新对话",
            projectId: targetProject?.id,
            workingDirectory: cwd,
            model: targetProject?.overrideModel ?? preferences.defaultModel,
            effort: targetProject?.overrideEffort ?? preferences.defaultEffort,
            mode: targetProject?.overrideMode ?? preferences.defaultMode,
            sandboxEnabled: targetProject?.overrideSandbox ?? preferences.defaultSandbox
        )
        conversations.insert(conv, at: 0)
        selectedConversationId = conv.id
        selectedSection = .conversations
        savePersistedState()
        Task { await refreshInspector() }
    }

    func resumeCLIConversation(_ summary: CLIConversationSummary) {
        if let existing = conversations.first(where: { $0.cliConversationId == summary.id }) {
            selectedConversationId = existing.id
            selectedSection = .conversations
            return
        }
        let conv = ConversationThread(
            cliConversationId: summary.id,
            title: summary.title,
            projectId: activeProject?.id,
            workingDirectory: activeWorkingDirectory,
            model: preferences.defaultModel,
            effort: preferences.defaultEffort,
            mode: preferences.defaultMode,
            sandboxEnabled: preferences.defaultSandbox,
            messages: [
                ChatMessage(
                    role: .system,
                    text: "已关联历史 CLI 会话 `\(summary.id)`。发送消息将继续在此上下文中对话（使用 Stream-JSON 续接或新会话）。"
                )
            ]
        )
        conversations.insert(conv, at: 0)
        selectedConversationId = conv.id
        selectedSection = .conversations
        savePersistedState()
    }

    func deleteConversation(_ id: UUID) {
        conversations.removeAll { $0.id == id }
        runStates.removeValue(forKey: id)
        if selectedConversationId == id {
            selectedConversationId = conversations.first?.id
        }
        if conversations.isEmpty {
            createNewConversation()
        }
        savePersistedState()
    }

    func togglePinConversation(_ id: UUID) {
        guard let idx = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[idx].pinned.toggle()
        savePersistedState()
    }

    func renameConversation(_ id: UUID, newTitle: String) {
        guard let idx = conversations.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        conversations[idx].title = trimmed
        savePersistedState()
    }

    func updateActiveConversationSettings(
        model: String? = nil,
        effort: ReasoningEffort? = nil,
        mode: AgentExecutionMode? = nil,
        sandbox: Bool? = nil,
        workingDirectory: String? = nil
    ) {
        guard let idx = activeConversationIndex else { return }
        if let m = model {
            conversations[idx].model = m
            if let sid = conversations[idx].cliConversationId, preferences.engineMode == .acp {
                Task { await acpClient.setModel(sessionId: sid, modelId: m) }
            }
        }
        if let e = effort { conversations[idx].effort = e }
        if let md = mode {
            conversations[idx].mode = md
            if let sid = conversations[idx].cliConversationId, preferences.engineMode == .acp {
                Task { await acpClient.setMode(sessionId: sid, modeId: md.rawValue) }
            }
        }
        if let sb = sandbox { conversations[idx].sandboxEnabled = sb }
        if let cwd = workingDirectory {
            conversations[idx].workingDirectory = cwd
            Task { await refreshInspector() }
        }
        savePersistedState()
    }

    // MARK: - Sending Messages (ACP + Stream-JSON Dual Engine)

    func sendMessage(text: String, attachments: [AttachmentItem]) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !attachments.isEmpty else { return }
        guard let idx = activeConversationIndex else { return }
        let convId = conversations[idx].id

        // Local quick slash commands
        if trimmed == "/clear" || trimmed == "/new" {
            conversations[idx].messages.removeAll()
            conversations[idx].planEntries.removeAll()
            conversations[idx].cliConversationId = nil
            savePersistedState()
            return
        }
        if trimmed == "/usage" {
            navigateTo(.powertools)
            Task { await refreshUsageAndServer() }
            return
        }

        // Auto title on first user message
        if conversations[idx].messages.filter({ $0.role == .user }).isEmpty && conversations[idx].title == "新对话" {
            let shortTitle = String(trimmed.prefix(32)).replacingOccurrences(of: "\n", with: " ")
            conversations[idx].title = shortTitle.isEmpty ? "新对话" : shortTitle
        }

        let userMsg = ChatMessage(role: .user, text: trimmed, attachments: attachments)
        let assistantMsg = ChatMessage(role: .assistant, text: "", isStreaming: true)
        conversations[idx].messages.append(userMsg)
        conversations[idx].messages.append(assistantMsg)
        conversations[idx].updatedAt = Date()
        turnStartTimes[convId] = Date()
        runStates[convId] = .running
        savePersistedState()

        let convSnapshot = conversations[idx]
        let extraDirs = projects.first(where: { $0.id == convSnapshot.projectId })?.additionalDirs ?? []

        // If user explicitly resumed an older CLI conversation UUID and didn't create via ACP, stream-json handles --conversation seamlessly
        let shouldUseStreamJSON = preferences.engineMode == .streamJSON

        if shouldUseStreamJSON {
            runWithStreamJSON(
                conversationUUID: convId,
                conv: convSnapshot,
                prompt: trimmed,
                attachments: attachments,
                additionalDirs: extraDirs
            )
        } else {
            runWithACP(
                conversationUUID: convId,
                conv: convSnapshot,
                prompt: trimmed,
                attachments: attachments,
                additionalDirs: extraDirs
            )
        }
    }

    func stopCurrentGeneration() {
        guard let convId = selectedConversationId else { return }
        if let idx = conversations.firstIndex(where: { $0.id == convId }),
           let sessionId = conversations[idx].cliConversationId,
           preferences.engineMode == .acp {
            acpClient.cancelSession(sessionId: sessionId)
        }
        activeACPTask?.cancel()
        streamRunner.cancel()
        activeStreamTask?.cancel()
        finishStreaming(conversationUUID: convId, errorText: nil, tokenInfo: nil)
        showToast("已中止当前生成")
    }

    private func runWithACP(
        conversationUUID: UUID,
        conv: ConversationThread,
        prompt: String,
        attachments: [AttachmentItem],
        additionalDirs: [String]
    ) {
        activeACPTask = Task {
            do {
                try await acpClient.startIfNeeded(
                    agyBinary: resolvedAgyBinary,
                    workingDirectory: conv.workingDirectory,
                    sandbox: conv.sandboxEnabled,
                    skipPermissions: preferences.dangerouslySkipPermissions,
                    additionalDirs: additionalDirs
                )

                var sessionId = conv.cliConversationId
                if sessionId == nil || sessionToConversationMap[sessionId!] != conversationUUID {
                    let created = try await acpClient.createSession(workingDirectory: conv.workingDirectory)
                    sessionId = created.sessionId
                    sessionToConversationMap[created.sessionId] = conversationUUID
                    if let idx = conversations.firstIndex(where: { $0.id == conversationUUID }) {
                        conversations[idx].cliConversationId = created.sessionId
                    }
                    await acpClient.setMode(sessionId: created.sessionId, modeId: conv.mode.rawValue)
                    if !conv.model.isEmpty {
                        await acpClient.setModel(sessionId: created.sessionId, modelId: conv.model)
                    }
                }

                guard let sid = sessionId else { return }
                let result = try await acpClient.sendPrompt(sessionId: sid, text: prompt, attachments: attachments)
                let stopReason = result["stopReason"] as? String
                finishStreaming(conversationUUID: conversationUUID, errorText: nil, tokenInfo: stopReason.map { "完成状态: \($0)" })
            } catch {
                appendLog("[ACP 错误] \(error.localizedDescription)")
                // Graceful fallback tip
                let msg = "ACP 会话执行失败：\(error.localizedDescription)\n\n提示：你可以在「设置」中切换为 **CLI Stream-JSON** 引擎，或检查 `agy` 是否已完成登录（终端运行 `agy login`）。"
                finishStreaming(conversationUUID: conversationUUID, errorText: msg, tokenInfo: nil)
            }
            await refreshInspector()
        }
    }

    private func runWithStreamJSON(
        conversationUUID: UUID,
        conv: ConversationThread,
        prompt: String,
        attachments: [AttachmentItem],
        additionalDirs: [String]
    ) {
        activeStreamTask = Task {
            var finalError: String?
            var finalTokenInfo: String?

            await streamRunner.runPrompt(
                agyBinary: resolvedAgyBinary,
                prompt: prompt,
                attachments: attachments,
                workingDirectory: conv.workingDirectory,
                conversationId: conv.cliConversationId,
                model: conv.model,
                effort: conv.effort,
                mode: conv.mode,
                sandbox: conv.sandboxEnabled,
                skipPermissions: preferences.dangerouslySkipPermissions,
                additionalDirs: additionalDirs
            ) { [weak self] event in
                Task { @MainActor [weak self] in
                    guard let self = self else { return }
                    switch event {
                    case .log(let line):
                        self.appendLog(line)
                    case .sessionId(let sid):
                        if let idx = self.conversations.firstIndex(where: { $0.id == conversationUUID }) {
                            self.conversations[idx].cliConversationId = sid
                        }
                    case .thoughtDelta(let delta):
                        self.appendAssistantThought(conversationUUID: conversationUUID, delta: delta)
                    case .textDelta(let delta):
                        self.appendAssistantText(conversationUUID: conversationUUID, delta: delta)
                    case .toolUse(let item):
                        self.upsertToolCall(conversationUUID: conversationUUID, item: item)
                    case .toolResult(let toolId, let output, let isErr):
                        self.updateToolCall(
                            conversationUUID: conversationUUID,
                            toolId: toolId,
                            title: nil,
                            status: isErr ? .failed : .completed,
                            output: output,
                            locations: nil
                        )
                    case .result(let info):
                        finalTokenInfo = info
                    case .error(let err):
                        finalError = err
                    }
                }
            }

            finishStreaming(conversationUUID: conversationUUID, errorText: finalError, tokenInfo: finalTokenInfo)
            await refreshInspector()
        }
    }

    // MARK: - ACP Event Handling

    private func setupACPHandlers() {
        acpClient.onEvent = { [weak self] event in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                switch event {
                case .log(let msg):
                    self.appendLog(msg)
                case .thoughtChunk(let sid, let text):
                    if let cid = self.sessionToConversationMap[sid] ?? self.selectedConversationId {
                        self.appendAssistantThought(conversationUUID: cid, delta: text)
                    }
                case .messageChunk(let sid, let text):
                    if let cid = self.sessionToConversationMap[sid] ?? self.selectedConversationId {
                        self.appendAssistantText(conversationUUID: cid, delta: text)
                    }
                case .toolCallStart(let sid, let item):
                    if let cid = self.sessionToConversationMap[sid] ?? self.selectedConversationId {
                        self.upsertToolCall(conversationUUID: cid, item: item)
                    }
                case .toolCallUpdate(let sid, let toolId, let title, let status, let output, let locs):
                    if let cid = self.sessionToConversationMap[sid] ?? self.selectedConversationId {
                        self.updateToolCall(conversationUUID: cid, toolId: toolId, title: title, status: status, output: output, locations: locs)
                    }
                case .planUpdate(let sid, let entries):
                    if let cid = self.sessionToConversationMap[sid] ?? self.selectedConversationId,
                       let idx = self.conversations.firstIndex(where: { $0.id == cid }) {
                        self.conversations[idx].planEntries = entries
                    }
                case .availableCommands(_, let cmds):
                    var merged = SlashCommandInfo.builtIn
                    for c in cmds where !merged.contains(where: { $0.command == c.command }) {
                        merged.append(c)
                    }
                    self.availableSlashCommands = merged
                case .modeChanged(let sid, let modeId):
                    if let cid = self.sessionToConversationMap[sid],
                       let idx = self.conversations.firstIndex(where: { $0.id == cid }),
                       let parsed = AgentExecutionMode(rawValue: modeId) {
                        self.conversations[idx].mode = parsed
                    }
                case .permissionRequested(let req):
                    self.pendingPermissions.append(req)
                    if let cid = self.sessionToConversationMap[req.sessionId] ?? self.selectedConversationId {
                        self.runStates[cid] = .waitingPermission
                    }
                    self.sendSystemNotification(title: "Antigravity 需要权限审批", body: req.title)
                case .disconnected(let reason):
                    self.appendLog("[ACP 断开] \(reason)")
                }
            }
        }
    }

    func resolvePermission(_ request: PermissionRequest, optionId: String?) {
        acpClient.respondToPermission(requestId: request.id, optionId: optionId)
        pendingPermissions.removeAll { $0.id == request.id }
        if let cid = sessionToConversationMap[request.sessionId] ?? selectedConversationId {
            runStates[cid] = .running
        }
    }

    // MARK: - Streaming Mutation Helpers

    private func appendAssistantThought(conversationUUID: UUID, delta: String) {
        guard let idx = conversations.firstIndex(where: { $0.id == conversationUUID }),
              !conversations[idx].messages.isEmpty else { return }
        let last = conversations[idx].messages.count - 1
        conversations[idx].messages[last].thinking += delta
    }

    private func appendAssistantText(conversationUUID: UUID, delta: String) {
        guard let idx = conversations.firstIndex(where: { $0.id == conversationUUID }),
              !conversations[idx].messages.isEmpty else { return }
        let last = conversations[idx].messages.count - 1
        conversations[idx].messages[last].text += delta
    }

    private func upsertToolCall(conversationUUID: UUID, item: ToolCallItem) {
        guard let idx = conversations.firstIndex(where: { $0.id == conversationUUID }),
              !conversations[idx].messages.isEmpty else { return }
        let last = conversations[idx].messages.count - 1
        if let tIdx = conversations[idx].messages[last].toolCalls.firstIndex(where: { $0.id == item.id }) {
            conversations[idx].messages[last].toolCalls[tIdx] = item
        } else {
            conversations[idx].messages[last].toolCalls.append(item)
        }
        if item.isFileMutation {
            recordEditedFiles(conversationIdx: idx, messageIdx: last, locations: item.locations, title: item.title)
        }
    }

    private func updateToolCall(
        conversationUUID: UUID,
        toolId: String,
        title: String?,
        status: ToolCallStatus?,
        output: String?,
        locations: [String]?
    ) {
        guard let idx = conversations.firstIndex(where: { $0.id == conversationUUID }),
              !conversations[idx].messages.isEmpty else { return }
        let last = conversations[idx].messages.count - 1
        guard let tIdx = conversations[idx].messages[last].toolCalls.firstIndex(where: { $0.id == toolId }) else { return }
        if let title = title, !title.isEmpty {
            conversations[idx].messages[last].toolCalls[tIdx].title = title
        }
        if let status = status {
            conversations[idx].messages[last].toolCalls[tIdx].status = status
            if status == .completed || status == .failed || status == .cancelled {
                conversations[idx].messages[last].toolCalls[tIdx].finishedAt = Date()
            }
        }
        if let output = output, !output.isEmpty {
            let prev = conversations[idx].messages[last].toolCalls[tIdx].output
            conversations[idx].messages[last].toolCalls[tIdx].output = prev.isEmpty ? output : (prev + "\n" + output)
        }
        if let locs = locations, !locs.isEmpty {
            conversations[idx].messages[last].toolCalls[tIdx].locations = locs
            if conversations[idx].messages[last].toolCalls[tIdx].isFileMutation {
                recordEditedFiles(conversationIdx: idx, messageIdx: last, locations: locs, title: conversations[idx].messages[last].toolCalls[tIdx].title)
            }
        }
    }

    private func recordEditedFiles(conversationIdx: Int, messageIdx: Int, locations: [String], title: String) {
        for loc in locations {
            let pathOnly = loc.components(separatedBy: ":").first ?? loc
            guard !pathOnly.isEmpty else { continue }
            if !conversations[conversationIdx].messages[messageIdx].editedFiles.contains(pathOnly) {
                conversations[conversationIdx].messages[messageIdx].editedFiles.append(pathOnly)
            }
            if !conversations[conversationIdx].editedFiles.contains(pathOnly) {
                conversations[conversationIdx].editedFiles.append(pathOnly)
            }
        }
    }

    private func finishStreaming(conversationUUID: UUID, errorText: String?, tokenInfo: String?) {
        guard let idx = conversations.firstIndex(where: { $0.id == conversationUUID }),
              !conversations[idx].messages.isEmpty else { return }
        let last = conversations[idx].messages.count - 1
        conversations[idx].messages[last].isStreaming = false
        if let start = turnStartTimes.removeValue(forKey: conversationUUID) {
            conversations[idx].messages[last].workedSeconds = max(1, Date().timeIntervalSince(start))
        }
        if let err = errorText {
            conversations[idx].messages[last].errorMessage = err
            runStates[conversationUUID] = .error
        } else {
            runStates[conversationUUID] = .idle
        }
        if let info = tokenInfo {
            conversations[idx].messages[last].tokenInfo = info
        }
        for i in conversations[idx].messages[last].toolCalls.indices {
            if conversations[idx].messages[last].toolCalls[i].status == .inProgress {
                conversations[idx].messages[last].toolCalls[i].status = .completed
            }
        }
        conversations[idx].updatedAt = Date()
        savePersistedState()

        if preferences.notifyOnCompletion && !NSApp.isActive {
            sendSystemNotification(
                title: "Antigravity 已完成回复",
                body: conversations[idx].title
            )
        }
    }

    // MARK: - Projects

    func addProject(url: URL) {
        let path = url.path
        if let existing = projects.first(where: { $0.path == path }) {
            activeProjectId = existing.id
            return
        }
        let project = WorkspaceProject(name: url.lastPathComponent, path: path)
        projects.append(project)
        activeProjectId = project.id
        savePersistedState()
    }

    func removeProject(_ id: UUID) {
        projects.removeAll { $0.id == id }
        if activeProjectId == id {
            activeProjectId = projects.first?.id
        }
        savePersistedState()
    }

    func updateProject(_ updated: WorkspaceProject) {
        if let idx = projects.firstIndex(where: { $0.id == updated.id }) {
            projects[idx] = updated
            savePersistedState()
        }
    }

    // MARK: - Scheduled Tasks

    func addScheduledTask(_ task: ScheduledTaskItem) {
        scheduledTasks.append(task)
        savePersistedState()
    }

    func updateScheduledTask(_ task: ScheduledTaskItem) {
        if let idx = scheduledTasks.firstIndex(where: { $0.id == task.id }) {
            scheduledTasks[idx] = task
            savePersistedState()
        }
    }

    func deleteScheduledTask(_ id: UUID) {
        scheduledTasks.removeAll { $0.id == id }
        savePersistedState()
    }

    func runScheduledTaskNow(_ id: UUID) {
        guard let idx = scheduledTasks.firstIndex(where: { $0.id == id }) else { return }
        let task = scheduledTasks[idx]
        scheduledTasks[idx].lastStatus = "运行中..."
        scheduledTasks[idx].lastRunAt = Date()
        savePersistedState()

        Task {
            var args = ["-p", task.prompt, "--mode", task.mode.rawValue]
            if !task.model.isEmpty { args.append(contentsOf: ["--model", task.model]) }
            if task.sandbox { args.append("--sandbox") }
            let res = await ShellRunner.run(
                executable: resolvedAgyBinary,
                arguments: args,
                workingDirectory: task.workingDirectory,
                timeoutSeconds: 300
            )
            if let i = scheduledTasks.firstIndex(where: { $0.id == id }) {
                scheduledTasks[i].lastStatus = res.exitCode == 0 ? "成功" : "失败 (exit \(res.exitCode))"
                scheduledTasks[i].lastOutput = res.stdout.isEmpty ? res.stderr : res.stdout
                if scheduledTasks[i].scheduleKind == .oneShot {
                    scheduledTasks[i].enabled = false
                }
                savePersistedState()
            }
            sendSystemNotification(title: "定时任务完成：\(task.name)", body: res.exitCode == 0 ? "执行成功" : "执行失败")
        }
    }

    private func startSchedulerTimer() {
        schedulerTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkDueScheduledTasks()
            }
        }
    }

    private func checkDueScheduledTasks() {
        let now = Date()
        let cal = Calendar.current
        for task in scheduledTasks where task.enabled && task.lastStatus != "运行中..." {
            switch task.scheduleKind {
            case .intervalMinutes:
                let interval = TimeInterval(max(1, task.intervalMinutes) * 60)
                if let last = task.lastRunAt {
                    if now.timeIntervalSince(last) >= interval {
                        runScheduledTaskNow(task.id)
                    }
                } else {
                    runScheduledTaskNow(task.id)
                }
            case .daily:
                let comps = cal.dateComponents([.hour, .minute], from: now)
                if comps.hour == task.dailyHour && comps.minute == task.dailyMinute {
                    if let last = task.lastRunAt, cal.isDate(last, inSameDayAs: now) {
                        continue
                    }
                    runScheduledTaskNow(task.id)
                }
            case .oneShot:
                if now >= task.oneShotDate && task.lastRunAt == nil {
                    runScheduledTaskNow(task.id)
                }
            }
        }
    }

    // MARK: - Terminal & Hub

    func runTerminalCommand(_ cmd: String) {
        let trimmed = cmd.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        terminalOutput += "\n$ \(trimmed)\n"
        isTerminalRunning = true
        Task {
            let res = await ShellRunner.runShellCommand(trimmed, workingDirectory: activeWorkingDirectory)
            if !res.stdout.isEmpty { terminalOutput += res.stdout }
            if !res.stderr.isEmpty { terminalOutput += res.stderr }
            if res.exitCode != 0 { terminalOutput += "\n[exit \(res.exitCode)]\n" }
            isTerminalRunning = false
            await refreshInspector()
        }
    }

    func toggleHub() {
        if isHubRunning {
            cliService.stopHub()
            isHubRunning = false
            showToast("已停止本地 Web Hub")
        } else {
            do {
                try cliService.startHub(agyBinary: resolvedAgyBinary, port: preferences.hubPort, workingDirectory: activeWorkingDirectory)
                isHubRunning = true
                showToast("已启动本地 Hub (http://localhost:\(preferences.hubPort))")
            } catch {
                showToast("启动 Hub 失败: \(error.localizedDescription)")
            }
        }
    }

    func openInteractiveLoginInTerminal() {
        let escaped = resolvedAgyBinary.replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        tell application "Terminal"
            activate
            do script "\\"\(escaped)\\" login"
        end tell
        """
        if let appleScript = NSAppleScript(source: script) {
            var err: NSDictionary?
            appleScript.executeAndReturnError(&err)
        }
    }

    // MARK: - Logging, Toast & Notifications

    func appendLog(_ text: String) {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        protocolLogs.append("[\(df.string(from: Date()))] \(text)")
        if protocolLogs.count > 400 {
            protocolLogs.removeFirst(protocolLogs.count - 400)
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }

    func sendSystemNotification(title: String, body: String) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(req, withCompletionHandler: nil)
        }
    }

    // MARK: - Persistence

    private struct PersistedStore: Codable {
        var preferences: AppPreferences
        var projects: [WorkspaceProject]
        var activeProjectId: UUID?
        var conversations: [ConversationThread]
        var selectedConversationId: UUID?
        var scheduledTasks: [ScheduledTaskItem]
    }

    func savePersistedState() {
        let store = PersistedStore(
            preferences: preferences,
            projects: projects,
            activeProjectId: activeProjectId,
            conversations: conversations,
            selectedConversationId: selectedConversationId,
            scheduledTasks: scheduledTasks
        )
        let url = storeDir.appendingPathComponent("state.json")
        if let data = try? JSONEncoder().encode(store) {
            try? data.write(to: url)
        }
    }

    private func loadPersistedState() {
        let url = storeDir.appendingPathComponent("state.json")
        guard let data = try? Data(contentsOf: url),
              let store = try? JSONDecoder().decode(PersistedStore.self, from: data) else { return }
        self.preferences = store.preferences
        self.projects = store.projects
        self.activeProjectId = store.activeProjectId
        self.conversations = store.conversations.map { conv in
            var c = conv
            for i in c.messages.indices {
                c.messages[i].isStreaming = false
            }
            return c
        }
        self.selectedConversationId = store.selectedConversationId
        self.scheduledTasks = store.scheduledTasks
    }

    func shutdown() {
        acpClient.stop()
        streamRunner.cancel()
        cliService.stopHub()
        savePersistedState()
    }
}
