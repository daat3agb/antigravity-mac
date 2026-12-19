import Foundation

enum StreamJSONEvent {
    case log(String)
    case sessionId(String)
    case thoughtDelta(String)
    case textDelta(String)
    case toolUse(ToolCallItem)
    case toolResult(toolId: String, output: String, isError: Bool)
    case result(tokenInfo: String?)
    case error(String)
}

/// Runs `agy -p ... --output-format stream-json` as a streaming subprocess.
final class StreamJSONRunner {
    private var activeProcess: Process?
    private let queue = DispatchQueue(label: "com.antigravity.mac.streamjson")

    func cancel() {
        if let proc = activeProcess, proc.isRunning {
            proc.terminate()
        }
        activeProcess = nil
    }

    func runPrompt(
        agyBinary: String,
        prompt: String,
        attachments: [AttachmentItem],
        workingDirectory: String,
        conversationId: String?,
        model: String,
        effort: ReasoningEffort,
        mode: AgentExecutionMode,
        sandbox: Bool,
        skipPermissions: Bool,
        additionalDirs: [String],
        onEvent: @escaping (StreamJSONEvent) -> Void
    ) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async { [weak self] in
                guard let self = self else {
                    continuation.resume()
                    return
                }

                var fullPrompt = prompt
                if !attachments.isEmpty {
                    let refs = attachments.map { "@\($0.path)" }.joined(separator: "\n")
                    fullPrompt += "\n\n附件:\n\(refs)"
                }

                var args: [String] = [
                    "-p", fullPrompt,
                    "--output-format", "stream-json",
                    "--mode", mode.rawValue,
                    "--effort", effort.rawValue
                ]
                if !model.isEmpty {
                    args.append(contentsOf: ["--model", model])
                }
                if let convId = conversationId, !convId.isEmpty {
                    args.append(contentsOf: ["--conversation", convId])
                }
                if sandbox {
                    args.append("--sandbox")
                }
                if skipPermissions {
                    args.append("--dangerously-skip-permissions")
                }
                for dir in additionalDirs where !dir.isEmpty {
                    args.append(contentsOf: ["--add-dir", dir])
                }

                let proc = Process()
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

                let outPipe = Pipe()
                let errPipe = Pipe()
                proc.standardOutput = outPipe
                proc.standardError = errPipe
                self.activeProcess = proc

                final class StreamBufferBox: @unchecked Sendable {
                    var buffer = Data()
                    var stderrLines: [String] = []
                }
                let box = StreamBufferBox()
                let parseQueue = DispatchQueue(label: "com.antigravity.mac.streamjson.parse")

                outPipe.fileHandleForReading.readabilityHandler = { handle in
                    let chunk = handle.availableData
                    if chunk.isEmpty {
                        handle.readabilityHandler = nil
                        return
                    }
                    parseQueue.async {
                        box.buffer.append(chunk)
                        while let nl = box.buffer.firstIndex(of: 0x0A) {
                            let lineData = box.buffer.subdata(in: 0..<nl)
                            box.buffer.removeSubrange(0...nl)
                            self.parseNDJSONLine(lineData, onEvent: onEvent)
                        }
                    }
                }

                errPipe.fileHandleForReading.readabilityHandler = { handle in
                    let chunk = handle.availableData
                    if chunk.isEmpty {
                        handle.readabilityHandler = nil
                        return
                    }
                    if let s = String(data: chunk, encoding: .utf8) {
                        let cleaned = ShellRunner.stripANSI(s).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !cleaned.isEmpty {
                            parseQueue.async {
                                box.stderrLines.append(cleaned)
                                onEvent(.log("[CLI stderr] \(cleaned)"))
                            }
                        }
                    }
                }

                onEvent(.log("[CLI] 启动 stream-json: agy \(args.joined(separator: " "))"))

                do {
                    try proc.run()
                } catch {
                    onEvent(.error("无法启动 agy: \(error.localizedDescription)"))
                    self.activeProcess = nil
                    continuation.resume()
                    return
                }

                proc.waitUntilExit()
                outPipe.fileHandleForReading.readabilityHandler = nil
                errPipe.fileHandleForReading.readabilityHandler = nil

                parseQueue.sync {
                    if !box.buffer.isEmpty {
                        self.parseNDJSONLine(box.buffer, onEvent: onEvent)
                        box.buffer.removeAll()
                    }
                    if proc.terminationStatus != 0 && proc.terminationReason != .uncaughtSignal {
                        let errMsg = box.stderrLines.joined(separator: "\n")
                        if !errMsg.isEmpty {
                            onEvent(.error("agy 执行失败 (exit \(proc.terminationStatus)): \(errMsg)"))
                        }
                    }
                }

                self.activeProcess = nil
                continuation.resume()
            }
        }
    }

    private func parseNDJSONLine(_ data: Data, onEvent: @escaping (StreamJSONEvent) -> Void) {
        guard let lineStr = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !lineStr.isEmpty else { return }

        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            // Plain text fallback if CLI prints raw line
            onEvent(.textDelta(ShellRunner.stripANSI(lineStr) + "\n"))
            return
        }

        if let convId = (obj["conversation_id"] as? String)
            ?? (obj["conversationId"] as? String)
            ?? (obj["session_id"] as? String)
            ?? (obj["sessionId"] as? String),
           !convId.isEmpty {
            onEvent(.sessionId(convId))
        }

        let type = (obj["type"] as? String ?? "").lowercased()
        switch type {
        case "system", "init":
            onEvent(.log("[stream-json] \(lineStr)"))

        case "thought", "thinking", "reasoning":
            if let delta = (obj["delta"] as? String) ?? (obj["text"] as? String) ?? (obj["content"] as? String) {
                onEvent(.thoughtDelta(delta))
            }

        case "assistant", "message", "content_block_delta", "text":
            if let delta = obj["delta"] as? [String: Any] {
                if let text = delta["text"] as? String {
                    onEvent(.textDelta(text))
                } else if let thinking = delta["thinking"] as? String {
                    onEvent(.thoughtDelta(thinking))
                }
            } else if let deltaStr = obj["delta"] as? String {
                onEvent(.textDelta(deltaStr))
            } else if let text = obj["text"] as? String {
                onEvent(.textDelta(text))
            } else if let msg = obj["message"] as? [String: Any] {
                handleMessageObject(msg, onEvent: onEvent)
            } else if let content = obj["content"] as? String {
                onEvent(.textDelta(content))
            } else if let contentBlocks = obj["content"] as? [[String: Any]] {
                handleContentBlocks(contentBlocks, onEvent: onEvent)
            }

        case "tool_use", "tool_call":
            let id = (obj["tool_id"] as? String) ?? (obj["id"] as? String) ?? UUID().uuidString
            let name = (obj["name"] as? String) ?? (obj["tool_name"] as? String) ?? "Tool"
            let inputObj = obj["input"] ?? obj["parameters"] ?? obj["args"]
            let inputSummary = serializeValue(inputObj)
            let item = ToolCallItem(
                id: id,
                title: name,
                kind: inferKind(from: name),
                status: .inProgress,
                inputSummary: inputSummary
            )
            onEvent(.toolUse(item))

        case "tool_result":
            let id = (obj["tool_id"] as? String) ?? (obj["tool_use_id"] as? String) ?? (obj["id"] as? String) ?? ""
            let isErr = (obj["is_error"] as? Bool) ?? ((obj["status"] as? String)?.lowercased() == "failed")
            let output = serializeValue(obj["output"] ?? obj["content"] ?? obj["result"])
            onEvent(.toolResult(toolId: id, output: output, isError: isErr))

        case "result":
            if let text = obj["result"] as? String, !text.isEmpty {
                // Only emit if no streaming deltas preceded or caller handles dedup
                onEvent(.log("[stream-json result] completed"))
            }
            var info: String?
            if let stats = obj["stats"] as? [String: Any] {
                let inp = stats["input_tokens"] as? Int
                let out = stats["output_tokens"] as? Int
                if let inp = inp, let out = out {
                    info = "输入 \(inp) · 输出 \(out) tokens"
                }
            } else if let usage = obj["usage"] as? [String: Any] {
                let inp = usage["input_tokens"] as? Int
                let out = usage["output_tokens"] as? Int
                if let inp = inp, let out = out {
                    info = "输入 \(inp) · 输出 \(out) tokens"
                }
            }
            onEvent(.result(tokenInfo: info))

        case "error":
            let msg = (obj["message"] as? String) ?? (obj["error"] as? String) ?? lineStr
            onEvent(.error(msg))

        default:
            onEvent(.log("[stream-json:\(type)] \(lineStr)"))
        }
    }

    private func handleMessageObject(_ msg: [String: Any], onEvent: @escaping (StreamJSONEvent) -> Void) {
        if let contentStr = msg["content"] as? String, !contentStr.isEmpty {
            onEvent(.textDelta(contentStr))
        } else if let blocks = msg["content"] as? [[String: Any]] {
            handleContentBlocks(blocks, onEvent: onEvent)
        }
    }

    private func handleContentBlocks(_ blocks: [[String: Any]], onEvent: @escaping (StreamJSONEvent) -> Void) {
        for block in blocks {
            let bType = (block["type"] as? String ?? "").lowercased()
            switch bType {
            case "text":
                if let t = block["text"] as? String {
                    onEvent(.textDelta(t))
                }
            case "thinking", "thought":
                if let t = (block["thinking"] as? String) ?? (block["text"] as? String) {
                    onEvent(.thoughtDelta(t))
                }
            case "tool_use", "tool_call":
                let id = (block["id"] as? String) ?? (block["tool_id"] as? String) ?? UUID().uuidString
                let name = (block["name"] as? String) ?? "Tool"
                let inputSummary = serializeValue(block["input"] ?? block["args"])
                onEvent(.toolUse(ToolCallItem(
                    id: id,
                    title: name,
                    kind: inferKind(from: name),
                    status: .inProgress,
                    inputSummary: inputSummary
                )))
            case "tool_result":
                let id = (block["tool_use_id"] as? String) ?? (block["id"] as? String) ?? ""
                let out = serializeValue(block["content"] ?? block["output"])
                let isErr = (block["is_error"] as? Bool) ?? false
                onEvent(.toolResult(toolId: id, output: out, isError: isErr))
            default:
                break
            }
        }
    }

    private func inferKind(from toolName: String) -> String {
        let lower = toolName.lowercased()
        if lower.contains("read") || lower.contains("view") { return "read" }
        if lower.contains("write") || lower.contains("edit") || lower.contains("replace") { return "edit" }
        if lower.contains("bash") || lower.contains("command") || lower.contains("shell") || lower.contains("exec") { return "execute" }
        if lower.contains("grep") || lower.contains("search") || lower.contains("find") { return "search" }
        if lower.contains("web") || lower.contains("fetch") || lower.contains("browser") { return "fetch" }
        return "other"
    }

    private func serializeValue(_ val: Any?) -> String {
        guard let val = val else { return "" }
        if let s = val as? String { return s }
        if JSONSerialization.isValidJSONObject(val),
           let data = try? JSONSerialization.data(withJSONObject: val, options: [.prettyPrinted, .sortedKeys]),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return "\(val)"
    }
}
