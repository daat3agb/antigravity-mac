import SwiftUI
import AppKit

struct MarketplacePluginItem: Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let category: String
    let installTarget: String
    let iconSystemName: String
    let iconColorHex: UInt32
    let iconText: String?
}

/// Pixel-faithful Official Antigravity "Plugins" page (Screenshots 1 & 2):
/// Centered Marketplace with Featured Notion banner + 2-column category grids,
/// plus Installed tab for Plugins, MCP Servers, Skills & Rules, and Custom Agents.
struct CustomizationsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var topTab: Int = 0 // 0 = Marketplace, 1 = Installed
    @State private var installedSubTab: Int = 0 // 0 = Plugins, 1 = MCP, 2 = Skills/Rules, 3 = Agents
    @State private var searchText: String = ""
    @State private var selectedCategoryFilter: String = "All"
    @State private var showAddMCPSheet = false
    @State private var showRawMCP = false
    @State private var rawMCPDraft = ""
    @State private var pluginInstallTarget = ""
    @State private var detailPlugin: MarketplacePluginItem?
    @State private var isBusy = false

    private let catalog: [MarketplacePluginItem] = [
        // Google Workspace
        .init(id: "google-drive", name: "Google Drive", description: "Search, upload, download, and share files.", category: "Google Workspace", installTarget: "google-drive", iconSystemName: "externaldrive.fill.badge.icloud", iconColorHex: 0x34A853, iconText: nil),
        .init(id: "google-sheets", name: "Google Sheets", description: "Read, write, and format spreadsheets.", category: "Google Workspace", installTarget: "google-sheets", iconSystemName: "tablecells.fill", iconColorHex: 0x0F9D58, iconText: nil),
        .init(id: "google-docs", name: "Google Docs", description: "Read, draft, and edit docs.", category: "Google Workspace", installTarget: "google-docs", iconSystemName: "doc.text.fill", iconColorHex: 0x4285F4, iconText: nil),
        .init(id: "gmail", name: "Gmail", description: "Search, read, draft, and send emails in Gmail.", category: "Google Workspace", installTarget: "gmail", iconSystemName: "envelope.fill", iconColorHex: 0xEA4335, iconText: nil),
        .init(id: "google-slides", name: "Google Slides", description: "Read, edit, and export presentations.", category: "Google Workspace", installTarget: "google-slides", iconSystemName: "rectangle.on.rectangle.angled", iconColorHex: 0xFBBC04, iconText: nil),
        .init(id: "google-calendar", name: "Google Calendar", description: "Check availability, schedule events, and RSVP.", category: "Google Workspace", installTarget: "google-calendar", iconSystemName: "calendar", iconColorHex: 0x1A73E8, iconText: "31"),

        // Build with Google
        .init(id: "chrome-devtools", name: "Chrome DevTools", description: "Reliable automation, in-depth debugging, and live DOM inspection.", category: "Build with Google", installTarget: "chrome-devtools", iconSystemName: "globe", iconColorHex: 0x4285F4, iconText: nil),
        .init(id: "android-cli", name: "Android CLI", description: "Core tools and knowledge required to develop Android apps.", category: "Build with Google", installTarget: "android-cli", iconSystemName: "iphone", iconColorHex: 0x3DDC84, iconText: nil),
        .init(id: "gemini-api", name: "Gemini API", description: "Build applications and shell workflows with the Gemini API.", category: "Build with Google", installTarget: "gemini-api", iconSystemName: "sparkle", iconColorHex: 0x4C8DFF, iconText: nil),
        .init(id: "antigravity-sdk", name: "Google Antigravity SDK", description: "Using the Google Antigravity Python SDK to build custom agents.", category: "Build with Google", installTarget: "antigravity-sdk", iconSystemName: "chevron.up", iconColorHex: 0x3186FF, iconText: nil),
        .init(id: "modern-web", name: "Modern Web Guidance", description: "Keep your coding agent up to date with modern web best practices.", category: "Build with Google", installTarget: "modern-web-guidance", iconSystemName: "safari", iconColorHex: 0x2563EB, iconText: nil),
        .init(id: "firebase", name: "Firebase", description: "Prototype, build & run modern apps that users love.", category: "Build with Google", installTarget: "firebase", iconSystemName: "flame.fill", iconColorHex: 0xF57C00, iconText: nil),

        // Design, Creative & Media
        .init(id: "canva", name: "Canva", description: "Create, edit, review, resize, and brand-check Canva designs.", category: "Design, Creative & Media", installTarget: "canva", iconSystemName: "paintbrush.fill", iconColorHex: 0x00C4CC, iconText: "Canva"),
        .init(id: "figma", name: "Figma", description: "Turn Figma designs into production code, map tokens & specs.", category: "Design, Creative & Media", installTarget: "figma", iconSystemName: "square.stack.3d.up.fill", iconColorHex: 0xA259FF, iconText: nil),
        .init(id: "mobbin", name: "Mobbin", description: "Give your AI agent 600,000+ real app screens for UI inspiration.", category: "Design, Creative & Media", installTarget: "mobbin", iconSystemName: "rectangle.grid.2x2.fill", iconColorHex: 0x111214, iconText: "M"),
        .init(id: "invideo", name: "invideo", description: "Connect your agent to invideo's AI-native video workflows.", category: "Design, Creative & Media", installTarget: "invideo", iconSystemName: "film.fill", iconColorHex: 0xFACC15, iconText: nil),
        .init(id: "kling-ai", name: "Kling AI", description: "Create and edit images and video with Kling AI.", category: "Design, Creative & Media", installTarget: "kling-ai", iconSystemName: "wand.and.stars", iconColorHex: 0x18191C, iconText: nil)
    ]

    private let categorySubtitles: [String: String] = [
        "Google Workspace": "Connect to Google Workspace, including Docs, Sheets, Slides, Drive, Calendar, and Gmail.",
        "Build with Google": "Build on Google's developer platforms, including Android, Chrome, Gemini, and Google Cloud.",
        "Design, Creative & Media": "Design, creative, and media tools."
    ]

    private var categories: [String] {
        ["Google Workspace", "Build with Google", "Design, Creative & Media"]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header: Plugins | [Marketplace | Installed]
                HStack {
                    Text("Plugins")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                    Spacer()

                    // Official Pill Segmented Switcher
                    HStack(spacing: 2) {
                        pillTabButton(title: "Marketplace", selected: topTab == 0) { topTab = 0 }
                        pillTabButton(title: "Installed", selected: topTab == 1) {
                            topTab = 1
                            Task { await appState.refreshCustomizations() }
                        }
                    }
                    .padding(3)
                    .background(palette.surface)
                    .cornerRadius(9)
                }

                // Full-width Search Bar + Filter Icon (Matches Screenshots 1 & 2)
                HStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textMuted)
                        TextField("Search plugins...", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                        if !searchText.isEmpty {
                            Button(action: { searchText = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(palette.surface)
                    .cornerRadius(9)

                    Menu {
                        Button("All Categories") { selectedCategoryFilter = "All" }
                        Divider()
                        ForEach(categories, id: \.self) { cat in
                            Button(cat) { selectedCategoryFilter = cat }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 12))
                            .foregroundColor(selectedCategoryFilter == "All" ? palette.textSecondary : palette.accent)
                            .frame(width: 34, height: 34)
                            .background(palette.surface)
                            .cornerRadius(9)
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 34)
                }

                if topTab == 0 {
                    marketplaceBody
                } else {
                    installedBody
                }
            }
            .frame(maxWidth: 740, alignment: .leading)
            .padding(.horizontal, 36)
            .padding(.top, 28)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvasBg)
        .onAppear {
            rawMCPDraft = appState.rawMCPConfigJSON
            Task { await appState.refreshCustomizations() }
        }
        .onChange(of: appState.rawMCPConfigJSON) { newVal in
            rawMCPDraft = newVal
        }
        .sheet(isPresented: $showAddMCPSheet) {
            AddMCPServerSheet { cfg in
                Task {
                    isBusy = true
                    let r = await appState.cliService.addMCPServer(agyBinary: appState.resolvedAgyBinary, config: cfg)
                    isBusy = false
                    appState.showToast(r.exitCode == 0 ? "Added MCP: \(cfg.name)" : "Failed: \(r.stderr)")
                    await appState.refreshCustomizations()
                }
            }
        }
        .sheet(item: $detailPlugin) { item in
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    pluginIconTile(item, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(.headline)
                        Text(item.category).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                }
                Text(item.description).font(.system(size: 13))
                Text("安装命令：agy plugin install \(item.installTarget)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(6)
                HStack {
                    Spacer()
                    Button("关闭") { detailPlugin = nil }
                    Button("+ Add Plugin") {
                        let target = item.installTarget
                        detailPlugin = nil
                        installPluginTarget(target, displayName: item.name)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(20)
            .frame(width: 420)
        }
    }

    // MARK: - Marketplace View (Exact Match to Screenshots 1 & 2)

    private var marketplaceBody: some View {
        VStack(alignment: .leading, spacing: 26) {
            // Featured Notion Card (shown when not filtering)
            if searchText.trimmingCharacters(in: .whitespaces).isEmpty && selectedCategoryFilter == "All" {
                featuredNotionCard
            }

            // Categorized 2-Column Plugin Grids
            ForEach(filteredCategories, id: \.self) { category in
                let items = filteredItems(in: category)
                if !items.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(category)
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundColor(palette.textPrimary)
                            if let sub = categorySubtitles[category] {
                                Text(sub)
                                    .font(.system(size: 12))
                                    .foregroundColor(palette.textMuted)
                            }
                        }

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 6) {
                            ForEach(items) { item in
                                MarketplacePluginRow(item: item, iconView: pluginIconTile(item, size: 34)) {
                                    installPluginTarget(item.installTarget, displayName: item.name)
                                } onInspect: {
                                    detailPlugin = item
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private var featuredNotionCard: some View {
        HStack(spacing: 0) {
            // Left: Soft Periwinkle-Lavender Floating App Icons Graphic
            ZStack {
                LinearGradient(
                    gradient: Gradient(colors: palette.isDark
                        ? [Color(hex: 0x20253A), Color(hex: 0x1A1E2E)]
                        : [Color(hex: 0xDCE3FB), Color(hex: 0xEEF1FD)]
                    ),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Floating tilted white app tiles matching Screenshot 2
                HStack(spacing: 18) {
                    VStack(spacing: 18) {
                        floatingBadgeTile(icon: "flame.fill", color: Color(hex: 0xF57C00), rotation: -8)
                        floatingBadgeTile(text: "N", color: Color(hex: 0x111214), rotation: -4, highlighted: true)
                    }
                    VStack(spacing: 18) {
                        floatingBadgeTile(icon: "tablecells.fill", color: Color(hex: 0x0F9D58), rotation: 5)
                        floatingBadgeTile(icon: "circle.lefthalf.filled", color: Color(hex: 0x5E6AD2), rotation: -6)
                    }
                    VStack(spacing: 18) {
                        floatingBadgeTile(icon: "cube.fill", color: Color(hex: 0x4285F4), rotation: 7)
                        floatingBadgeTile(text: "S", color: Color(hex: 0x635BFF), rotation: -5)
                    }
                }
                .padding(18)
            }
            .frame(width: 410, height: 190)
            .clipped()

            // Right: Featured Notion Text + Buttons
            VStack(alignment: .leading, spacing: 8) {
                Text("Featured")
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)
                Text("Notion")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                Text("Connect Antigravity to your Notion workspace with the Notion MCP server, plus skills for research, documentation, meeting prep, specs, trackers...")
                    .font(.system(size: 12))
                    .foregroundColor(palette.textSecondary)
                    .lineSpacing(2.5)
                    .lineLimit(4)

                Spacer(minLength: 6)

                HStack(spacing: 8) {
                    Button(action: {
                        installPluginTarget("notion", displayName: "Notion")
                    }) {
                        Text("+ Add")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Color(hex: 0x3B72E8))
                            .cornerRadius(99)
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        detailPlugin = MarketplacePluginItem(
                            id: "notion",
                            name: "Notion",
                            description: "Connect Antigravity to your Notion workspace with the Notion MCP server, plus skills for research, documentation, meeting prep, specs, trackers.",
                            category: "Featured",
                            installTarget: "notion",
                            iconSystemName: "doc.text.fill",
                            iconColorHex: 0x111214,
                            iconText: "N"
                        )
                    }) {
                        Text("Details")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(palette.surface)
                            .cornerRadius(99)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surfaceElevated)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(palette.hairline, lineWidth: 1))
    }

    private func floatingBadgeTile(icon: String? = nil, text: String? = nil, color: Color, rotation: Double, highlighted: Bool = false) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white)
                .frame(width: 48, height: 48)
                .shadow(color: Color.black.opacity(0.08), radius: 8, y: 3)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(highlighted ? Color(hex: 0x3B72E8) : Color.clear, lineWidth: 2)
                )
            if let text = text {
                Text(text)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundColor(color)
            } else if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 20))
                    .foregroundColor(color)
            }
        }
        .rotationEffect(.degrees(rotation))
    }

    // MARK: - Installed Tab (Plugins, MCP Servers, Skills & Rules, Agents)

    private var installedBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Picker("", selection: $installedSubTab) {
                    Text("Plugins (\(appState.plugins.count))").tag(0)
                    Text("MCP Servers (\(appState.mcpServers.count))").tag(1)
                    Text("Skills & Rules (\(appState.localCustomizations.count))").tag(2)
                    Text("Agents").tag(3)
                }
                .pickerStyle(.segmented)

                Button(action: { Task { await appState.refreshCustomizations() } }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12))
                        .foregroundColor(palette.textSecondary)
                }
                .buttonStyle(.plain)
            }

            switch installedSubTab {
            case 0: installedPluginsSection
            case 1: mcpServersSection
            case 2: localSkillsSection
            default: customAgentsSection
            }
        }
    }

    private var installedPluginsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("Install plugin by name, marketplace slug, or path...", text: $pluginInstallTarget)
                    .textFieldStyle(.roundedBorder)
                Button("+ Install") {
                    let t = pluginInstallTarget.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return }
                    pluginInstallTarget = ""
                    installPluginTarget(t, displayName: t)
                }
                .buttonStyle(.borderedProminent)
                .disabled(pluginInstallTarget.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBusy)
            }

            if appState.plugins.isEmpty {
                emptyBox("No plugins installed yet. Browse the Marketplace tab or install via slug above.")
            } else {
                ForEach(appState.plugins) { plugin in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plugin.name).font(.system(size: 13, weight: .semibold)).foregroundColor(palette.textPrimary)
                            if !plugin.description.isEmpty {
                                Text(plugin.description).font(.system(size: 11.5)).foregroundColor(palette.textMuted)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { plugin.enabled },
                            set: { en in
                                Task {
                                    let r = await appState.cliService.togglePlugin(agyBinary: appState.resolvedAgyBinary, name: plugin.name, enable: en)
                                    appState.showToast(r.exitCode == 0 ? "Updated \(plugin.name)" : r.stderr)
                                    await appState.refreshCustomizations()
                                }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)

                        Button(action: {
                            Task {
                                let r = await appState.cliService.uninstallPlugin(agyBinary: appState.resolvedAgyBinary, name: plugin.name)
                                appState.showToast(r.exitCode == 0 ? "Uninstalled \(plugin.name)" : r.stderr)
                                await appState.refreshCustomizations()
                            }
                        }) {
                            Image(systemName: "trash").foregroundColor(palette.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .background(palette.surface)
                    .cornerRadius(10)
                }
            }
        }
    }

    private var mcpServersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("+ Add MCP Server") { showAddMCPSheet = true }
                    .buttonStyle(.borderedProminent)
                Toggle("Edit mcp_config.json", isOn: $showRawMCP)
                Spacer()
                Button("Reveal Config") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appState.cliService.mcpConfigFilePath)])
                }
                .controlSize(.small)
            }

            if showRawMCP {
                TextEditor(text: $rawMCPDraft)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(height: 220)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline))
                HStack {
                    Spacer()
                    Button("Save mcp_config.json") {
                        do {
                            try appState.cliService.saveRawMCPConfig(rawMCPDraft)
                            appState.showToast("Saved mcp_config.json")
                            Task { await appState.refreshCustomizations() }
                        } catch {
                            appState.showToast("Save failed: \(error.localizedDescription)")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else if appState.mcpServers.isEmpty {
                emptyBox("No MCP servers configured. Click '+ Add MCP Server' to add stdio or HTTP MCP servers.")
            } else {
                ForEach(appState.mcpServers) { srv in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(srv.name).font(.system(size: 13, weight: .semibold)).foregroundColor(palette.textPrimary)
                            Text(([srv.commandOrURL] + srv.args).joined(separator: " "))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.textMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { srv.enabled },
                            set: { en in
                                Task {
                                    let r = await appState.cliService.toggleMCPServer(agyBinary: appState.resolvedAgyBinary, name: srv.name, enable: en)
                                    appState.showToast(r.exitCode == 0 ? "Updated \(srv.name)" : r.stderr)
                                    await appState.refreshCustomizations()
                                }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)

                        Button(action: {
                            Task {
                                let r = await appState.cliService.removeMCPServer(agyBinary: appState.resolvedAgyBinary, name: srv.name)
                                appState.showToast(r.exitCode == 0 ? "Removed \(srv.name)" : r.stderr)
                                await appState.refreshCustomizations()
                            }
                        }) {
                            Image(systemName: "trash").foregroundColor(palette.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .background(palette.surface)
                    .cornerRadius(10)
                }
            }
        }
    }

    private var localSkillsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if appState.localCustomizations.isEmpty {
                emptyBox("No local Skills, Rules, or Hooks found in ~/.gemini/antigravity-cli or current project.")
            } else {
                ForEach(appState.localCustomizations) { file in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(file.name).font(.system(size: 12.5, weight: .medium)).foregroundColor(palette.textPrimary)
                            Text("\(file.category) · \(file.path)").font(.system(size: 11, design: .monospaced)).foregroundColor(palette.textMuted).lineLimit(1)
                        }
                        Spacer()
                        Button("Open") { NSWorkspace.shared.open(URL(fileURLWithPath: file.path)) }.controlSize(.small)
                    }
                    .padding(10)
                    .background(palette.surface)
                    .cornerRadius(8)
                }
            }
        }
    }

    private var customAgentsSection: some View {
        Text(appState.customAgentsOutput.isEmpty ? "No custom agents output yet." : appState.customAgentsOutput)
            .font(.system(size: 12, design: .monospaced))
            .foregroundColor(palette.textPrimary)
            .textSelection(.enabled)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface)
            .cornerRadius(9)
    }

    // MARK: - Helpers

    private func pillTabButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: selected ? .medium : .regular))
                .foregroundColor(selected ? palette.textPrimary : palette.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(selected ? palette.surfaceElevated : Color.clear)
                .cornerRadius(7)
                .shadow(color: selected ? Color.black.opacity(palette.isDark ? 0.2 : 0.05) : .clear, radius: 2, y: 1)
        }
        .buttonStyle(.plain)
    }

    private func pluginIconTile(_ item: MarketplacePluginItem, size: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24)
                .fill(Color(hex: item.iconColorHex).opacity(0.14))
                .frame(width: size, height: size)
            if let txt = item.iconText {
                Text(txt)
                    .font(.system(size: txt.count > 2 ? 9.5 : 14, weight: .bold))
                    .foregroundColor(Color(hex: item.iconColorHex))
            } else {
                Image(systemName: item.iconSystemName)
                    .font(.system(size: size * 0.48, weight: .semibold))
                    .foregroundColor(Color(hex: item.iconColorHex))
            }
        }
    }

    private func emptyBox(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5))
            .foregroundColor(palette.textMuted)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface)
            .cornerRadius(10)
    }

    private var filteredCategories: [String] {
        selectedCategoryFilter == "All" ? categories : [selectedCategoryFilter]
    }

    private func filteredItems(in category: String) -> [MarketplacePluginItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return catalog.filter { item in
            item.category == category && (q.isEmpty || item.name.lowercased().contains(q) || item.description.lowercased().contains(q))
        }
    }

    private func installPluginTarget(_ target: String, displayName: String) {
        appState.showToast("Installing \(displayName)...")
        Task {
            isBusy = true
            let r = await appState.cliService.installPlugin(agyBinary: appState.resolvedAgyBinary, target: target)
            isBusy = false
            if r.exitCode == 0 {
                appState.showToast("Installed \(displayName)")
            } else {
                appState.showToast("Install output: \(r.stderr.isEmpty ? r.stdout : r.stderr)")
            }
            await appState.refreshCustomizations()
        }
    }
}

private struct MarketplacePluginRow<IconView: View>: View {
    @Environment(\.agyPalette) var palette
    let item: MarketplacePluginItem
    let iconView: IconView
    let onAdd: () -> Void
    let onInspect: () -> Void
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 12) {
            iconView
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Text(item.description)
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(palette.textSecondary)
                    .frame(width: 26, height: 26)
                    .background(hovered ? palette.surfaceHover : Color.clear)
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
            .help("Add \(item.name)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .background(hovered ? palette.surfaceElevated : Color.clear)
        .cornerRadius(11)
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(hovered ? palette.hairline : Color.clear, lineWidth: 1)
        )
        .shadow(color: hovered ? Color.black.opacity(palette.isDark ? 0.25 : 0.04) : .clear, radius: 6, y: 2)
        .contentShape(Rectangle())
        .onHover { hovering in hovered = hovering }
        .onTapGesture { onInspect() }
    }
}

private struct AddMCPServerSheet: View {
    @Environment(\.presentationMode) var presentationMode
    let onSave: (MCPServerConfig) -> Void

    @State private var name = ""
    @State private var transportType = "stdio"
    @State private var commandOrURL = ""
    @State private var argsText = ""
    @State private var envText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add MCP Server").font(.headline)

            TextField("Name (e.g. filesystem / github)", text: $name)
                .textFieldStyle(.roundedBorder)

            Picker("Transport", selection: $transportType) {
                Text("Stdio Command").tag("stdio")
                Text("HTTP / SSE URL").tag("http")
            }
            .pickerStyle(.segmented)

            TextField(transportType == "http" ? "Server URL (https://...)" : "Executable (e.g. npx / docker / python3)", text: $commandOrURL)
                .textFieldStyle(.roundedBorder)

            if transportType == "stdio" {
                TextField("Arguments (space separated)", text: $argsText)
                    .textFieldStyle(.roundedBorder)
            }

            TextField("Environment variables (optional, KEY=VALUE,...)", text: $envText)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button("Cancel") { presentationMode.wrappedValue.dismiss() }
                Button("Add") {
                    let args = argsText.split(separator: " ").map(String.init)
                    var env: [String: String] = [:]
                    for pair in envText.split(separator: ",") {
                        let kv = pair.split(separator: "=", maxSplits: 1).map { String($0).trimmingCharacters(in: .whitespaces) }
                        if kv.count == 2 { env[kv[0]] = kv[1] }
                    }
                    let cfg = MCPServerConfig(
                        name: name.trimmingCharacters(in: .whitespaces),
                        transportType: transportType,
                        commandOrURL: commandOrURL.trimmingCharacters(in: .whitespaces),
                        args: args,
                        env: env
                    )
                    onSave(cfg)
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || commandOrURL.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
