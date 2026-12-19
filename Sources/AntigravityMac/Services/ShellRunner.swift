import Foundation

struct CommandResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String
}

enum ShellRunner {
    static var bundledAgyBinary: String? {
        guard let resURL = Bundle.main.resourceURL else { return nil }
        let candidate = resURL.appendingPathComponent("bin/agy").path
        return FileManager.default.isExecutableFile(atPath: candidate) ? candidate : nil
    }

    static var enrichedEnvironment: [String: String] {
        var env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var extraPaths: [String] = []
        if let resURL = Bundle.main.resourceURL {
            let bundledBinDir = resURL.appendingPathComponent("bin").path
            if FileManager.default.fileExists(atPath: bundledBinDir) {
                extraPaths.append(bundledBinDir)
            }
        }
        extraPaths.append(contentsOf: [
            "\(home)/.local/bin",
            "/usr/local/bin",
            "/opt/homebrew/bin",
            "/opt/homebrew/sbin",
            "\(home)/.nvm/versions/node",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ])
        let existing = env["PATH"] ?? ""
        let parts = (extraPaths + existing.split(separator: ":").map(String.init))
        var seen = Set<String>()
        let merged = parts.filter { !$0.isEmpty && seen.insert($0).inserted }
        env["PATH"] = merged.joined(separator: ":")
        env["HOME"] = home
        env["LANG"] = env["LANG"] ?? "en_US.UTF-8"
        env["TERM"] = "dumb"
        env["NO_COLOR"] = "1"
        return env
    }

    static func resolveAgyBinary(customPath: String = "") -> String {
        let trimmed = customPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, FileManager.default.isExecutableFile(atPath: trimmed) {
            return trimmed
        }
        // Prefer bundled agy inside Antigravity.app for zero-setup all-in-one experience
        if let bundled = bundledAgyBinary {
            return bundled
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.local/bin/agy",
            "/usr/local/bin/agy",
            "/opt/homebrew/bin/agy",
            "\(home)/bin/agy"
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return "/usr/bin/env"
    }

    static func run(
        executable: String,
        arguments: [String],
        workingDirectory: String? = nil,
        timeoutSeconds: TimeInterval = 30
    ) async -> CommandResult {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                if executable == "/usr/bin/env" {
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
                    process.arguments = ["agy"] + arguments
                } else {
                    process.executableURL = URL(fileURLWithPath: executable)
                    process.arguments = arguments
                }
                if let cwd = workingDirectory, !cwd.isEmpty,
                   FileManager.default.fileExists(atPath: cwd) {
                    process.currentDirectoryURL = URL(fileURLWithPath: cwd)
                }
                process.environment = enrichedEnvironment

                let outPipe = Pipe()
                let errPipe = Pipe()
                process.standardOutput = outPipe
                process.standardError = errPipe

                final class DataBox: @unchecked Sendable {
                    var value = Data()
                }
                let outBox = DataBox()
                let errBox = DataBox()
                let group = DispatchGroup()

                group.enter()
                DispatchQueue.global(qos: .utility).async {
                    outBox.value = outPipe.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                }
                group.enter()
                DispatchQueue.global(qos: .utility).async {
                    errBox.value = errPipe.fileHandleForReading.readDataToEndOfFile()
                    group.leave()
                }

                do {
                    try process.run()
                } catch {
                    continuation.resume(returning: CommandResult(
                        exitCode: -1,
                        stdout: "",
                        stderr: "无法启动进程 \(executable): \(error.localizedDescription)"
                    ))
                    return
                }

                let deadline = DispatchTime.now() + timeoutSeconds
                let waitQueue = DispatchQueue.global(qos: .utility)
                let sem = DispatchSemaphore(value: 0)
                waitQueue.async {
                    process.waitUntilExit()
                    sem.signal()
                }
                if sem.wait(timeout: deadline) == .timedOut {
                    process.terminate()
                }
                group.wait()

                let stdout = String(data: outBox.value, encoding: .utf8) ?? ""
                let stderr = String(data: errBox.value, encoding: .utf8) ?? ""
                continuation.resume(returning: CommandResult(
                    exitCode: process.terminationStatus,
                    stdout: stripANSI(stdout),
                    stderr: stripANSI(stderr)
                ))
            }
        }
    }

    static func runShellCommand(
        _ command: String,
        workingDirectory: String,
        timeoutSeconds: TimeInterval = 60
    ) async -> CommandResult {
        await run(
            executable: "/bin/zsh",
            arguments: ["-lc", command],
            workingDirectory: workingDirectory,
            timeoutSeconds: timeoutSeconds
        )
    }

    static func stripANSI(_ input: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: "\\x1B\\[[0-9;?]*[ -/]*[@-~]",
            options: []
        ) else { return input }
        let range = NSRange(input.startIndex..., in: input)
        return regex.stringByReplacingMatches(in: input, options: [], range: range, withTemplate: "")
    }
}
