import SwiftUI

/// Unified Powertools Hub matching the official Antigravity sidebar entry:
/// Hosts Projects, Usage & Server, and Official Web Hub in a clean tabbed surface.
struct PowertoolsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var selectedTab: Int = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("Powertools")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(palette.textPrimary)

                Spacer()

                Picker("", selection: $selectedTab) {
                    Text("Projects").tag(0)
                    Text("Usage & Server").tag(1)
                    Text("Web Hub").tag(2)
                }
                .pickerStyle(.segmented)
                .frame(width: 320)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Rectangle().fill(palette.hairline).frame(height: 1)

            Group {
                switch selectedTab {
                case 0:
                    ProjectsView()
                case 1:
                    UsageAndServerView()
                default:
                    WebHubView()
                }
            }
        }
        .background(palette.canvasBg)
        .onAppear {
            if selectedTab == 1 {
                Task { await appState.refreshUsageAndServer() }
            }
        }
    }
}
