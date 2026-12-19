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
    var isNew: Bool = false
}

/// Pixel-faithful Official Antigravity "Plugins" page (Screenshots 23–27):
/// Interactive Featured banner (Firebase / Context7 / Notion / Linear / Stripe / Google)
/// + ALL 10 official Marketplace categories in clean 2-column grids,
/// plus Installed tab for Plugins, MCP Servers, Skills & Rules, and Custom Agents.
struct CustomizationsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var topTab: Int = 0 // 0 = Marketplace, 1 = Installed
    @State private var expandPluginsSection: Bool = true
    @State private var expandSkillsSection: Bool = false
    @State private var expandAgentsSection: Bool = false
    @State private var expandMCPSection: Bool = false
    @State private var searchText: String = ""
    @State private var selectedCategoryFilter: String = "All"
    @State private var selectedFeaturedIndex: Int = 0
    @State private var showCreatePluginSheet = false
    @State private var showAddMCPSheet = false
    @State private var showRawMCP = false
    @State private var rawMCPDraft = ""
    @State private var pluginInstallTarget = ""
    @State private var detailPlugin: MarketplacePluginItem?
    @State private var isBusy = false

    private let featuredItems: [MarketplacePluginItem] = [
        .init(id: "firebase", name: "Firebase", description: "Prototype, build & run modern apps that users love with Firebase's backend, AI, and operational infrastructure.", category: "Featured", installTarget: "firebase", iconSystemName: "flame.fill", iconColorHex: 0xF57C00, iconText: nil),
        .init(id: "context7", name: "Context7", description: "Up-to-date documentation lookup. Pull version-specific library docs and code examples straight into your agent context.", category: "Featured", installTarget: "context7", iconSystemName: "curlybraces", iconColorHex: 0x059669, iconText: "7"),
        .init(id: "google-workspace", name: "Google Workspace", description: "Connect to Google Drive, Docs, Sheets, Slides, Gmail, and Calendar with official Google Workspace MCP tools.", category: "Featured", installTarget: "google-workspace", iconSystemName: "square.grid.2x2.fill", iconColorHex: 0x34A853, iconText: nil),
        .init(id: "notion", name: "Notion", description: "Connect Antigravity to your Notion workspace with the Notion MCP server, plus skills for research, documentation, and specs.", category: "Featured", installTarget: "notion", iconSystemName: "doc.text.fill", iconColorHex: 0x111214, iconText: "N"),
        .init(id: "linear", name: "Linear", description: "The product development system for teams and agents. Triage issues, plan cycles, and link pull requests.", category: "Featured", installTarget: "linear", iconSystemName: "circle.lefthalf.filled", iconColorHex: 0x5E6AD2, iconText: nil),
        .init(id: "stripe", name: "Stripe", description: "Accept payments and grow your business. Inspect customers, subscriptions, webhooks, and Stripe API docs.", category: "Featured", installTarget: "stripe", iconSystemName: "creditcard.fill", iconColorHex: 0x635BFF, iconText: "S")
    ]

    private let catalog: [MarketplacePluginItem] = [
        // 1. Google Workspace
        .init(id: "google-drive", name: "Google Drive", description: "Search, upload, download, and share files.", category: "Google Workspace", installTarget: "google-drive", iconSystemName: "externaldrive.fill.badge.icloud", iconColorHex: 0x34A853, iconText: nil),
        .init(id: "google-sheets", name: "Google Sheets", description: "Read, write, and format spreadsheets.", category: "Google Workspace", installTarget: "google-sheets", iconSystemName: "tablecells.fill", iconColorHex: 0x0F9D58, iconText: nil),
        .init(id: "google-docs", name: "Google Docs", description: "Read, draft, and edit docs.", category: "Google Workspace", installTarget: "google-docs", iconSystemName: "doc.text.fill", iconColorHex: 0x4285F4, iconText: nil),
        .init(id: "gmail", name: "Gmail", description: "Search, read, draft, and send emails in Gmail.", category: "Google Workspace", installTarget: "gmail", iconSystemName: "envelope.fill", iconColorHex: 0xEA4335, iconText: nil),
        .init(id: "google-slides", name: "Google Slides", description: "Read, edit, and export presentations.", category: "Google Workspace", installTarget: "google-slides", iconSystemName: "rectangle.on.rectangle.angled", iconColorHex: 0xFBBC04, iconText: nil),
        .init(id: "google-calendar", name: "Google Calendar", description: "Check availability, schedule events, and RSVP.", category: "Google Workspace", installTarget: "google-calendar", iconSystemName: "calendar", iconColorHex: 0x1A73E8, iconText: "31"),

        // 2. Build with Google
        .init(id: "chrome-devtools", name: "Chrome DevTools", description: "Reliable automation, in-depth debugging, and live DOM inspection.", category: "Build with Google", installTarget: "chrome-devtools", iconSystemName: "globe", iconColorHex: 0x4285F4, iconText: nil),
        .init(id: "android-cli", name: "Android CLI", description: "Core tools and knowledge required to develop Android apps.", category: "Build with Google", installTarget: "android-cli", iconSystemName: "iphone", iconColorHex: 0x3DDC84, iconText: nil),
        .init(id: "gemini-api", name: "Gemini API", description: "Build applications and shell workflows with the Gemini API.", category: "Build with Google", installTarget: "gemini-api", iconSystemName: "sparkle", iconColorHex: 0x4C8DFF, iconText: nil),
        .init(id: "antigravity-sdk", name: "Google Antigravity SDK", description: "Using the Google Antigravity Python SDK to build custom agents.", category: "Build with Google", installTarget: "antigravity-sdk", iconSystemName: "chevron.up", iconColorHex: 0x3186FF, iconText: nil),
        .init(id: "modern-web", name: "Modern Web Guidance", description: "Keep your coding agent up to date with modern web best practices.", category: "Build with Google", installTarget: "modern-web-guidance", iconSystemName: "safari", iconColorHex: 0x2563EB, iconText: nil),
        .init(id: "firebase-cat", name: "Firebase", description: "Prototype, build & run modern apps that users love.", category: "Build with Google", installTarget: "firebase", iconSystemName: "flame.fill", iconColorHex: 0xF57C00, iconText: nil),

        // 3. Design, Creative & Media
        .init(id: "canva", name: "Canva", description: "Create, edit, review, resize, and brand-check Canva designs.", category: "Design, Creative & Media", installTarget: "canva", iconSystemName: "paintbrush.fill", iconColorHex: 0x00C4CC, iconText: "Canva"),
        .init(id: "figma", name: "Figma", description: "Turn Figma designs into production code, map tokens & specs.", category: "Design, Creative & Media", installTarget: "figma", iconSystemName: "square.stack.3d.up.fill", iconColorHex: 0xA259FF, iconText: nil),
        .init(id: "mobbin", name: "Mobbin", description: "Give your AI agent 600,000+ real app screens for UI inspiration.", category: "Design, Creative & Media", installTarget: "mobbin", iconSystemName: "rectangle.grid.2x2.fill", iconColorHex: 0x111214, iconText: "M"),
        .init(id: "invideo", name: "invideo", description: "Connect your agent to invideo's AI-native video workflows.", category: "Design, Creative & Media", installTarget: "invideo", iconSystemName: "film.fill", iconColorHex: 0xEAB308, iconText: nil),
        .init(id: "kling-ai", name: "Kling AI", description: "Create and edit images with Kling Image 4.0 and video tools.", category: "Design, Creative & Media", installTarget: "kling-ai", iconSystemName: "wand.and.stars", iconColorHex: 0x18191C, iconText: nil),

        // 4. Robotics & Hardware Engineering (Screenshot 26)
        .init(id: "cad-sim", name: "CAD and Simulation", description: "Build 3D CAD models, PCBs & physics sims with precision.", category: "Robotics & Hardware Engineering", installTarget: "cad-simulation", iconSystemName: "cube.transparent", iconColorHex: 0x2563EB, iconText: nil),
        .init(id: "robotics-overview", name: "Robotics Overview", description: "Overview and routing guide for the Antigravity robotics suite.", category: "Robotics & Hardware Engineering", installTarget: "robotics-overview", iconSystemName: "cpu", iconColorHex: 0x3B82F6, iconText: nil, isNew: true),
        .init(id: "robotics-hw", name: "Robotics Hardware Design", description: "Design, verify, and build 3D-printable robot tooling and parts.", category: "Robotics & Hardware Engineering", installTarget: "robotics-hardware", iconSystemName: "wrench.and.screwdriver.fill", iconColorHex: 0xEA580C, iconText: nil, isNew: true),
        .init(id: "mujoco", name: "Robotics Simulation (MuJoCo)", description: "Build and inspect live MuJoCo Studio simulation scenes.", category: "Robotics & Hardware Engineering", installTarget: "mujoco", iconSystemName: "m.square.fill", iconColorHex: 0x1E3A5F, iconText: "M", isNew: true),
        .init(id: "hri", name: "Human-Robot Interaction", description: "Design safe, responsive human-robot interaction loops.", category: "Robotics & Hardware Engineering", installTarget: "human-robot-interaction", iconSystemName: "person.2.wave.2", iconColorHex: 0x7C3AED, iconText: nil, isNew: true),
        .init(id: "robotics-plan", name: "Robotics Planning & Control", description: "Motion planning, kinematics, and trajectory control tools.", category: "Robotics & Hardware Engineering", installTarget: "robotics-planning", iconSystemName: "point.topleft.down.curvedto.point.bottomright.up", iconColorHex: 0x0EA5E9, iconText: nil, isNew: true),

        // 5. Science (Screenshot 25)
        .init(id: "sci-lit", name: "Scientific Literature", description: "Search, synthesize, and review scientific literature & citations.", category: "Science", installTarget: "scientific-literature", iconSystemName: "book.closed", iconColorHex: 0xB45309, iconText: "Sl"),
        .init(id: "sci-overview", name: "Science Overview", description: "Antigravity for science highlights, and an overview of tools.", category: "Science", installTarget: "science-overview", iconSystemName: "atom", iconColorHex: 0x0F172A, iconText: nil),
        .init(id: "genomics", name: "Genomics", description: "AlphaGenome and major genetics databases & sequence tools.", category: "Science", installTarget: "genomics", iconSystemName: "waveform.path.ecg", iconColorHex: 0x15803D, iconText: "Gn"),
        .init(id: "struct-bio", name: "Structural Biology", description: "Tools to analyze protein sequence, structure, and folding.", category: "Science", installTarget: "structural-biology", iconSystemName: "hexagon", iconColorHex: 0x7C3AED, iconText: "Sb"),
        .init(id: "chemistry", name: "Chemistry", description: "Tools to work with molecules, their properties, and reactions.", category: "Science", installTarget: "chemistry", iconSystemName: "flask", iconColorHex: 0x2563EB, iconText: "Ch"),
        .init(id: "mass-spec", name: "Mass Spectrometry", description: "Collection of tools for tandem mass spectrometry analysis.", category: "Science", installTarget: "mass-spectrometry", iconSystemName: "chart.bar", iconColorHex: 0xDC2626, iconText: "Ms"),

        // 6. Productivity & Project Management (Screenshot 25)
        .init(id: "notion-cat", name: "Notion", description: "Connect Antigravity to your Notion workspace and pages.", category: "Productivity & Project Management", installTarget: "notion", iconSystemName: "doc.text.fill", iconColorHex: 0x111214, iconText: "N"),
        .init(id: "linear-cat", name: "Linear", description: "The product development system for teams and agents.", category: "Productivity & Project Management", installTarget: "linear", iconSystemName: "circle.lefthalf.filled", iconColorHex: 0x5E6AD2, iconText: nil),
        .init(id: "atlassian", name: "Atlassian Teamwork Graph CLI", description: "Teamwork Graph CLI is Atlassian's agent-first Jira & Confluence CLI.", category: "Productivity & Project Management", installTarget: "atlassian", iconSystemName: "circle.grid.cross.fill", iconColorHex: 0x0052CC, iconText: nil),
        .init(id: "dropbox", name: "Dropbox", description: "Connect Antigravity to Dropbox to search and inspect files.", category: "Productivity & Project Management", installTarget: "dropbox", iconSystemName: "shippingbox.fill", iconColorHex: 0x0061FF, iconText: nil),
        .init(id: "clickup", name: "ClickUp", description: "Connect Antigravity to your ClickUp workspace and tasks.", category: "Productivity & Project Management", installTarget: "clickup", iconSystemName: "chevron.up.chevron.down", iconColorHex: 0x7B68EE, iconText: nil),
        .init(id: "granola", name: "Granola", description: "The AI notepad for meetings. Connect to your meeting notes.", category: "Productivity & Project Management", installTarget: "granola", iconSystemName: "leaf.fill", iconColorHex: 0x65A30D, iconText: nil),

        // 7. Cloud Hosting & Deployment (Screenshot 24)
        .init(id: "cloudflare", name: "Cloudflare", description: "Build, deploy and manage apps on Cloudflare Workers & Pages.", category: "Cloud Hosting & Deployment", installTarget: "cloudflare", iconSystemName: "cloud.fill", iconColorHex: 0xF38020, iconText: nil),
        .init(id: "vercel", name: "Vercel", description: "Build and deploy web apps and AI agents on Vercel.", category: "Cloud Hosting & Deployment", installTarget: "vercel", iconSystemName: "triangle.fill", iconColorHex: 0x111214, iconText: nil),
        .init(id: "netlify", name: "Netlify", description: "Build and deploy on Netlify: functions, edge functions & sites.", category: "Cloud Hosting & Deployment", installTarget: "netlify", iconSystemName: "diamond.fill", iconColorHex: 0x00C7B7, iconText: nil),
        .init(id: "railway", name: "Railway", description: "Deploy, configure, monitor, and troubleshoot cloud services.", category: "Cloud Hosting & Deployment", installTarget: "railway", iconSystemName: "tram.fill", iconColorHex: 0x111214, iconText: nil),
        .init(id: "wordpress", name: "WordPress", description: "Build, publish, and manage WordPress.com and self-hosted sites.", category: "Cloud Hosting & Deployment", installTarget: "wordpress", iconSystemName: "w.circle.fill", iconColorHex: 0x21759B, iconText: "W"),
        .init(id: "wix", name: "Wix", description: "Build Wix apps and headless sites, and manage collections.", category: "Cloud Hosting & Deployment", installTarget: "wix", iconSystemName: "square.fill", iconColorHex: 0x111214, iconText: "WIX"),

        // 8. Developer Tools (Screenshot 24)
        .init(id: "supabase", name: "Supabase", description: "Official Supabase plugin for Antigravity with SQL & Auth.", category: "Developer Tools", installTarget: "supabase", iconSystemName: "bolt.fill", iconColorHex: 0x3ECF8E, iconText: nil),
        .init(id: "context7-cat", name: "Context7", description: "Up-to-date documentation lookup. Pull version-exact docs.", category: "Developer Tools", installTarget: "context7", iconSystemName: "curlybraces", iconColorHex: 0x059669, iconText: "7"),
        .init(id: "superpowers", name: "Superpowers", description: "Make your coding agent a better software engineer.", category: "Developer Tools", installTarget: "superpowers", iconSystemName: "link", iconColorHex: 0x111214, iconText: nil),
        .init(id: "unity", name: "Unity", description: "Unity's official plugin for Antigravity, with curated game tools.", category: "Developer Tools", installTarget: "unity", iconSystemName: "cube.fill", iconColorHex: 0x222C37, iconText: nil),
        .init(id: "coderabbit", name: "CodeRabbit", description: "CodeRabbit is the governance and control layer for PR reviews.", category: "Developer Tools", installTarget: "coderabbit", iconSystemName: "hare.fill", iconColorHex: 0xEA580C, iconText: nil),
        .init(id: "browserbase", name: "Browserbase", description: "Give your agent a real cloud browser: navigate, click, test.", category: "Developer Tools", installTarget: "browserbase", iconSystemName: "b.square.fill", iconColorHex: 0xDC2626, iconText: "B"),

        // 9. Business (Screenshot 23)
        .init(id: "stripe-cat", name: "Stripe", description: "Accept payments and grow your business with Stripe tools.", category: "Business", installTarget: "stripe", iconSystemName: "creditcard.fill", iconColorHex: 0x635BFF, iconText: "S"),
        .init(id: "zapier", name: "Zapier", description: "Automate workflows across 10,000+ apps directly from chat.", category: "Business", installTarget: "zapier", iconSystemName: "bolt.horizontal.fill", iconColorHex: 0xFF4F00, iconText: "zap"),
        .init(id: "semrush", name: "Semrush", description: "SEO workflows on live Semrush data: keyword research & audits.", category: "Business", installTarget: "semrush", iconSystemName: "flame", iconColorHex: 0x111214, iconText: nil),
        .init(id: "wispr-flow", name: "Wispr Flow", description: "Search and read your Wispr Flow meeting notes & dictations.", category: "Business", installTarget: "wispr-flow", iconSystemName: "waveform", iconColorHex: 0x111214, iconText: nil),
        .init(id: "databricks", name: "Databricks", description: "Databricks skills for the CLI, Apps, Lakebase, and ML.", category: "Business", installTarget: "databricks", iconSystemName: "square.stack.3d.down.right", iconColorHex: 0xFF3621, iconText: nil),
        .init(id: "bigin", name: "Bigin", description: "Manage your Bigin CRM from Antigravity: review pipelines.", category: "Business", installTarget: "bigin", iconSystemName: "chart.pie.fill", iconColorHex: 0x16A34A, iconText: nil),

        // 10. More Plugins (Screenshot 23)
        .init(id: "mumo", name: "mumo", description: "Bring Claude, GPT, Kimi & more into Antigravity workflows.", category: "More Plugins", installTarget: "mumo", iconSystemName: "circle.grid.2x2.fill", iconColorHex: 0x111214, iconText: nil),
        .init(id: "obsidian", name: "Obsidian", description: "Work with local Obsidian vaults using the Obsidian MCP.", category: "More Plugins", installTarget: "obsidian", iconSystemName: "diamond.fill", iconColorHex: 0x7C3AED, iconText: nil),
        .init(id: "n8n", name: "n8n", description: "Build, test, and manage n8n workflows and Agent nodes.", category: "More Plugins", installTarget: "n8n", iconSystemName: "point.3.connected.trianglepath.dotted", iconColorHex: 0xEA4B71, iconText: nil),
        .init(id: "adspirer", name: "Adspirer Marketing Analytics", description: "Read-only marketing analytics: report spend, campaigns & ROAS.", category: "More Plugins", installTarget: "adspirer", iconSystemName: "chart.line.uptrend.xyaxis", iconColorHex: 0x111214, iconText: "AD"),
        .init(id: "scriptivox", name: "Scriptivox", description: "Transcribe meetings, interviews, podcasts and media files.", category: "More Plugins", installTarget: "scriptivox", iconSystemName: "waveform.and.mic", iconColorHex: 0x0EA5E9, iconText: nil),
        .init(id: "why-wont-ai", name: "Why Won't AI", description: "See what GPTBot, ClaudeBot, PerplexityBot and crawlers read.", category: "More Plugins", installTarget: "why-wont-ai", iconSystemName: "questionmark.square.fill", iconColorHex: 0x15803D, iconText: "?!")
    ]

    private let categorySubtitles: [String: String] = [
        "Google Workspace": "Connect to Google Workspace, including Docs, Sheets, Slides, Drive, Calendar, and Gmail.",
        "Build with Google": "Build on Google's developer platforms, including Android, Chrome, Gemini, and Google Cloud.",
        "Design, Creative & Media": "Design, creative, and media tools.",
        "Robotics & Hardware Engineering": "Robot simulation, planning and control, human-robot interaction, and hardware engineering.",
        "Science": "Agent skills, databases, and interactive viewers for scientific research.",
        "Productivity & Project Management": "Plan work, track issues, sign documents, and manage your notes and files.",
        "Cloud Hosting & Deployment": "Deploy and host your apps, sites, and their backends.",
        "Developer Tools": "APIs, services, and tools to build, test, secure, and run your apps.",
        "Business": "Payments, CRM, accounting, data, identity, customer support, marketing, and workflow automation.",
        "More Plugins": "Explore other marketplace plugins"
    ]

    private let categories: [String] = [
        "Google Workspace",
        "Build with Google",
        "Design, Creative & Media",
        "Robotics & Hardware Engineering",
        "Science",
        "Productivity & Project Management",
        "Cloud Hosting & Deployment",
        "Developer Tools",
        "Business",
        "More Plugins"
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header: Plugins | [Marketplace | Installed]
                HStack {
                    Text("Plugins")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                    Spacer()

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

                // Full-width Search Bar (+ Filter Icon on Marketplace only, matching official Installed screenshot)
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
                    .cornerRadius(99)
                    .overlay(RoundedRectangle(cornerRadius: 99).stroke(palette.hairline, lineWidth: 1))

                    if topTab == 0 {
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
        .sheet(isPresented: $showCreatePluginSheet) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Install or Create Plugin").font(.headline)
                Text("Enter a plugin marketplace slug, GitHub repository URL, or local plugin directory path:")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                TextField("e.g. firebase, notion, or /path/to/plugin", text: $pluginInstallTarget)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Choose Folder...") {
                        if let url = NativeFilePicker.chooseDirectory(title: "Select Local Plugin Directory") {
                            pluginInstallTarget = url.path
                        }
                    }
                    Spacer()
                    Button("Cancel") { showCreatePluginSheet = false }
                    Button("Install") {
                        let t = pluginInstallTarget.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        pluginInstallTarget = ""
                        showCreatePluginSheet = false
                        installPluginTarget(t, displayName: URL(fileURLWithPath: t).lastPathComponent)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(pluginInstallTarget.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBusy)
                }
            }
            .padding(20)
            .frame(width: 440)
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
                Text("CLI command: agy plugin install \(item.installTarget)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(6)
                HStack {
                    Spacer()
                    Button("Close") { detailPlugin = nil }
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

    // MARK: - Marketplace View

    private var marketplaceBody: some View {
        VStack(alignment: .leading, spacing: 26) {
            if searchText.trimmingCharacters(in: .whitespaces).isEmpty && selectedCategoryFilter == "All" {
                featuredHeroCard
            }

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

    private var featuredHeroCard: some View {
        let current = featuredItems[min(selectedFeaturedIndex, featuredItems.count - 1)]
        return HStack(spacing: 0) {
            // Left: Soft Periwinkle-Lavender Interactive Floating App Icons (Matches Screenshot 27!)
            ZStack {
                LinearGradient(
                    gradient: Gradient(colors: palette.isDark
                        ? [Color(hex: 0x1D2234), Color(hex: 0x181B29)]
                        : [Color(hex: 0xDCE3FB), Color(hex: 0xEEF1FD)]
                    ),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                HStack(spacing: 18) {
                    VStack(spacing: 16) {
                        interactiveFeaturedTile(index: 0, icon: "flame.fill", text: nil, color: Color(hex: 0xF57C00), rotation: -6)
                        interactiveFeaturedTile(index: 3, icon: nil, text: "N", color: Color(hex: 0x111214), rotation: -4)
                    }
                    VStack(spacing: 16) {
                        interactiveFeaturedTile(index: 1, icon: nil, text: "7", color: Color(hex: 0x059669), rotation: 4)
                        interactiveFeaturedTile(index: 4, icon: "circle.lefthalf.filled", text: nil, color: Color(hex: 0x5E6AD2), rotation: -5)
                    }
                    VStack(spacing: 16) {
                        interactiveFeaturedTile(index: 2, icon: "square.grid.2x2.fill", text: nil, color: Color(hex: 0x34A853), rotation: 6)
                        interactiveFeaturedTile(index: 5, icon: nil, text: "S", color: Color(hex: 0x635BFF), rotation: -4)
                    }
                }
                .padding(18)
            }
            .frame(width: 400, height: 188)
            .clipped()

            // Right: Dynamic Featured Plugin Details
            VStack(alignment: .leading, spacing: 8) {
                Text("Featured")
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)
                Text(current.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                Text(current.description)
                    .font(.system(size: 12))
                    .foregroundColor(palette.textSecondary)
                    .lineSpacing(2.5)
                    .lineLimit(4)

                Spacer(minLength: 6)

                HStack(spacing: 8) {
                    Button(action: {
                        installPluginTarget(current.installTarget, displayName: current.name)
                    }) {
                        Text("+ Add")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(palette.accent)
                            .cornerRadius(99)
                    }
                    .buttonStyle(.plain)

                    Button(action: { detailPlugin = current }) {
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
        .frame(height: 188)
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(palette.hairline, lineWidth: 1))
    }

    private func interactiveFeaturedTile(index: Int, icon: String?, text: String?, color: Color, rotation: Double) -> some View {
        let highlighted = selectedFeaturedIndex == index
        return Button(action: {
            withAnimation(.easeInOut(duration: 0.16)) {
                selectedFeaturedIndex = index
            }
        }) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white)
                    .frame(width: highlighted ? 54 : 46, height: highlighted ? 54 : 46)
                    .shadow(color: Color.black.opacity(highlighted ? 0.14 : 0.07), radius: highlighted ? 10 : 6, y: 3)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(highlighted ? palette.accent : Color.clear, lineWidth: 2)
                    )
                if let text = text {
                    Text(text)
                        .font(.system(size: highlighted ? 21 : 18, weight: .bold, design: .serif))
                        .foregroundColor(color)
                } else if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: highlighted ? 22 : 19))
                        .foregroundColor(color)
                }
            }
            .rotationEffect(.degrees(highlighted ? 0 : rotation))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Installed Tab (Exact Match to Official Screenshot: 4 Collapsible Accordion Sections!)

    private var customAgentsCount: Int {
        let lines = appState.customAgentsOutput
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.lowercased().hasPrefix("no ") && !$0.lowercased().hasPrefix("available") }
        return lines.count
    }

    private var filteredInstalledPlugins: [AgyPluginInfo] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return appState.plugins }
        return appState.plugins.filter { $0.name.lowercased().contains(q) || $0.description.lowercased().contains(q) }
    }

    private var filteredSkills: [LocalCustomizationFile] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return appState.localCustomizations }
        return appState.localCustomizations.filter { $0.name.lowercased().contains(q) || $0.category.lowercased().contains(q) }
    }

    private var filteredMCPServers: [MCPServerConfig] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return appState.mcpServers }
        return appState.mcpServers.filter { $0.name.lowercased().contains(q) || $0.commandOrURL.lowercased().contains(q) }
    }

    private var installedBody: some View {
        VStack(alignment: .leading, spacing: 26) {
            // 1. Plugins (count) ⌄  ...  + Create
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    accordionHeader(
                        title: "Plugins",
                        count: filteredInstalledPlugins.count + 1, // +1 for Built-In Swarm
                        expanded: $expandPluginsSection
                    )
                    Spacer()
                    Button(action: { showCreatePluginSheet = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "plus").font(.system(size: 11, weight: .regular))
                            Text("Create").font(.system(size: 12.5, weight: .regular))
                        }
                        .foregroundColor(palette.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .agyHoverRow(isSelected: false, cornerRadius: 7)
                    }
                    .buttonStyle(.plain)
                }

                if expandPluginsSection {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)], spacing: 10) {
                        // Built-in Swarm tile (exact match to official Installed screenshot!)
                        if searchText.trimmingCharacters(in: .whitespaces).isEmpty || "swarm".contains(searchText.lowercased()) {
                            installedBuiltInSwarmRow
                        }

                        ForEach(filteredInstalledPlugins) { plugin in
                            InstalledPluginCardRow(
                                plugin: plugin,
                                matchedCatalog: catalog.first(where: {
                                    $0.installTarget.lowercased() == plugin.name.lowercased()
                                        || $0.name.lowercased() == plugin.name.lowercased()
                                }),
                                iconView: AnyView(installedPluginIconView(for: plugin)),
                                onToggle: {
                                    Task {
                                        let r = await appState.cliService.togglePlugin(agyBinary: appState.resolvedAgyBinary, name: plugin.name, enable: !plugin.enabled)
                                        appState.showToast(r.exitCode == 0 ? "Updated \(plugin.name)" : r.stderr)
                                        await appState.refreshCustomizations()
                                    }
                                },
                                onUninstall: {
                                    Task {
                                        let r = await appState.cliService.uninstallPlugin(agyBinary: appState.resolvedAgyBinary, name: plugin.name)
                                        appState.showToast(r.exitCode == 0 ? "Uninstalled \(plugin.name)" : r.stderr)
                                        await appState.refreshCustomizations()
                                    }
                                }
                            )
                        }
                    }
                }
            }

            // 2. Skills & Rules (count) >
            VStack(alignment: .leading, spacing: 10) {
                accordionHeader(
                    title: "Skills & Rules",
                    count: filteredSkills.count,
                    expanded: $expandSkillsSection
                )
                if expandSkillsSection {
                    localSkillsSection
                }
            }

            // 3. Custom Agents (count) >
            VStack(alignment: .leading, spacing: 10) {
                accordionHeader(
                    title: "Custom Agents",
                    count: customAgentsCount,
                    expanded: $expandAgentsSection
                )
                if expandAgentsSection {
                    customAgentsSection
                }
            }

            // 4. MCP Servers (count) >
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    accordionHeader(
                        title: "MCP Servers",
                        count: filteredMCPServers.count,
                        expanded: $expandMCPSection
                    )
                    Spacer()
                    if expandMCPSection {
                        Button(action: { showAddMCPSheet = true }) {
                            HStack(spacing: 4) {
                                Image(systemName: "plus").font(.system(size: 11))
                                Text("Add Server").font(.system(size: 12))
                            }
                            .foregroundColor(palette.textSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .agyHoverRow(isSelected: false, cornerRadius: 7)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if expandMCPSection {
                    mcpServersSection
                }
            }
        }
        .padding(.top, 4)
    }

    private func accordionHeader(title: String, count: Int, expanded: Binding<Bool>) -> some View {
        Button(action: {
            withAnimation(.easeInOut(duration: 0.15)) {
                expanded.wrappedValue.toggle()
            }
        }) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                Text("\(count)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(palette.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(palette.surface)
                    .cornerRadius(99)
                Image(systemName: expanded.wrappedValue ? "chevron.down" : "chevron.right")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(palette.textMuted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var installedBuiltInSwarmRow: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(Color(hex: 0xFEF3C7))
                    .frame(width: 36, height: 36)
                Image(systemName: "ant.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(hex: 0xD97706))
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Swarm")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                    Text("Built In")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(palette.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(palette.surface)
                        .cornerRadius(5)
                }
                Text("Unlock the power of agent swarms.")
                    .font(.system(size: 12))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Button(action: {
                appState.startChatWithPrompt("/swarm ")
            }) {
                Image(systemName: "ellipsis")
                    .rotationEffect(.degrees(90))
                    .font(.system(size: 12))
                    .foregroundColor(palette.textMuted)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("Start /swarm in a new conversation")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .agyHoverRow(isSelected: false, cornerRadius: 10)
    }

    @ViewBuilder
    private func installedPluginIconView(for plugin: AgyPluginInfo) -> some View {
        if let cat = catalog.first(where: {
            $0.installTarget.lowercased() == plugin.name.lowercased()
                || $0.name.lowercased() == plugin.name.lowercased()
        }) {
            pluginIconTile(cat, size: 36)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(palette.surface)
                    .frame(width: 36, height: 36)
                Image(systemName: "puzzlepiece.extension.fill")
                    .font(.system(size: 15))
                    .foregroundColor(plugin.enabled ? palette.accent : palette.textMuted)
            }
        }
    }

    private var mcpServersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Toggle("Edit mcp_config.json", isOn: $showRawMCP)
                    .font(.system(size: 12))
                Spacer()
                Button("Reveal Config") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appState.cliService.mcpConfigFilePath)])
                }
                .controlSize(.small)
            }

            if showRawMCP {
                TextEditor(text: $rawMCPDraft)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(height: 200)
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
            } else if filteredMCPServers.isEmpty {
                emptyBox("No MCP servers configured. Click '+ Add Server' to add stdio or HTTP MCP servers.")
            } else {
                ForEach(filteredMCPServers) { srv in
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
        VStack(alignment: .leading, spacing: 6) {
            if filteredSkills.isEmpty {
                emptyBox("No local Skills, Rules, or Hooks found in ~/.gemini/antigravity-cli or current project.")
            } else {
                ForEach(filteredSkills) { file in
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
        Text(appState.customAgentsOutput.isEmpty ? "No custom agents configured." : appState.customAgentsOutput)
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
                    .font(.system(size: txt.count > 2 ? 9 : 13, weight: .bold))
                    .foregroundColor(Color(hex: item.iconColorHex))
            } else {
                Image(systemName: item.iconSystemName)
                    .font(.system(size: size * 0.46, weight: .semibold))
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

private struct InstalledPluginCardRow: View {
    @Environment(\.agyPalette) var palette
    let plugin: AgyPluginInfo
    let matchedCatalog: MarketplacePluginItem?
    let iconView: AnyView
    let onToggle: () -> Void
    let onUninstall: () -> Void
    @State private var showMenu = false

    var body: some View {
        HStack(spacing: 12) {
            iconView

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(plugin.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(plugin.enabled ? palette.textPrimary : palette.textMuted)
                        .lineLimit(1)
                    if !plugin.enabled {
                        Text("Disabled")
                            .font(.system(size: 10))
                            .foregroundColor(palette.textMuted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(palette.surface)
                            .cornerRadius(4)
                    }
                }
                Text(plugin.description.isEmpty ? (matchedCatalog?.description ?? "Installed Antigravity plugin") : plugin.description)
                    .font(.system(size: 12))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button(action: { showMenu.toggle() }) {
                Image(systemName: "ellipsis")
                    .rotationEffect(.degrees(90))
                    .font(.system(size: 12))
                    .foregroundColor(palette.textMuted)
                    .frame(width: 24, height: 24)
                    .agyHoverRow(isSelected: showMenu, cornerRadius: 6)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showMenu, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Button(action: {
                        showMenu = false
                        onToggle()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: plugin.enabled ? "pause.circle" : "play.circle")
                                .font(.system(size: 12))
                                .foregroundColor(palette.textSecondary)
                            Text(plugin.enabled ? "Disable Plugin" : "Enable Plugin")
                                .font(.system(size: 12.5))
                                .foregroundColor(palette.textPrimary)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .agyHoverRow(isSelected: false, cornerRadius: 6)
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.vertical, 2)

                    Button(action: {
                        showMenu = false
                        onUninstall()
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundColor(palette.red)
                            Text("Uninstall")
                                .font(.system(size: 12.5))
                                .foregroundColor(palette.red)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .agyHoverRow(isSelected: false, cornerRadius: 6)
                    }
                    .buttonStyle(.plain)
                }
                .padding(6)
                .frame(width: 156)
                .background(palette.surfaceElevated)
                .environment(\.agyPalette, palette)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .agyHoverRow(isSelected: false, cornerRadius: 10)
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
                HStack(spacing: 6) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                    if item.isNew {
                        Text("New")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(palette.accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(palette.softBlueBg)
                            .cornerRadius(4)
                    }
                }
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
