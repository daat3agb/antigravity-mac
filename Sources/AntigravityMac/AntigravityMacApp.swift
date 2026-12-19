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
                Button("New Conversation") {
                    appState.createNewConversation()
                }
                .keyboardShortcut("n", modifiers: .command)
                Button("New Git Worktree Thread") {
                    appState.createWorktreeConversation()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                Divider()
                Button("Open Conversation Picker") {
                    appState.showQuickSearch.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
            }
            CommandGroup(after: .sidebar) {
                Button(appState.showSidebar ? "Hide Sidebar" : "Show Sidebar") {
                    appState.showSidebar.toggle()
                }
                .keyboardShortcut("b", modifiers: .command)

                Button(appState.showInspector ? "Hide Side Panel" : "Show Side Panel") {
                    appState.showInspector.toggle()
                }
                .keyboardShortcut("\\", modifiers: .command)

                Button("Toggle Terminal") {
                    if appState.showInspector && appState.selectedInspectorTab == .terminal {
                        appState.showInspector = false
                    } else {
                        appState.selectedInspectorTab = .terminal
                        appState.showInspector = true
                    }
                }
                .keyboardShortcut("j", modifiers: .command)

                Divider()
                ForEach(1..<10) { num in
                    Button("Switch to Conversation \(num)") {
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
                Button("Software Engineering Layout") {
                    appState.setLayoutMode(.softwareEngineering)
                }
                Button("Knowledge Work Layout") {
                    appState.setLayoutMode(.knowledgeWork)
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    appState.openSettings(.general)
                }
                .keyboardShortcut(",", modifiers: .command)
                Divider()
                Button("Install 'agy' CLI to Terminal") {
                    appState.installBundledCLIToShellPath()
                }
                Button("Sign in with Google (agy login)") {
                    appState.openInteractiveLoginInTerminal()
                }
            }
        }
    }
}
