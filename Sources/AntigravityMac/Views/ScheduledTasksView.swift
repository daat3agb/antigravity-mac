import SwiftUI

/// Pixel-faithful Official Antigravity "Automations" Page (Screenshots 21 & 22):
/// Centered 680px canvas with "Automations" header, "✨ Create with Prompt" & "+ New" pills,
/// account connection banner, soft blue "Set up or change a remote automation in chat" card,
/// and clean empty state / scheduled automation cards.
struct ScheduledTasksView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @State private var showCreateSheet = false
    @State private var expandedTaskId: UUID?

    private var isAccountConnected: Bool {
        !appState.usageReport.accountEmail.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header: Automations | [✨ Create with Prompt] [+ New]
                HStack(spacing: 8) {
                    Text("Automations")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(palette.textPrimary)

                    Spacer()

                    Button(action: {
                        appState.startChatWithPrompt("Help me set up a scheduled automation: ")
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 11))
                            Text("Create with Prompt")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(palette.surface)
                        .cornerRadius(99)
                    }
                    .buttonStyle(.plain)

                    Button(action: { showCreateSheet = true }) {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .medium))
                            Text("New")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(palette.surface)
                        .cornerRadius(99)
                    }
                    .buttonStyle(.plain)
                }

                // Account status banner (Matches Screenshot 21/22)
                HStack(spacing: 10) {
                    Image(systemName: isAccountConnected ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(.system(size: 12.5))
                        .foregroundColor(isAccountConnected ? palette.green : palette.textSecondary)
                    Text(isAccountConnected
                         ? "Connected as \(appState.usageReport.accountEmail). Local & scheduled automations are ready."
                         : "Connect an account so the agent can run automations while you're offline.")
                        .font(.system(size: 12.5))
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                    Button(isAccountConnected ? "Account" : "Connect") {
                        if isAccountConnected {
                            appState.openSettings(.account)
                        } else {
                            appState.openInteractiveLoginInTerminal()
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(palette.surfaceElevated)
                    .cornerRadius(7)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(palette.hairline, lineWidth: 1))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(palette.surface.opacity(0.75))
                .cornerRadius(10)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))

                // Soft Blue Highlight Card: Set up or change a remote automation in chat
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(palette.accent.opacity(0.12))
                            .frame(width: 34, height: 34)
                        Image(systemName: "sparkles")
                            .font(.system(size: 14))
                            .foregroundColor(palette.accent)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text("Set up or change a remote automation in chat")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                        Text("Describe what should run and when — the agent will ask any follow-up questions and configure the schedule for you.")
                            .font(.system(size: 12))
                            .foregroundColor(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 10)

                    Button(action: {
                        appState.startChatWithPrompt("I want to set up a recurring automation. Please ask me what task to run and on what schedule: ")
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "text.bubble")
                                .font(.system(size: 11.5))
                            Text("Set up in chat")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(palette.accent)
                        .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .background(palette.softBlueBg)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.softBlueBorder, lineWidth: 1))

                // Empty State OR Clean Automation Cards
                if appState.scheduledTasks.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("No automations yet")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                        Text("Run a prompt on a schedule, like a morning summary of yesterday's changes. Runs show up here.")
                            .font(.system(size: 12.5))
                            .foregroundColor(palette.textMuted)
                            .frame(maxWidth: 420, alignment: .leading)
                    }
                    .padding(.top, 56)
                } else {
                    VStack(spacing: 10) {
                        ForEach(appState.scheduledTasks) { task in
                            automationRowCard(task)
                        }
                    }
                    .padding(.top, 12)
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 36)
            .padding(.top, 28)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
        .background(palette.canvasBg)
        .sheet(isPresented: $showCreateSheet) {
            CreateScheduledTaskSheet(defaultWorkingDir: appState.activeWorkingDirectory) { newTask in
                appState.addScheduledTask(newTask)
                expandedTaskId = newTask.id
            }
        }
    }

    private func automationRowCard(_ task: ScheduledTaskItem) -> some View {
        let isExpanded = expandedTaskId == task.id
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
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

                VStack(alignment: .leading, spacing: 2) {
                    Text(task.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                    HStack(spacing: 8) {
                        Text(scheduleSummary(task))
                            .font(.system(size: 11.5))
                            .foregroundColor(palette.textSecondary)
                        Text("·")
                            .foregroundColor(palette.textMuted)
                        Text(task.lastStatus)
                            .font(.system(size: 11.5))
                            .foregroundColor(task.lastStatus.contains("失败") ? palette.red : palette.textMuted)
                    }
                }

                Spacer()

                Button(action: { appState.runScheduledTaskNow(task.id) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill").font(.system(size: 9.5))
                        Text("Run").font(.system(size: 11.5, weight: .medium))
                    }
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.surface)
                    .cornerRadius(7)
                }
                .buttonStyle(.plain)
                .disabled(task.lastStatus == "运行中...")

                Button(action: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        expandedTaskId = isExpanded ? nil : task.id
                    }
                }) {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11))
                        .foregroundColor(palette.textMuted)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)

                Button(action: { appState.deleteScheduledTask(task.id) }) {
                    Image(systemName: "trash")
                        .font(.system(size: 11.5))
                        .foregroundColor(palette.textMuted)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(14)

            if isExpanded {
                Rectangle().fill(palette.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 10) {
                    Text(task.workingDirectory)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(palette.textMuted)
                    Text(task.prompt)
                        .font(.system(size: 12.5))
                        .foregroundColor(palette.textPrimary)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(palette.surface)
                        .cornerRadius(8)

                    if !task.lastOutput.isEmpty {
                        Text("Latest Output")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(palette.textSecondary)
                        MarkdownContentView(markdown: task.lastOutput, fontSize: 12)
                            .padding(10)
                            .background(palette.codeBg)
                            .cornerRadius(8)
                    }
                }
                .padding(14)
            }
        }
        .background(palette.surfaceElevated)
        .cornerRadius(11)
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(palette.hairline, lineWidth: 1))
    }

    private func scheduleSummary(_ task: ScheduledTaskItem) -> String {
        switch task.scheduleKind {
        case .intervalMinutes:
            return "Every \(task.intervalMinutes)m"
        case .daily:
            return String(format: "Daily at %02d:%02d", task.dailyHour, task.dailyMinute)
        case .oneShot:
            let df = DateFormatter()
            df.dateFormat = "MM-dd HH:mm"
            return "Once on \(df.string(from: task.oneShotDate))"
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
    @State private var kind: ScheduledTaskItem.ScheduleKind = .daily
    @State private var intervalMinutes = 60
    @State private var dailyHour = 9
    @State private var dailyMinute = 0
    @State private var oneShotDate = Date().addingTimeInterval(3600)
    @State private var sandbox = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("New Automation").font(.headline)

            TextField("Automation name (e.g. Morning Git Summary)", text: $name)
                .textFieldStyle(.roundedBorder)

            HStack {
                TextField("Workspace directory", text: $workingDir)
                    .textFieldStyle(.roundedBorder)
                Button("Browse...") {
                    if let url = NativeFilePicker.chooseDirectory() {
                        workingDir = url.path
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Prompt").font(.caption).foregroundColor(.secondary)
                TextEditor(text: $prompt)
                    .font(.system(size: 13))
                    .frame(height: 90)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.3)))
            }

            Picker("Schedule", selection: $kind) {
                ForEach(ScheduledTaskItem.ScheduleKind.allCases) { k in
                    Text(k.rawValue).tag(k)
                }
            }
            .pickerStyle(.segmented)

            switch kind {
            case .intervalMinutes:
                Stepper("Every \(intervalMinutes) minutes", value: $intervalMinutes, in: 1...1440, step: 5)
            case .daily:
                HStack {
                    Stepper("Hour: \(dailyHour)", value: $dailyHour, in: 0...23)
                    Stepper("Min: \(dailyMinute)", value: $dailyMinute, in: 0...59, step: 5)
                }
            case .oneShot:
                DatePicker("Run at", selection: $oneShotDate, displayedComponents: [.date, .hourAndMinute])
            }

            Toggle("Run inside sandbox (--sandbox)", isOn: $sandbox)

            HStack {
                Spacer()
                Button("Cancel") { presentationMode.wrappedValue.dismiss() }
                Button("Create") {
                    let task = ScheduledTaskItem(
                        name: name.isEmpty ? "Untitled Automation" : name,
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
