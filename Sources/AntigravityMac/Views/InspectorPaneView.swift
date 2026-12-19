import SwiftUI
import AppKit

struct InspectorPaneView: View {
    @EnvironmentObject var appState: AppState
    @State private var terminalInput: String = ""
    @State private var showProtocolLogs: Bool = false
    @State private var selectedArtifact: ArtifactFileItem?
    @State private var selectedArtifactText: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // Inspector Tab Bar
            HStack(spacing: 4) {
                ForEach(InspectorTab.allCases) { tab in
                    Button(action: {
                        appState.selectedInspectorTab = tab
                        if tab == .filesChanged || tab == .artifacts {
                            Task { await appState.refreshInspector() }
                        }
                    }) {
                        VStack(spacing: 3) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 12))
                            Text(tab.rawValue)
                                .font(.system(size: 10))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(appState.selectedInspectorTab == tab ? Color.accentColor.opacity(0.14) : Color.clear)
                        .foregroundColor(appState.selectedInspectorTab == tab ? .accentColor : .secondary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)

            Divider()

            Group {
                switch appState.selectedInspectorTab {
                case .activity:
                    activityTab
                case .filesChanged:
                    filesChangedTab
                case .artifacts:
                    artifactsTab
                case .terminal:
                    terminalTab
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor).opacity(0.45))
    }

    // MARK: - Tab 1: Activity & Plan

    private var activityTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let conv = appState.activeConversation {
                    if !conv.planEntries.isEmpty {
                        PlanChecklistCard(entries: conv.planEntries)
                    }

                    let allTools = conv.messages.flatMap { $0.toolCalls }
                    HStack {
                        Text("工具调用时间线 (\(allTools.count))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                        Spacer()
                    }

                    if allTools.isEmpty {
                        Text("本会话暂无工具调用记录。发送需要读写文件、搜索或执行命令的任务后，实时进度会显示在这里。")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    } else {
                        ForEach(allTools) { tool in
                            ToolCallRowCard(tool: tool)
                        }
                    }
                }
            }
            .padding(12)
        }
    }

    // MARK: - Tab 2: Files Changed (Git Diff)

    private var filesChangedTab: some View {
        VStack(spacing: 0) {
            HStack {
                if appState.isGitRepo {
                    Label(appState.gitBranch, systemImage: "arrow.triangle.branch")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(.secondary)
                } else {
                    Text("当前目录非 Git 仓库")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: { Task { await appState.refreshInspector() } }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
                .help("刷新 Git 变更")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            if appState.gitChanges.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 26))
                        .foregroundColor(.secondary)
                    Text(appState.isGitRepo ? "工作区干净，暂无未提交变更" : "切换至 Git 项目目录可实时查看代码 Diff")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Spacer()
                }
                .padding(16)
            } else {
                VSplitView {
                    List(appState.gitChanges) { change in
                        Button(action: {
                            Task { await appState.loadDiff(for: change.path) }
                        }) {
                            HStack(spacing: 6) {
                                Text(change.statusLabel)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(change.statusColor)
                                    .cornerRadius(4)
                                Text(change.path)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .lineLimit(1)
                                Spacer()
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("在 Finder 中显示") {
                                let full = URL(fileURLWithPath: appState.activeWorkingDirectory).appendingPathComponent(change.path)
                                NSWorkspace.shared.activateFileViewerSelecting([full])
                            }
                        }
                    }
                    .frame(minHeight: 120)

                    // Diff Viewer
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            Text(appState.selectedDiffFile ?? "点击上方文件查看 Diff")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(NSColor.controlBackgroundColor))

                        Divider()

                        ScrollView([.horizontal, .vertical]) {
                            VStack(alignment: .leading, spacing: 1) {
                                ForEach(Array(appState.selectedDiffContent.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                                    Text(line.isEmpty ? " " : line)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(diffLineColor(line))
                                        .background(diffLineBackground(line))
                                        .textSelection(.enabled)
                                }
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .background(Color(NSColor.textBackgroundColor))
                    }
                    .frame(minHeight: 160)
                }
            }
        }
    }

    private func diffLineColor(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return .green }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return .red }
        if line.hasPrefix("@@") { return .blue }
        return .primary
    }

    private func diffLineBackground(_ line: String) -> Color {
        if line.hasPrefix("+") && !line.hasPrefix("+++") { return Color.green.opacity(0.1) }
        if line.hasPrefix("-") && !line.hasPrefix("---") { return Color.red.opacity(0.1) }
        return .clear
    }

    // MARK: - Tab 3: Artifacts

    private var artifactsTab: some View {
        VStack(spacing: 0) {
            HStack {
                Text("本地产物 (\(appState.artifacts.count))")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()
                Button(action: { Task { await appState.refreshInspector() } }) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            if appState.artifacts.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 26))
                        .foregroundColor(.secondary)
                    Text("暂无会话产物文件")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else {
                VSplitView {
                    List(appState.artifacts) { item in
                        Button(action: {
                            selectedArtifact = item
                            selectedArtifactText = (try? String(contentsOfFile: item.path, encoding: .utf8)) ?? "（无法预览此文件）"
                        }) {
                            HStack {
                                Image(systemName: item.name.hasSuffix(".png") ? "photo" : "doc.text")
                                    .foregroundColor(.accentColor)
                                Text(item.name)
                                    .font(.system(size: 11.5))
                                    .lineLimit(1)
                                Spacer()
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("在 Finder 中显示") {
                                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.path)])
                            }
                        }
                    }
                    .frame(minHeight: 110)

                    ScrollView {
                        if let art = selectedArtifact {
                            if art.path.lowercased().hasSuffix(".png"), let img = NSImage(contentsOfFile: art.path) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .padding(10)
                            } else {
                                MarkdownContentView(markdown: selectedArtifactText, fontSize: 12)
                                    .padding(10)
                            }
                        } else {
                            Text("点击上方产物查看预览")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                                .padding(16)
                        }
                    }
                    .frame(minHeight: 160)
                }
            }
        }
    }

    // MARK: - Tab 4: Terminal & Protocol Logs

    private var terminalTab: some View {
        VStack(spacing: 0) {
            HStack {
                Picker("", selection: $showProtocolLogs) {
                    Text("工作区终端").tag(false)
                    Text("协议日志").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Button(action: {
                    if showProtocolLogs {
                        appState.protocolLogs.removeAll()
                    } else {
                        appState.terminalOutput = ""
                    }
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
                .help("清空输出")
            }
            .padding(8)

            Divider()

            if showProtocolLogs {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(appState.protocolLogs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Color(NSColor.textBackgroundColor))
            } else {
                ScrollView {
                    Text(appState.terminalOutput)
                        .font(.system(size: 11.5, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .background(Color(NSColor.textBackgroundColor))

                Divider()

                HStack(spacing: 6) {
                    Text("$")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(.accentColor)
                    TextField("在当前工作区执行 Shell 命令...", text: $terminalInput, onCommit: {
                        let cmd = terminalInput
                        terminalInput = ""
                        appState.runTerminalCommand(cmd)
                    })
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    if appState.isTerminalRunning {
                        ProgressView().scaleEffect(0.55).frame(width: 14, height: 14)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
        }
    }
}
