import SwiftUI
import AppKit

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = 0
    @State private var allowlistDraft = ""
    @State private var denylistDraft = ""
    @State private var rawJSONDraft = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("设置")
                        .font(.system(size: 18, weight: .bold))
                    Text("配置应用偏好、通讯引擎，并直接同步 ~/.gemini/antigravity-cli/settings.json")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("重新加载 settings.json") {
                    loadSettingsIntoDrafts()
                    appState.showToast("已重新加载 settings.json")
                }
            }
            .padding(18)

            Picker("", selection: $selectedTab) {
                Text("应用与引擎").tag(0)
                Text("Agent 与权限策略").tag(1)
                Text("原始 settings.json").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 18)
            .padding(.bottom, 12)

            Divider()

            Group {
                switch selectedTab {
                case 0: appPrefsTab
                case 1: agentPolicyTab
                default: rawSettingsTab
                }
            }
        }
        .onAppear {
            loadSettingsIntoDrafts()
        }
    }

    // MARK: - Tab 0: App Preferences & Engine

    private var appPrefsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                settingsSection("通信引擎与 CLI 路径") {
                    settingsRow("底层通信引擎") {
                        Picker("", selection: $appState.preferences.engineMode) {
                            ForEach(EngineMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 240)
                    }
                    Text(appState.preferences.engineMode.description)
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)

                    settingsRow("agy 可执行路径") {
                        HStack {
                            TextField(
                                appState.isUsingBundledCLI ? "默认使用应用内置 CLI（开箱即用）" : "留空自动探测（当前：\(appState.resolvedAgyBinary)）",
                                text: $appState.preferences.agyBinaryPath
                            )
                            .textFieldStyle(.roundedBorder)
                            Button("浏览...") {
                                let urls = NativeFilePicker.chooseFiles(title: "选择 agy 可执行文件")
                                if let u = urls.first {
                                    appState.preferences.agyBinaryPath = u.path
                                }
                            }
                            if !appState.preferences.agyBinaryPath.isEmpty {
                                Button("恢复内置") {
                                    appState.preferences.agyBinaryPath = ""
                                }
                            }
                        }
                    }

                    HStack(spacing: 10) {
                        Image(systemName: appState.isUsingBundledCLI ? "checkmark.seal.fill" : "terminal")
                            .foregroundColor(appState.isUsingBundledCLI ? .green : .secondary)
                        Text(appState.isUsingBundledCLI ? "当前正在使用应用内置的 agy CLI（无需单独安装）" : "当前 CLI 路径：\(appState.resolvedAgyBinary)")
                            .font(.system(size: 11.5))
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("安装 'agy' 命令到系统终端") {
                            appState.installBundledCLIToShellPath()
                        }
                        .controlSize(.small)
                    }

                    settingsRow("Web Hub 本地端口") {
                        Stepper("\(appState.preferences.hubPort)", value: $appState.preferences.hubPort, in: 1024...65535)
                            .frame(width: 140, alignment: .leading)
                    }
                }

                settingsSection("新建对话默认参数") {
                    settingsRow("默认模型") {
                        Picker("", selection: $appState.preferences.defaultModel) {
                            Text("跟随 CLI settings.json").tag("")
                            ForEach(appState.availableModels.filter { !$0.id.isEmpty }) { m in
                                Text(m.displayName).tag(m.id)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 240)
                    }

                    settingsRow("默认思考深度") {
                        Picker("", selection: $appState.preferences.defaultEffort) {
                            ForEach(ReasoningEffort.allCases) { e in
                                Text(e.displayName).tag(e)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 240)
                    }

                    settingsRow("默认执行模式") {
                        Picker("", selection: $appState.preferences.defaultMode) {
                            ForEach(AgentExecutionMode.allCases) { m in
                                Text(m.displayName).tag(m)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 240)
                    }

                    Toggle("默认开启终端沙箱 (--sandbox)", isOn: $appState.preferences.defaultSandbox)
                    Toggle("自动跳过全部权限确认 (--dangerously-skip-permissions，慎用)", isOn: $appState.preferences.dangerouslySkipPermissions)
                }

                settingsSection("界面布局与外观（Antigravity 2.0）") {
                    settingsRow("界面布局模式 (Interface Layout)") {
                        Picker("", selection: Binding(
                            get: { appState.preferences.layoutMode },
                            set: { appState.setLayoutMode($0) }
                        )) {
                            ForEach(InterfaceLayoutMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 260)
                    }
                    Text(appState.preferences.layoutMode.description)
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)

                    settingsRow("实时浏览器默认地址") {
                        TextField("http://localhost:3000", text: $appState.preferences.defaultBrowserURL)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 260)
                    }

                    settingsRow("界面主题预设") {
                        Picker("", selection: $appState.preferences.appearance) {
                            Text("跟随系统").tag("system")
                            Text("Antigravity Light").tag("light")
                            Text("Antigravity Dark").tag("dark")
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 280)
                    }

                    settingsRow("对话阅读宽度") {
                        Picker("", selection: $appState.preferences.conversationWidth) {
                            ForEach(ConversationWidthMode.allCases) { w in
                                Text(w.displayName).tag(w)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 280)
                    }

                    settingsRow("正文字号 (\(String(format: "%.1f", appState.preferences.fontSize))pt)") {
                        Slider(value: $appState.preferences.fontSize, in: 11...18, step: 0.5)
                            .frame(width: 220)
                    }

                    Toggle("按 Enter 发送消息（Shift+Enter 换行）；取消勾选则使用 ⌘Enter 发送", isOn: $appState.preferences.sendWithReturn)
                    Toggle("后台完成回复或需要权限审批时发送 macOS 通知", isOn: $appState.preferences.notifyOnCompletion)
                }

                HStack {
                    Spacer()
                    Button("保存应用偏好") {
                        appState.savePersistedState()
                        applyAppearance(appState.preferences.appearance)
                        appState.showToast("应用偏好已保存")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Tab 1: Global CLI Settings (settings.json)

    private var agentPolicyTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                settingsSection("CLI 全局策略 (~/.gemini/antigravity-cli/settings.json)") {
                    settingsRow("工具执行权限策略") {
                        Picker("", selection: $appState.agySettings.toolPermission) {
                            Text("请求审批 (request-review)").tag("request-review")
                            Text("沙箱内自动执行 (proceed-in-sandbox)").tag("proceed-in-sandbox")
                            Text("始终自动执行 (always-proceed)").tag("always-proceed")
                            Text("严格模式 (strict)").tag("strict")
                        }
                        .labelsHidden()
                        .frame(width: 260)
                    }

                    settingsRow("Agent 默认模式") {
                        Picker("", selection: $appState.agySettings.agentMode) {
                            Text("accept-edits").tag("accept-edits")
                            Text("auto").tag("auto")
                            Text("plan").tag("plan")
                        }
                        .labelsHidden()
                        .frame(width: 260)
                    }

                    settingsRow("非工作区文件访问") {
                        Picker("", selection: $appState.agySettings.nonWorkspaceFileAccess) {
                            Text("每次询问 (ask)").tag("ask")
                            Text("允许 (allow)").tag("allow")
                            Text("拒绝 (deny)").tag("deny")
                        }
                        .labelsHidden()
                        .frame(width: 260)
                    }

                    settingsRow("网络访问策略") {
                        Picker("", selection: $appState.agySettings.internetAccessPolicy) {
                            Text("每次询问 (ask)").tag("ask")
                            Text("允许 (allow)").tag("allow")
                            Text("拒绝 (deny)").tag("deny")
                        }
                        .labelsHidden()
                        .frame(width: 260)
                    }

                    settingsRow("输出详细度") {
                        Picker("", selection: $appState.agySettings.verbosity) {
                            Text("简洁 (low)").tag("low")
                            Text("正常 (normal)").tag("normal")
                            Text("详细 (high)").tag("high")
                        }
                        .labelsHidden()
                        .frame(width: 260)
                    }

                    Toggle("默认启用终端沙箱 (sandboxMode)", isOn: $appState.agySettings.sandboxMode)
                    Toggle("允许遥测数据 (enableTelemetry)", isOn: $appState.agySettings.enableTelemetry)
                }

                settingsSection("终端命令白名单 / 黑名单（每行一条命令前缀）") {
                    HStack(alignment: .top, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("允许列表 (commandAllowlist)").font(.caption).foregroundColor(.secondary)
                            TextEditor(text: $allowlistDraft)
                                .font(.system(size: 12, design: .monospaced))
                                .frame(height: 95)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("禁止列表 (commandDenylist)").font(.caption).foregroundColor(.secondary)
                            TextEditor(text: $denylistDraft)
                                .font(.system(size: 12, design: .monospaced))
                                .frame(height: 95)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))
                        }
                    }
                }

                HStack {
                    Button("在 Finder 显示 settings.json") {
                        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appState.cliService.settingsFilePath)])
                    }
                    Spacer()
                    Button("写入 settings.json") {
                        var s = appState.agySettings
                        s.commandAllowlist = allowlistDraft.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        s.commandDenylist = denylistDraft.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        do {
                            try appState.cliService.saveAgySettingsStructured(s)
                            loadSettingsIntoDrafts()
                            appState.showToast("已写入 settings.json")
                        } catch {
                            appState.showToast("保存失败: \(error.localizedDescription)")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Tab 2: Raw JSON Editor

    private var rawSettingsTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(appState.cliService.settingsFilePath)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundColor(.secondary)

            TextEditor(text: $rawJSONDraft)
                .font(.system(size: 12, design: .monospaced))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))

            HStack {
                Spacer()
                Button("保存原始 JSON") {
                    do {
                        try appState.cliService.saveAgySettingsRawJSON(rawJSONDraft)
                        loadSettingsIntoDrafts()
                        appState.showToast("settings.json 保存成功")
                    } catch {
                        appState.showToast("保存失败: \(error.localizedDescription)")
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
    }

    // MARK: - Helpers

    private func loadSettingsIntoDrafts() {
        appState.agySettings = appState.cliService.loadAgySettings()
        allowlistDraft = appState.agySettings.commandAllowlist.joined(separator: "\n")
        denylistDraft = appState.agySettings.commandDenylist.joined(separator: "\n")
        rawJSONDraft = appState.agySettings.rawJSON
    }

    private func applyAppearance(_ mode: String) {
        switch mode {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(9)
        }
    }

    private func settingsRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5))
                .frame(width: 170, alignment: .leading)
            content()
            Spacer()
        }
    }
}
