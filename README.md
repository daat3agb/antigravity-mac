# Antigravity for macOS 12 (All-in-One Native Desktop App)

专为 **macOS 12 Monterey（Intel x86_64）** 构建的一体化原生 SwiftUI 桌面客户端。由于官方最新 Antigravity 桌面端不再支持 macOS 12，本项目基于 SwiftUI + AppKit 原生重构了桌面端完整工作台，并**将 `agy` CLI 完整内嵌在应用包内**，下载 `.dmg` 拖入「应用程序」即可开箱即用。

## 下载安装

前往 **[GitHub Releases](https://github.com/daat3agb/antigravity-mac/releases/latest)** 下载最新一体化安装包：

- `Antigravity-1.0.0-macOS12-x86_64.dmg`（已内置完整 `agy` CLI，支持 macOS 12.0+）

安装步骤：
1. 双击打开 `.dmg` 镜像。
2. 将左侧的 **Antigravity.app** 拖入右侧 **Applications** 文件夹。
3. 从「应用程序」或启动台启动（若首次运行提示未验证开发者，右键应用选「打开」或在「系统偏好设置 → 安全性与隐私」中允许即可）。
4. 首次使用账号登录：点击顶部菜单栏 **Antigravity → 登录 Google 账号 (agy login)**，按终端引导完成授权。

## 核心功能

### 1. 双引擎驱动 + 官方 Hub 融合
- **ACP 协议引擎（默认）**：基于 `agy acp --stdio`（JSON-RPC 2.0）实现持久化多轮会话、思考过程流式折叠、实时工具调用卡片、执行计划清单与**原生交互式权限审批卡片**。
- **Stream-JSON 备选引擎**：支持在设置中一键切换为 `agy -p --output-format stream-json`。
- **官方 Web Hub 视图**：内嵌 `WKWebView` 一键启停并加载 `agy --hub` 本地界面。
- **内置 CLI 零配置**：应用包内置 `Contents/Resources/bin/agy`，同时支持通过菜单栏一键安装 `agy` 命令到系统终端（`~/.local/bin/agy`）。

### 2. 三栏原生 macOS 12 工作台
- **左侧栏**：新建/搜索/置顶/重命名对话、项目工作区快切、CLI 历史会话恢复/压缩/清理、全部功能导航。
- **中间对话画布**：流式 Markdown 与代码块一键复制、可折叠 Thinking 推理卡片、工具调用参数与输出折叠、顶部实时切换模型 / 思考深度（`effort`）/ 执行模式（`accept-edits` / `auto` / `plan`）/ 沙箱开关、`/` 斜杠命令自动补全、`@` 工作区文件补全、拖拽文件及剪贴板截图粘贴。
- **右侧辅助面板（`⌘\` 切换）**：活动与执行计划时间线、工作区 Git 文件变更与着色 Diff 查看、会话产物（Artifacts）预览、工作区快捷终端与协议调试日志。

### 3. 完整管理视图
- **项目管理**：多工作区管理、`--add-dir` 附加目录、项目级模型/模式/沙箱覆盖。
- **定时任务**：每隔 N 分钟 / 每天定时 / 单次定时自动执行 `agy -p` 任务并发送 macOS 通知。
- **插件与扩展**：MCP 服务器增删启停 + 原始 `mcp_config.json` 编辑、插件管理、本地 Skills/Rules 浏览、Custom Agents 列表。
- **额度与本地服务**：账号配额（`agy usage`）、本地共享服务（`agy server`）、远程控制（`agy remote-control`）、CLI 更新。
- **全局设置**：应用偏好、权限策略与 `~/.gemini/antigravity-cli/settings.json` 可视化与原始 JSON 双向同步。

## 从源码编译与打包

需要 macOS 12+ 与 Command Line Tools（Swift 5.7+，无需安装完整 Xcode）：

```zsh
# 1. 编译 Release 并组装 Antigravity.app（自动内嵌本机 ~/.local/bin/agy）
./build_app.sh

# 2. 打包为一体化 DMG 镜像（输出到 dist/）
./build_dmg.sh
```

## 快捷键

- `⌘N`：新建对话
- `⌘\`：显示 / 隐藏右侧辅助面板
- `⌘,`：打开设置
- `Enter` 发送消息 / `Shift+Enter` 换行（可在设置中切换为 `⌘Enter` 发送）
