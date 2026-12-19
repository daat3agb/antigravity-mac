import SwiftUI
import AppKit

/// Pixel-faithful Official Antigravity Centered Floating Settings Modal
/// Matches official Antigravity v2.42 screenshots across General, Appearance, Voice,
/// Keyboard Shortcuts, Notifications, Models & Usage, Permissions, Browser, Environments, Projects, and Account.
struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var searchQuery: String = ""
    @State private var showAllProjects: Bool = false

    private var userNameDisplay: String {
        if appState.preferences.hideNameAndEmail == true { return "User" }
        let full = NSFullUserName().trimmingCharacters(in: .whitespacesAndNewlines)
        return full.isEmpty ? NSUserName() : full
    }

    private var userEmailDisplay: String {
        if appState.preferences.hideNameAndEmail == true { return "Hidden" }
        if !appState.usageReport.accountEmail.isEmpty {
            return appState.usageReport.accountEmail
        }
        return "Google Account (agy login)"
    }

    private var userInitials: String {
        let parts = userNameDisplay.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(userNameDisplay.prefix(2)).uppercased()
    }

    var body: some View {
        ZStack {
            // Soft dimmed backdrop; click outside dismisses modal
            palette.modalBackdrop
                .ignoresSafeArea()
                .onTapGesture {
                    appState.showSettingsModal = false
                }

            // Floating Rounded Official Modal Window (~796 x 600)
            HStack(spacing: 0) {
                modalLeftSidebar
                    .frame(width: 196)
                    .background(palette.modalSidebarBg)

                Rectangle().fill(palette.hairline).frame(width: 1)

                // Right Content Area with top-right × close button
                ZStack(alignment: .topTrailing) {
                    activePaneContent
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(palette.canvasBg)

                    Button(action: { appState.showSettingsModal = false }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(palette.textSecondary)
                            .frame(width: 26, height: 26)
                            .agyHoverRow(isSelected: false, cornerRadius: 6)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.escape, modifiers: [])
                    .padding(.top, 14)
                    .padding(.trailing, 14)
                    .help("Close Settings (Esc)")
                }
            }
            .frame(maxWidth: 810, maxHeight: 610)
            .background(palette.canvasBg)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(palette.borderStrong, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(palette.isDark ? 0.55 : 0.22), radius: 28, y: 12)
            .padding(24)
        }
        .onAppear {
            appState.agySettings = appState.cliService.loadAgySettings()
        }
    }

    // MARK: - Left Sidebar Rail

    private var modalLeftSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Search Settings Input
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)
                TextField("Search settings", text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                if !searchQuery.isEmpty {
                    Button(action: { searchQuery = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(palette.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(palette.isDark ? Color.white.opacity(0.06) : Color(hex: 0xECEEF2))
            .cornerRadius(8)
            .padding(.horizontal, 10)
            .padding(.top, 12)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if matches("general appearance voice keyboard shortcuts notifications") {
                        sidebarSection("PREFERENCES") {
                            if matches("general interface layout input box application version") {
                                navItem(.general, icon: "gearshape", title: "General")
                            }
                            if matches("appearance theme contrast font size light dark color advanced") {
                                navItem(.appearance, icon: "paintpalette", title: "Appearance")
                            }
                            if matches("voice microphone dictation volume") {
                                navItem(.voice, icon: "mic", title: "Voice")
                            }
                            if matches("keyboard shortcuts hotkey keybinding") {
                                navItem(.keyboardShortcuts, icon: "keyboard", title: "Keyboard Shortcuts")
                            }
                            if matches("notifications sound alerts") {
                                navItem(.notifications, icon: "bell", title: "Notifications")
                            }
                        }
                    }

                    if matches("models usage quota credits orchestrator api permissions browser") {
                        sidebarSection("AGENT") {
                            if matches("models usage quota credits orchestrator api") {
                                navItem(.modelsUsage, icon: "sparkles", title: "Models & Usage")
                            }
                            if matches("permissions sandbox turbo review allowlist") {
                                navItem(.permissions, icon: "shield", title: "Permissions")
                            }
                            if matches("browser links download actuation") {
                                navItem(.browser, icon: "globe", title: "Browser")
                            }
                        }
                    }

                    if matches("environments remote control secrets variables") {
                        sidebarSection("SYSTEM") {
                            navItem(.environments, icon: "macwindow.on.rectangle", title: "Environments")
                        }
                    }

                    if !appState.projects.isEmpty {
                        sidebarSection("PROJECTS") {
                            let visible = showAllProjects ? appState.projects : Array(appState.projects.prefix(3))
                            ForEach(visible) { proj in
                                if matches(proj.name) {
                                    navItem(.project(proj.id), icon: "folder", title: proj.name)
                                }
                            }
                            if appState.projects.count > 3 {
                                Button(action: { showAllProjects.toggle() }) {
                                    Text(showAllProjects ? "Show Less" : "Show All")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(palette.textMuted)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    sidebarSection("NOT IN PROJECT") {
                        navItem(.conversations, icon: nil, title: "Conversations")
                        Button(action: {
                            if let url = URL(string: "https://github.com/daat3agb/antigravity-mac/issues") {
                                NSWorkspace.shared.open(url)
                            }
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: "text.bubble")
                                    .font(.system(size: 12))
                                    .foregroundColor(palette.textSecondary)
                                    .frame(width: 16)
                                Text("Give Feedback")
                                    .font(.system(size: 12.5))
                                    .foregroundColor(palette.textPrimary)
                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .agyHoverRow(isSelected: false, cornerRadius: 7)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 12)
            }

            Rectangle().fill(palette.hairline).frame(height: 1)

            // Bottom User Profile Footer -> opens Account pane
            Button(action: { appState.activeSettingsTab = .account }) {
                HStack(spacing: 9) {
                    ZStack {
                        Circle()
                            .fill(Color(hex: 0x8E24AA))
                            .frame(width: 28, height: 28)
                        Text(userInitials)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(userNameDisplay)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                            .lineLimit(1)
                        Text(userEmailDisplay)
                            .font(.system(size: 10.5))
                            .foregroundColor(palette.textMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .agyHoverRow(isSelected: appState.activeSettingsTab == .account, cornerRadius: 0)
            }
            .buttonStyle(.plain)
        }
    }

    private func matches(_ keywords: String) -> Bool {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return true }
        return keywords.lowercased().contains(q)
    }

    private func sidebarSection<Content: View>(_ header: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(header)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(palette.textMuted)
                .tracking(0.5)
                .padding(.horizontal, 10)
                .padding(.bottom, 3)
            content()
        }
    }

    private func navItem(_ tab: SettingsModalTab, icon: String?, title: String) -> some View {
        let selected = appState.activeSettingsTab == tab
        return Button(action: {
            appState.activeSettingsTab = tab
            if tab == .modelsUsage || tab == .environments || tab == .account {
                Task { await appState.refreshUsageAndServer() }
            }
        }) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 12))
                        .foregroundColor(selected ? palette.textPrimary : palette.textSecondary)
                        .frame(width: 16)
                }
                Text(title)
                    .font(.system(size: 12.5, weight: selected ? .medium : .regular))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .agyHoverRow(isSelected: selected, cornerRadius: 7)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Active Pane Router

    @ViewBuilder
    private var activePaneContent: some View {
        switch appState.activeSettingsTab {
        case .general:
            SettingsGeneralPane()
        case .appearance:
            SettingsAppearancePane()
        case .voice:
            SettingsVoicePane()
        case .keyboardShortcuts:
            SettingsShortcutsPane()
        case .notifications:
            SettingsNotificationsPane()
        case .modelsUsage:
            SettingsModelsUsagePane()
        case .permissions:
            SettingsPermissionsPane()
        case .browser:
            SettingsBrowserPane()
        case .environments:
            SettingsEnvironmentsPane()
        case .conversations:
            SettingsConversationsPane()
        case .account:
            SettingsAccountPane()
        case .project(let pid):
            SettingsProjectPane(projectId: pid)
        }
    }
}

// MARK: - Shared Official Settings Modal Primitives

struct SettingsPaneContainer<Content: View>: View {
    @Environment(\.agyPalette) var palette
    let title: String
    let subtitle: String
    var showRefresh: Bool = false
    var onRefresh: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                        if showRefresh, let onRefresh = onRefresh {
                            Button(action: onRefresh) {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 12))
                                    .foregroundColor(palette.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .help("Refresh")
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundColor(palette.textMuted)
                }
                .padding(.trailing, 28)

                content()
            }
            .padding(.horizontal, 34)
            .padding(.top, 26)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SettingsSectionGroup<Content: View>: View {
    @Environment(\.agyPalette) var palette
    let title: String
    var subtitle: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                if let sub = subtitle {
                    Text(sub)
                        .font(.system(size: 11.5))
                        .foregroundColor(palette.textMuted)
                }
            }

            VStack(spacing: 0) {
                content()
            }
            .background(palette.surfaceElevated)
            .cornerRadius(10)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
        }
    }
}

struct SettingsRowBlock<Accessory: View>: View {
    @Environment(\.agyPalette) var palette
    let title: String
    let subtitle: String?
    var showDivider: Bool = false
    @ViewBuilder let accessory: () -> Accessory

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2.5) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                    if let subtitle = subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 11.5))
                            .foregroundColor(palette.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 10)
                accessory()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            if showDivider {
                Rectangle()
                    .fill(palette.hairline)
                    .frame(height: 1)
                    .padding(.leading, 14)
            }
        }
    }
}

struct SettingsSegmentedPill: View {
    @Environment(\.agyPalette) var palette
    let options: [(id: String, label: String)]
    let selected: String
    let onSelect: (String) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.id) { opt in
                let isSel = selected == opt.id
                Button(action: { onSelect(opt.id) }) {
                    Text(opt.label)
                        .font(.system(size: 11.5, weight: isSel ? .medium : .regular))
                        .foregroundColor(isSel ? palette.textPrimary : palette.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .background(isSel ? palette.surfaceElevated : Color.clear)
                        .cornerRadius(6)
                        .shadow(color: isSel ? Color.black.opacity(palette.isDark ? 0.25 : 0.06) : .clear, radius: 1.5, y: 0.5)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(palette.surface)
        .cornerRadius(8)
    }
}

// MARK: - 1. General Pane (Screenshot 20)

struct SettingsGeneralPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette

    var body: some View {
        SettingsPaneContainer(
            title: "General",
            subtitle: "Configure your interface layout, chat input, application behavior, and workspace defaults."
        ) {
            // Interface Layout 2-Card Selector
            VStack(alignment: .leading, spacing: 8) {
                Text("Interface Layout")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(palette.textPrimary)

                HStack(spacing: 12) {
                    layoutCard(
                        mode: .knowledgeWork,
                        icon: "briefcase",
                        title: "Knowledge Work",
                        description: "Simplified interface for research, writing, and everyday tasks."
                    )
                    layoutCard(
                        mode: .softwareEngineering,
                        icon: "wrench.and.screwdriver",
                        title: "Software Engineering",
                        description: "Full interface for coding, developer tools, and managing agents."
                    )
                }
            }

            // Input Box
            SettingsSectionGroup(title: "Input Box") {
                SettingsRowBlock(
                    title: "Queued messages",
                    subtitle: "Configure when follow-up messages are sent.",
                    showDivider: true
                ) {
                    SettingsSegmentedPill(
                        options: [("queue", "Queue"), ("immediate", "Send Immediately")],
                        selected: appState.preferences.queuedMessagesMode ?? "queue"
                    ) { val in
                        appState.preferences.queuedMessagesMode = val
                        appState.savePersistedState()
                    }
                }

                SettingsRowBlock(
                    title: "Send message",
                    subtitle: "Choose which key sends a message in the chat composer."
                ) {
                    SettingsSegmentedPill(
                        options: [("enter", "Enter"), ("cmdEnter", "Cmd+Enter")],
                        selected: appState.preferences.sendWithReturn ? "enter" : "cmdEnter"
                    ) { val in
                        appState.preferences.sendWithReturn = (val == "enter")
                        appState.savePersistedState()
                    }
                }
            }

            // Application
            SettingsSectionGroup(title: "Application") {
                SettingsRowBlock(
                    title: "Prevent sleep",
                    subtitle: "Prevent the computer from sleeping while the app is running.",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.preventSleep ?? true },
                        set: { appState.preferences.preventSleep = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                SettingsRowBlock(
                    title: "Keep in menu bar",
                    subtitle: "Keep the app accessible from the menu bar and running in the background when all windows are closed.",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.keepInMenuBar ?? true },
                        set: { appState.preferences.keepInMenuBar = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                SettingsRowBlock(
                    title: "Automatic check for updates",
                    subtitle: "Automatically check for newer AntigravityMac builds on GitHub."
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.autoCheckUpdates ?? true },
                        set: { appState.preferences.autoCheckUpdates = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }

            // Version
            SettingsSectionGroup(title: "Version") {
                SettingsRowBlock(title: "App version", subtitle: appState.isUsingBundledCLI ? "All-in-One macOS 12 Bundle (agy CLI embedded)" : appState.resolvedAgyBinary) {
                    Text("2.4.4")
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundColor(palette.textSecondary)
                }
            }
        }
    }

    private func layoutCard(mode: InterfaceLayoutMode, icon: String, title: String, description: String) -> some View {
        let selected = appState.preferences.layoutMode == mode
        return Button(action: { appState.setLayoutMode(mode) }) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundColor(selected ? palette.accent : palette.textSecondary)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(palette.textPrimary)
                Text(description)
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? palette.softBlueBg : palette.surfaceElevated)
            .cornerRadius(10)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(selected ? palette.accent : palette.hairline, lineWidth: selected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 2. Appearance Pane (Screenshots 18 & 19 + Advanced Engine & settings.json)

struct SettingsAppearancePane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var showAdvanced = false
    @State private var rawJSONDraft = ""

    var body: some View {
        SettingsPaneContainer(
            title: "Appearance",
            subtitle: "Configure the agent's visual theme and display preferences."
        ) {
            SettingsSectionGroup(title: "Chat") {
                SettingsRowBlock(
                    title: "Conversation steps",
                    subtitle: "Choose how much detail is shown during a conversation."
                ) {
                    SettingsSegmentedPill(
                        options: [("default", "Default"), ("verbose", "Verbose")],
                        selected: appState.preferences.conversationStepsMode ?? "default"
                    ) { val in
                        appState.preferences.conversationStepsMode = val
                        appState.savePersistedState()
                    }
                }
            }

            SettingsSectionGroup(title: "Appearance") {
                SettingsRowBlock(title: "Theme", subtitle: nil, showDivider: true) {
                    HStack(spacing: 2) {
                        themeIconPill(value: "system", icon: "desktopcomputer")
                        themeIconPill(value: "light", icon: "sun.max")
                        themeIconPill(value: "dark", icon: "moon")
                    }
                    .padding(2.5)
                    .background(palette.surface)
                    .cornerRadius(8)
                }

                SettingsRowBlock(title: "Contrast", subtitle: nil, showDivider: true) {
                    SettingsSegmentedPill(
                        options: [("default", "Default"), ("strong", "Strong")],
                        selected: appState.preferences.contrastMode ?? "default"
                    ) { val in
                        appState.preferences.contrastMode = val
                        appState.savePersistedState()
                    }
                }

                SettingsRowBlock(title: "Font", subtitle: nil, showDivider: true) {
                    Menu {
                        ForEach(["Google Sans", "SF Pro", "Inter", "SF Mono"], id: \.self) { f in
                            Button(f) {
                                appState.preferences.fontFamily = f
                                appState.savePersistedState()
                            }
                        }
                    } label: {
                        dropdownPill(appState.preferences.fontFamily ?? "Google Sans")
                    }
                    .menuStyle(.borderlessButton)
                }

                SettingsRowBlock(title: "Font size", subtitle: nil, showDivider: true) {
                    Menu {
                        ForEach([12.0, 13.0, 14.0, 15.0, 16.0], id: \.self) { sz in
                            Button("\(Int(sz))px") {
                                appState.preferences.fontSize = sz
                                appState.savePersistedState()
                            }
                        }
                    } label: {
                        dropdownPill("\(Int(appState.preferences.fontSize))px")
                    }
                    .menuStyle(.borderlessButton)
                }

                SettingsRowBlock(
                    title: "Seasonal touches",
                    subtitle: "Small holiday details through Jan 1"
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.seasonalTouches ?? false },
                        set: { appState.preferences.seasonalTouches = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }

            SettingsSectionGroup(title: "Light Theme") {
                SettingsRowBlock(title: "Preset", subtitle: nil, showDivider: true) { dropdownPill("Default Light") }
                SettingsRowBlock(title: "Background", subtitle: nil, showDivider: true) { hexSwatch(hex: 0xFFFFFF, label: "#FFFFFF") }
                SettingsRowBlock(title: "Foreground", subtitle: nil, showDivider: true) { hexSwatch(hex: 0x0A0A0C, label: "#0A0A0C") }
                SettingsRowBlock(title: "Accent", subtitle: nil) { hexSwatch(hex: 0x2F75C3, label: "#2F75C3") }
            }

            SettingsSectionGroup(title: "Dark Theme") {
                SettingsRowBlock(title: "Preset", subtitle: nil, showDivider: true) { dropdownPill("Default Dark") }
                SettingsRowBlock(title: "Background", subtitle: nil, showDivider: true) { hexSwatch(hex: 0x070708, label: "#070708") }
                SettingsRowBlock(title: "Foreground", subtitle: nil, showDivider: true) { hexSwatch(hex: 0xFFFFFF, label: "#FFFFFF") }
                SettingsRowBlock(title: "Accent", subtitle: nil) { hexSwatch(hex: 0x2F71E3, label: "#2F71E3") }
            }

            // Expandable Advanced Settings (Engine Mode, Bundled CLI, Raw settings.json)
            VStack(alignment: .leading, spacing: 10) {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showAdvanced.toggle()
                        if showAdvanced { rawJSONDraft = appState.agySettings.rawJSON }
                    }
                }) {
                    HStack(spacing: 4) {
                        Text("Advanced Settings")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(palette.textSecondary)
                        Image(systemName: showAdvanced ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10))
                            .foregroundColor(palette.textMuted)
                    }
                }
                .buttonStyle(.plain)

                if showAdvanced {
                    SettingsSectionGroup(title: "CLI Engine & settings.json") {
                        SettingsRowBlock(title: "Communication Engine", subtitle: appState.preferences.engineMode.description, showDivider: true) {
                            SettingsSegmentedPill(
                                options: [("acp", "ACP"), ("stream-json", "Stream JSON")],
                                selected: appState.preferences.engineMode.rawValue
                            ) { val in
                                if let em = EngineMode(rawValue: val) {
                                    appState.preferences.engineMode = em
                                    appState.savePersistedState()
                                }
                            }
                        }

                        SettingsRowBlock(
                            title: "Bundled agy CLI",
                            subtitle: appState.isUsingBundledCLI ? "Using embedded All-in-One agy binary" : appState.resolvedAgyBinary,
                            showDivider: true
                        ) {
                            HStack(spacing: 6) {
                                Button("Install to Terminal") {
                                    appState.installBundledCLIToShellPath()
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11.5, weight: .medium))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.surface)
                                .cornerRadius(7)
                            }
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("~/.gemini/antigravity-cli/settings.json")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(palette.textMuted)
                                Spacer()
                                Button("Reveal in Finder") {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appState.cliService.settingsFilePath)])
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11))
                                .foregroundColor(palette.accent)
                            }

                            TextEditor(text: $rawJSONDraft)
                                .font(.system(size: 11.5, design: .monospaced))
                                .frame(height: 120)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(palette.hairline))

                            HStack {
                                Spacer()
                                Button("Save settings.json") {
                                    do {
                                        try appState.cliService.saveAgySettingsRawJSON(rawJSONDraft)
                                        appState.agySettings = appState.cliService.loadAgySettings()
                                        appState.showToast("Saved settings.json")
                                    } catch {
                                        appState.showToast("Failed: \(error.localizedDescription)")
                                    }
                                }
                                .buttonStyle(.plain)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(palette.accent)
                                .cornerRadius(7)
                            }
                        }
                        .padding(14)
                    }
                }
            }
        }
    }

    private func themeIconPill(value: String, icon: String) -> some View {
        let isSel = appState.preferences.appearance == value
        return Button(action: {
            appState.preferences.appearance = value
            appState.savePersistedState()
        }) {
            Image(systemName: icon)
                .font(.system(size: 11.5))
                .foregroundColor(isSel ? palette.textPrimary : palette.textSecondary)
                .frame(width: 28, height: 22)
                .background(isSel ? palette.surfaceElevated : Color.clear)
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    private func dropdownPill(_ text: String) -> some View {
        HStack(spacing: 6) {
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(palette.textPrimary)
            Image(systemName: "chevron.down")
                .font(.system(size: 9))
                .foregroundColor(palette.textMuted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(palette.surface)
        .cornerRadius(7)
    }

    private func hexSwatch(hex: UInt32, label: String) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(hex: hex))
                .frame(width: 14, height: 14)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(palette.borderStrong, lineWidth: 1))
            Text(label)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundColor(palette.textPrimary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(palette.surface)
        .cornerRadius(7)
    }
}

// MARK: - 3. Voice Pane (Screenshot 17)

struct SettingsVoicePane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var selectedVoice = "macOS Speech"
    @State private var selectedMic = "System default"

    var body: some View {
        SettingsPaneContainer(
            title: "Voice",
            subtitle: "Configure voice mode and speech dictation preferences."
        ) {
            SettingsSectionGroup(title: "Voice mode") {
                SettingsRowBlock(
                    title: "Voice",
                    subtitle: "The voice used in Voice mode. Powered by Gemini Live & macOS Speech.",
                    showDivider: true
                ) {
                    HStack(spacing: 8) {
                        Text(selectedVoice)
                            .font(.system(size: 12))
                            .foregroundColor(palette.textMuted)
                        Menu {
                            Button("macOS Speech (Default)") { selectedVoice = "macOS Speech" }
                            Button("Gemini Live (Puck)") { selectedVoice = "Puck" }
                            Button("Gemini Live (Charon)") { selectedVoice = "Charon" }
                            Button("Gemini Live (Kore)") { selectedVoice = "Kore" }
                        } label: {
                            Text("Change")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(palette.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.surface)
                                .cornerRadius(7)
                        }
                        .menuStyle(.borderlessButton)
                    }
                }

                SettingsRowBlock(
                    title: "Microphone",
                    subtitle: "Input device for voice mode and dictation.",
                    showDivider: true
                ) {
                    Menu {
                        Button("System default") { selectedMic = "System default" }
                        Button("MacBook Built-in Microphone") { selectedMic = "Built-in Microphone" }
                    } label: {
                        HStack(spacing: 6) {
                            Text(selectedMic).font(.system(size: 12)).foregroundColor(palette.textPrimary)
                            Image(systemName: "chevron.down").font(.system(size: 9)).foregroundColor(palette.textMuted)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.surface)
                        .cornerRadius(7)
                    }
                    .menuStyle(.borderlessButton)
                }

                SettingsRowBlock(
                    title: "Volume",
                    subtitle: "How loud Antigravity's voice is."
                ) {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { appState.preferences.voiceVolume ?? 100 },
                                set: { appState.preferences.voiceVolume = $0; appState.savePersistedState() }
                            ),
                            in: 0...100,
                            step: 5
                        )
                        .frame(width: 120)
                        Text("\(Int(appState.preferences.voiceVolume ?? 100))%")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(palette.textPrimary)
                            .frame(width: 38, alignment: .trailing)
                    }
                }
            }
        }
    }
}

// MARK: - 4. Keyboard Shortcuts Pane (Screenshots 2, 6, 16)

struct SettingsShortcutsPane: View {
    @Environment(\.agyPalette) var palette
    @State private var query: String = ""

    private struct ShortcutDef: Identifiable {
        let id = UUID()
        let category: String
        let action: String
        let keys: String
    }

    private let shortcuts: [ShortcutDef] = [
        .init(category: "Navigation", action: "Open Conversation Picker", keys: "⌘ + K"),
        .init(category: "Navigation", action: "New Conversation", keys: "⌘ + N"),
        .init(category: "Navigation", action: "New Git Worktree Thread", keys: "⇧ + ⌘ + N"),
        .init(category: "Navigation", action: "Open Settings", keys: "⌘ + ,"),
        .init(category: "Navigation", action: "Switch Conversation 1–9", keys: "⌘ + 1..9"),
        .init(category: "Navigation", action: "Close Window", keys: "⌘ + W"),
        .init(category: "Conversation", action: "Send Prompt", keys: "Enter"),
        .init(category: "Conversation", action: "Insert Newline", keys: "⇧ + Enter"),
        .init(category: "Conversation", action: "Slash Commands", keys: "/"),
        .init(category: "Conversation", action: "Mention Workspace File", keys: "@"),
        .init(category: "Layout Controls", action: "Toggle Sidebar", keys: "⌘ + B"),
        .init(category: "Layout Controls", action: "Toggle Side Panel", keys: "⌘ + \\"),
        .init(category: "Layout Controls", action: "Toggle Terminal", keys: "⌘ + J")
    ]

    private var categories: [String] { ["Navigation", "Conversation", "Layout Controls"] }

    var body: some View {
        SettingsPaneContainer(
            title: "Shortcuts",
            subtitle: "Keyboard shortcuts for quick navigation and control."
        ) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(palette.textMuted)
                TextField("Search shortcuts...", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(palette.surface)
            .cornerRadius(8)

            ForEach(categories, id: \.self) { cat in
                let filtered = shortcuts.filter {
                    $0.category == cat && (query.isEmpty || $0.action.lowercased().contains(query.lowercased()) || $0.keys.lowercased().contains(query.lowercased()))
                }
                if !filtered.isEmpty {
                    SettingsSectionGroup(title: cat) {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { index, item in
                            SettingsRowBlock(title: item.action, subtitle: nil, showDivider: index < filtered.count - 1) {
                                Text(item.keys)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundColor(palette.textSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(palette.surface)
                                    .cornerRadius(6)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(palette.hairline, lineWidth: 1))
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 5. Notifications Pane (Screenshot 1)

struct SettingsNotificationsPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette

    var body: some View {
        SettingsPaneContainer(
            title: "Notifications",
            subtitle: "Manage your notification preferences."
        ) {
            SettingsSectionGroup(title: "General") {
                SettingsRowBlock(
                    title: "Enable notifications for agent",
                    subtitle: "Show system notifications when your action is needed or the agent finishes."
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.notifyOnCompletion },
                        set: { appState.preferences.notifyOnCompletion = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }

            SettingsSectionGroup(title: "Sound") {
                SettingsRowBlock(
                    title: "Enable sounds for agent",
                    subtitle: "Play a sound when your action is needed or the agent finishes.",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.soundForAgent ?? false },
                        set: { appState.preferences.soundForAgent = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                SettingsRowBlock(
                    title: "Volume",
                    subtitle: "Set the volume of agent sounds."
                ) {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { appState.preferences.soundVolume ?? 100 },
                                set: { appState.preferences.soundVolume = $0; appState.savePersistedState() }
                            ),
                            in: 0...100,
                            step: 5
                        )
                        .frame(width: 120)
                        Text("\(Int(appState.preferences.soundVolume ?? 100))%")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(palette.textPrimary)
                            .frame(width: 38, alignment: .trailing)
                    }
                }
            }

            SettingsSectionGroup(title: "Notifications") {
                SettingsRowBlock(
                    title: "Notification settings",
                    subtitle: "To modify notification settings, open your operating system's system preferences."
                ) {
                    Button("Open System Preferences") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.surface)
                    .cornerRadius(7)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(palette.hairline, lineWidth: 1))
                }
            }
        }
    }
}
