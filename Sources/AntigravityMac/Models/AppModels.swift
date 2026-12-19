import Foundation
import SwiftUI

// MARK: - Navigation

enum SidebarSection: String, CaseIterable, Identifiable {
    case conversations = "对话"
    case projects = "项目"
    case scheduledTasks = "定时任务"
    case customizations = "插件与扩展"
    case usageAndServer = "额度与服务"
    case webHub = "官方 Hub"
    case settings = "设置"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .conversations: return "bubble.left.and.bubble.right"
        case .projects: return "folder"
        case .scheduledTasks: return "clock.arrow.circlepath"
        case .customizations: return "puzzlepiece.extension"
        case .usageAndServer: return "gauge"
        case .webHub: return "globe"
        case .settings: return "gearshape"
        }
    }
}

enum InspectorTab: String, CaseIterable, Identifiable {
    case activity = "活动与计划"
    case filesChanged = "文件变更"
    case artifacts = "产物"
    case terminal = "终端与日志"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .activity: return "list.bullet.rectangle"
        case .filesChanged: return "doc.badge.gearshape"
        case .artifacts: return "doc.richtext"
        case .terminal: return "terminal"
        }
    }
}

enum EngineMode: String, CaseIterable, Identifiable, Codable {
    case acp = "acp"
    case streamJSON = "stream-json"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .acp: return "ACP 协议（推荐）"
        case .streamJSON: return "CLI Stream-JSON"
        }
    }

    var description: String {
        switch self {
        case .acp: return "持久化 JSON-RPC 会话，支持实时思考流、工具状态和交互式权限审批。"
        case .streamJSON: return "通过 agy -p --output-format stream-json 逐轮执行，兼容性最强。"
        }
    }
}

enum AgentExecutionMode: String, CaseIterable, Identifiable, Codable {
    case acceptEdits = "accept-edits"
    case auto = "auto"
    case plan = "plan"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .acceptEdits: return "Accept Edits"
        case .auto: return "Auto"
        case .plan: return "Plan"
        }
    }

    var icon: String {
        switch self {
        case .acceptEdits: return "pencil.and.outline"
        case .auto: return "bolt.fill"
        case .plan: return "map"
        }
    }
}

enum ReasoningEffort: String, CaseIterable, Identifiable, Codable {
    case none = "none"
    case low = "low"
    case medium = "medium"
    case high = "high"
    case xhigh = "xhigh"
    case max = "max"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "无"
        case .low: return "Low"
        case .medium: return "Medium"
        case .high: return "High"
        case .xhigh: return "Extra High"
        case .max: return "Max"
        }
    }
}

// MARK: - Projects

struct WorkspaceProject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var path: String
    var additionalDirs: [String] = []
    var overrideModel: String?
    var overrideMode: AgentExecutionMode?
    var overrideEffort: ReasoningEffort?
    var overrideSandbox: Bool?
    var overrideFileAccessPolicy: String?
    var overrideInternetAccessPolicy: String?
    var overrideAutoExecPolicy: String?
    var createdAt: Date = Date()

    var existsOnDisk: Bool {
        FileManager.default.fileExists(atPath: path)
    }
}

// MARK: - Conversations & Messages

enum ConversationRunState: String, Codable {
    case idle
    case running
    case waitingPermission
    case error
}

struct AttachmentItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var path: String
    var mimeType: String
    var isImage: Bool
    var fileSize: Int64 = 0
}

enum ToolCallStatus: String, Codable {
    case pending
    case inProgress = "in_progress"
    case completed
    case failed
    case cancelled

    var color: Color {
        switch self {
        case .pending: return .secondary
        case .inProgress: return .blue
        case .completed: return .green
        case .failed: return .red
        case .cancelled: return .orange
        }
    }

    var icon: String {
        switch self {
        case .pending: return "clock"
        case .inProgress: return "arrow.triangle.2.circlepath"
        case .completed: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        case .cancelled: return "slash.circle"
        }
    }
}

struct ToolCallItem: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var kind: String // read, edit, execute, search, fetch, think, other
    var status: ToolCallStatus = .inProgress
    var inputSummary: String = ""
    var output: String = ""
    var locations: [String] = []
    var startedAt: Date = Date()
    var finishedAt: Date?

    var kindIcon: String {
        switch kind.lowercased() {
        case "read": return "doc.text"
        case "edit", "write": return "pencil"
        case "execute", "command", "bash", "shell": return "terminal"
        case "search", "grep", "find": return "magnifyingglass"
        case "fetch", "web", "browser": return "globe"
        case "delete": return "trash"
        default: return "wrench.and.screwdriver"
        }
    }
}

struct PlanEntry: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var content: String
    var status: String // pending, in_progress, completed
    var priority: String = "medium"
}

struct PermissionOption: Identifiable, Codable, Hashable {
    var id: String // optionId
    var name: String
    var kind: String // allow_once, allow_always, reject_once, reject_always
}

struct PermissionRequest: Identifiable, Hashable {
    var id: String // JSON-RPC request id
    var sessionId: String
    var title: String
    var details: String
    var toolKind: String
    var options: [PermissionOption]
    var createdAt: Date = Date()
}

struct ChatMessage: Identifiable, Codable, Hashable {
    enum Role: String, Codable {
        case user
        case assistant
        case system
    }

    var id: UUID = UUID()
    var role: Role
    var text: String = ""
    var thinking: String = ""
    var toolCalls: [ToolCallItem] = []
    var attachments: [AttachmentItem] = []
    var timestamp: Date = Date()
    var isStreaming: Bool = false
    var errorMessage: String?
    var tokenInfo: String?
}

struct ConversationThread: Identifiable, Codable {
    var id: UUID = UUID()
    var cliConversationId: String? // agy conversation / ACP session id
    var title: String
    var projectId: UUID?
    var workingDirectory: String
    var model: String
    var effort: ReasoningEffort
    var mode: AgentExecutionMode
    var sandboxEnabled: Bool
    var pinned: Bool = false
    var starred: Bool = false
    var archived: Bool = false
    var messages: [ChatMessage] = []
    var planEntries: [PlanEntry] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

struct CLIConversationSummary: Identifiable, Hashable {
    var id: String
    var title: String
    var sizeText: String
    var updatedText: String
    var rawLine: String
    var brainPath: String?
}

// MARK: - Models, MCP, Plugins, Skills, Usage

struct AgyModelInfo: Identifiable, Hashable, Codable {
    var id: String
    var displayName: String
    var description: String = ""
    var isDefault: Bool = false
}

struct MCPServerConfig: Identifiable, Hashable, Codable {
    var id: String { name }
    var name: String
    var transportType: String // stdio | http
    var commandOrURL: String
    var args: [String] = []
    var env: [String: String] = [:]
    var headers: [String: String] = [:]
    var enabled: Bool = true
}

struct AgyPluginInfo: Identifiable, Hashable, Codable {
    var id: String { name }
    var name: String
    var version: String = ""
    var description: String = ""
    var enabled: Bool = true
    var source: String = ""
}

struct LocalCustomizationFile: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var category: String // Skill, Rule, Hook, Agent
    var path: String
    var preview: String
}

struct UsageQuotaItem: Identifiable, Hashable {
    var id: String = UUID().uuidString
    var label: String
    var usedPercent: Double? // 0...100
    var detail: String
    var resetTime: String?
}

struct UsageReport {
    var planName: String = "未知"
    var accountEmail: String = ""
    var items: [UsageQuotaItem] = []
    var rawOutput: String = ""
    var fetchedAt: Date = Date()
}

// MARK: - Scheduled Tasks

struct ScheduledTaskItem: Identifiable, Codable {
    enum ScheduleKind: String, CaseIterable, Identifiable, Codable {
        case intervalMinutes = "每隔 N 分钟"
        case daily = "每天定时"
        case oneShot = "单次定时"

        var id: String { rawValue }
    }

    var id: UUID = UUID()
    var name: String
    var prompt: String
    var workingDirectory: String
    var model: String = ""
    var mode: AgentExecutionMode = .acceptEdits
    var sandbox: Bool = true
    var scheduleKind: ScheduleKind = .intervalMinutes
    var intervalMinutes: Int = 60
    var dailyHour: Int = 9
    var dailyMinute: Int = 0
    var oneShotDate: Date = Date().addingTimeInterval(3600)
    var enabled: Bool = true
    var lastRunAt: Date?
    var lastStatus: String = "未运行"
    var lastOutput: String = ""
}

// MARK: - Git & Artifacts

struct GitFileChange: Identifiable, Hashable {
    var id: String { "\(status)-\(path)" }
    var status: String // M, A, D, ??, R
    var path: String

    var statusLabel: String {
        switch status.trimmingCharacters(in: .whitespaces) {
        case "M": return "修改"
        case "A": return "新增"
        case "D": return "删除"
        case "??": return "未跟踪"
        case "R": return "重命名"
        default: return status
        }
    }

    var statusColor: Color {
        switch status.trimmingCharacters(in: .whitespaces) {
        case "M": return .orange
        case "A", "??": return .green
        case "D": return .red
        default: return .blue
        }
    }
}

struct ArtifactFileItem: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var path: String
    var modifiedAt: Date
    var sizeBytes: Int64
}

// MARK: - Slash Commands

struct SlashCommandInfo: Identifiable, Hashable {
    var id: String { command }
    var command: String
    var description: String
    var category: String

    static let builtIn: [SlashCommandInfo] = [
        .init(command: "/plan", description: "在修改代码前先制定结构化执行计划", category: "工作流"),
        .init(command: "/goal", description: "持续深入执行直到目标完全验证通过", category: "工作流"),
        .init(command: "/boost", description: "启用多视角深度思考与严格验证", category: "工作流"),
        .init(command: "/fast", description: "快速直接执行简单任务", category: "工作流"),
        .init(command: "/grill-me", description: "通过交互式提问帮你理清需求与设计决策", category: "工作流"),
        .init(command: "/teamwork", description: "多智能体协作完成大型复杂项目", category: "工作流"),
        .init(command: "/compact", description: "压缩总结当前对话以释放上下文空间", category: "会话"),
        .init(command: "/clear", description: "清空当前对话并开启新上下文", category: "会话"),
        .init(command: "/context", description: "查看当前上下文窗口占用情况", category: "会话"),
        .init(command: "/btw", description: "旁路提问而不打断主任务上下文", category: "会话"),
        .init(command: "/learn", description: "将当前修正或配置固化为长期行为", category: "自定义"),
        .init(command: "/usage", description: "查看当前账号额度与配额使用情况", category: "系统"),
        .init(command: "/mcp", description: "查看或管理 MCP 服务器连接", category: "系统"),
        .init(command: "/plugin", description: "管理已安装的插件与扩展", category: "系统")
    ]
}

// MARK: - App Preferences

struct AppPreferences: Codable {
    var agyBinaryPath: String = ""
    var engineMode: EngineMode = .acp
    var defaultModel: String = ""
    var defaultEffort: ReasoningEffort = .high
    var defaultMode: AgentExecutionMode = .acceptEdits
    var defaultSandbox: Bool = true
    var dangerouslySkipPermissions: Bool = false
    var sendWithReturn: Bool = true
    var notifyOnCompletion: Bool = true
    var hubPort: Int = 4400
    var appearance: String = "system" // system, light, dark
    var fontSize: Double = 13.5
}

// MARK: - Settings JSON Bridge Model

struct AgySettingsFile: Codable {
    var model: String = ""
    var agentMode: String = "accept-edits"
    var toolPermission: String = "request-review"
    var sandboxMode: Bool = true
    var nonWorkspaceFileAccess: String = "ask"
    var internetAccessPolicy: String = "ask"
    var verbosity: String = "normal"
    var colorScheme: String = "dark"
    var enableTelemetry: Bool = true
    var commandAllowlist: [String] = []
    var commandDenylist: [String] = []
    var rawJSON: String = "{}"
}
