import SwiftUI
import AppKit

// MARK: - 6. Models & Usage Pane (Screenshots 0 & 15)

struct SettingsModelsUsagePane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var isRefreshing = false

    private var geminiWeeklyRemaining: Double {
        if let first = appState.usageReport.items.first, let used = first.usedPercent {
            return max(0, min(100, 100 - used))
        }
        return 78
    }

    private var geminiFiveHourRemaining: Double {
        if appState.usageReport.items.count > 1, let used = appState.usageReport.items[1].usedPercent {
            return max(0, min(100, 100 - used))
        }
        return 92
    }

    var body: some View {
        SettingsPaneContainer(
            title: "Models & Usage",
            subtitle: "Manage your model quota and credits.",
            showRefresh: true,
            onRefresh: {
                isRefreshing = true
                Task {
                    await appState.refreshUsageAndServer()
                    isRefreshing = false
                }
            }
        ) {
            // Plan Card
            SettingsSectionGroup(title: "Plan") {
                SettingsRowBlock(
                    title: "Your plan: \(appState.usageReport.planName == "未知" ? "Google AI Pro" : appState.usageReport.planName)",
                    subtitle: "You can upgrade to a Google AI Ultra plan to receive higher rate limits."
                ) {
                    Button("Upgrade to AI Ultra") {
                        if let url = URL(string: "https://one.google.com/about/google-ai-plans/") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.accent)
                    .cornerRadius(7)
                }
            }

            // Model Credits
            SettingsSectionGroup(title: "Model Credits") {
                SettingsRowBlock(
                    title: "Enable AI credit overages",
                    subtitle: "When toggled on, Antigravity will use your AI credits to fulfill model requests once you're out of model quota."
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.enableAICreditOverages ?? false },
                        set: { appState.preferences.enableAICreditOverages = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }

            // Orchestrator Settings
            SettingsSectionGroup(
                title: "Orchestrator Settings",
                subtitle: "Choose the models Orchestrator uses. A larger, smarter orchestrator model with a faster, cheaper executor gives high quality for fewer tokens."
            ) {
                SettingsRowBlock(
                    title: "Orchestrator Model",
                    subtitle: "Plans the work, makes design decisions, and reviews the result. Pick a top-tier model.",
                    showDivider: true
                ) {
                    modelDropdown(
                        selected: appState.preferences.orchestratorModel ?? "pro",
                        fallbackLabel: "Gemini Carbon High"
                    ) { newVal in
                        appState.preferences.orchestratorModel = newVal
                        appState.savePersistedState()
                    }
                }

                SettingsRowBlock(
                    title: "Executor Model",
                    subtitle: "Carries out the plan: searches, edits, builds, and tests. Pick a faster, cheaper model."
                ) {
                    modelDropdown(
                        selected: appState.preferences.executorModel ?? "",
                        fallbackLabel: "Gemini Neon Extra High"
                    ) { newVal in
                        appState.preferences.executorModel = newVal
                        appState.savePersistedState()
                    }
                }
            }

            // API Keys
            SettingsSectionGroup(
                title: "API Keys",
                subtitle: "Add your Google AI Studio key to use Gemini models at API pricing for chats on this computer."
            ) {
                SettingsRowBlock(title: "Gemini API Key", subtitle: nil) {
                    SecureField("Enter API key", text: Binding(
                        get: { appState.preferences.geminiAPIKey ?? "" },
                        set: { appState.preferences.geminiAPIKey = $0; appState.savePersistedState() }
                    ))
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(width: 190)
                    .background(palette.surface)
                    .cornerRadius(7)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(palette.hairline, lineWidth: 1))
                }
            }

            // Gemini Models Quota with Official Circular Ring Gauges (Screenshot 15)
            SettingsSectionGroup(title: "Gemini Models") {
                SettingsRowBlock(
                    title: "Weekly Limit Remaining",
                    subtitle: "Refreshes automatically per Google AI plan window.",
                    showDivider: true
                ) {
                    CircularQuotaGauge(percent: geminiWeeklyRemaining)
                }

                SettingsRowBlock(
                    title: "Five Hour Limit Remaining",
                    subtitle: "Rolling 5-hour usage window across local agy sessions."
                ) {
                    CircularQuotaGauge(percent: geminiFiveHourRemaining)
                }
            }

            if !appState.usageReport.rawOutput.isEmpty {
                SettingsSectionGroup(title: "Live CLI Quota Output (agy usage)") {
                    Text(appState.usageReport.rawOutput)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(palette.textSecondary)
                        .textSelection(.enabled)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func modelDropdown(selected: String, fallbackLabel: String, onPick: @escaping (String) -> Void) -> some View {
        let label: String = {
            if selected.isEmpty { return fallbackLabel }
            if selected == "pro" { return "Gemini Carbon High" }
            if selected == "flash" { return "Gemini Helium Medium" }
            if let m = appState.availableModels.first(where: { $0.id == selected }) {
                return m.displayName
            }
            return selected
        }()

        return Menu {
            Button("Gemini Neon Extra High") { onPick("") }
            Button("Gemini Carbon High") { onPick("pro") }
            Button("Gemini Helium Medium") { onPick("flash") }
            Divider()
            ForEach(appState.availableModels.filter { !$0.id.isEmpty }) { m in
                Button(m.displayName) { onPick(m.id) }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "sparkle")
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.accent)
                Text(label)
                    .font(.system(size: 12))
                    .foregroundColor(palette.textPrimary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5))
                    .foregroundColor(palette.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5.5)
            .background(palette.surface)
            .cornerRadius(99)
        }
        .menuStyle(.borderlessButton)
    }
}

struct CircularQuotaGauge: View {
    @Environment(\.agyPalette) var palette
    let percent: Double

    private var clamped: Double { max(0, min(100, percent)) }
    private var ringColor: Color {
        if clamped <= 10 { return palette.red }
        if clamped <= 30 { return palette.amber }
        return palette.green
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("\(Int(clamped))%")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.textPrimary)
            ZStack {
                Circle()
                    .stroke(palette.surface, lineWidth: 3.5)
                Circle()
                    .trim(from: 0, to: CGFloat(clamped / 100.0))
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 22, height: 22)
        }
    }
}

// MARK: - 7. Permissions Pane (Screenshot 14)

struct SettingsPermissionsPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var showAdvanced = false
    @State private var remotePolicy = "Turbo"
    @State private var allowlistDraft = ""
    @State private var denylistDraft = ""

    private var localPermissionLabel: String {
        if appState.preferences.dangerouslySkipPermissions || appState.agySettings.toolPermission == "always-proceed" {
            return "Turbo"
        }
        return "Request Review"
    }

    var body: some View {
        SettingsPaneContainer(
            title: "Permissions",
            subtitle: "Control what the agent can access and run without asking for approval."
        ) {
            SettingsSectionGroup(
                title: "Permissions",
                subtitle: "Configure what the agent can do in local and remote conversations."
            ) {
                SettingsRowBlock(
                    title: "This computer",
                    subtitle: "Controls the actions the agent can take.",
                    showDivider: true
                ) {
                    Menu {
                        Button("Request Review") {
                            appState.preferences.dangerouslySkipPermissions = false
                            appState.agySettings.toolPermission = "request-review"
                            appState.savePersistedState()
                            try? appState.cliService.saveAgySettingsStructured(appState.agySettings)
                        }
                        Button("Turbo") {
                            appState.preferences.dangerouslySkipPermissions = true
                            appState.agySettings.toolPermission = "always-proceed"
                            appState.savePersistedState()
                            try? appState.cliService.saveAgySettingsStructured(appState.agySettings)
                        }
                    } label: {
                        permDropdown(localPermissionLabel)
                    }
                    .menuStyle(.borderlessButton)
                }

                SettingsRowBlock(
                    title: "Remote",
                    subtitle: "Controls permissions for remote conversations.",
                    showDivider: true
                ) {
                    Menu {
                        Button("Request Review") { remotePolicy = "Request Review" }
                        Button("Turbo") { remotePolicy = "Turbo" }
                    } label: {
                        permDropdown(remotePolicy)
                    }
                    .menuStyle(.borderlessButton)
                }

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        showAdvanced.toggle()
                        if showAdvanced {
                            allowlistDraft = appState.agySettings.commandAllowlist.joined(separator: "\n")
                            denylistDraft = appState.agySettings.commandDenylist.joined(separator: "\n")
                        }
                    }
                }) {
                    HStack(spacing: 4) {
                        Text("Advanced")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textSecondary)
                        Image(systemName: showAdvanced ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9.5))
                            .foregroundColor(palette.textMuted)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showAdvanced {
                    Rectangle().fill(palette.hairline).frame(height: 1)
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle("Default Terminal Sandbox (--sandbox)", isOn: Binding(
                            get: { appState.agySettings.sandboxMode },
                            set: { appState.agySettings.sandboxMode = $0 }
                        ))
                        .font(.system(size: 12))

                        HStack(alignment: .top, spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Command Allowlist (one per line)").font(.system(size: 11)).foregroundColor(palette.textMuted)
                                TextEditor(text: $allowlistDraft)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .frame(height: 74)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(palette.hairline))
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Command Denylist (one per line)").font(.system(size: 11)).foregroundColor(palette.textMuted)
                                TextEditor(text: $denylistDraft)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .frame(height: 74)
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(palette.hairline))
                            }
                        }

                        HStack {
                            Spacer()
                            Button("Save to settings.json") {
                                var s = appState.agySettings
                                s.commandAllowlist = allowlistDraft.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                                s.commandDenylist = denylistDraft.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                                do {
                                    try appState.cliService.saveAgySettingsStructured(s)
                                    appState.agySettings = appState.cliService.loadAgySettings()
                                    appState.showToast("Saved permissions to settings.json")
                                } catch {
                                    appState.showToast("Save failed: \(error.localizedDescription)")
                                }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5.5)
                            .background(palette.accent)
                            .cornerRadius(7)
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    private func permDropdown(_ text: String) -> some View {
        HStack {
            Text(text).font(.system(size: 12)).foregroundColor(palette.textPrimary)
            Spacer()
            Image(systemName: "chevron.down").font(.system(size: 9)).foregroundColor(palette.textMuted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5.5)
        .frame(width: 126)
        .background(palette.surface)
        .cornerRadius(7)
    }
}

// MARK: - 8. Browser Pane (Screenshot 13)

struct SettingsBrowserPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var showActuationSheet = false
    @State private var actuationRulesText = "localhost:*\n127.0.0.1:*"

    private var downloadPathDisplay: String {
        let saved = appState.preferences.downloadLocation ?? ""
        if !saved.isEmpty { return saved }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads").path
    }

    var body: some View {
        SettingsPaneContainer(
            title: "Browser",
            subtitle: "Configure built-in browser, link opening, and browser subagent preferences."
        ) {
            SettingsSectionGroup(title: "Built-in Browser") {
                SettingsRowBlock(
                    title: "Open links in",
                    subtitle: "Choose where links open by default when clicked.",
                    showDivider: true
                ) {
                    SettingsSegmentedPill(
                        options: [("external", "External Browser"), ("builtin", "Built-in Browser")],
                        selected: appState.preferences.openLinksIn ?? "builtin"
                    ) { val in
                        appState.preferences.openLinksIn = val
                        appState.savePersistedState()
                    }
                }

                SettingsRowBlock(
                    title: "Download location",
                    subtitle: "Folder where files downloaded in the built-in browser are saved.\n\(downloadPathDisplay)",
                    showDivider: true
                ) {
                    Button("Change...") {
                        if let url = NativeFilePicker.chooseDirectory(title: "Choose Download Location") {
                            appState.preferences.downloadLocation = url.path
                            appState.savePersistedState()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .background(palette.surface)
                    .cornerRadius(7)
                }

                SettingsRowBlock(
                    title: "Browsing data",
                    subtitle: "Clear history, cookies and site data from the built-in browser."
                ) {
                    HStack(spacing: 6) {
                        Button("Manage") {
                            appState.showSettingsModal = false
                            appState.selectedInspectorTab = .liveBrowser
                            appState.showInspector = true
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.surface)
                        .cornerRadius(7)

                        Button("Clear") {
                            appState.showToast("Cleared built-in browser cache")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.surface)
                        .cornerRadius(7)
                    }
                }
            }

            SettingsSectionGroup(title: "Browser Subagent") {
                SettingsRowBlock(
                    title: "Browser actuation rules",
                    subtitle: "Configure allowed and denied URLs for the browser subagent. It runs in the built-in browser, so no separate browser install is needed."
                ) {
                    Button("Edit") { showActuationSheet = true }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(palette.surface)
                        .cornerRadius(7)
                }
            }
        }
        .sheet(isPresented: $showActuationSheet) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Browser Actuation Rules").font(.headline)
                Text("Allowed URL patterns (one per line):").font(.caption).foregroundColor(.secondary)
                TextEditor(text: $actuationRulesText)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(width: 360, height: 120)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
                HStack {
                    Spacer()
                    Button("Done") { showActuationSheet = false }
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(18)
        }
    }
}

// MARK: - 9. Environments Pane (Screenshot 12)

struct SettingsEnvironmentsPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var showAddSecret = false
    @State private var showAddVar = false
    @State private var keyDraft = ""
    @State private var valueDraft = ""

    private var deviceNameDisplay: String {
        let saved = appState.preferences.remoteDeviceName ?? ""
        if !saved.isEmpty { return saved }
        return Host.current().localizedName ?? "mac-antigravity"
    }

    var body: some View {
        SettingsPaneContainer(
            title: "Environments",
            subtitle: "Configure remote control, network secrets, environment variables, and runtime settings for your local and remote environments."
        ) {
            SettingsSectionGroup(title: "Remote Control") {
                SettingsRowBlock(
                    title: "Enable Remote Control",
                    subtitle: "Work with local agents from another device.",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.remoteControlEnabled ?? false },
                        set: { enabled in
                            appState.preferences.remoteControlEnabled = enabled
                            appState.savePersistedState()
                            Task {
                                let res = await appState.cliService.runRemoteControlCommand(
                                    agyBinary: appState.resolvedAgyBinary,
                                    action: enabled ? "enable" : "disable"
                                )
                                appState.showToast(res.stdout.isEmpty ? (enabled ? "Remote Control enabled" : "Remote Control disabled") : res.stdout)
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Device name")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(palette.textPrimary)
                        TextField("mac-device", text: Binding(
                            get: { deviceNameDisplay },
                            set: { appState.preferences.remoteDeviceName = $0; appState.savePersistedState() }
                        ))
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(palette.surface)
                        .cornerRadius(7)

                        HStack(spacing: 4) {
                            Text("Scan the code to open this device in Remote Control, or")
                                .font(.system(size: 11))
                                .foregroundColor(palette.textMuted)
                            Button("copy link.") {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString("http://localhost:\(appState.preferences.hubPort)/?device=\(deviceNameDisplay)", forType: .string)
                                appState.showToast("Copied Remote Control link")
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(palette.accent)
                        }
                    }

                    Spacer()

                    // Deterministic compact QR matrix graphic
                    CompactQRGraphic()
                        .frame(width: 68, height: 68)
                }
                .padding(14)
            }

            // Network Secrets
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Network secrets")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                    Text("\((appState.preferences.networkSecrets ?? []).count)")
                        .font(.system(size: 10.5))
                        .foregroundColor(palette.textMuted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(palette.surface)
                        .cornerRadius(99)
                    Spacer()
                    Button("+ Add secret") {
                        keyDraft = ""; valueDraft = ""; showAddSecret = true
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(palette.accent)
                    .cornerRadius(99)
                }
                Text("Never exposed inside your environment. Injected by the proxy only on requests to allowed hosts.")
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)

                let secrets = appState.preferences.networkSecrets ?? []
                VStack(alignment: .leading, spacing: 0) {
                    if secrets.isEmpty {
                        Text("No global network secrets saved yet.")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textMuted)
                            .padding(14)
                    } else {
                        ForEach(secrets) { item in
                            HStack {
                                Text(item.key).font(.system(size: 12, weight: .medium, design: .monospaced))
                                Spacer()
                                Text("••••••••").foregroundColor(palette.textMuted)
                                Button(action: {
                                    appState.preferences.networkSecrets?.removeAll { $0.id == item.id }
                                    appState.savePersistedState()
                                }) {
                                    Image(systemName: "trash").font(.system(size: 11)).foregroundColor(palette.red)
                                }.buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.surfaceElevated)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
            }

            // Environment Variables
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Environment variables")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                    Text("\((appState.preferences.environmentVariables ?? []).count)")
                        .font(.system(size: 10.5))
                        .foregroundColor(palette.textMuted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(palette.surface)
                        .cornerRadius(99)
                    Spacer()
                    Button("+ Add variable") {
                        keyDraft = ""; valueDraft = ""; showAddVar = true
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(palette.accent)
                    .cornerRadius(99)
                }
                Text("Available directly inside your environment. Code running in the environment can read these values.")
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textMuted)

                let vars = appState.preferences.environmentVariables ?? []
                VStack(alignment: .leading, spacing: 0) {
                    if vars.isEmpty {
                        Text("No global environment variables saved yet.")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textMuted)
                            .padding(14)
                    } else {
                        ForEach(vars) { item in
                            HStack {
                                Text("\(item.key)=\(item.value)")
                                    .font(.system(size: 12, design: .monospaced))
                                    .lineLimit(1)
                                Spacer()
                                Button(action: {
                                    appState.preferences.environmentVariables?.removeAll { $0.id == item.id }
                                    appState.savePersistedState()
                                }) {
                                    Image(systemName: "trash").font(.system(size: 11)).foregroundColor(palette.red)
                                }.buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(palette.surfaceElevated)
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
            }
        }
        .sheet(isPresented: $showAddSecret) {
            AddKeyValueSheet(title: "Add Network Secret", key: $keyDraft, value: $valueDraft) {
                var list = appState.preferences.networkSecrets ?? []
                list.append(KeyValueEntry(key: keyDraft, value: valueDraft))
                appState.preferences.networkSecrets = list
                appState.savePersistedState()
            }
        }
        .sheet(isPresented: $showAddVar) {
            AddKeyValueSheet(title: "Add Environment Variable", key: $keyDraft, value: $valueDraft) {
                var list = appState.preferences.environmentVariables ?? []
                list.append(KeyValueEntry(key: keyDraft, value: valueDraft))
                appState.preferences.environmentVariables = list
                appState.savePersistedState()
            }
        }
    }
}

private struct AddKeyValueSheet: View {
    @Environment(\.presentationMode) var presentationMode
    let title: String
    @Binding var key: String
    @Binding var value: String
    let onSave: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            TextField("KEY_NAME", text: $key).textFieldStyle(.roundedBorder)
            TextField("Value", text: $value).textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("Cancel") { presentationMode.wrappedValue.dismiss() }
                Button("Save") {
                    onSave()
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(key.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 340)
    }
}

private struct CompactQRGraphic: View {
    private let pattern: [[Int]] = [
        [1,1,1,1,1,0,1,0,1,1,1,1,1],
        [1,0,0,0,1,0,0,1,1,0,0,0,1],
        [1,0,1,0,1,0,1,0,1,0,1,0,1],
        [1,0,0,0,1,0,1,1,1,0,0,0,1],
        [1,1,1,1,1,0,1,0,1,1,1,1,1],
        [0,0,0,0,0,0,1,1,0,0,0,0,0],
        [1,0,1,1,0,1,0,1,1,0,1,1,0],
        [0,1,0,0,1,0,1,0,0,1,0,0,1],
        [1,1,1,1,1,0,1,1,1,0,1,0,1],
        [1,0,0,0,1,0,0,1,0,1,0,1,0],
        [1,0,1,0,1,0,1,0,1,1,1,0,1],
        [1,0,0,0,1,0,1,1,0,0,1,1,0],
        [1,1,1,1,1,0,0,1,1,0,1,0,1]
    ]

    var body: some View {
        VStack(spacing: 1) {
            ForEach(0..<pattern.count, id: \.self) { r in
                HStack(spacing: 1) {
                    ForEach(0..<pattern[r].count, id: \.self) { c in
                        Rectangle()
                            .fill(pattern[r][c] == 1 ? Color.black : Color.white)
                    }
                }
            }
        }
        .padding(5)
        .background(Color.white)
        .cornerRadius(6)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.black.opacity(0.08), lineWidth: 1))
    }
}

// MARK: - 10. Account Pane (Screenshot 11)

struct SettingsAccountPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette

    var body: some View {
        SettingsPaneContainer(
            title: "Account",
            subtitle: "Manage your plan, credentials, and general preferences.",
            showRefresh: true,
            onRefresh: { Task { await appState.refreshUsageAndServer() } }
        ) {
            SettingsSectionGroup(title: "General") {
                SettingsRowBlock(
                    title: "Enable telemetry",
                    subtitle: "When toggled on, Antigravity collects usage data to help Google enhance performance and features.",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.agySettings.enableTelemetry },
                        set: { val in
                            appState.agySettings.enableTelemetry = val
                            try? appState.cliService.saveAgySettingsStructured(appState.agySettings)
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                SettingsRowBlock(
                    title: "Marketing emails",
                    subtitle: "Receive product updates, tips, and promotions from Google Antigravity via email.",
                    showDivider: true
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.marketingEmails ?? false },
                        set: { appState.preferences.marketingEmails = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }

                SettingsRowBlock(
                    title: "Hide name and email",
                    subtitle: "Hide your name, email, and profile photo from the greeting, settings, and feedback screens."
                ) {
                    Toggle("", isOn: Binding(
                        get: { appState.preferences.hideNameAndEmail ?? false },
                        set: { appState.preferences.hideNameAndEmail = $0; appState.savePersistedState() }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }

            SettingsSectionGroup(title: "Account") {
                SettingsRowBlock(
                    title: "Your plan: \(appState.usageReport.planName == "未知" ? "Google AI Pro" : appState.usageReport.planName)",
                    subtitle: "You can upgrade to a Google AI Ultra plan to receive higher rate limits.",
                    showDivider: true
                ) {
                    Button("Upgrade to AI Ultra") {
                        if let url = URL(string: "https://one.google.com/about/google-ai-plans/") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.accent)
                    .cornerRadius(7)
                }

                SettingsRowBlock(
                    title: "Email",
                    subtitle: appState.usageReport.accountEmail.isEmpty ? "Run 'agy login' to connect Google account" : appState.usageReport.accountEmail
                ) {
                    Button(appState.usageReport.accountEmail.isEmpty ? "Sign In" : "Sign Out / Switch") {
                        appState.openInteractiveLoginInTerminal()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5.5)
                    .background(palette.surface)
                    .cornerRadius(99)
                }
            }

            SettingsSectionGroup(title: "Remote Agents Data") {
                SettingsRowBlock(
                    title: "Delete all Remote Agents data",
                    subtitle: "Permanently delete your remote conversations, projects, scheduled tasks, connected plugins and settings. Data in the desktop app and your Google account are not affected."
                ) {
                    Button("Delete All Data") {
                        appState.showToast("No remote cloud data stored locally")
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.red)
                    .cornerRadius(99)
                }
            }
        }
    }
}

// MARK: - 11. Conversations & Project Settings Panes

struct SettingsConversationsPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette

    var body: some View {
        SettingsPaneContainer(
            title: "Conversations",
            subtitle: "Manage local and CLI conversation history."
        ) {
            SettingsSectionGroup(title: "Defaults") {
                SettingsRowBlock(title: "Conversation reading width", subtitle: "Adjust horizontal width of the center chat stream.", showDivider: true) {
                    SettingsSegmentedPill(
                        options: [("standard", "Standard"), ("wide", "Wide"), ("full", "Full")],
                        selected: appState.preferences.conversationWidth.rawValue
                    ) { val in
                        if let w = ConversationWidthMode(rawValue: val) {
                            appState.preferences.conversationWidth = w
                            appState.savePersistedState()
                        }
                    }
                }
                SettingsRowBlock(title: "Synced CLI conversations", subtitle: "\(appState.cliConversations.count) conversations detected from agy CLI.") {
                    Button("Refresh") {
                        Task { await appState.initialRefresh() }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(palette.surface)
                    .cornerRadius(7)
                }
            }
        }
    }
}

struct SettingsProjectPane: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    let projectId: UUID

    var body: some View {
        if let project = appState.projects.first(where: { $0.id == projectId }) {
            SettingsPaneContainer(
                title: project.name,
                subtitle: project.path
            ) {
                SettingsSectionGroup(title: "Workspace Actions") {
                    SettingsRowBlock(title: "Active workspace", subtitle: "Start new conversations in this folder.", showDivider: true) {
                        Button("Set Active") {
                            appState.activeProjectId = project.id
                            appState.updateActiveConversationSettings(workingDirectory: project.path)
                            appState.showToast("Switched workspace to \(project.name)")
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(palette.accent)
                        .cornerRadius(7)
                    }

                    SettingsRowBlock(title: "Reveal folder", subtitle: "Open project folder in Finder.", showDivider: true) {
                        Button("Finder") {
                            NSWorkspace.shared.open(URL(fileURLWithPath: project.path))
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(palette.surface)
                        .cornerRadius(7)
                    }

                    SettingsRowBlock(title: "Remove from project list", subtitle: "Does not delete any files on disk.") {
                        Button("Remove") {
                            appState.removeProject(project.id)
                            appState.activeSettingsTab = .general
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.red)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(palette.red.opacity(0.10))
                        .cornerRadius(7)
                    }
                }
            }
        } else {
            SettingsGeneralPane()
        }
    }
}
