import SwiftUI

struct ScheduledTasksView: View {
    @EnvironmentObject var appState: AppState
    @State private var showCreateSheet = false
    @State private var selectedTaskId: UUID?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("定时任务")
                        .font(.system(size: 18, weight: .bold))
                    Text("定时自动通过 agy 执行巡检、测试总结或周期性 Agent 任务，完成后发送系统通知")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button(action: { showCreateSheet = true }) {
                    Label("新建定时任务", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(18)

            Divider()

            if appState.scheduledTasks.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary)
                    Text("还没有定时任务")
                        .font(.headline)
                    Text("例如：每天早上 9 点检查项目 Git 状态与测试，或每隔 1 小时巡检日志。")
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                    Button("创建第一个定时任务") { showCreateSheet = true }
                        .buttonStyle(.borderedProminent)
                    Spacer()
                }
            } else {
                HSplitView {
                    List(appState.scheduledTasks, selection: $selectedTaskId) { task in
                        HStack(spacing: 8) {
                            Toggle("", isOn: Binding(
                                get: { task.enabled },
                                set: { val in
                                    var updated = task
                                    updated.enabled = val
                                    appState.updateScheduledTask(updated)
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.name)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(scheduleSummary(task))
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                Text("上次状态: \(task.lastStatus)")
                                    .font(.system(size: 10.5))
                                    .foregroundColor(task.lastStatus.contains("失败") ? .red : .secondary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                        .tag(task.id)
                        .contentShape(Rectangle())
                        .onTapGesture { selectedTaskId = task.id }
                    }
                    .frame(minWidth: 250, idealWidth: 280, maxWidth: 360)

                    if let id = selectedTaskId,
                       let task = appState.scheduledTasks.first(where: { $0.id == id }) {
                        ScheduledTaskDetailView(task: task)
                    } else if let first = appState.scheduledTasks.first {
                        ScheduledTaskDetailView(task: first)
                    }
                }
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateScheduledTaskSheet(defaultWorkingDir: appState.activeWorkingDirectory) { newTask in
                appState.addScheduledTask(newTask)
                selectedTaskId = newTask.id
            }
        }
    }

    private func scheduleSummary(_ task: ScheduledTaskItem) -> String {
        switch task.scheduleKind {
        case .intervalMinutes:
            return "每隔 \(task.intervalMinutes) 分钟"
        case .daily:
            return String(format: "每天 %02d:%02d", task.dailyHour, task.dailyMinute)
        case .oneShot:
            let df = DateFormatter()
            df.dateFormat = "MM-dd HH:mm"
            return "单次 \(df.string(from: task.oneShotDate))"
        }
    }
}

private struct ScheduledTaskDetailView: View {
    @EnvironmentObject var appState: AppState
    let task: ScheduledTaskItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(task.name)
                            .font(.system(size: 17, weight: .bold))
                        Text("工作区: \(task.workingDirectory)")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(action: { appState.runScheduledTaskNow(task.id) }) {
                        Label("立即运行", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(task.lastStatus == "运行中...")

                    Button(role: .destructive) {
                        appState.deleteScheduledTask(task.id)
                    } label: {
                        Image(systemName: "trash")
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("提示词 (Prompt)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.secondary)
                    Text(task.prompt)
                        .font(.system(size: 13))
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(NSColor.controlBackgroundColor))
                        .cornerRadius(8)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("最近执行输出")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.secondary)
                        Spacer()
                        if let last = task.lastRunAt {
                            Text("运行于 \(last.formatted(date: .abbreviated, time: .standard))")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }

                    if task.lastOutput.isEmpty {
                        Text("尚未产生输出。点击「立即运行」可手动测试。")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    } else {
                        MarkdownContentView(markdown: task.lastOutput, fontSize: 12.5)
                            .padding(12)
                            .background(Color(NSColor.textBackgroundColor))
                            .cornerRadius(8)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.2)))
                    }
                }
            }
            .padding(20)
        }
    }
}

private struct CreateScheduledTaskSheet: View {
    @Environment(\.presentationMode) var presentationMode
    let defaultWorkingDir: String
    let onCreate: (ScheduledTaskItem) -> Void

    @State private var name = ""
    @State private var prompt = ""
    @State private var workingDir = ""
    @State private var kind: ScheduledTaskItem.ScheduleKind = .intervalMinutes
    @State private var intervalMinutes = 60
    @State private var dailyHour = 9
    @State private var dailyMinute = 0
    @State private var oneShotDate = Date().addingTimeInterval(3600)
    @State private var sandbox = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("新建定时任务").font(.headline)

            TextField("任务名称（如：每日代码测试巡检）", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                TextField("工作区目录", text: $workingDir)
                    .textFieldStyle(.roundedBorder)
                Button("选择...") {
                    if let url = NativeFilePicker.chooseDirectory() {
                        workingDir = url.path
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("任务 Prompt").font(.caption).foregroundColor(.secondary)
                TextEditor(text: $prompt)
                    .font(.system(size: 13))
                    .frame(height: 90)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }

            Picker("触发频率", selection: $kind) {
                ForEach(ScheduledTaskItem.ScheduleKind.allCases) { k in
                    Text(k.rawValue).tag(k)
                }
            }
            .pickerStyle(.segmented)

            switch kind {
            case .intervalMinutes:
                Stepper("每隔 \(intervalMinutes) 分钟执行一次", value: $intervalMinutes, in: 1...1440, step: 5)
            case .daily:
                HStack {
                    Stepper("小时: \(dailyHour)", value: $dailyHour, in: 0...23)
                    Stepper("分钟: \(dailyMinute)", value: $dailyMinute, in: 0...59, step: 5)
                }
            case .oneShot:
                DatePicker("执行时间", selection: $oneShotDate, displayedComponents: [.date, .hourAndMinute])
            }

            Toggle("在沙箱模式 (--sandbox) 中运行", isOn: $sandbox)

            HStack {
                Spacer()
                Button("取消") { presentationMode.wrappedValue.dismiss() }
                Button("创建") {
                    let task = ScheduledTaskItem(
                        name: name.isEmpty ? "未命名定时任务" : name,
                        prompt: prompt,
                        workingDirectory: workingDir.isEmpty ? defaultWorkingDir : workingDir,
                        sandbox: sandbox,
                        scheduleKind: kind,
                        intervalMinutes: intervalMinutes,
                        dailyHour: dailyHour,
                        dailyMinute: dailyMinute,
                        oneShotDate: oneShotDate
                    )
                    onCreate(task)
                    presentationMode.wrappedValue.dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 460)
        .onAppear {
            workingDir = defaultWorkingDir
        }
    }
}
