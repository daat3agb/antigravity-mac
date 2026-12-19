import SwiftUI

struct UsageAndServerView: View {
    @EnvironmentObject var appState: AppState
    @State private var isRefreshing = false
    @State private var updateOutput = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("额度与本地服务")
                            .font(.system(size: 18, weight: .bold))
                        Text("查看账号配额、管理共享本地 agy server、远程控制与 CLI 登录/更新")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(action: {
                        Task {
                            isRefreshing = true
                            await appState.refreshUsageAndServer()
                            isRefreshing = false
                        }
                    }) {
                        Label(isRefreshing ? "刷新中..." : "刷新全部", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isRefreshing)
                }

                // Quota & Usage Card
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "gauge")
                            .foregroundColor(.accentColor)
                        Text("账号额度与配额 (`agy usage`)")
                            .font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Text(appState.usageReport.planName)
                            .font(.system(size: 11.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15))
                            .cornerRadius(6)
                    }

                    if !appState.usageReport.items.isEmpty {
                        ForEach(appState.usageReport.items) { item in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.label).font(.system(size: 12.5, weight: .medium))
                                    Spacer()
                                    Text(item.detail).font(.system(size: 11.5)).foregroundColor(.secondary)
                                }
                                if let pct = item.usedPercent {
                                    ProgressView(value: min(max(pct, 0), 100), total: 100)
                                        .progressViewStyle(.linear)
                                }
                                if let reset = item.resetTime {
                                    Text("重置时间: \(reset)")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }

                    if !appState.usageReport.rawOutput.isEmpty {
                        Text(appState.usageReport.rawOutput)
                            .font(.system(size: 11.5, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(NSColor.textBackgroundColor))
                            .cornerRadius(6)
                    }
                }
                .padding(14)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)

                // Shared Local CLI Server Control Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "cpu")
                            .foregroundColor(.blue)
                        Text("共享本地服务 (`agy server`)")
                            .font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Button("启动") { runServer("start") }
                        Button("重启") { runServer("restart") }
                        Button("停止") { runServer("stop") }
                    }
                    Text(appState.serverStatusText)
                        .font(.system(size: 11.5, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(6)
                }
                .padding(14)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)

                // Remote Control Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "iphone.radiowaves.left.and.right")
                            .foregroundColor(.purple)
                        Text("远程控制 (`agy remote-control`)")
                            .font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Button("开启远程控制") { runRemoteControl("start") }
                        Button("停止") { runRemoteControl("stop") }
                    }
                    Text(appState.remoteControlStatusText)
                        .font(.system(size: 11.5, design: .monospaced))
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(6)
                }
                .padding(14)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)

                // Account & CLI Maintenance Card
                VStack(alignment: .leading, spacing: 10) {
                    Text("账号认证与 CLI 维护")
                        .font(.system(size: 14, weight: .semibold))
                    HStack(spacing: 10) {
                        Button(action: { appState.openInteractiveLoginInTerminal() }) {
                            Label("在终端登录 Google 账号 (agy login)", systemImage: "person.badge.key")
                        }
                        Button(action: {
                            Task {
                                updateOutput = "正在检查并更新 agy CLI..."
                                let res = await appState.cliService.runUpdateCLI(agyBinary: appState.resolvedAgyBinary)
                                updateOutput = res.stdout.isEmpty ? res.stderr : res.stdout
                                appState.showToast(res.exitCode == 0 ? "CLI 更新检查完成" : "更新出错")
                            }
                        }) {
                            Label("检查更新 CLI (agy update)", systemImage: "arrow.down.circle")
                        }
                    }
                    if !updateOutput.isEmpty {
                        Text(updateOutput)
                            .font(.system(size: 11.5, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(NSColor.textBackgroundColor))
                            .cornerRadius(6)
                    }
                }
                .padding(14)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(10)
            }
            .padding(20)
        }
        .onAppear {
            Task { await appState.refreshUsageAndServer() }
        }
    }

    private func runServer(_ action: String) {
        Task {
            let res = await appState.cliService.runServerCommand(agyBinary: appState.resolvedAgyBinary, action: action)
            appState.serverStatusText = res.stdout.isEmpty ? res.stderr : res.stdout
            appState.showToast("agy server \(action) 已执行")
        }
    }

    private func runRemoteControl(_ action: String) {
        Task {
            let res = await appState.cliService.runRemoteControlCommand(agyBinary: appState.resolvedAgyBinary, action: action)
            appState.remoteControlStatusText = res.stdout.isEmpty ? res.stderr : res.stdout
            appState.showToast("agy remote-control \(action) 已执行")
        }
    }
}
