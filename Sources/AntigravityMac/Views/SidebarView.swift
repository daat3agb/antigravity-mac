import SwiftUI
import AppKit

struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @State private var renamingConversationId: UUID?
    @State private var renameDraft: String = ""
    @State private var showCLIHistory: Bool = false

    private var filteredConversations: [ConversationThread] {
        let list = appState.conversations.filter { !$0.archived }
        let sorted = list.sorted { $0.updatedAt > $1.updatedAt }
        let q = appState.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.lowercased().contains(q)
                || $0.workingDirectory.lowercased().contains(q)
                || ($0.worktreeInfo?.branchName.lowercased().contains(q) ?? false)
                || $0.messages.contains(where: { $0.text.lowercased().contains(q) })
        }
    }

    private var waitingConversations: [ConversationThread] {
        filteredConversations.filter { (appState.runStates[$0.id] ?? .idle) == .waitingPermission }
    }

    private var runningConversations: [ConversationThread] {
        filteredConversations.filter { (appState.runStates[$0.id] ?? .idle) == .running }
    }

    private var pinnedConversations: [ConversationThread] {
        filteredConversations.filter {
            let st = appState.runStates[$0.id] ?? .idle
            return st != .waitingPermission && st != .running && $0.pinned
        }
    }

    private var recentConversations: [ConversationThread] {
        filteredConversations.filter {
            let st = appState.runStates[$0.id] ?? .idle
            return st != .waitingPermission && st != .running && !$0.pinned
        }
    }

    var body: some View {
        ZStack {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Header + New Thread Menu (Local or Git Worktree)
                HStack(spacing: 8) {
                    if let appIcon = NSApp.applicationIconImage {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 22, height: 22)
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.accentColor)
                    }
                    Text("Antigravity")
                        .font(.system(size: 15, weight: .bold))
                    Text("2.0")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.accentColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.accentColor.opacity(0.14))
                        .cornerRadius(4)
                    Spacer()

                    if appState.preferences.layoutMode == .softwareEngineering {
                        Menu {
                            Button(action: { appState.createNewConversation() }) {
                                Label("新建本地线程 (Local)", systemImage: "square.and.pencil")
                            }
                            Button(action: { appState.createWorktreeConversation() }) {
                                Label("新建隔离 Git Worktree 线程", systemImage: "arrow.triangle.branch")
                            }
                        } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 13.5))
                        }
                        .menuStyle(.borderlessButton)
                        .frame(width: 26)
                        .help("新建本地或隔离 Worktree 线程 (⌘N)")
                    } else {
                        Button(action: { appState.createNewConversation() }) {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: 13.5))
                        }
                        .buttonStyle(.borderless)
                        .help("新建对话 (⌘N)")
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)

                // Active Project Quick Switcher
                Menu {
                    ForEach(appState.projects) { project in
                        Button(action: {
                            appState.activeProjectId = project.id
                            appState.updateActiveConversationSettings(workingDirectory: project.path)
                        }) {
                            Label(project.name, systemImage: appState.activeProjectId == project.id ? "checkmark.circle.fill" : "folder")
                        }
                    }
                    Divider()
                    Button(action: {
                        if let url = NativeFilePicker.chooseDirectory() {
                            appState.addProject(url: url)
                            appState.updateActiveConversationSettings(workingDirectory: url.path)
                        }
                    }) {
                        Label("添加本地项目文件夹...", systemImage: "folder.badge.plus")
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 11))
                            .foregroundColor(.accentColor)
                        Text(appState.activeProject?.name ?? "选择工作区")
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06))
                    .cornerRadius(7)
                }
                .menuStyle(.borderlessButton)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

                // Primary Navigation Sections
                VStack(spacing: 2) {
                    ForEach(SidebarSection.allCases) { section in
                        SidebarNavRow(
                            section: section,
                            isSelected: appState.selectedSection == section,
                            badge: badgeCount(for: section)
                        ) {
                            appState.selectedSection = section
                            if section == .customizations {
                                Task { await appState.refreshCustomizations() }
                            } else if section == .usageAndServer {
                                Task { await appState.refreshUsageAndServer() }
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)

                Divider().padding(.horizontal, 10)

                // Search Threads
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    TextField("搜索线程、分支或内容...", text: $appState.searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                    if !appState.searchText.isEmpty {
                        Button(action: { appState.searchText = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.05))
                .cornerRadius(6)
                .padding(.horizontal, 10)
                .padding(.top, 8)
                .padding(.bottom, 6)

                // Status-Grouped Parallel Threads (Antigravity 2.0 Agent Manager Style)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if !waitingConversations.isEmpty {
                            sectionHeader("等待你审批", icon: "hand.raised.fill", color: .orange, count: waitingConversations.count)
                            ForEach(waitingConversations) { conv in
                                threadRow(conv)
                            }
                        }

                        if !runningConversations.isEmpty {
                            sectionHeader("运行中", icon: "bolt.circle.fill", color: .blue, count: runningConversations.count)
                            ForEach(runningConversations) { conv in
                                threadRow(conv)
                            }
                        }

                        if !pinnedConversations.isEmpty {
                            sectionHeader("已置顶", icon: "pin.fill", color: .orange, count: pinnedConversations.count)
                            ForEach(pinnedConversations) { conv in
                                threadRow(conv)
                            }
                        }

                        if !recentConversations.isEmpty {
                            sectionHeader("最近线程", icon: "clock", color: .secondary, count: recentConversations.count)
                            ForEach(recentConversations) { conv in
                                threadRow(conv)
                            }
                        }

                        // CLI History Collapsible Section
                        if !appState.cliConversations.isEmpty {
                            DisclosureGroup(isExpanded: $showCLIHistory) {
                                ForEach(appState.cliConversations.prefix(20)) { summary in
                                    Button(action: {
                                        appState.resumeCLIConversation(summary)
                                    }) {
                                        HStack(spacing: 6) {
                                            Image(systemName: "terminal")
                                                .font(.system(size: 10))
                                                .foregroundColor(.secondary)
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(summary.title)
                                                    .font(.system(size: 11.5))
                                                    .lineLimit(1)
                                                Text("\(summary.updatedText) \(summary.sizeText)")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(.secondary)
                                            }
                                            Spacer()
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button("恢复此会话") { appState.resumeCLIConversation(summary) }
                                        Button("压缩 (compact)") {
                                            Task {
                                                let r = await appState.cliService.compactCLIConversation(agyBinary: appState.resolvedAgyBinary, id: summary.id)
                                                appState.showToast(r.exitCode == 0 ? "会话已压缩" : "压缩失败: \(r.stderr)")
                                                await appState.initialRefresh()
                                            }
                                        }
                                        Button("清理删除") {
                                            Task {
                                                let r = await appState.cliService.deleteCLIConversation(agyBinary: appState.resolvedAgyBinary, id: summary.id)
                                                appState.showToast(r.exitCode == 0 ? "已删除 CLI 会话" : "删除失败: \(r.stderr)")
                                                await appState.initialRefresh()
                                            }
                                        }
                                    }
                                }
                            } label: {
                                Text("CLI 历史会话 (\(appState.cliConversations.count))")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.top, 10)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 12)
                }

                Divider()

                // Footer Status + Quick Layout Mode Switcher
                HStack(spacing: 6) {
                    Circle()
                        .fill(FileManager.default.isExecutableFile(atPath: appState.resolvedAgyBinary) || appState.resolvedAgyBinary == "/usr/bin/env" ? Color.green : Color.red)
                        .frame(width: 7, height: 7)
                    Text((appState.isUsingBundledCLI ? "内置 CLI · " : "") + (appState.preferences.engineMode == .acp ? "ACP" : "Stream"))
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button(action: {
                        let next: InterfaceLayoutMode = appState.preferences.layoutMode == .softwareEngineering ? .knowledgeWork : .softwareEngineering
                        appState.setLayoutMode(next)
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: appState.preferences.layoutMode.icon)
                                .font(.system(size: 9.5))
                            Text(appState.preferences.layoutMode.shortName)
                                .font(.system(size: 10.5, weight: .medium))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.07))
                        .cornerRadius(5)
                    }
                    .buttonStyle(.plain)
                    .help("一键切换布局模式：软件工程 / 知识工作")
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
        }
        .sheet(isPresented: Binding(
            get: { renamingConversationId != nil },
            set: { if !$0 { renamingConversationId = nil } }
        )) {
            VStack(alignment: .leading, spacing: 12) {
                Text("重命名对话").font(.headline)
                TextField("对话标题", text: $renameDraft)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 280)
                HStack {
                    Spacer()
                    Button("取消") { renamingConversationId = nil }
                    Button("保存") {
                        if let id = renamingConversationId {
                            appState.renameConversation(id, newTitle: renameDraft)
                        }
                        renamingConversationId = nil
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(18)
        }
    }

    private func sectionHeader(_ title: String, icon: String, color: Color, count: Int) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 9.5))
                .foregroundColor(color)
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.secondary)
            Spacer()
            Text("\(count)")
                .font(.system(size: 10))
                .foregroundColor(.secondary.opacity(0.8))
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }

    private func threadRow(_ conv: ConversationThread) -> some View {
        ConversationSidebarRow(
            conversation: conv,
            runState: appState.runStates[conv.id] ?? .idle,
            isSelected: appState.selectedSection == .conversations && appState.selectedConversationId == conv.id,
            showGitDetails: appState.preferences.layoutMode == .softwareEngineering
        ) {
            appState.selectedConversationId = conv.id
            appState.selectedSection = .conversations
            Task { await appState.refreshInspector() }
        }
        .contextMenu {
            Button(conv.pinned ? "取消置顶" : "置顶线程") {
                appState.togglePinConversation(conv.id)
            }
            Button("重命名...") {
                renameDraft = conv.title
                renamingConversationId = conv.id
            }
            if appState.preferences.layoutMode == .softwareEngineering {
                Divider()
                Button("在隔离 Git Worktree 中分叉") {
                    appState.forkConversationInWorktree(conv.id)
                }
            }
            Divider()
            Button("删除线程") {
                appState.deleteConversation(conv.id)
            }
        }
    }

    private func badgeCount(for section: SidebarSection) -> Int {
        switch section {
        case .conversations:
            return appState.pendingPermissions.count
        case .scheduledTasks:
            return appState.scheduledTasks.filter { $0.enabled }.count
        case .webHub:
            return appState.isHubRunning ? 1 : 0
        default:
            return 0
        }
    }
}

private struct SidebarNavRow: View {
    let section: SidebarSection
    let isSelected: Bool
    let badge: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: section.icon)
                    .font(.system(size: 13))
                    .frame(width: 18)
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                Text(section.rawValue)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? .primary : .primary.opacity(0.88))
                Spacer()
                if badge > 0 {
                    Text("\(badge)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(section == .conversations ? .white : .secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(section == .conversations ? Color.orange : Color.primary.opacity(0.08))
                        .cornerRadius(6)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5.5)
            .background(isSelected ? Color.accentColor.opacity(0.14) : Color.clear)
            .cornerRadius(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ConversationSidebarRow: View {
    let conversation: ConversationThread
    let runState: ConversationRunState
    let isSelected: Bool
    let showGitDetails: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                statusDot
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if conversation.pinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9))
                                .foregroundColor(.orange)
                        }
                        Text(conversation.title)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                            .lineLimit(1)
                    }
                    HStack(spacing: 5) {
                        if showGitDetails, let wt = conversation.worktreeInfo {
                            HStack(spacing: 2) {
                                Image(systemName: "arrow.triangle.branch")
                                    .font(.system(size: 8.5))
                                Text(wt.branchName)
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .lineLimit(1)
                            }
                            .foregroundColor(.purple)
                        } else {
                            Text(URL(fileURLWithPath: conversation.workingDirectory).lastPathComponent)
                                .font(.system(size: 10.5))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }

                        if !conversation.pendingComments.isEmpty {
                            Text("\(conversation.pendingComments.count) 批注")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(.orange)
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(isSelected ? Color.accentColor.opacity(0.14) : Color.clear)
            .cornerRadius(6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var statusDot: some View {
        switch runState {
        case .running:
            Circle().fill(Color.blue).frame(width: 7, height: 7)
        case .waitingPermission:
            Circle().fill(Color.orange).frame(width: 7, height: 7)
        case .error:
            Circle().fill(Color.red).frame(width: 7, height: 7)
        case .idle:
            Circle().fill(Color.secondary.opacity(0.35)).frame(width: 6, height: 6)
        }
    }
}
