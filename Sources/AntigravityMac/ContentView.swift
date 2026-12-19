import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack(alignment: .bottom) {
            HSplitView {
                // Left Sidebar
                SidebarView()
                    .frame(minWidth: 225, idealWidth: 255, maxWidth: 320)

                // Center Main Content
                mainContent
                    .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)

                // Right Auxiliary Inspector Pane (visible in Conversations)
                if appState.selectedSection == .conversations && appState.showInspector {
                    InspectorPaneView()
                        .frame(minWidth: 280, idealWidth: 330, maxWidth: 480)
                }
            }
            .frame(minWidth: 960, minHeight: 620)

            // Toast Notification Banner
            if let toast = appState.toastMessage {
                Text(toast)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.82))
                    .cornerRadius(8)
                    .shadow(radius: 6)
                    .padding(.bottom, 18)
                    .transition(.opacity)
            }
        }
        .onAppear {
            applySavedAppearance()
        }
    }

    @ViewBuilder
    private var mainContent: some View {
        switch appState.selectedSection {
        case .conversations:
            ChatCanvasView()
        case .projects:
            ProjectsView()
        case .scheduledTasks:
            ScheduledTasksView()
        case .customizations:
            CustomizationsView()
        case .usageAndServer:
            UsageAndServerView()
        case .webHub:
            WebHubView()
        case .settings:
            SettingsView()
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
