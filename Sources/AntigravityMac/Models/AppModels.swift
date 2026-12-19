import Foundation
import SwiftUI

// MARK: - Navigation & Antigravity 2.0 Layout Modes

enum InterfaceLayoutMode: String, CaseIterable, Identifiable, Codable {
    case softwareEngineering = "software-engineering"
    case knowledgeWork = "knowledge-work"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .softwareEngineering: return "软件工程 (Software Engineering)"
        case .knowledgeWork: return "知识工作 (Knowledge Work)"
        }
    }

    var shortName: String {
        switch self {
        case .softwareEngineering: return "研发模式"
        case .knowledgeWork: return "文档模式"
        }
    }

    var description: String {
        switch self {
        case .softwareEngineering:
            return "完整展示 Git Worktree、三态代码审查 Diff、集成终端、Subagent 卡片与深度配置。"
        case .knowledgeWork:
            return "隐藏 Git、Diff 与终端等研发控件，聚焦对话、实时浏览器预览与 Walkthrough 产物。"
        }
    }

    var icon: String {
        switch self {
        case .softwareEngineering: return "chevron.left.forwardslash.chevron.right"
        case .knowledgeWork: return "doc.text.image"
        }
    }
}

enum SidebarSection: String, CaseIterable, Identifiable {
    case conversations = "Conversations"
    case automations = "Automations"
    case plugins = "Plugins"
    case powertools = "Powertools"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .conversations: return "bubble.left.and.bubble.right"
        case .automations: return "clock.arrow.circlepath"
        case .plugins: return "square.grid.2x2"
        case .powertools: return "slider.horizontal.3"
        case .settings: return "gearshape"
        }
    }
}

enum SettingsModalTab: Hashable {
    case general
    case appearance
    case voice
    case keyboardShortcuts
    case notifications
    case modelsUsage
    case permissions
    case browser
    case environments
    case conversations
    case account
    case project(UUID)
}

struct KeyValueEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var key: String
    var value: String
    var hostPattern: String = "*"
}

enum ExecutionTargetKind: String, CaseIterable, Identifiable, Codable {
    case localCheckout = "Local Checkout"
    case newWorktree = "New Git Worktree"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .localCheckout: return "macwindow"
        case .newWorktree: return "arrow.triangle.branch"
        }
    }
}

enum InspectorTab: String, CaseIterable, Identifiable {
    case overview = "Overview"
    case files = "Files"
    case reviewChanges = "Review"
    case liveBrowser = "Browser"
    case terminal = "Terminal"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .overview: return "总览"
        case .files: return "文件"
        case .reviewChanges: return "审查"
        case .liveBrowser: return "浏览器"
        case .terminal: return "终端"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "square.grid.2x2"
        case .files: return "folder"
        case .reviewChanges: return "doc.badge.gearshape"
        case .liveBrowser: return "safari"
        case .terminal: return "terminal"
        }
    }

    var isEngineeringOnly: Bool {
        switch self {
        case .reviewChanges, .terminal: return true
        case .overview, .files, .liveBrowser: return false
        }
    }
}

enum ConversationWidthMode: String, CaseIterable, Identifiable, Codable {
    case standard = "standard"
    case wide = "wide"
    case full = "full"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: return "标准 (760px)"
        case .wide: return "宽屏 (960px)"
        case .full: return "铺满窗口"
        }
    }

    var maxWidth: CGFloat {
        switch self {
        case .standard: return 760
        case .wide: return 960
        case .full: return .infinity
        }
    }
}

enum DiffFilterMode: String, CaseIterable, Identifiable {
    case uncommitted = "Uncommitted"
    case branch = "Branch"
    case agentEdits = "Agent Edits"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .uncommitted: return "未提交 (Uncommitted)"
        case .branch: return "分支变更 (Branch)"
        case .agentEdits: return "本线程改动 (Agent Edits)"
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

// MARK: - Projects & Worktrees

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

struct GitWorktreeInfo: Codable, Hashable {
    var sourceRepoPath: String
    var worktreePath: String
    var branchName: String
    var baseBranch: String
}

// MARK: - Conversations, Messages, Review Comments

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
    var kind: String // read, edit, execute, search, fetch, subagent, swarm, other
    var status: ToolCallStatus = .inProgress
    var inputSummary: String = ""
    var output: String = ""
    var locations: [String] = []
    var startedAt: Date = Date()
    var finishedAt: Date?

    var isSubagentOrSwarm: Bool {
        let lower = (title + " " + kind).lowercased()
        return lower.contains("subagent") || lower.contains("swarm") || lower.contains("workflow") || kind == "subagent"
    }

    var isFileMutation: Bool {
        let k = kind.lowercased()
        let t = title.lowercased()
        return k == "edit" || k == "write" || t.contains("edit_file") || t.contains("write_file") || t.contains("modify") || t.contains("create file")
    }

    var kindIcon: String {
        if isSubagentOrSwarm { return "person.3.sequence.fill" }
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

/// Google Docs-style inline review comment attached to a diff line or artifact excerpt.
struct ReviewComment: Identifiable, Codable, Hashable {
    enum TargetKind: String, Codable {
        case diffLine = "代码 Diff"
        case artifact = "产物文档"
        case browserQuote = "网页引用"
    }

    var id: UUID = UUID()
    var targetKind: TargetKind
    var targetPath: String // file path, artifact name, or URL
    var lineNumber: Int?
    var quotedText: String
    var commentText: String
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
    var editedFiles: [String] = []
    var attachments: [AttachmentItem] = []
    var timestamp: Date = Date()
    var isStreaming: Bool = false
    var errorMessage: String?
    var tokenInfo: String?
    var workedSeconds: Double?
    var feedback: Int? // 1 = thumbsUp, -1 = thumbsDown
}

struct ConversationThread: Identifiable, Codable {
    var id: UUID = UUID()
    var cliConversationId: String?
    var title: String
    var projectId: UUID?
    var workingDirectory: String
    var worktreeInfo: GitWorktreeInfo?
    var model: String
    var effort: ReasoningEffort
    var mode: AgentExecutionMode
    var sandboxEnabled: Bool
    var pinned: Bool = false
    var starred: Bool = false
    var archived: Bool = false
    var messages: [ChatMessage] = []
    var planEntries: [PlanEntry] = []
    var editedFiles: [String] = []
    var pendingComments: [ReviewComment] = []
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
    var category: String
    var path: String
    var preview: String
}

struct UsageQuotaItem: Identifiable, Hashable {
    var id: String = UUID().uuidString
    var label: String
    var usedPercent: Double?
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
    var status: String
    var path: String

    var statusLabel: String {
        switch status.trimmingCharacters(in: .whitespaces) {
        case "M": return "修改"
        case "A": return "新增"
        case "D": return "删除"
        case "??": return "未跟踪"
        case "R": return "重命名"
        case "E": return "Agent"
        default: return status
        }
    }

    var statusColor: Color {
        switch status.trimmingCharacters(in: .whitespaces) {
        case "M": return .orange
        case "A", "??": return .green
        case "D": return .red
        case "E": return .purple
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

    var isWalkthrough: Bool {
        name.lowercased().contains("walkthrough")
    }

    var isPlan: Bool {
        name.lowercased().contains("plan") || name.lowercased().contains("task")
    }
}

// MARK: - Slash Commands

struct SlashCommandInfo: Identifiable, Hashable {
    var id: String { command }
    var command: String
    var description: String
    var category: String

    static let builtIn: [SlashCommandInfo] = [
        .init(command: "/swarm", description: "启动多智能体团队在隔离 Worktree 中并行协作完成大型任务", category: "多代理"),
        .init(command: "/teamwork", description: "多智能体自主协作完成复杂项目", category: "多代理"),
        .init(command: "/browser", description: "启动内置浏览器对页面或 Web 应用进行实时交互验证", category: "验证"),
        .init(command: "/plan", description: "在修改代码前先制定结构化执行计划", category: "工作流"),
        .init(command: "/goal", description: "持续深入执行直到目标完全验证通过", category: "工作流"),
        .init(command: "/boost", description: "启用多视角深度思考与严格验证", category: "工作流"),
        .init(command: "/fast", description: "快速直接执行简单任务", category: "工作流"),
        .init(command: "/grill-me", description: "通过交互式提问帮你理清需求与设计决策", category: "工作流"),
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
    var layoutMode: InterfaceLayoutMode = .softwareEngineering
    var defaultModel: String = ""
    var defaultEffort: ReasoningEffort = .high
    var defaultMode: AgentExecutionMode = .acceptEdits
    var defaultSandbox: Bool = true
    var dangerouslySkipPermissions: Bool = false
    var sendWithReturn: Bool = true
    var notifyOnCompletion: Bool = true
    var hubPort: Int = 4400
    var defaultBrowserURL: String = "http://localhost:3000"
    var appearance: String = "system"
    var conversationWidth: ConversationWidthMode = .standard
    var fontSize: Double = 14.0

    // Official Antigravity 2.42 Settings Preferences (optional/defaulted for seamless migration)
    var queuedMessagesMode: String? = "queue" // "queue" | "immediate"
    var preventSleep: Bool? = true
    var keepInMenuBar: Bool? = true
    var autoCheckUpdates: Bool? = true
    var conversationStepsMode: String? = "default" // "default" | "verbose"
    var contrastMode: String? = "default" // "default" | "strong"
    var fontFamily: String? = "Google Sans"
    var seasonalTouches: Bool? = false
    var soundForAgent: Bool? = false
    var soundVolume: Double? = 100.0
    var voiceVolume: Double? = 100.0
    var orchestratorModel: String? = "pro"
    var executorModel: String? = ""
    var enableAICreditOverages: Bool? = false
    var geminiAPIKey: String? = ""
    var openLinksIn: String? = "builtin" // "external" | "builtin"
    var downloadLocation: String? = ""
    var remoteControlEnabled: Bool? = false
    var remoteDeviceName: String? = ""
    var hideNameAndEmail: Bool? = false
    var marketingEmails: Bool? = false
    var networkSecrets: [KeyValueEntry]? = []
    var environmentVariables: [KeyValueEntry]? = []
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
