import SwiftUI
import AppKit

/// Configures the macOS NSWindow for a seamless unified transparent titlebar
/// (zero gray titlebar bar, native traffic lights floating cleanly over the sidebar).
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
        AgyPalette(isDark: effectiveIsDark)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            UnifiedWindowConfigurator()
                .frame(width: 0, height: 0)

            HSplitView {
                // Left Sidebar
                SidebarView()
                    .frame(minWidth: 235, idealWidth: 260, maxWidth: 320)

                // Center Main Content
                mainContent
                    .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)

                // Right Auxiliary Panel (Overview / Files / Review / Browser / Terminal)
                if appState.selectedSection == .conversations && appState.showInspector {
                    InspectorPaneView()
                        .frame(minWidth: 300, idealWidth: 360, maxWidth: 520)
                }
            }
            .background(palette.canvasBg)
            .ignoresSafeArea(.container, edges: .top)
            .frame(minWidth: 1000, minHeight: 640)

            // Toast Banner
            if let toast = appState.toastMessage {
                Text(toast)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(palette.ctaFg)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(palette.ctaBg.opacity(0.92))
                    .cornerRadius(9)
                    .shadow(color: Color.black.opacity(0.22), radius: 10, y: 4)
                    .padding(.bottom, 20)
                    .transition(.opacity)
            }
        }
        .environment(\.agyPalette, palette)
        .onAppear {
            applySavedAppearance()
        }
        .onChange(of: appState.preferences.appearance) { _ in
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
                .padding(.top, 26)
                .background(palette.canvasBg)
        case .scheduledTasks:
            ScheduledTasksView()
                .padding(.top, 26)
                .background(palette.canvasBg)
        case .customizations:
            CustomizationsView()
                .padding(.top, 26)
                .background(palette.canvasBg)
        case .usageAndServer:
            UsageAndServerView()
                .padding(.top, 26)
                .background(palette.canvasBg)
        case .webHub:
            WebHubView()
                .padding(.top, 26)
                .background(palette.canvasBg)
        case .settings:
            SettingsView()
                .padding(.top, 26)
                .background(palette.canvasBg)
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
