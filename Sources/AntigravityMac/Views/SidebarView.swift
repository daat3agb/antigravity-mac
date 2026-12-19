import SwiftUI
import AppKit

/// Pixel-faithful Official Antigravity Left Sidebar:
/// + New Conversation white pill, Automations, Plugins, Powertools,
/// clean Pinned / Running / Idle thread list with right-aligned compact age ("20h", "2h", "5d"),
/// Show Less / Show More, and clean Settings pinned at bottom.
struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var renamingConversationId: UUID?
    @State private var renameDraft: String = ""
    @State private var showAllIdle: Bool = false
    @State private var sortByRecent: Bool = true

    private var filteredConversations: [ConversationThread] {
        let list = appState.conversations.filter { !$0.archived }
        let sorted = list.sorted { a, b in
            sortByRecent ? (a.updatedAt > b.updatedAt) : (a.title.localizedCompare(b.title) == .orderedAscending)
        }
        let q = appState.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return sorted }
        return sorted.filter {
            $0.title.lowercased().contains(q)
                || $0.workingDirectory.lowercased().contains(q)
                || $0.messages.contains(where: { $0.text.lowercased().contains(q) })
        }
    }

    private var pinnedThreads: [ConversationThread] {
        filteredConversations.filter { $0.pinned }
    }

    private var activeThreads: [ConversationThread] {
        filteredConversations.filter {
            let st = appState.runStates[$0.id] ?? .idle
            return !$0.pinned && (st == .running || st == .waitingPermission)
        }
    }

    private var idleThreads: [ConversationThread] {
        filteredConversations.filter {
            let st = appState.runStates[$0.id] ?? .idle
            return !$0.pinned && st != .running && st != .waitingPermission
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Top 4 Official Entries
            VStack(spacing: 4) {
                // "+ New Conversation" Crisp White Pill Button
                Button(action: { appState.createNewConversation() }) {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(palette.textPrimary)
                        Text("New Conversation")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                        Spacer()
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(palette.surfaceElevated)
                    .cornerRadius(8)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 1))
                    .shadow(color: Color.black.opacity(palette.isDark ? 0.18 : 0.03), radius: 2, y: 1)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 4)

                sidebarTopNavRow(section: .automations)
                sidebarTopNavRow(section: .plugins)
                sidebarTopNavRow(section: .powertools)
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)
            .padding(.bottom, 12)

            // Clean Thread List (Pinned -> Running -> Idle -> CLI History)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    if !pinnedThreads.isEmpty {
                        groupHeader("Pinned", showSortButton: true)
                        ForEach(pinnedThreads) { conv in
                            officialThreadRow(conv)
                        }
                        Spacer().frame(height: 12)
                    }

                    if !activeThreads.isEmpty {
                        groupHeader("Running", showSortButton: false)
                        ForEach(activeThreads) { conv in
                            officialThreadRow(conv)
                        }
                        Spacer().frame(height: 12)
                    }

                    if !idleThreads.isEmpty {
                        groupHeader("Idle", showSortButton: pinnedThreads.isEmpty)
                        let visibleIdle = showAllIdle ? idleThreads : Array(idleThreads.prefix(10))
                        ForEach(visibleIdle) { conv in
                            officialThreadRow(conv)
                        }

                        if idleThreads.count > 10 {
                            Button(action: { showAllIdle.toggle() }) {
                                Text(showAllIdle ? "Show Less" : "Show More")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(palette.textMuted)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Imported CLI History items seamlessly shown if available
                    if !appState.cliConversations.isEmpty {
                        Spacer().frame(height: 10)
                        groupHeader("CLI History", showSortButton: false)
                        ForEach(appState.cliConversations.prefix(showAllIdle ? 20 : 5)) { summary in
                            Button(action: { appState.resumeCLIConversation(summary) }) {
                                HStack(spacing: 6) {
                                    Text(summary.title)
                                        .font(.system(size: 12.5))
                                        .foregroundColor(palette.textSecondary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(summary.updatedText)
                                        .font(.system(size: 10.5))
                                        .foregroundColor(palette.textMuted)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .agyHoverRow(isSelected: false, cornerRadius: 7)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 12)
            }

            // Bottom Pinned Settings Entry (EXACTLY like official screenshot!)
            Button(action: { appState.navigateTo(.settings) }) {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 13))
                        .foregroundColor(appState.selectedSection == .settings ? palette.textPrimary : palette.textSecondary)
                    Text("Settings")
                        .font(.system(size: 12.5, weight: appState.selectedSection == .settings ? .semibold : .medium))
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .agyHoverRow(isSelected: appState.selectedSection == .settings, cornerRadius: 7)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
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

    private func sidebarTopNavRow(section: SidebarSection) -> some View {
        let isSelected = appState.selectedSection == section
        return Button(action: { appState.navigateTo(section) }) {
            HStack(spacing: 9) {
                Image(systemName: section.icon)
                    .font(.system(size: 12.5))
                    .foregroundColor(isSelected ? palette.textPrimary : palette.textSecondary)
                    .frame(width: 16)
                Text(section.rawValue)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(palette.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .agyHoverRow(isSelected: isSelected, cornerRadius: 7)
        }
        .buttonStyle(.plain)
    }

    private func groupHeader(_ title: String, showSortButton: Bool) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(palette.textMuted)
            Spacer()
            if showSortButton {
                Button(action: { sortByRecent.toggle() }) {
                    Image(systemName: "line.3.horizontal.decrease")
                        .font(.system(size: 10.5))
                        .foregroundColor(palette.textMuted)
                }
                .buttonStyle(.plain)
                .help(sortByRecent ? "Sorted by recent (click to sort by name)" : "Sorted by name (click to sort by recent)")
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 5)
    }

    private func officialThreadRow(_ conv: ConversationThread) -> some View {
        let isSelected = appState.selectedSection == .conversations && appState.selectedConversationId == conv.id
        let runState = appState.runStates[conv.id] ?? .idle

        return Button(action: {
            appState.selectedConversationId = conv.id
            appState.navigateTo(.conversations)
            Task { await appState.refreshInspector() }
        }) {
            HStack(spacing: 8) {
                Text(conv.title)
                    .font(.system(size: 12.5, weight: isSelected ? .medium : .regular))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)

                // Right-aligned live status dot OR compact relative timestamp ("20h", "2h", "5d")
                if runState == .waitingPermission {
                    Circle()
                        .fill(palette.amber)
                        .frame(width: 6.5, height: 6.5)
                } else if runState == .running || isSelected {
                    Circle()
                        .fill(palette.accent)
                        .frame(width: 6, height: 6)
                        .overlay(Circle().stroke(palette.accent.opacity(0.28), lineWidth: 3))
                } else {
                    Text(compactRelativeAge(from: conv.updatedAt))
                        .font(.system(size: 11))
                        .foregroundColor(palette.textMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .agyHoverRow(isSelected: isSelected, cornerRadius: 7)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(conv.pinned ? "Unpin" : "Pin") { appState.togglePinConversation(conv.id) }
            Button("Rename...") {
                renameDraft = conv.title
                renamingConversationId = conv.id
            }
            Divider()
            Button("Fork in New Git Worktree") {
                appState.forkConversationInWorktree(conv.id)
            }
            Divider()
            Button("Delete") { appState.deleteConversation(conv.id) }
        }
    }

    private func compactRelativeAge(from date: Date) -> String {
        let seconds = max(0, Int(Date().timeIntervalSince(date)))
        if seconds < 60 { return "now" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        if hours < 24 { return "\(hours)h" }
        let days = hours / 24
        return "\(days)d"
    }
}
