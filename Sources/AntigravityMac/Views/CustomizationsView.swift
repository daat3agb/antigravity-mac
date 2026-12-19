import SwiftUI
import AppKit

struct CustomizationsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedTab = 0
    @State private var showAddMCPSheet = false
    @State private var showRawMCP = false
    @State private var rawMCPDraft = ""
    @State private var pluginInstallTarget = ""
    @State private var isBusy = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("插件与扩展")
                        .font(.system(size: 18, weight: .bold))
                    Text("统一管理 MCP 服务器、Antigravity 插件、本地 Skills/Rules 与自定义 Agents")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: {
                    Task { await appState.refreshCustomizations() }
                }) {
                    Label("刷新", systemImage: "arrow.clockwise")
                }
            }
            .padding(18)

            Picker("", selection: $selectedTab) {
                Text("MCP 服务器 (\(appState.mcpServers.count))").tag(0)
                Text("插件 (\(appState.plugins.count))").tag(1)
                Text("Skills & Rules (\(appState.localCustomizations.count))").tag(2)
                Text("Custom Agents").tag(3)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 18)
            .padding(.bottom, 12)

            Divider()

            Group {
                switch selectedTab {
                case 0: mcpTab
                case 1: pluginsTab
                case 2: skillsAndRulesTab
                default: agentsTab
                }
            }
        }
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
                    appState.showToast(r.exitCode == 0 ? "已添加 MCP: \(cfg.name)" : "添加失败: \(r.stderr)")
                    await appState.refreshCustomizations()
                }
            }
        }
    }

    // MARK: - MCP Tab

    private var mcpTab: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: { showAddMCPSheet = true }) {
                    Label("添加 MCP 服务器", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)

                Toggle("编辑原始 mcp_config.json", isOn: $showRawMCP)
                    .toggleStyle(.checkbox)

                Spacer()

                Button("在 Finder 显示配置文件") {
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: appState.cliService.mcpConfigFilePath)])
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)

            Divider()

            if showRawMCP {
                VStack(alignment: .leading, spacing: 10) {
                    TextEditor(text: $rawMCPDraft)
                        .font(.system(size: 12, design: .monospaced))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.25)))
                    HStack {
                        Text(appState.cliService.mcpConfigFilePath)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("保存 JSON") {
                            do {
                                try appState.cliService.saveRawMCPConfig(rawMCPDraft)
                                appState.showToast("已保存 mcp_config.json")
                                Task { await appState.refreshCustomizations() }
                            } catch {
                                appState.showToast("保存失败: \(error.localizedDescription)")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                .padding(18)
            } else if appState.mcpServers.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "server.rack")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    Text("尚未配置 MCP 服务器")
                        .font(.headline)
                    Text("点击「添加 MCP 服务器」配置 stdio 或 http MCP 工具。")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                List(appState.mcpServers) { srv in
                    HStack(spacing: 12) {
                        Image(systemName: srv.transportType == "http" ? "globe" : "terminal")
                            .font(.system(size: 15))
                            .foregroundColor(srv.enabled ? .accentColor : .secondary)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(srv.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                Text(srv.transportType.uppercased())
                                    .font(.system(size: 10, weight: .medium))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.secondary.opacity(0.15))
                                    .cornerRadius(4)
                            }
                            Text(([srv.commandOrURL] + srv.args).joined(separator: " "))
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { srv.enabled },
                            set: { enable in
                                Task {
                                    let r = await appState.cliService.toggleMCPServer(agyBinary: appState.resolvedAgyBinary, name: srv.name, enable: enable)
                                    appState.showToast(r.exitCode == 0 ? "已\(enable ? "启用" : "禁用") \(srv.name)" : r.stderr)
                                    await appState.refreshCustomizations()
                                }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)

                        Button(role: .destructive) {
                            Task {
                                let r = await appState.cliService.removeMCPServer(agyBinary: appState.resolvedAgyBinary, name: srv.name)
                                appState.showToast(r.exitCode == 0 ? "已移除 \(srv.name)" : r.stderr)
                                await appState.refreshCustomizations()
                            }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }

    // MARK: - Plugins Tab

    private var pluginsTab: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("输入插件名或地址（如 plugin@marketplace 或本地路径）", text: $pluginInstallTarget)
                    .textFieldStyle(.roundedBorder)
                Button(action: {
                    let target = pluginInstallTarget.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !target.isEmpty else { return }
                    Task {
                        isBusy = true
                        let r = await appState.cliService.installPlugin(agyBinary: appState.resolvedAgyBinary, target: target)
                        isBusy = false
                        appState.showToast(r.exitCode == 0 ? "插件安装成功" : "安装失败: \(r.stderr)")
                        pluginInstallTarget = ""
                        await appState.refreshCustomizations()
                    }
                }) {
                    Label("安装插件", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.borderedProminent)
                .disabled(pluginInstallTarget.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isBusy)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)

            Divider()

            if appState.plugins.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "puzzlepiece.extension")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    Text("暂未安装第三方插件")
                        .font(.headline)
                    Spacer()
                }
            } else {
                List(appState.plugins) { plugin in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(plugin.name).font(.system(size: 13.5, weight: .semibold))
                                if !plugin.version.isEmpty {
                                    Text("v\(plugin.version)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.secondary)
                                }
                            }
                            if !plugin.description.isEmpty {
                                Text(plugin.description)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { plugin.enabled },
                            set: { en in
                                Task {
                                    let r = await appState.cliService.togglePlugin(agyBinary: appState.resolvedAgyBinary, name: plugin.name, enable: en)
                                    appState.showToast(r.exitCode == 0 ? "已更新 \(plugin.name)" : r.stderr)
                                    await appState.refreshCustomizations()
                                }
                            }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)

                        Button(role: .destructive) {
                            Task {
                                let r = await appState.cliService.uninstallPlugin(agyBinary: appState.resolvedAgyBinary, name: plugin.name)
                                appState.showToast(r.exitCode == 0 ? "已卸载 \(plugin.name)" : r.stderr)
                                await appState.refreshCustomizations()
                            }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 5)
                }
            }
        }
    }

    // MARK: - Local Skills & Rules Tab

    private var skillsAndRulesTab: some View {
        Group {
            if appState.localCustomizations.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 32))
                        .foregroundColor(.secondary)
                    Text("未在全局或当前工作区发现自定义 Skills / Rules / Hooks")
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                    Text("可将 Markdown 规则放于 ~/.gemini/antigravity-cli/skills 或项目 .agents/skills 中。")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                List(appState.localCustomizations) { file in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(file.category)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.accentColor)
                                    .cornerRadius(4)
                                Text(file.name)
                                    .font(.system(size: 13, weight: .medium))
                            }
                            Text(file.path)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button("打开") {
                            NSWorkspace.shared.open(URL(fileURLWithPath: file.path))
                        }
                        .controlSize(.small)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Agents Tab

    private var agentsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("已注册的可用 Agents (`agy agents`)")
                    .font(.system(size: 13, weight: .semibold))
                Text(appState.customAgentsOutput.isEmpty ? "暂无输出，请点击右上角刷新。" : appState.customAgentsOutput)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.textBackgroundColor))
                    .cornerRadius(8)
            }
            .padding(18)
        }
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
            Text("添加 MCP 服务器").font(.headline)

            TextField("名称（如 filesystem / github）", text: $name)
                .textFieldStyle(.roundedBorder)

            Picker("传输类型", selection: $transportType) {
                Text("Stdio 本地命令").tag("stdio")
                Text("HTTP / SSE 远程 URL").tag("http")
            }
            .pickerStyle(.segmented)

            TextField(transportType == "http" ? "服务器 URL (https://...)" : "可执行命令（如 npx / docker / python3）", text: $commandOrURL)
                .textFieldStyle(.roundedBorder)

            if transportType == "stdio" {
                TextField("命令参数（空格分隔，如 -y @modelcontextprotocol/server-filesystem /path）", text: $argsText)
                    .textFieldStyle(.roundedBorder)
            }

            TextField("环境变量（可选，逗号分隔 KEY=VALUE）", text: $envText)
                .textFieldStyle(.roundedBorder)

            HStack {
                Spacer()
                Button("取消") { presentationMode.wrappedValue.dismiss() }
                Button("添加") {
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
