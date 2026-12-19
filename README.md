# Antigravity 2.0 for macOS 12 (All-in-One Native Desktop App)

专为 **macOS 12 Monterey（Intel x86_64）** 打造的 **Antigravity 2.0** 一体化原生 SwiftUI 桌面端。针对 macOS 12 无法安装官方最新桌面端的问题，本项目完整复刻并对齐了官方 **Antigravity 2.0** 的多智能体指挥中心界面与核心工作流，并**将 `agy` CLI 完整内嵌在应用包内**，下载 `.dmg` 拖入「应用程序」即可开箱即用。

## 下载安装

前往 **[GitHub Releases](https://github.com/daat3agb/antigravity-mac/releases/latest)** 下载最新一体化安装包：

- **`Antigravity-2.4.1-macOS12-x86_64.dmg`**（全面对齐官方 Antigravity v2.42 桌面端实机 UI：居中悬浮式 Settings 弹窗全 11 面板、环形配额仪表盘、Automations 对话创建页、Plugins 全部 10 大官方分类与可交互 Featured 横幅、活跃对话面包屑/左侧进度圆点/右上角悬浮 Overview 卡片与 `Worked for Xs >` + 内置完整 `agy` CLI + 白色官方图标，支持 macOS 12.0+）

安装步骤：
1. 双击打开 `.dmg` 镜像，将左侧 **Antigravity.app** 拖入右侧 **Applications** 文件夹。
2. 首次打开若提示未验证开发者，右键应用选择「打开」或在「系统偏好设置 → 安全性与隐私」中允许。
3. 首次登录点击顶部菜单栏 **Antigravity → 登录 Google 账号 (agy login)** 完成授权即可使用。

## 完整对齐官方 Antigravity 2.0 的核心能力

### 1. 双角色自适应界面布局（Interface Layout）
- **Software Engineering（软件工程模式）**：完整展示 Git Worktree、三态代码 Diff 审查、集成终端、Subagent / Swarm 卡片与深度配置。
- **Knowledge Work（知识工作模式）**：隐藏 Git、Diff 与终端控件，聚焦对话、内嵌实时浏览器与 Walkthrough / 文档产物。
- 支持在左下角状态栏、菜单栏或「设置」中一键切换。

### 2. 并行多智能体指挥中心（Agent Manager & Git Worktrees）
- **左侧栏按运行状态分组**：自动置顶 **等待你审批（Waiting on You）**、**运行中（Running）**、**已置顶（Pinned）** 与 **最近线程**。
- **Git Worktree 隔离线程**：新建（`⇧⌘N`）或右键分叉对话到独立 Git Worktree 分支（`agy/...`），支持并行改代码互不污染，审查后一键合并回主分支或清理 Worktree。
- **Subagent & `/swarm` 多代理支持**：独立高亮展示子智能体与 `/swarm` 协作进度卡片。

### 3. 三态代码审查 + Google Docs 式行内批注（Review Changes）
- **消息底部审查锚点**：每轮 Agent 编辑文件后自动出现 `X 个文件已变更 · Review` 快捷条，一键打开右侧审查面板。
- **三态 Diff 筛选**：自由切换 **未提交（Uncommitted）** / **分支变更（Branch）** / **本线程改动（Agent Edits）**。
- **行内批注评论（Inline Comments）**：点击任意 Diff 代码行或 Walkthrough 产物添加批注，集中汇总后一键打包发给 Agent 精准迭代。

### 4. 右侧内嵌实时浏览器（Live Browser）+ 语音输入
- **内嵌实时浏览器**：内置 `WKWebView` 支持本地开发地址快速切换（`localhost:3000` / `5173` / `8080` / `4400`）、页内查找、**选中网页文字一键引用到 Prompt（Quote to Prompt）** 与 **一键网页截图附入对话**。
- **实时语音听写（Live Voice Transcription）**：输入框旁麦克风按钮，基于 macOS 原生 `Speech` 框架实时转写语音为提示词。

### 5. 双引擎、官方 Web Hub 与全量配置管理
- **ACP 协议引擎（含原生交互式权限审批卡片）** + **CLI Stream-JSON 引擎** + **内嵌官方 Web Hub (`agy --hub`)**。
- 完整支持多项目管理（含 `--add-dir`）、定时任务调度、MCP 服务器与插件管理、Skills/Rules 浏览、额度与本地服务控制、以及 `~/.gemini/antigravity-cli/settings.json` 双向同步。

## 从源码编译与打包

需要 macOS 12+ 与 Command Line Tools（Swift 5.7+，无需安装完整 Xcode）：

```zsh
./build_app.sh
./build_dmg.sh
```

## 快捷键

- `⌘N`：新建本地对话
- `⇧⌘N`：新建隔离 Git Worktree 线程
- `⌘\`：显示 / 隐藏右侧辅助面板
- `⌘,`：打开设置
- `Enter` 发送 / `Shift+Enter` 换行（可在设置中切换为 `⌘Enter` 发送）
