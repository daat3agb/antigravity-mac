import SwiftUI
import AppKit

struct ProjectsView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedProjectId: UUID?

    private var selectedProject: WorkspaceProject? {
        if let id = selectedProjectId {
            return appState.projects.first(where: { $0.id == id })
        }
        return appState.activeProject
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("项目管理")
                        .font(.system(size: 18, weight: .bold))
                    Text("管理本地工作区与项目级策略覆盖（支持多目录 --add-dir）")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: {
                    if let url = NativeFilePicker.chooseDirectory(title: "添加项目工作区") {
                        appState.addProject(url: url)
                        selectedProjectId = appState.activeProjectId
                    }
                }) {
                    Label("添加项目", systemImage: "folder.badge.plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(18)

            Divider()

            HSplitView {
                // Left: Project List
                List(appState.projects, selection: $selectedProjectId) { project in
                    HStack(spacing: 8) {
                        Image(systemName: appState.activeProjectId == project.id ? "folder.fill" : "folder")
                            .foregroundColor(appState.activeProjectId == project.id ? .accentColor : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(project.name)
                                .font(.system(size: 13, weight: .medium))
                            Text(project.path)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if !project.existsOnDisk {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.orange)
                                .help("路径不存在")
                        }
                    }
                    .padding(.vertical, 4)
                    .tag(project.id)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedProjectId = project.id
                    }
                    .contextMenu {
                        Button("设为当前活跃项目") {
                            appState.activeProjectId = project.id
                            appState.savePersistedState()
                        }
                        Button("在此项目新建对话") {
                            appState.activeProjectId = project.id
                            appState.createNewConversation(in: project)
                        }
                        Button("在 Finder 中打开") {
                            NSWorkspace.shared.open(URL(fileURLWithPath: project.path))
                        }
                        Divider()
                        Button("移除项目") {
                            appState.removeProject(project.id)
                        }
                    }
                }
                .frame(minWidth: 230, idealWidth: 260, maxWidth: 340)

                // Right: Project Detail & Overrides
                if let project = selectedProject {
                    ProjectDetailEditor(project: project)
                } else {
                    VStack {
                        Spacer()
                        Text("请选择或添加一个本地项目文件夹")
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .onAppear {
            if selectedProjectId == nil {
                selectedProjectId = appState.activeProjectId
            }
        }
    }
}

private struct ProjectDetailEditor: View {
    @EnvironmentObject var appState: AppState
    let project: WorkspaceProject

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(project.name)
                            .font(.system(size: 17, weight: .bold))
                        Text(project.path)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                    }
                    Spacer()
                    Button("在 Finder 打开") {
                        NSWorkspace.shared.open(URL(fileURLWithPath: project.path))
                    }
                    Button("新建对话") {
                        appState.activeProjectId = project.id
                        appState.createNewConversation(in: project)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Divider()

                // Additional Directories (--add-dir)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("附加工作区目录 (--add-dir)")
                            .font(.system(size: 13.5, weight: .semibold))
                        Spacer()
                        Button(action: {
                            if let url = NativeFilePicker.chooseDirectory(title: "添加附加工作区目录") {
                                var updated = project
                                if !updated.additionalDirs.contains(url.path) {
                                    updated.additionalDirs.append(url.path)
                                    appState.updateProject(updated)
                                }
                            }
                        }) {
                            Label("添加目录", systemImage: "plus")
                        }
                        .controlSize(.small)
                    }

                    if project.additionalDirs.isEmpty {
                        Text("暂无附加目录。添加后会自动以 --add-dir 传入 agy 会话。")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(project.additionalDirs, id: \.self) { dir in
                            HStack {
                                Image(systemName: "folder").foregroundColor(.secondary)
                                Text(dir)
                                    .font(.system(size: 12, design: .monospaced))
                                    .lineLimit(1)
                                Spacer()
                                Button(action: {
                                    var updated = project
                                    updated.additionalDirs.removeAll { $0 == dir }
                                    appState.updateProject(updated)
                                }) {
                                    Image(systemName: "trash").foregroundColor(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(8)
                            .background(Color(NSColor.controlBackgroundColor))
                            .cornerRadius(6)
                        }
                    }
                }

                Divider()

                // Project-Level Policy Overrides
                VStack(alignment: .leading, spacing: 12) {
                    Text("项目级策略覆盖")
                        .font(.system(size: 13.5, weight: .semibold))

                    HStack {
                        Text("默认模型覆盖")
                            .frame(width: 140, alignment: .leading)
                        Picker("", selection: Binding(
                            get: { project.overrideModel ?? "" },
                            set: { val in
                                var u = project
                                u.overrideModel = val.isEmpty ? nil : val
                                appState.updateProject(u)
                            }
                        )) {
                            Text("跟随全局设置").tag("")
                            ForEach(appState.availableModels.filter { !$0.id.isEmpty }) { m in
                                Text(m.displayName).tag(m.id)
                            }
                        }
                        .labelsHidden()
                    }

                    HStack {
                        Text("执行模式覆盖")
                            .frame(width: 140, alignment: .leading)
                        Picker("", selection: Binding(
                            get: { project.overrideMode?.rawValue ?? "" },
                            set: { val in
                                var u = project
                                u.overrideMode = AgentExecutionMode(rawValue: val)
                                appState.updateProject(u)
                            }
                        )) {
                            Text("跟随全局设置").tag("")
                            ForEach(AgentExecutionMode.allCases) { m in
                                Text(m.displayName).tag(m.rawValue)
                            }
                        }
                        .labelsHidden()
                    }

                    HStack {
                        Text("终端沙箱覆盖")
                            .frame(width: 140, alignment: .leading)
                        Picker("", selection: Binding<String>(
                            get: { () -> String in
                                guard let sb = project.overrideSandbox else { return "inherit" }
                                return sb ? "on" : "off"
                            },
                            set: { val in
                                var u = project
                                if val == "inherit" { u.overrideSandbox = nil }
                                else { u.overrideSandbox = (val == "on") }
                                appState.updateProject(u)
                            }
                        )) {
                            Text("跟随全局设置").tag("inherit")
                            Text("强制开启沙箱").tag("on")
                            Text("关闭沙箱").tag("off")
                        }
                        .labelsHidden()
                    }
                }

                Divider()

                HStack {
                    Spacer()
                    Button(role: .destructive) {
                        appState.removeProject(project.id)
                    } label: {
                        Label("从列表中移除该项目", systemImage: "trash")
                    }
                }
            }
            .padding(20)
        }
    }
}
