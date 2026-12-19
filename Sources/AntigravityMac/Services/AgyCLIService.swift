import Foundation

/// Bridges `agy` CLI subcommands, local `~/.gemini` files, git status/diff, and `agy --hub`.
final class AgyCLIService {
    private var hubProcess: Process?

    var agyHomeDir: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/.gemini/antigravity-cli"
    }

    var geminiConfigDir: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/.gemini/config"
    }

    var settingsFilePath: String {
        "\(agyHomeDir)/settings.json"
    }

    var mcpConfigFilePath: String {
        "\(geminiConfigDir)/mcp_config.json"
    }

    var brainDirectoryPath: String {
        "\(agyHomeDir)/brain"
    }

    // MARK: - Models

    func fetchModels(agyBinary: String) async -> [AgyModelInfo] {
        let res = await ShellRunner.run(executable: agyBinary, arguments: ["models"], timeoutSeconds: 15)
        var parsed: [AgyModelInfo] = []
        if res.exitCode == 0 {
            let lines = res.stdout.components(separatedBy: .newlines)
            for raw in lines {
                let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !line.isEmpty else { continue }
                let lower = line.lowercased()
                if lower.hasPrefix("available") || lower.hasPrefix("model") && lower.contains("description") || line.hasPrefix("---") || line.hasPrefix("===") {
                    continue
                }
                let isDef = lower.contains("(default)") || line.hasPrefix("*") || line.hasPrefix("●")
                let cleaned = line
                    .replacingOccurrences(of: "*", with: "")
                    .replacingOccurrences(of: "●", with: "")
                    .replacingOccurrences(of: "•", with: "")
                    .trimmingCharacters(in: .whitespaces)
                // Split id token from human display name (handles tab, 2+ spaces, or single space)
                let wsTokens = cleaned.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
                if let idToken = wsTokens.first, !idToken.isEmpty {
                    let remainder = cleaned.dropFirst(idToken.count).trimmingCharacters(in: .whitespacesAndNewlines)
                    let tabOrMulti = remainder
                        .replacingOccurrences(of: "\t", with: "  ")
                        .components(separatedBy: "  ")
                        .map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }
                    let label = tabOrMulti.first ?? idToken
                    let desc = tabOrMulti.count > 1 ? tabOrMulti.dropFirst().joined(separator: " · ") : ""
                    if !parsed.contains(where: { $0.id == idToken }) {
                        parsed.append(AgyModelInfo(id: idToken, displayName: label, description: desc, isDefault: isDef))
                    }
                }
            }
        }

        if parsed.isEmpty {
            return Self.fallbackModels
        }
        return parsed
    }

    static let fallbackModels: [AgyModelInfo] = [
        AgyModelInfo(id: "", displayName: "跟随 CLI 默认设置", description: "使用 settings.json 中配置的默认模型", isDefault: true),
        AgyModelInfo(id: "pro", displayName: "Pro（旗舰推理模型）", description: "高阶推理别名，适用于复杂开发任务"),
        AgyModelInfo(id: "flash", displayName: "Flash（高速均衡模型）", description: "响应迅速，适合日常编程与迭代"),
        AgyModelInfo(id: "flash_lite", displayName: "Flash Lite（超轻量模型）", description: "最快速度，适合简单查询与批量处理")
    ]

    // MARK: - CLI Conversations

    func fetchCLIConversations(agyBinary: String) async -> [CLIConversationSummary] {
        let res = await ShellRunner.run(executable: agyBinary, arguments: ["conversations", "list", "--limit", "50", "--sort", "age"], timeoutSeconds: 15)
        var results: [CLIConversationSummary] = []

        if res.exitCode == 0 {
            let uuidRegex = try? NSRegularExpression(pattern: "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}")
            for raw in res.stdout.components(separatedBy: .newlines) {
                let line = raw.trimmingCharacters(in: .whitespaces)
                guard !line.isEmpty else { continue }
                if let regex = uuidRegex,
                   let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                   let range = Range(match.range, in: line) {
                    let id = String(line[range])
                    let rest = line.replacingOccurrences(of: id, with: "").trimmingCharacters(in: .whitespaces)
                    let cols = rest.components(separatedBy: "  ").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    let sizeText = cols.first ?? ""
                    let updated = cols.count > 1 ? cols[1] : ""
                    let title = cols.count > 2 ? cols.dropFirst(2).joined(separator: " ") : "CLI 会话 \(id.prefix(8))"
                    let brainPath = "\(brainDirectoryPath)/\(id)"
                    let hasBrain = FileManager.default.fileExists(atPath: brainPath)
                    results.append(CLIConversationSummary(
                        id: id,
                        title: title,
                        sizeText: sizeText,
                        updatedText: updated,
                        rawLine: line,
                        brainPath: hasBrain ? brainPath : nil
                    ))
                }
            }
        }

        // Also supplement from brain directory if CLI returned empty
        if results.isEmpty, let dirs = try? FileManager.default.contentsOfDirectory(atPath: brainDirectoryPath) {
            for name in dirs where !name.hasPrefix(".") {
                let full = "\(brainDirectoryPath)/\(name)"
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue {
                    let attrs = try? FileManager.default.attributesOfItem(atPath: full)
                    let modDate = (attrs?[.modificationDate] as? Date) ?? Date.distantPast
                    let fmt = RelativeDateTimeFormatter()
                    results.append(CLIConversationSummary(
                        id: name,
                        title: "会话 \(name.prefix(8))",
                        sizeText: "",
                        updatedText: fmt.localizedString(for: modDate, relativeTo: Date()),
                        rawLine: name,
                        brainPath: full
                    ))
                }
            }
        }
        return results
    }

    func compactCLIConversation(agyBinary: String, id: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["conversations", "compact", id, "--yes"], timeoutSeconds: 30)
    }

    func deleteCLIConversation(agyBinary: String, id: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["conversations", "clean", id, "--yes"], timeoutSeconds: 30)
    }

    // MARK: - MCP Servers

    func fetchMCPServers(agyBinary: String) async -> ([MCPServerConfig], String) {
        var configs: [MCPServerConfig] = []
        var rawJSON = "{}"

        if let data = try? Data(contentsOf: URL(fileURLWithPath: mcpConfigFilePath)),
           let text = String(data: data, encoding: .utf8) {
            rawJSON = text
            if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let serversDict = (root["mcpServers"] as? [String: Any]) ?? root
                for (name, val) in serversDict.sorted(by: { $0.key < $1.key }) {
                    guard let dict = val as? [String: Any] else { continue }
                    let url = (dict["url"] as? String) ?? (dict["serverUrl"] as? String)
                    let cmd = (dict["command"] as? String) ?? ""
                    let args = (dict["args"] as? [String]) ?? []
                    let env = (dict["env"] as? [String: String]) ?? [:]
                    let headers = (dict["headers"] as? [String: String]) ?? [:]
                    let disabled = (dict["disabled"] as? Bool) ?? false
                    let isHTTP = url != nil && !(url?.isEmpty ?? true)
                    configs.append(MCPServerConfig(
                        name: name,
                        transportType: isHTTP ? "http" : "stdio",
                        commandOrURL: isHTTP ? (url ?? "") : cmd,
                        args: args,
                        env: env,
                        headers: headers,
                        enabled: !disabled
                    ))
                }
            }
        }

        if configs.isEmpty {
            let res = await ShellRunner.run(executable: agyBinary, arguments: ["mcp", "list"], timeoutSeconds: 15)
            if res.exitCode == 0 {
                for raw in res.stdout.components(separatedBy: .newlines) {
                    let line = raw.trimmingCharacters(in: .whitespaces)
                    guard !line.isEmpty, !line.lowercased().hasPrefix("no mcp"), !line.lowercased().hasPrefix("configured") else { continue }
                    let parts = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
                    if let name = parts.first {
                        let rest = parts.dropFirst().joined(separator: " ")
                        let enabled = !line.lowercased().contains("disabled")
                        configs.append(MCPServerConfig(
                            name: name.replacingOccurrences(of: ":", with: ""),
                            transportType: rest.contains("http://") || rest.contains("https://") ? "http" : "stdio",
                            commandOrURL: rest,
                            enabled: enabled
                        ))
                    }
                }
            }
        }
        return (configs, rawJSON)
    }

    func addMCPServer(agyBinary: String, config: MCPServerConfig) async -> CommandResult {
        var args = ["mcp", "add", "--type", config.transportType]
        for (k, v) in config.env where !k.isEmpty {
            args.append(contentsOf: ["--env", "\(k)=\(v)"])
        }
        for (k, v) in config.headers where !k.isEmpty {
            args.append(contentsOf: ["--header", "\(k): \(v)"])
        }
        args.append(config.name)
        args.append(config.commandOrURL)
        args.append(contentsOf: config.args)
        return await ShellRunner.run(executable: agyBinary, arguments: args, timeoutSeconds: 20)
    }

    func toggleMCPServer(agyBinary: String, name: String, enable: Bool) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["mcp", enable ? "enable" : "disable", name], timeoutSeconds: 15)
    }

    func removeMCPServer(agyBinary: String, name: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["mcp", "remove", name], timeoutSeconds: 15)
    }

    func saveRawMCPConfig(_ json: String) throws {
        guard let data = json.data(using: .utf8),
              (try? JSONSerialization.jsonObject(with: data)) != nil else {
            throw NSError(domain: "MCPConfig", code: -1, userInfo: [NSLocalizedDescriptionKey: "JSON 格式无效"])
        }
        try FileManager.default.createDirectory(atPath: geminiConfigDir, withIntermediateDirectories: true)
        try data.write(to: URL(fileURLWithPath: mcpConfigFilePath))
    }

    // MARK: - Plugins & Custom Agents & Local Skills/Rules

    func fetchPlugins(agyBinary: String) async -> [AgyPluginInfo] {
        let res = await ShellRunner.run(executable: agyBinary, arguments: ["plugin", "list", "--json"], timeoutSeconds: 15)
        if res.exitCode == 0, let data = res.stdout.data(using: .utf8) {
            if let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                return arr.compactMap { parsePluginDict($0) }
            }
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let arr = (obj["plugins"] as? [[String: Any]]) ?? (obj["installed"] as? [[String: Any]]) {
                return arr.compactMap { parsePluginDict($0) }
            }
        }
        // Plain text fallback
        let plain = await ShellRunner.run(executable: agyBinary, arguments: ["plugin", "list"], timeoutSeconds: 15)
        var list: [AgyPluginInfo] = []
        if plain.exitCode == 0 {
            for raw in plain.stdout.components(separatedBy: .newlines) {
                let line = raw.trimmingCharacters(in: .whitespaces)
                guard !line.isEmpty, !line.lowercased().hasPrefix("no plugin") else { continue }
                let cols = line.components(separatedBy: .whitespaces).filter { !$0.isEmpty }
                if let name = cols.first {
                    list.append(AgyPluginInfo(
                        name: name,
                        description: cols.dropFirst().joined(separator: " "),
                        enabled: !line.lowercased().contains("disabled")
                    ))
                }
            }
        }
        return list
    }

    private func parsePluginDict(_ d: [String: Any]) -> AgyPluginInfo? {
        guard let name = (d["name"] as? String) ?? (d["id"] as? String) else { return nil }
        return AgyPluginInfo(
            name: name,
            version: (d["version"] as? String) ?? "",
            description: (d["description"] as? String) ?? "",
            enabled: (d["enabled"] as? Bool) ?? !((d["disabled"] as? Bool) ?? false),
            source: (d["source"] as? String) ?? (d["marketplace"] as? String) ?? ""
        )
    }

    func installPlugin(agyBinary: String, target: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["plugin", "install", target], timeoutSeconds: 60)
    }

    func uninstallPlugin(agyBinary: String, name: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["plugin", "uninstall", name], timeoutSeconds: 30)
    }

    func togglePlugin(agyBinary: String, name: String, enable: Bool) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["plugin", enable ? "enable" : "disable", name], timeoutSeconds: 15)
    }

    func fetchCustomAgents(agyBinary: String) async -> String {
        let res = await ShellRunner.run(executable: agyBinary, arguments: ["agents"], timeoutSeconds: 15)
        return res.stdout.isEmpty ? res.stderr : res.stdout
    }

    func scanLocalCustomizations(workspacePath: String) -> [LocalCustomizationFile] {
        var found: [LocalCustomizationFile] = []
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let searchRoots: [(String, String)] = [
            ("\(home)/.gemini/antigravity-cli/skills", "全局 Skill"),
            ("\(home)/.gemini/antigravity-cli/rules", "全局 Rule"),
            ("\(home)/.gemini/antigravity-cli/hooks", "全局 Hook"),
            ("\(workspacePath)/.agents/skills", "项目 Skill"),
            ("\(workspacePath)/.agents/rules", "项目 Rule"),
            ("\(workspacePath)/.gemini/skills", "项目 Skill"),
            ("\(workspacePath)/.gemini/rules", "项目 Rule")
        ]

        let fm = FileManager.default
        for (dir, category) in searchRoots {
            guard fm.fileExists(atPath: dir),
                  let enumerator = fm.enumerator(atPath: dir) else { continue }
            while let rel = enumerator.nextObject() as? String {
                guard rel.hasSuffix(".md") || rel.hasSuffix(".json") || rel.hasSuffix(".yaml") else { continue }
                let fullPath = "\(dir)/\(rel)"
                let preview = (try? String(contentsOfFile: fullPath, encoding: .utf8))?.prefix(300) ?? ""
                found.append(LocalCustomizationFile(
                    name: rel,
                    category: category,
                    path: fullPath,
                    preview: String(preview)
                ))
            }
        }
        return found
    }

    // MARK: - Usage, Server, Remote Control

    func fetchUsage(agyBinary: String) async -> UsageReport {
        var report = UsageReport()
        let jsonRes = await ShellRunner.run(executable: agyBinary, arguments: ["usage", "--json"], timeoutSeconds: 20)
        if jsonRes.exitCode == 0,
           let data = jsonRes.stdout.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            report.rawOutput = jsonRes.stdout
            report.planName = (obj["plan"] as? String)
                ?? (obj["planName"] as? String)
                ?? (obj["tier"] as? String)
                ?? "Antigravity"
            report.accountEmail = (obj["email"] as? String) ?? (obj["account"] as? String) ?? ""

            if let quotas = (obj["quotas"] as? [[String: Any]]) ?? (obj["buckets"] as? [[String: Any]]) ?? (obj["limits"] as? [[String: Any]]) {
                for q in quotas {
                    let label = (q["name"] as? String) ?? (q["label"] as? String) ?? (q["model"] as? String) ?? "额度"
                    var pct: Double?
                    if let p = q["usedPercent"] as? Double { pct = p }
                    else if let p = q["percentUsed"] as? Double { pct = p }
                    else if let rem = q["remainingFraction"] as? Double { pct = (1.0 - rem) * 100.0 }
                    let reset = (q["resetTime"] as? String) ?? (q["resetsAt"] as? String)
                    let detail = (q["summary"] as? String) ?? (q["status"] as? String) ?? (pct != nil ? String(format: "已用 %.1f%%", pct!) : "")
                    report.items.append(UsageQuotaItem(label: label, usedPercent: pct, detail: detail, resetTime: reset))
                }
            }
            return report
        }

        let textRes = await ShellRunner.run(executable: agyBinary, arguments: ["usage"], timeoutSeconds: 20)
        report.rawOutput = textRes.stdout.isEmpty ? textRes.stderr : textRes.stdout
        return report
    }

    func runServerCommand(agyBinary: String, action: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["server", action], timeoutSeconds: 20)
    }

    func runRemoteControlCommand(agyBinary: String, action: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["remote-control", action], timeoutSeconds: 20)
    }

    func runUpdateCLI(agyBinary: String) async -> CommandResult {
        await ShellRunner.run(executable: agyBinary, arguments: ["update"], timeoutSeconds: 120)
    }

    // MARK: - Official Hub Process (`agy --hub`)

    var isHubRunning: Bool {
        hubProcess?.isRunning == true
    }

    func startHub(agyBinary: String, port: Int, workingDirectory: String) throws {
        stopHub()
        let proc = Process()
        let args = ["--hub", "--hub-port", "\(port)"]
        if agyBinary == "/usr/bin/env" {
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            proc.arguments = ["agy"] + args
        } else {
            proc.executableURL = URL(fileURLWithPath: agyBinary)
            proc.arguments = args
        }
        if FileManager.default.fileExists(atPath: workingDirectory) {
            proc.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)
        }
        proc.environment = ShellRunner.enrichedEnvironment
        proc.standardOutput = Pipe()
        proc.standardError = Pipe()
        try proc.run()
        self.hubProcess = proc
    }

    func stopHub() {
        if let proc = hubProcess, proc.isRunning {
            proc.terminate()
        }
        hubProcess = nil
    }

    // MARK: - Settings JSON

    func loadAgySettings() -> AgySettingsFile {
        var model = AgySettingsFile()
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: settingsFilePath)),
              let raw = String(data: data, encoding: .utf8) else {
            return model
        }
        model.rawJSON = raw
        if let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            model.model = (dict["model"] as? String) ?? ""
            model.agentMode = (dict["agentMode"] as? String) ?? "accept-edits"
            model.toolPermission = (dict["toolPermission"] as? String) ?? "request-review"
            model.sandboxMode = (dict["sandboxMode"] as? Bool) ?? true
            model.nonWorkspaceFileAccess = (dict["nonWorkspaceFileAccess"] as? String) ?? "ask"
            model.internetAccessPolicy = (dict["internetAccessPolicy"] as? String) ?? "ask"
            model.verbosity = (dict["verbosity"] as? String) ?? "normal"
            model.colorScheme = (dict["colorScheme"] as? String) ?? "dark"
            model.enableTelemetry = (dict["enableTelemetry"] as? Bool) ?? true
            model.commandAllowlist = (dict["commandAllowlist"] as? [String]) ?? []
            model.commandDenylist = (dict["commandDenylist"] as? [String]) ?? []
        }
        return model
    }

    func saveAgySettingsStructured(_ settings: AgySettingsFile) throws {
        var dict: [String: Any] = [:]
        if let existingData = try? Data(contentsOf: URL(fileURLWithPath: settingsFilePath)),
           let existing = try? JSONSerialization.jsonObject(with: existingData) as? [String: Any] {
            dict = existing
        }
        if !settings.model.isEmpty { dict["model"] = settings.model } else { dict.removeValue(forKey: "model") }
        dict["agentMode"] = settings.agentMode
        dict["toolPermission"] = settings.toolPermission
        dict["sandboxMode"] = settings.sandboxMode
        dict["nonWorkspaceFileAccess"] = settings.nonWorkspaceFileAccess
        dict["internetAccessPolicy"] = settings.internetAccessPolicy
        dict["verbosity"] = settings.verbosity
        dict["colorScheme"] = settings.colorScheme
        dict["enableTelemetry"] = settings.enableTelemetry
        if !settings.commandAllowlist.isEmpty { dict["commandAllowlist"] = settings.commandAllowlist }
        if !settings.commandDenylist.isEmpty { dict["commandDenylist"] = settings.commandDenylist }

        try FileManager.default.createDirectory(atPath: agyHomeDir, withIntermediateDirectories: true)
        let data = try JSONSerialization.data(withJSONObject: dict, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: URL(fileURLWithPath: settingsFilePath))
    }

    func saveAgySettingsRawJSON(_ raw: String) throws {
        guard let data = raw.data(using: .utf8),
              (try? JSONSerialization.jsonObject(with: data)) != nil else {
            throw NSError(domain: "Settings", code: -1, userInfo: [NSLocalizedDescriptionKey: "settings.json 格式无效"])
        }
        try FileManager.default.createDirectory(atPath: agyHomeDir, withIntermediateDirectories: true)
        try data.write(to: URL(fileURLWithPath: settingsFilePath))
    }

    // MARK: - Git, Worktrees, Three-Way Diff & Artifacts

    func fetchGitStatus(in workspace: String) async -> (isGitRepo: Bool, branch: String, changes: [GitFileChange]) {
        let branchRes = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["rev-parse", "--abbrev-ref", "HEAD"], workingDirectory: workspace, timeoutSeconds: 8)
        guard branchRes.exitCode == 0 else {
            return (false, "", [])
        }
        let branch = branchRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let statusRes = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["status", "--porcelain"], workingDirectory: workspace, timeoutSeconds: 8)
        var changes: [GitFileChange] = []
        for line in statusRes.stdout.components(separatedBy: .newlines) where line.count >= 4 {
            let status = String(line.prefix(2))
            let path = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            changes.append(GitFileChange(status: status, path: path))
        }
        return (true, branch, changes)
    }

    func fetchGitChanges(
        in workspace: String,
        mode: DiffFilterMode,
        agentEditedFiles: [String],
        baseBranch: String? = nil
    ) async -> (isGitRepo: Bool, branch: String, changes: [GitFileChange]) {
        let base = await fetchGitStatus(in: workspace)
        guard base.isGitRepo else {
            if mode == .agentEdits && !agentEditedFiles.isEmpty {
                let mapped = agentEditedFiles.map { GitFileChange(status: "E", path: $0) }
                return (false, "", mapped)
            }
            return base
        }

        switch mode {
        case .uncommitted:
            return base

        case .branch:
            let targetBase = await detectDefaultBaseBranch(in: workspace, preferred: baseBranch)
            let res = await ShellRunner.run(
                executable: "/usr/bin/git",
                arguments: ["diff", "--name-status", "\(targetBase)...HEAD"],
                workingDirectory: workspace,
                timeoutSeconds: 10
            )
            var list: [GitFileChange] = []
            if res.exitCode == 0 {
                for line in res.stdout.components(separatedBy: .newlines) where !line.isEmpty {
                    let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        list.append(GitFileChange(status: parts[0], path: parts[1]))
                    }
                }
            }
            // Merge any uncommitted changes too
            for c in base.changes where !list.contains(where: { $0.path == c.path }) {
                list.append(c)
            }
            return (true, base.branch, list)

        case .agentEdits:
            let normalizedPrefix = workspace.hasSuffix("/") ? workspace : workspace + "/"
            var unique: [String] = []
            for raw in agentEditedFiles {
                var rel = raw
                if rel.hasPrefix(normalizedPrefix) {
                    rel = String(rel.dropFirst(normalizedPrefix.count))
                }
                if let colon = rel.firstIndex(of: ":") {
                    rel = String(rel[..<colon])
                }
                if !rel.isEmpty && !unique.contains(rel) {
                    unique.append(rel)
                }
            }
            let mapped = unique.map { rel -> GitFileChange in
                if let existing = base.changes.first(where: { $0.path == rel }) {
                    return existing
                }
                return GitFileChange(status: "E", path: rel)
            }
            return (true, base.branch, mapped)
        }
    }

    func fetchGitDiff(
        in workspace: String,
        filePath: String,
        mode: DiffFilterMode = .uncommitted,
        baseBranch: String? = nil
    ) async -> String {
        if mode == .branch {
            let targetBase = await detectDefaultBaseBranch(in: workspace, preferred: baseBranch)
            let branchDiff = await ShellRunner.run(
                executable: "/usr/bin/git",
                arguments: ["diff", "\(targetBase)...HEAD", "--", filePath],
                workingDirectory: workspace,
                timeoutSeconds: 10
            )
            if !branchDiff.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return branchDiff.stdout
            }
        }

        let res = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["diff", "--", filePath], workingDirectory: workspace, timeoutSeconds: 10)
        if !res.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return res.stdout
        }
        let staged = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["diff", "--cached", "--", filePath], workingDirectory: workspace, timeoutSeconds: 10)
        if !staged.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return staged.stdout
        }
        let fullPath = filePath.hasPrefix("/") ? filePath : "\(workspace)/\(filePath)"
        if let content = try? String(contentsOfFile: fullPath, encoding: .utf8) {
            return "+++ \(filePath) (新增/当前文件内容)\n" + content.prefix(12000)
        }
        return "（无差异内容）"
    }

    private func detectDefaultBaseBranch(in workspace: String, preferred: String?) async -> String {
        if let p = preferred, !p.isEmpty { return p }
        for candidate in ["origin/main", "main", "origin/master", "master"] {
            let check = await ShellRunner.run(
                executable: "/usr/bin/git",
                arguments: ["rev-parse", "--verify", candidate],
                workingDirectory: workspace,
                timeoutSeconds: 5
            )
            if check.exitCode == 0 {
                return candidate
            }
        }
        return "HEAD~1"
    }

    func createGitWorktree(from repoPath: String, label: String) async -> Result<GitWorktreeInfo, Error> {
        let topRes = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["rev-parse", "--show-toplevel"], workingDirectory: repoPath, timeoutSeconds: 8)
        guard topRes.exitCode == 0 else {
            return .failure(NSError(domain: "Worktree", code: -1, userInfo: [NSLocalizedDescriptionKey: "当前项目目录不是 Git 仓库，无法创建 Worktree"]))
        }
        let rootRepo = topRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let curBranchRes = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["rev-parse", "--abbrev-ref", "HEAD"], workingDirectory: rootRepo, timeoutSeconds: 8)
        let baseBranch = curBranchRes.stdout.trimmingCharacters(in: .whitespacesAndNewlines)

        let slug = label.lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let suffix = String(UUID().uuidString.prefix(6)).lowercased()
        let branchName = "agy/\(slug.isEmpty ? "thread" : String(slug.prefix(18)))-\(suffix)"

        let worktreesRoot = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".antigravity-worktrees", isDirectory: true)
            .appendingPathComponent(URL(fileURLWithPath: rootRepo).lastPathComponent, isDirectory: true)
        try? FileManager.default.createDirectory(at: worktreesRoot, withIntermediateDirectories: true)
        let targetPath = worktreesRoot.appendingPathComponent(branchName.replacingOccurrences(of: "/", with: "-")).path

        let addRes = await ShellRunner.run(
            executable: "/usr/bin/git",
            arguments: ["worktree", "add", "-b", branchName, targetPath],
            workingDirectory: rootRepo,
            timeoutSeconds: 20
        )
        guard addRes.exitCode == 0 else {
            return .failure(NSError(domain: "Worktree", code: Int(addRes.exitCode), userInfo: [NSLocalizedDescriptionKey: addRes.stderr.isEmpty ? "创建 Worktree 失败" : addRes.stderr]))
        }

        return .success(GitWorktreeInfo(
            sourceRepoPath: rootRepo,
            worktreePath: targetPath,
            branchName: branchName,
            baseBranch: baseBranch.isEmpty ? "main" : baseBranch
        ))
    }

    func removeGitWorktree(_ info: GitWorktreeInfo) async -> CommandResult {
        let rm = await ShellRunner.run(
            executable: "/usr/bin/git",
            arguments: ["worktree", "remove", "--force", info.worktreePath],
            workingDirectory: info.sourceRepoPath,
            timeoutSeconds: 15
        )
        _ = await ShellRunner.run(
            executable: "/usr/bin/git",
            arguments: ["branch", "-D", info.branchName],
            workingDirectory: info.sourceRepoPath,
            timeoutSeconds: 10
        )
        return rm
    }

    func mergeGitWorktree(_ info: GitWorktreeInfo) async -> CommandResult {
        // Auto-commit any uncommitted changes inside worktree first so nothing is lost
        let status = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["status", "--porcelain"], workingDirectory: info.worktreePath, timeoutSeconds: 8)
        if !status.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            _ = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["add", "-A"], workingDirectory: info.worktreePath, timeoutSeconds: 10)
            _ = await ShellRunner.run(executable: "/usr/bin/git", arguments: ["commit", "-m", "Antigravity worktree changes (\(info.branchName))"], workingDirectory: info.worktreePath, timeoutSeconds: 15)
        }
        return await ShellRunner.run(
            executable: "/usr/bin/git",
            arguments: ["merge", "--no-ff", info.branchName, "-m", "Merge Antigravity thread \(info.branchName)"],
            workingDirectory: info.sourceRepoPath,
            timeoutSeconds: 20
        )
    }

    func listArtifacts(conversationId: String?) -> [ArtifactFileItem] {
        var dir = brainDirectoryPath
        if let cid = conversationId, !cid.isEmpty {
            let candidate = "\(brainDirectoryPath)/\(cid)"
            if FileManager.default.fileExists(atPath: candidate) {
                dir = candidate
            }
        }
        var items: [ArtifactFileItem] = []
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(atPath: dir) else { return [] }
        while let rel = enumerator.nextObject() as? String {
            if rel.contains(".system_generated") || rel.hasPrefix(".") { continue }
            guard rel.hasSuffix(".md") || rel.hasSuffix(".txt") || rel.hasSuffix(".json") || rel.hasSuffix(".png") else { continue }
            let full = "\(dir)/\(rel)"
            if let attrs = try? fm.attributesOfItem(atPath: full) {
                let mod = (attrs[.modificationDate] as? Date) ?? Date()
                let size = (attrs[.size] as? Int64) ?? 0
                items.append(ArtifactFileItem(name: rel, path: full, modifiedAt: mod, sizeBytes: size))
            }
            if items.count >= 60 { break }
        }
        // Prioritize walkthrough.md and plan docs first, like Antigravity 2.0
        return items.sorted { a, b in
            if a.isWalkthrough != b.isWalkthrough { return a.isWalkthrough }
            if a.isPlan != b.isPlan { return a.isPlan }
            return a.modifiedAt > b.modifiedAt
        }
    }

    func listWorkspaceFiles(in workspace: String, query: String, limit: Int = 25) -> [String] {
        guard FileManager.default.fileExists(atPath: workspace) else { return [] }
        let fm = FileManager.default
        let lowerQuery = query.lowercased()
        var matches: [String] = []
        let ignored: Set<String> = [".git", "node_modules", ".build", "DerivedData", ".DS_Store", "dist", "build", ".venv", "__pycache__"]

        guard let enumerator = fm.enumerator(atPath: workspace) else { return [] }
        var scanned = 0
        while let rel = enumerator.nextObject() as? String {
            scanned += 1
            if scanned > 2500 { break }
            let firstComp = rel.split(separator: "/").first.map(String.init) ?? rel
            if ignored.contains(firstComp) {
                enumerator.skipDescendants()
                continue
            }
            if lowerQuery.isEmpty || rel.lowercased().contains(lowerQuery) {
                matches.append(rel)
                if matches.count >= limit { break }
            }
        }
        return matches
    }
}
