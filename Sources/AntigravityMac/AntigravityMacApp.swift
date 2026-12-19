import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        onTerminate?()
    }
}

@main
struct AntigravityMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup("Antigravity") {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    appDelegate.onTerminate = { [weak appState] in
                        Task { @MainActor in
                            appState?.shutdown()
                        }
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建本地对话") {
                    appState.createNewConversation()
                }
                .keyboardShortcut("n", modifiers: .command)
                Button("新建隔离 Git Worktree 线程") {
                    appState.createWorktreeConversation()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
            CommandGroup(after: .sidebar) {
                Button(appState.showInspector ? "隐藏辅助面板" : "显示辅助面板") {
                    appState.showInspector.toggle()
                }
                .keyboardShortcut("\\", modifiers: .command)
                Divider()
                ForEach(1..<10) { num in
                    Button("切换至第 \(num) 个对话") {
                        let visible = appState.conversations.filter { !$0.archived }
                        let ordered = visible.filter { $0.pinned } + visible.filter { !$0.pinned }
                        if num - 1 < ordered.count {
                            appState.selectedConversationId = ordered[num - 1].id
                            appState.navigateTo(.conversations)
                        }
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(num)")), modifiers: .command)
                }
                Divider()
                Button("切换至软件工程布局 (Software Engineering)") {
                    appState.setLayoutMode(.softwareEngineering)
                }
                Button("切换至知识工作布局 (Knowledge Work)") {
                    appState.setLayoutMode(.knowledgeWork)
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("设置...") {
                    appState.selectedSection = .settings
                }
                .keyboardShortcut(",", modifiers: .command)
                Divider()
                Button("安装命令行工具 'agy' 到终端") {
                    appState.installBundledCLIToShellPath()
                }
                Button("登录 Google 账号 (agy login)") {
                    appState.openInteractiveLoginInTerminal()
                }
            }
        }
    }
}
