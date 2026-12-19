import Foundation

/// Events emitted by the ACP JSON-RPC stdio client.
enum ACPEvent {
    case log(String)
    case thoughtChunk(sessionId: String, text: String)
    case messageChunk(sessionId: String, text: String)
    case toolCallStart(sessionId: String, item: ToolCallItem)
    case toolCallUpdate(sessionId: String, toolCallId: String, title: String?, status: ToolCallStatus?, output: String?, locations: [String]?)
    case planUpdate(sessionId: String, entries: [PlanEntry])
    case availableCommands(sessionId: String, commands: [SlashCommandInfo])
    case modeChanged(sessionId: String, modeId: String)
    case permissionRequested(PermissionRequest)
    case disconnected(String)
}

/// JSON-RPC 2.0 client communicating with `agy acp --stdio`.
final class ACPClient {
    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutPipe: Pipe?
    private var stderrPipe: Pipe?

    private let ioQueue = DispatchQueue(label: "com.antigravity.mac.acp.io")
    private let stateLock = NSLock()
    private var nextRequestId: Int = 1
    private var pendingRequests: [String: (Result<[String: Any], Error>) -> Void] = [:]
    private var stdoutBuffer = Data()
    private var isInitialized = false
    private var currentCwd: String = ""
    private var currentSandbox: Bool = true
    private var currentSkipPermissions: Bool = false

    var onEvent: ((ACPEvent) -> Void)?

    var isRunning: Bool {
        process?.isRunning == true && isInitialized
    }

    func startIfNeeded(
        agyBinary: String,
        workingDirectory: String,
        sandbox: Bool,
        skipPermissions: Bool,
        additionalDirs: [String] = []
    ) async throws {
        if isRunning, currentCwd == workingDirectory, currentSandbox == sandbox, currentSkipPermissions == skipPermissions {
            return
        }
        stop()

        let proc = Process()
        var args = ["acp", "--stdio"]
        if sandbox {
            args.append("--sandbox")
        }
        if skipPermissions {
            args.append("--dangerously-skip-permissions")
        }
        for dir in additionalDirs where !dir.isEmpty {
            args.append(contentsOf: ["--add-dir", dir])
        }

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

        let inPipe = Pipe()
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardInput = inPipe
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        self.process = proc
        self.stdinHandle = inPipe.fileHandleForWriting
        self.stdoutPipe = outPipe
        self.stderrPipe = errPipe
        self.stdoutBuffer = Data()
        self.currentCwd = workingDirectory
        self.currentSandbox = sandbox
        self.currentSkipPermissions = skipPermissions

        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard let self = self else { return }
            if data.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            self.ioQueue.async {
                self.handleStdoutData(data)
            }
        }

        errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard let self = self else { return }
            if data.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            if let text = String(data: data, encoding: .utf8), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                self.emit(.log("[ACP stderr] \(ShellRunner.stripANSI(text).trimmingCharacters(in: .whitespacesAndNewlines))"))
            }
        }

        proc.terminationHandler = { [weak self] p in
            guard let self = self else { return }
            self.isInitialized = false
            self.failAllPending(NSError(
                domain: "ACPClient",
                code: Int(p.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: "ACP 进程已退出 (code \(p.terminationStatus))"]
            ))
            self.emit(.disconnected("ACP 进程已退出 (exit code \(p.terminationStatus))"))
        }

        try proc.run()
        emit(.log("[ACP] 启动进程: \(agyBinary) \(args.joined(separator: " "))"))

        // Perform ACP initialize handshake
        let initParams: [String: Any] = [
            "protocolVersion": 1,
            "clientCapabilities": [
                "fs": [
                    "readTextFile": false,
                    "writeTextFile": false
                ],
                "terminal": false
            ],
            "clientInfo": [
                "name": "AntigravityMac",
                "title": "Antigravity for macOS 12",
                "version": "1.0.0"
            ]
        ]

        let initResult = try await sendRequest(method: "initialize", params: initParams, timeout: 25)
        isInitialized = true
        emit(.log("[ACP] initialize 成功: \(compactJSON(initResult))"))
    }

    func stop() {
        stdoutPipe?.fileHandleForReading.readabilityHandler = nil
        stderrPipe?.fileHandleForReading.readabilityHandler = nil
        if let proc = process, proc.isRunning {
            proc.terminate()
        }
        process = nil
        stdinHandle = nil
        stdoutPipe = nil
        stderrPipe = nil
        isInitialized = false
        failAllPending(NSError(domain: "ACPClient", code: -999, userInfo: [NSLocalizedDescriptionKey: "ACP 连接已关闭"]))
    }

    func createSession(workingDirectory: String) async throws -> (sessionId: String, modes: [String], currentMode: String?, models: [String]) {
        let params: [String: Any] = [
            "cwd": workingDirectory,
            "mcpServers": []
        ]
        let result = try await sendRequest(method: "session/new", params: params, timeout: 25)
        guard let sessionId = result["sessionId"] as? String else {
            throw NSError(domain: "ACPClient", code: -2, userInfo: [NSLocalizedDescriptionKey: "session/new 未返回 sessionId"])
        }

        var modes: [String] = []
        var currentMode: String?
        if let modesObj = result["modes"] as? [String: Any] {
            currentMode = modesObj["currentModeId"] as? String
            if let avail = modesObj["availableModes"] as? [[String: Any]] {
                modes = avail.compactMap { $0["id"] as? String }
            }
        }
        var models: [String] = []
        if let modelsObj = result["models"] as? [String: Any],
           let avail = modelsObj["availableModels"] as? [[String: Any]] {
            models = avail.compactMap { $0["modelId"] as? String ?? $0["id"] as? String }
        }
        emit(.log("[ACP] session/new => \(sessionId)"))
        return (sessionId, modes, currentMode, models)
    }

    func setMode(sessionId: String, modeId: String) async {
        do {
            _ = try await sendRequest(method: "session/set_mode", params: [
                "sessionId": sessionId,
                "modeId": modeId
            ], timeout: 10)
        } catch {
            emit(.log("[ACP] set_mode(\(modeId)) 忽略错误: \(error.localizedDescription)"))
        }
    }

    func setModel(sessionId: String, modelId: String) async {
        guard !modelId.isEmpty else { return }
        do {
            _ = try await sendRequest(method: "session/set_model", params: [
                "sessionId": sessionId,
                "modelId": modelId
            ], timeout: 10)
        } catch {
            // Try newer ACP config option method if set_model isn't supported
            do {
                _ = try await sendRequest(method: "session/set_config_option", params: [
                    "sessionId": sessionId,
                    "configId": "model",
                    "value": modelId
                ], timeout: 10)
            } catch {
                emit(.log("[ACP] set_model(\(modelId)) 未生效: \(error.localizedDescription)"))
            }
        }
    }

    func sendPrompt(
        sessionId: String,
        text: String,
        attachments: [AttachmentItem]
    ) async throws -> [String: Any] {
        var contentBlocks: [[String: Any]] = []

        var promptText = text
        let nonImageFiles = attachments.filter { !$0.isImage }
        if !nonImageFiles.isEmpty {
            let refs = nonImageFiles.map { "@\($0.path)" }.joined(separator: "\n")
            promptText = "\(promptText)\n\n附件文件:\n\(refs)"
        }
        contentBlocks.append([
            "type": "text",
            "text": promptText
        ])

        for item in attachments where item.isImage {
            if let data = try? Data(contentsOf: URL(fileURLWithPath: item.path)) {
                contentBlocks.append([
                    "type": "image",
                    "mimeType": item.mimeType,
                    "data": data.base64EncodedString()
                ])
            }
        }

        let params: [String: Any] = [
            "sessionId": sessionId,
            "prompt": contentBlocks
        ]
        // Long timeout because agent turns can run tools for several minutes
        return try await sendRequest(method: "session/prompt", params: params, timeout: 1800)
    }

    func cancelSession(sessionId: String) {
        let notification: [String: Any] = [
            "jsonrpc": "2.0",
            "method": "session/cancel",
            "params": ["sessionId": sessionId]
        ]
        writeJSON(notification)
        emit(.log("[ACP] 发送 session/cancel (\(sessionId))"))
    }

    func respondToPermission(requestId: String, optionId: String?) {
        let idValue: Any = Int(requestId) ?? requestId
        let outcome: [String: Any]
        if let optionId = optionId {
            outcome = [
                "outcome": "selected",
                "optionId": optionId
            ]
        } else {
            outcome = [
                "outcome": "cancelled"
            ]
        }
        let response: [String: Any] = [
            "jsonrpc": "2.0",
            "id": idValue,
            "result": [
                "outcome": outcome
            ]
        ]
        writeJSON(response)
        emit(.log("[ACP] 已回复权限请求 #\(requestId): \(optionId ?? "cancelled")"))
    }

    // MARK: - Low-level JSON-RPC I/O

    private func sendRequest(method: String, params: [String: Any], timeout: TimeInterval) async throws -> [String: Any] {
        let reqId: Int = {
            stateLock.lock()
            defer { stateLock.unlock() }
            let id = nextRequestId
            nextRequestId += 1
            return id
        }()
        let idKey = String(reqId)

        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": reqId,
            "method": method,
            "params": params
        ]

        return try await withCheckedThrowingContinuation { continuation in
            var completed = false
            let finish: (Result<[String: Any], Error>) -> Void = { result in
                self.stateLock.lock()
                guard !completed else {
                    self.stateLock.unlock()
                    return
                }
                completed = true
                self.pendingRequests.removeValue(forKey: idKey)
                self.stateLock.unlock()
                continuation.resume(with: result)
            }

            stateLock.lock()
            pendingRequests[idKey] = finish
            stateLock.unlock()

            writeJSON(payload)

            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
                finish(.failure(NSError(
                    domain: "ACPClient",
                    code: -408,
                    userInfo: [NSLocalizedDescriptionKey: "ACP 请求 \(method) 超时"]
                )))
            }
        }
    }

    private func writeJSON(_ dict: [String: Any]) {
        ioQueue.async { [weak self] in
            guard let self = self, let handle = self.stdinHandle else { return }
            guard let data = try? JSONSerialization.data(withJSONObject: dict, options: []) else { return }
            var line = data
            line.append(0x0A)
            handle.write(line)
        }
    }

    private func handleStdoutData(_ data: Data) {
        stdoutBuffer.append(data)
        while let newlineIndex = stdoutBuffer.firstIndex(of: 0x0A) {
            let lineData = stdoutBuffer.subdata(in: 0..<newlineIndex)
            stdoutBuffer.removeSubrange(0...newlineIndex)
            guard !lineData.isEmpty else { continue }
            processLine(lineData)
        }
    }

    private func processLine(_ data: Data) {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            if let raw = String(data: data, encoding: .utf8), !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                emit(.log("[ACP stdout] \(raw)"))
            }
            return
        }

        let hasMethod = obj["method"] is String
        let rawId = obj["id"]

        // 1. Response to one of our outgoing requests (has id, no method)
        if !hasMethod, let rawId = rawId {
            let idKey = "\(rawId)"
            stateLock.lock()
            let callback = pendingRequests.removeValue(forKey: idKey)
            stateLock.unlock()

            if let errorObj = obj["error"] as? [String: Any] {
                let message = errorObj["message"] as? String ?? "ACP 返回未知错误"
                let code = errorObj["code"] as? Int ?? -1
                callback?(.failure(NSError(domain: "ACPClient", code: code, userInfo: [NSLocalizedDescriptionKey: message])))
            } else if let result = obj["result"] as? [String: Any] {
                callback?(.success(result))
            } else {
                callback?(.success([:]))
            }
            return
        }

        // 2. Incoming request from Agent to Client (has method AND id)
        if let method = obj["method"] as? String, let rawId = rawId {
            let idKey = "\(rawId)"
            let params = obj["params"] as? [String: Any] ?? [:]
            handleIncomingRequest(id: idKey, method: method, params: params)
            return
        }

        // 3. Incoming notification from Agent (has method, no id)
        if let method = obj["method"] as? String {
            let params = obj["params"] as? [String: Any] ?? [:]
            handleNotification(method: method, params: params)
        }
    }

    private func handleIncomingRequest(id: String, method: String, params: [String: Any]) {
        if method == "session/request_permission" {
            let sessionId = params["sessionId"] as? String ?? ""
            let toolCall = params["toolCall"] as? [String: Any]
            let title = (toolCall?["title"] as? String)
                ?? (params["message"] as? String)
                ?? (params["title"] as? String)
                ?? "Agent 请求执行权限"
            let kind = (toolCall?["kind"] as? String) ?? "execute"
            var detailsParts: [String] = []
            if let rawInput = toolCall?["rawInput"] {
                detailsParts.append(compactJSON(rawInput))
            }
            if let locations = toolCall?["locations"] as? [[String: Any]] {
                let paths = locations.compactMap { $0["path"] as? String }
                if !paths.isEmpty {
                    detailsParts.append("路径: " + paths.joined(separator: ", "))
                }
            }
            if let msg = params["message"] as? String, msg != title {
                detailsParts.append(msg)
            }

            var options: [PermissionOption] = []
            if let rawOptions = params["options"] as? [[String: Any]] {
                for opt in rawOptions {
                    let optId = (opt["optionId"] as? String) ?? (opt["id"] as? String) ?? UUID().uuidString
                    let name = (opt["name"] as? String) ?? optId
                    let optKind = (opt["kind"] as? String) ?? "allow_once"
                    options.append(PermissionOption(id: optId, name: name, kind: optKind))
                }
            }
            if options.isEmpty {
                options = [
                    PermissionOption(id: "allow_once", name: "允许一次", kind: "allow_once"),
                    PermissionOption(id: "reject_once", name: "拒绝", kind: "reject_once")
                ]
            }

            let req = PermissionRequest(
                id: id,
                sessionId: sessionId,
                title: title,
                details: detailsParts.joined(separator: "\n"),
                toolKind: kind,
                options: options
            )
            emit(.permissionRequested(req))
            return
        }

        // Unsupported reverse method: respond with JSON-RPC Method Not Found
        let idValue: Any = Int(id) ?? id
        writeJSON([
            "jsonrpc": "2.0",
            "id": idValue,
            "error": [
                "code": -32601,
                "message": "Method \(method) not implemented by AntigravityMac"
            ]
        ])
    }

    private func handleNotification(method: String, params: [String: Any]) {
        guard method == "session/update" else {
            emit(.log("[ACP notify] \(method)"))
            return
        }
        let sessionId = params["sessionId"] as? String ?? ""
        let update = params["update"] as? [String: Any] ?? params
        let updateType = (update["sessionUpdate"] as? String) ?? (update["type"] as? String) ?? ""

        switch updateType {
        case "agent_thought_chunk", "agent_thought":
            if let text = extractText(from: update), !text.isEmpty {
                emit(.thoughtChunk(sessionId: sessionId, text: text))
            }
        case "agent_message_chunk", "agent_message":
            if let text = extractText(from: update), !text.isEmpty {
                emit(.messageChunk(sessionId: sessionId, text: text))
            }
        case "tool_call":
            let toolId = (update["toolCallId"] as? String) ?? (update["id"] as? String) ?? UUID().uuidString
            let title = (update["title"] as? String) ?? (update["name"] as? String) ?? "工具调用"
            let kind = (update["kind"] as? String) ?? "other"
            let statusStr = (update["status"] as? String) ?? "in_progress"
            let status = parseToolStatus(statusStr)
            let inputSummary = update["rawInput"].map { compactJSON($0) } ?? ""
            let locs = extractLocations(from: update)
            let output = extractToolContent(from: update)
            let item = ToolCallItem(
                id: toolId,
                title: title,
                kind: kind,
                status: status,
                inputSummary: inputSummary,
                output: output,
                locations: locs
            )
            emit(.toolCallStart(sessionId: sessionId, item: item))
        case "tool_call_update":
            let toolId = (update["toolCallId"] as? String) ?? (update["id"] as? String) ?? ""
            guard !toolId.isEmpty else { return }
            let title = update["title"] as? String
            let status = (update["status"] as? String).map(parseToolStatus)
            let output = extractToolContent(from: update)
            let locs = extractLocations(from: update)
            emit(.toolCallUpdate(
                sessionId: sessionId,
                toolCallId: toolId,
                title: title,
                status: status,
                output: output.isEmpty ? nil : output,
                locations: locs.isEmpty ? nil : locs
            ))
        case "plan":
            if let entries = update["entries"] as? [[String: Any]] {
                let parsed = entries.map { e in
                    PlanEntry(
                        content: (e["content"] as? String) ?? "",
                        status: (e["status"] as? String) ?? "pending",
                        priority: (e["priority"] as? String) ?? "medium"
                    )
                }
                emit(.planUpdate(sessionId: sessionId, entries: parsed))
            }
        case "available_commands_update":
            if let cmds = update["availableCommands"] as? [[String: Any]] {
                let parsed = cmds.compactMap { c -> SlashCommandInfo? in
                    guard let name = c["name"] as? String else { return nil }
                    let slash = name.hasPrefix("/") ? name : "/\(name)"
                    let desc = (c["description"] as? String) ?? ""
                    return SlashCommandInfo(command: slash, description: desc, category: "CLI")
                }
                if !parsed.isEmpty {
                    emit(.availableCommands(sessionId: sessionId, commands: parsed))
                }
            }
        case "current_mode_update":
            if let modeId = update["currentModeId"] as? String {
                emit(.modeChanged(sessionId: sessionId, modeId: modeId))
            }
        default:
            emit(.log("[ACP update:\(updateType)] \(compactJSON(update))"))
        }
    }

    private func extractText(from update: [String: Any]) -> String? {
        if let contentDict = update["content"] as? [String: Any] {
            if let text = contentDict["text"] as? String {
                return text
            }
        }
        if let contentStr = update["content"] as? String {
            return contentStr
        }
        if let text = update["text"] as? String {
            return text
        }
        return nil
    }

    private func extractLocations(from update: [String: Any]) -> [String] {
        guard let raw = update["locations"] as? [[String: Any]] else { return [] }
        return raw.compactMap { loc in
            guard let path = loc["path"] as? String else { return nil }
            if let line = loc["line"] as? Int {
                return "\(path):\(line)"
            }
            return path
        }
    }

    private func extractToolContent(from update: [String: Any]) -> String {
        var parts: [String] = []
        if let rawOutput = update["rawOutput"] {
            if let s = rawOutput as? String, !s.isEmpty {
                parts.append(s)
            } else {
                let j = compactJSON(rawOutput)
                if !j.isEmpty && j != "{}" && j != "null" {
                    parts.append(j)
                }
            }
        }
        if let contentList = update["content"] as? [[String: Any]] {
            for item in contentList {
                if let inner = item["content"] as? [String: Any], let text = inner["text"] as? String {
                    parts.append(text)
                } else if let text = item["text"] as? String {
                    parts.append(text)
                } else if item["type"] as? String == "diff", let path = item["path"] as? String {
                    parts.append("修改文件: \(path)")
                }
            }
        }
        return parts.joined(separator: "\n")
    }

    private func parseToolStatus(_ s: String) -> ToolCallStatus {
        switch s.lowercased() {
        case "pending": return .pending
        case "in_progress", "running": return .inProgress
        case "completed", "done", "success": return .completed
        case "failed", "error": return .failed
        case "cancelled", "canceled": return .cancelled
        default: return .inProgress
        }
    }

    private func compactJSON(_ value: Any) -> String {
        if let s = value as? String { return s }
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]),
              let str = String(data: data, encoding: .utf8) else {
            return "\(value)"
        }
        return str
    }

    private func failAllPending(_ error: Error) {
        stateLock.lock()
        let callbacks = pendingRequests.values
        pendingRequests.removeAll()
        stateLock.unlock()
        for cb in callbacks {
            cb(.failure(error))
        }
    }

    private func emit(_ event: ACPEvent) {
        onEvent?(event)
    }
}
