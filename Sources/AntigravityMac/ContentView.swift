import SwiftUI
import AppKit

/// Configures the macOS NSWindow for a seamless unified transparent titlebar
/// matching the official Antigravity desktop chrome.
private struct UnifiedWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.styleMask.insert(.fullSizeContentView)
                window.isMovableByWindowBackground = true
                if #available(macOS 11.0, *) {
                    window.titlebarSeparatorStyle = .none
                }
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) var systemColorScheme

    private var effectiveIsDark: Bool {
        switch appState.preferences.appearance {
        case "dark": return true
        case "light": return false
        default: return systemColorScheme == .dark
        }
    }

    private var palette: AgyPalette {
        AgyPalette(
            isDark: effectiveIsDark,
            strongContrast: (appState.preferences.contrastMode ?? "default") == "strong"
        )
    }

    var body: some View {
        ZStack {
            UnifiedWindowConfigurator()
                .frame(width: 0, height: 0)

            VStack(spacing: 0) {
                // Official Antigravity Unified 36px Top Strip
                officialTopChromeBar

                // Optional Quick Search Strip (⌘K / magnifying glass)
                if appState.showQuickSearch {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textMuted)
                        TextField("Search conversations...", text: $appState.searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5))
                        if !appState.searchText.isEmpty {
                            Button(action: { appState.searchText = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                        Button("Done") {
                            appState.showQuickSearch = false
                        }
                        .font(.system(size: 11.5))
                        .buttonStyle(.plain)
                        .foregroundColor(palette.textSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(palette.sidebarBg)
                    Rectangle().fill(palette.hairline).frame(height: 1)
                }

                // Main Split Body (Continuous sidebarBg shell with rounded white main canvas!)
                HSplitView {
                    if appState.showSidebar {
                        SidebarView()
                            .frame(minWidth: 210, idealWidth: 226, maxWidth: 290)
                    }

                    mainContent
                        .frame(minWidth: 520, maxWidth: .infinity, maxHeight: .infinity)
                        .background(palette.canvasBg)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11)
                                .stroke(palette.hairline, lineWidth: 1)
                        )
                        .padding(.trailing, appState.showInspector && appState.selectedSection == .conversations ? 4 : 6)
                        .padding(.bottom, 6)

                    if appState.selectedSection == .conversations && appState.showInspector {
                        InspectorPaneView()
                            .frame(minWidth: 300, idealWidth: 360, maxWidth: 520)
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11)
                                    .stroke(palette.hairline, lineWidth: 1)
                            )
                            .padding(.trailing, 6)
                            .padding(.bottom, 6)
                    }
                }
            }
            .background(palette.sidebarBg)
            .ignoresSafeArea(.container, edges: .top)
            .frame(minWidth: 960, minHeight: 620)

            // Official Centered Floating Settings Modal Overlay (Matches all official Settings screenshots!)
            if appState.showSettingsModal {
                SettingsView()
                    .transition(.opacity)
                    .zIndex(20)
            }

            // Toast Notification
            if let toast = appState.toastMessage {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.ctaFg)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(palette.ctaBg.opacity(0.92))
                        .cornerRadius(9)
                        .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
                        .padding(.bottom, 20)
                }
                .transition(.opacity)
                .zIndex(30)
            }
        }
        .environment(\.agyPalette, palette)
        .onAppear { applySavedAppearance() }
        .onChange(of: appState.preferences.appearance) { _ in applySavedAppearance() }
    }

    // MARK: - Official Antigravity Top Chrome Bar (36px, exact breadcrumb & icon alignment)

    private var officialTopChromeBar: some View {
        HStack(spacing: 0) {
            // Left space reserved for native macOS traffic light buttons (● ● ●)
            Spacer().frame(width: 76)

            // Left toolbar icons: Sidebar Toggle, Back, Forward, Search
            HStack(spacing: 4) {
                topIconButton("sidebar.left", active: appState.showSidebar, help: "Toggle Sidebar (⌘B)") {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        appState.showSidebar.toggle()
                    }
                }
                topIconButton("arrow.left", disabled: !appState.canGoBack, help: "Back") {
                    appState.goBack()
                }
                topIconButton("arrow.right", disabled: !appState.canGoForward, help: "Forward") {
                    appState.goForward()
                }
                topIconButton("magnifyingglass", active: appState.showQuickSearch, help: "Search Conversations (⌘K)") {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        appState.showQuickSearch.toggle()
                    }
                }
            }

            // Official Left-Aligned Active Conversation Breadcrumb (<project> / <title>) — Screenshot 28
            if appState.selectedSection == .conversations,
               let conv = appState.activeConversation,
               !conv.messages.isEmpty {
                let projectName = URL(fileURLWithPath: conv.workingDirectory).lastPathComponent
                HStack(spacing: 6) {
                    Text(projectName)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundColor(palette.textMuted)
                        .lineLimit(1)
                    Text("/")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textMuted.opacity(0.65))
                    Text(conv.title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                    if let wt = conv.worktreeInfo {
                        Text(wt.branchName)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(palette.purple)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(palette.purple.opacity(0.12))
                            .cornerRadius(4)
                    }
                }
                .padding(.leading, appState.showSidebar ? 42 : 16)
                .frame(maxWidth: 420, alignment: .leading)
            }

            Spacer()

            // Right toolbar controls
            HStack(spacing: 6) {
                if appState.selectedSection == .conversations {
                    Menu {
                        Button(action: { appState.createWorktreeConversation() }) {
                            Label("New Git Worktree Thread", systemImage: "arrow.triangle.branch")
                        }
                        Button(action: {
                            let next: InterfaceLayoutMode = appState.preferences.layoutMode == .softwareEngineering ? .knowledgeWork : .softwareEngineering
                            appState.setLayoutMode(next)
                        }) {
                            Label("Switch Layout: \(appState.preferences.layoutMode == .softwareEngineering ? "Knowledge Work" : "Software Engineering")", systemImage: "rectangle.3.group")
                        }
                        Divider()
                        Button(action: { appState.openSettings(.general) }) {
                            Label("Settings...", systemImage: "gearshape")
                        }
                        Button(action: { appState.installBundledCLIToShellPath() }) {
                            Label("Install 'agy' CLI to Terminal", systemImage: "terminal")
                        }
                        Button(action: { appState.openInteractiveLoginInTerminal() }) {
                            Label("Sign in with Google (agy login)", systemImage: "person.badge.key")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .rotationEffect(.degrees(90))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.textSecondary)
                            .frame(width: 26, height: 24)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 26)
                    .help("More Actions")
                }

                Button(action: { appState.openCurrentWorkspaceInIDE() }) {
                    Text("Open IDE")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(palette.textPrimary.opacity(0.88))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .agyHoverRow(isSelected: false, cornerRadius: 6)
                }
                .buttonStyle(.plain)
                .help("Open current workspace in Antigravity IDE / Editor")

                if appState.selectedSection == .conversations {
                    topIconButton("sidebar.right", active: appState.showInspector, help: "Toggle Side Panel (⌘\\)") {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            appState.showInspector.toggle()
                        }
                    }
                }
            }
            .padding(.trailing, 10)
        }
        .frame(height: 36)
        .background(palette.sidebarBg)
    }

    private func topIconButton(
        _ systemName: String,
        active: Bool = false,
        disabled: Bool = false,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .regular))
                .foregroundColor(disabled ? palette.textMuted.opacity(0.4) : (active ? palette.textPrimary : palette.textSecondary))
                .frame(width: 26, height: 24)
                .background(active ? palette.surfaceHover : Color.clear)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(help)
    }

    @ViewBuilder
    private var mainContent: some View {
        switch appState.selectedSection {
        case .conversations:
            ChatCanvasView()
        case .automations:
            ScheduledTasksView()
                .background(palette.canvasBg)
        case .plugins:
            CustomizationsView()
                .background(palette.canvasBg)
        case .powertools:
            PowertoolsView()
                .background(palette.canvasBg)
        case .settings:
            ChatCanvasView()
        }
    }

    private func applySavedAppearance() {
        switch appState.preferences.appearance {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }
}
