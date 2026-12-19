import SwiftUI
import AppKit

/// Official Antigravity 2.0 Left Navigation Rail:
/// Generous traffic-light clearance, prominent "+ New Conversation" CTA, spacious status-grouped thread list,
/// and compact utility rail at the bottom.
struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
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

    private let utilitySections: [SidebarSection] = [
        .projects, .scheduledTasks, .customizations, .usageAndServer, .webHub, .settings
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Breathing room for unified transparent macOS traffic lights
            Spacer().frame(height: 30)

            // Brand + Workspace Selector
            HStack(spacing: 8) {
                if let appIcon = NSApp.applicationIconImage {
                    Image(nsImage: appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 22, height: 22)
                        .cornerRadius(5)
                }
                Text("Antigravity")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                Spacer()

                // Compact workspace menu
                Menu {
                    ForEach(appState.projects) { project in
                        Button(action: {
                            appState.activeProjectId = project.id
                            appState.updateActiveConversationSettings(workingDirectory: project.path)
                        }) {
                            Label(project.name, systemImage: appState.activeProjectId == project.id ? "checkmark" : "folder")
                        }
                    }
                    Divider()
                    Button(action: {
                        if let url = NativeFilePicker.chooseDirectory() {
                            appState.addProject(url: url)
                            appState.updateActiveConversationSettings(workingDirectory: url.path)
                        }
                    }) {
                        Label("打开本地文件夹...", systemImage: "folder.badge.plus")
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "folder")
                            .font(.system(size: 10))
                            .foregroundColor(palette.textSecondary)
                        Text(appState.activeProject?.name ?? "工作区")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(palette.textSecondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 8))
                            .foregroundColor(palette.textMuted)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(palette.surfaceHover)
                    .cornerRadius(6)
                }
                .menuStyle(.borderlessButton)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            // Prominent "+ New Conversation" Split Pill (with Worktree option)
            HStack(spacing: 4) {
                Button(action: { appState.createNewConversation() }) {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text("新建对话")
                            .font(.system(size: 12.5, weight: .medium))
                        Spacer()
                        Text("⌘N")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(palette.textMuted)
                    }
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(palette.surfaceElevated)
                    .cornerRadius(8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)

                if appState.preferences.layoutMode == .softwareEngineering {
                    Button(action: { appState.createWorktreeConversation() }) {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(palette.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(palette.surfaceElevated)
                            .cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .help("新建隔离 Git Worktree 线程 (⇧⌘N)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            // Search bar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.textMuted)
                TextField("搜索线程...", text: $appState.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                if !appState.searchText.isEmpty {
                    Button(action: { appState.searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10.5))
                            .foregroundColor(palette.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5.5)
            .background(palette.surfaceHover)
            .cornerRadius(7)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)

            // Main Thread List (Spacious primary area)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if !waitingConversations.isEmpty {
                        sectionHeader("等待审批", color: palette.amber, count: waitingConversations.count)
                        ForEach(waitingConversations) { conv in threadRow(conv) }
                    }

                    if !runningConversations.isEmpty {
                        sectionHeader("运行中", color: palette.accent, count: runningConversations.count)
                        ForEach(runningConversations) { conv in threadRow(conv) }
                    }

                    if !pinnedConversations.isEmpty {
                        sectionHeader("已置顶", color: palette.textMuted, count: pinnedConversations.count)
                        ForEach(pinnedConversations) { conv in threadRow(conv) }
                    }

                    if !recentConversations.isEmpty {
                        sectionHeader("线程", color: palette.textMuted, count: recentConversations.count)
                        ForEach(recentConversations) { conv in threadRow(conv) }
                    }

                    if !appState.cliConversations.isEmpty {
                        DisclosureGroup(isExpanded: $showCLIHistory) {
                            ForEach(appState.cliConversations.prefix(20)) { summary in
                                Button(action: { appState.resumeCLIConversation(summary) }) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "terminal")
                                            .font(.system(size: 9.5))
                                            .foregroundColor(palette.textMuted)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(summary.title)
                                                .font(.system(size: 11.5))
                                                .foregroundColor(palette.textPrimary)
                                                .lineLimit(1)
                                            Text("\(summary.updatedText) \(summary.sizeText)")
                                                .font(.system(size: 9.5))
                                                .foregroundColor(palette.textMuted)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4.5)
                                    .agyHoverRow(isSelected: false, cornerRadius: 6)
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
                            Text("CLI 历史 (\(appState.cliConversations.count))")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(palette.textMuted)
                        }
                        .padding(.horizontal, 8)
                        .padding(.top, 10)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
            }

            Rectangle().fill(palette.hairline).frame(height: 1)

            // Compact Utility Navigation Dock at Bottom
            VStack(spacing: 1) {
                ForEach(utilitySections) { section in
                    let isSel = appState.selectedSection == section
                    Button(action: {
                        appState.selectedSection = section
                        if section == .customizations {
                            Task { await appState.refreshCustomizations() }
                        } else if section == .usageAndServer {
                            Task { await appState.refreshUsageAndServer() }
                        }
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: section.icon)
                                .font(.system(size: 12))
                                .foregroundColor(isSel ? palette.textPrimary : palette.textSecondary)
                                .frame(width: 16)
                            Text(section.rawValue)
                                .font(.system(size: 12, weight: isSel ? .semibold : .regular))
                                .foregroundColor(isSel ? palette.textPrimary : palette.textSecondary)
                            Spacer()
                            if let b = badgeCount(for: section), b > 0 {
                                Text("\(b)")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(palette.textMuted)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(palette.surfaceHover)
                                    .cornerRadius(5)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .agyHoverRow(isSelected: isSel, cornerRadius: 7)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)

            Rectangle().fill(palette.hairline).frame(height: 1)

            // Minimal Status Footer + Layout Mode Toggle
            HStack(spacing: 6) {
                Circle()
                    .fill(FileManager.default.isExecutableFile(atPath: appState.resolvedAgyBinary) || appState.resolvedAgyBinary == "/usr/bin/env" ? palette.green : palette.red)
                    .frame(width: 6.5, height: 6.5)
                Text((appState.isUsingBundledCLI ? "内置 CLI · " : "") + (appState.preferences.engineMode == .acp ? "ACP" : "Stream"))
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.textMuted)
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
                    .foregroundColor(palette.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(palette.surfaceHover)
                    .cornerRadius(5)
                }
                .buttonStyle(.plain)
                .help("切换布局：软件工程 / 知识工作")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(palette.sidebarBg)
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

    private func sectionHeader(_ title: String, color: Color, count: Int) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(color)
            Spacer()
            Text("\(count)")
                .font(.system(size: 10))
                .foregroundColor(palette.textMuted)
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 2)
    }

    private func threadRow(_ conv: ConversationThread) -> some View {
        let isSelected = appState.selectedSection == .conversations && appState.selectedConversationId == conv.id
        let runState = appState.runStates[conv.id] ?? .idle

        return Button(action: {
            appState.selectedConversationId = conv.id
            appState.selectedSection = .conversations
            Task { await appState.refreshInspector() }
        }) {
            HStack(spacing: 8) {
                statusIndicator(runState)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if conv.pinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 8.5))
                                .foregroundColor(palette.amber)
                        }
                        Text(conv.title)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                            .foregroundColor(isSelected ? palette.textPrimary : palette.textPrimary.opacity(0.88))
                            .lineLimit(1)
                    }
                    HStack(spacing: 5) {
                        if appState.preferences.layoutMode == .softwareEngineering, let wt = conv.worktreeInfo {
                            HStack(spacing: 2) {
                                Image(systemName: "arrow.triangle.branch").font(.system(size: 8.5))
                                Text(wt.branchName).font(.system(size: 9.5, design: .monospaced)).lineLimit(1)
                            }
                            .foregroundColor(palette.purple)
                        } else {
                            Text(URL(fileURLWithPath: conv.workingDirectory).lastPathComponent)
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.textMuted)
                                .lineLimit(1)
                        }
                        if !conv.pendingComments.isEmpty {
                            Text("· \(conv.pendingComments.count) 批注")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(palette.amber)
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6.5)
            .agyHoverRow(isSelected: isSelected, cornerRadius: 8)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(conv.pinned ? "取消置顶" : "置顶线程") { appState.togglePinConversation(conv.id) }
            Button("重命名...") {
                renameDraft = conv.title
                renamingConversationId = conv.id
            }
            if appState.preferences.layoutMode == .softwareEngineering {
                Divider()
                Button("在隔离 Git Worktree 中分叉") { appState.forkConversationInWorktree(conv.id) }
            }
            Divider()
            Button("删除线程") { appState.deleteConversation(conv.id) }
        }
    }

    @ViewBuilder
    private func statusIndicator(_ state: ConversationRunState) -> some View {
        switch state {
        case .running:
            Circle().fill(palette.accent).frame(width: 6.5, height: 6.5)
        case .waitingPermission:
            Circle().fill(palette.amber).frame(width: 6.5, height: 6.5)
        case .error:
            Circle().fill(palette.red).frame(width: 6.5, height: 6.5)
        case .idle:
            Circle().fill(palette.textMuted.opacity(0.35)).frame(width: 5.5, height: 5.5)
        }
    }

    private func badgeCount(for section: SidebarSection) -> Int? {
        switch section {
        case .scheduledTasks: return appState.scheduledTasks.filter { $0.enabled }.count
        case .webHub: return appState.isHubRunning ? 1 : 0
        default: return nil
        }
    }
}
