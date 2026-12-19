import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Vector shape of the official Google Antigravity arch mark for the serene silver-gray center watermark.
struct AntigravityArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24.0
        let xOff = rect.minX + (rect.width - 24.0 * scale) / 2.0
        let yOff = rect.minY + (rect.height - 24.0 * scale) / 2.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: xOff + x * scale, y: yOff + y * scale)
        }

        var p = Path()
        p.move(to: pt(19.94, 20.59))
        p.addCurve(to: pt(21.17, 19.36), control1: pt(21.03, 21.41), control2: pt(22.67, 20.86))
        p.addCurve(to: pt(12.03, 3.0), control1: pt(16.67, 15.0), control2: pt(17.62, 3.0))
        p.addCurve(to: pt(2.89, 19.36), control1: pt(6.44, 3.0), control2: pt(7.39, 15.0))
        p.addCurve(to: pt(4.12, 20.59), control1: pt(1.25, 21.00), control2: pt(3.03, 21.41))
        p.addCurve(to: pt(12.03, 12.68), control1: pt(8.35, 17.73), control2: pt(8.07, 12.68))
        p.addCurve(to: pt(19.94, 20.59), control1: pt(15.99, 12.68), control2: pt(15.71, 17.73))
        p.closeSubpath()
        return p
    }
}

/// Pixel-faithful Official Antigravity Center Canvas:
/// Serene pure white/dark empty welcome screen with silver arch watermark + greeting,
/// borderless document message stream, and the signature 2-layer nested Antigravity Composer.
struct ChatCanvasView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.agyPalette) var palette
    @StateObject private var voiceService = VoiceTranscriptionService()
    @State private var draftText: String = ""
    @State private var composerTextHeight: CGFloat = 30
    @State private var voiceBaseDraft: String = ""
    @State private var draftAttachments: [AttachmentItem] = []
    @State private var mentionFiles: [String] = []
    @State private var showSlashPopover: Bool = false
    @State private var showMentionPopover: Bool = false
    @State private var showModelPopover: Bool = false
    @State private var showPermissionsPopover: Bool = false
    @State private var showHostPopover: Bool = false
    @State private var showProjectPopover: Bool = false
    @State private var showCheckoutPopover: Bool = false
    @State private var showPlusPopover: Bool = false
    @State private var hoveredModelId: String = ""
    @State private var isDropTargeted: Bool = false

    private var isEngineeringLayout: Bool {
        appState.preferences.layoutMode == .softwareEngineering
    }

    private var streamMaxWidth: CGFloat {
        appState.preferences.conversationWidth.maxWidth
    }

    private var greetingName: String {
        if appState.preferences.hideNameAndEmail == true { return "" }
        let full = NSFullUserName().trimmingCharacters(in: .whitespacesAndNewlines)
        if !full.isEmpty {
            return full.components(separatedBy: .whitespaces).first ?? full
        }
        return NSUserName()
    }

    private var filteredSlashCommands: [SlashCommandInfo] {
        guard draftText.hasPrefix("/") else { return [] }
        let token = draftText.components(separatedBy: .whitespacesAndNewlines).first?.lowercased() ?? "/"
        return appState.availableSlashCommands.filter {
            token == "/" || $0.command.lowercased().hasPrefix(token)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Pending Permission Approval Banner(s)
            if !appState.pendingPermissions.isEmpty {
                VStack(spacing: 8) {
                    ForEach(appState.pendingPermissions) { req in
                        PermissionRequestCard(request: req) { optionId in
                            appState.resolvePermission(req, optionId: optionId)
                        }
                        .frame(maxWidth: streamMaxWidth)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(palette.amber.opacity(0.07))
                Rectangle().fill(palette.hairline).frame(height: 1)
            }

            // Center Stream OR Serene Welcome Canvas
            if let conv = appState.activeConversation {
                if conv.messages.isEmpty {
                    officialZenWelcomeCanvas
                } else {
                    activeConversationStream(conv: conv)
                }
            }

            // Official 2-Layer Nested Antigravity Composer
            officialNestedComposerSection
        }
        .background(palette.canvasBg)
        .onChange(of: appState.composerInjectedText) { injected in
            if let text = injected, !text.isEmpty {
                draftText = draftText.isEmpty ? text : (draftText + "\n" + text)
                appState.composerInjectedText = nil
            }
        }
        .onChange(of: appState.composerInjectedAttachments) { injected in
            if !injected.isEmpty {
                draftAttachments.append(contentsOf: injected)
                appState.composerInjectedAttachments.removeAll()
            }
        }
        .onChange(of: voiceService.statusError) { err in
            if let err = err { appState.showToast(err) }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleFileDrop(providers)
        }
        .overlay(
            Group {
                if isDropTargeted {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [8]))
                        .background(palette.accent.opacity(0.05))
                        .overlay(
                            VStack(spacing: 8) {
                                Image(systemName: "arrow.down.doc")
                                    .font(.system(size: 28, weight: .light))
                                    .foregroundColor(palette.accent)
                                Text("Drop images or files to attach")
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundColor(palette.textPrimary)
                            }
                        )
                        .padding(16)
                }
            }
        )
    }

    // MARK: - Official Zen Welcome Canvas (Silver Arch Watermark + Greeting)

    private var officialZenWelcomeCanvas: some View {
        VStack(spacing: 18) {
            Spacer()

            AntigravityArchShape()
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: palette.isDark
                            ? [Color(hex: 0x525763), Color(hex: 0x262932)]
                            : [Color(hex: 0xB8BDC7), Color(hex: 0xECEEF2)]
                        ),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 72, height: 72)

            Text(greetingName.isEmpty ? "Good to see you. What's next?" : "Good to see you, \(greetingName). What's next?")
                .font(.system(size: 23, weight: .regular))
                .foregroundColor(palette.textPrimary)
                .tracking(-0.3)

            Spacer()
            Spacer().frame(height: 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Active Conversation Stream + Left Turn Minimap Dots + Floating Overview Card (Screenshot 28)

    private func activeConversationStream(conv: ConversationThread) -> some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .topTrailing) {
                HStack(spacing: 0) {
                    // Subtle Vertical Turn Minimap Dots along the left margin
                    turnMinimapDots(messages: conv.messages) { targetId in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(targetId, anchor: .top)
                        }
                    }
                    .padding(.leading, 8)
                    .padding(.top, 24)

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 20) {
                            if !conv.planEntries.isEmpty {
                                PlanChecklistCard(entries: conv.planEntries)
                            }

                            ForEach(conv.messages) { msg in
                                DocumentStreamRow(
                                    message: msg,
                                    fontSize: appState.preferences.fontSize,
                                    showCodeReviewAnchor: isEngineeringLayout,
                                    verboseSteps: (appState.preferences.conversationStepsMode ?? "default") == "verbose",
                                    onReviewChanges: {
                                        appState.openReviewForCurrentConversation(mode: .agentEdits)
                                    },
                                    onFork: {
                                        appState.forkConversationInWorktree(conv.id)
                                    },
                                    onFeedback: { value in
                                        let next = (msg.feedback == value) ? nil : value
                                        appState.setMessageFeedback(messageId: msg.id, feedback: next)
                                    }
                                )
                                .id(msg.id)
                            }
                            Color.clear.frame(height: 16).id("BOTTOM_ANCHOR")
                        }
                        .frame(maxWidth: streamMaxWidth, alignment: .leading)
                        .padding(.leading, 18)
                        .padding(.trailing, appState.showInspector ? 28 : 224)
                        .padding(.vertical, 24)
                        .frame(maxWidth: .infinity)
                    }
                    .onChange(of: conv.messages.count) { _ in
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo("BOTTOM_ANCHOR", anchor: .bottom)
                        }
                    }
                    .onChange(of: conv.messages.last?.text.count ?? 0) { _ in
                        proxy.scrollTo("BOTTOM_ANCHOR", anchor: .bottom)
                    }
                }

                // Official Floating Compact Overview Launcher Card (shown when right Side Panel is closed)
                if !appState.showInspector {
                    floatingOverviewLauncherCard
                        .padding(.top, 14)
                        .padding(.trailing, 14)
                }
            }
        }
    }

    private func turnMinimapDots(messages: [ChatMessage], onSelect: @escaping (UUID) -> Void) -> some View {
        let turns = messages.filter { $0.role == .user || $0.role == .assistant }
        let visible = Array(turns.suffix(24))
        return VStack(spacing: 5) {
            Spacer()
            ForEach(Array(visible.enumerated()), id: \.element.id) { idx, msg in
                let isLatest = idx == visible.count - 1
                Button(action: { onSelect(msg.id) }) {
                    Circle()
                        .fill(isLatest ? palette.textSecondary : palette.textMuted.opacity(0.32))
                        .frame(width: isLatest ? 5.5 : 4.5, height: isLatest ? 5.5 : 4.5)
                        .padding(2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(msg.role == .user ? "Jump to prompt" : "Jump to response")
            }
            Spacer()
        }
        .frame(width: 14)
    }

    private var floatingOverviewLauncherCard: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Overview")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(palette.textMuted)
                Spacer()
                Button(action: {
                    appState.selectedInspectorTab = .overview
                    withAnimation(.easeInOut(duration: 0.16)) { appState.showInspector = true }
                }) {
                    Image(systemName: "ellipsis")
                        .rotationEffect(.degrees(90))
                        .font(.system(size: 10.5))
                        .foregroundColor(palette.textMuted)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .help("Open Overview Panel")
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)
            .padding(.bottom, 4)

            if isEngineeringLayout {
                overviewLauncherRow(icon: "doc.text.magnifyingglass", title: "Review") {
                    appState.selectedInspectorTab = .reviewChanges
                    withAnimation(.easeInOut(duration: 0.16)) { appState.showInspector = true }
                }
            }
            overviewLauncherRow(icon: "doc", title: "Files") {
                appState.selectedInspectorTab = .files
                withAnimation(.easeInOut(duration: 0.16)) { appState.showInspector = true }
            }
            if isEngineeringLayout {
                overviewLauncherRow(icon: "terminal", title: "Terminal") {
                    appState.selectedInspectorTab = .terminal
                    withAnimation(.easeInOut(duration: 0.16)) { appState.showInspector = true }
                }
            }
            overviewLauncherRow(icon: "globe", title: "Browser") {
                appState.selectedInspectorTab = .liveBrowser
                withAnimation(.easeInOut(duration: 0.16)) { appState.showInspector = true }
            }
            overviewLauncherRow(icon: "puzzlepiece.extension", title: "Plugins", showChevron: true) {
                appState.navigateTo(.plugins)
            }
        }
        .padding(.bottom, 6)
        .frame(width: 184)
        .background(palette.surfaceElevated.opacity(0.96))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))
        .shadow(color: Color.black.opacity(palette.isDark ? 0.3 : 0.05), radius: 10, y: 3)
    }

    private func overviewLauncherRow(icon: String, title: String, showChevron: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textSecondary)
                    .frame(width: 15)
                Text(title)
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(palette.textPrimary)
                Spacer()
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9))
                        .foregroundColor(palette.textMuted)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .agyHoverRow(isSelected: false, cornerRadius: 7)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 4)
    }

    // MARK: - Official 2-Layer Nested Antigravity Composer

    private var officialNestedComposerSection: some View {
        VStack(spacing: 8) {
            composerReviewBanner
            if showSlashPopover && !filteredSlashCommands.isEmpty {
                composerSlashPopup
            }
            if showMentionPopover && !mentionFiles.isEmpty {
                composerMentionPopup
            }
            if let conv = appState.activeConversation {
                composerOuterShell(conv: conv)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 6)
        .padding(.bottom, 18)
    }

    @ViewBuilder
    private var composerReviewBanner: some View {
        if let conv = appState.activeConversation, !conv.pendingComments.isEmpty {
            HStack(spacing: 10) {
                Image(systemName: "text.bubble.fill").foregroundColor(palette.amber).font(.system(size: 12))
                Text("\(conv.pendingComments.count) review comment(s) ready to send")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                Spacer()
                Button(action: { appState.submitAllReviewCommentsToAgent() }) {
                    Text("Send Comments")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(palette.ctaFg)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(palette.ctaBg)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(palette.amber.opacity(0.10))
            .cornerRadius(10)
            .frame(maxWidth: 660)
        }
    }

    private var composerSlashPopup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(filteredSlashCommands.prefix(10)) { cmd in
                    Button(action: {
                        draftText = cmd.command + " "
                        showSlashPopover = false
                    }) {
                        HStack {
                            Text(cmd.command)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(palette.accent)
                            Text(cmd.description)
                                .font(.system(size: 12))
                                .foregroundColor(palette.textSecondary)
                                .lineLimit(1)
                            Spacer()
                            Text(cmd.category)
                                .font(.system(size: 10))
                                .foregroundColor(palette.textMuted)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .agyHoverRow(isSelected: false, cornerRadius: 6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
        }
        .frame(maxWidth: 660, maxHeight: 200)
        .background(palette.surfaceElevated)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderStrong, lineWidth: 1))
        .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.09), radius: 14, y: 4)
    }

    private var composerMentionPopup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(mentionFiles.prefix(10), id: \.self) { relPath in
                    Button(action: { insertMention(relPath) }) {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text").font(.system(size: 10.5)).foregroundColor(palette.accent)
                            Text(relPath).font(.system(size: 11.5, design: .monospaced)).foregroundColor(palette.textPrimary).lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .agyHoverRow(isSelected: false, cornerRadius: 6)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(5)
        }
        .frame(maxWidth: 660, maxHeight: 180)
        .background(palette.surfaceElevated)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.borderStrong, lineWidth: 1))
        .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.09), radius: 14, y: 4)
    }

    private func composerOuterShell(conv: ConversationThread) -> some View {
        VStack(spacing: 0) {
            composerTopContextBar(conv: conv)
            composerInnerWhiteCard(conv: conv)
        }
        .background(palette.surface)
        .cornerRadius(15)
        .overlay(
            RoundedRectangle(cornerRadius: 15)
                .stroke(palette.hairline, lineWidth: 1)
        )
        .frame(maxWidth: 640)
    }

    private func composerTopContextBar(conv: ConversationThread) -> some View {
        let folderName = URL(fileURLWithPath: conv.workingDirectory).lastPathComponent
        let checkoutIcon = conv.worktreeInfo != nil ? "arrow.triangle.branch" : "macwindow"
        let checkoutText = conv.worktreeInfo?.branchName ?? appState.executionTarget.rawValue

        return HStack(spacing: 12) {
            Button(action: { showHostPopover.toggle() }) {
                composerHeaderItem(icon: "laptopcomputer", text: "This Computer")
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .agyHoverRow(isSelected: showHostPopover, cornerRadius: 5)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showHostPopover, arrowEdge: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    composerPopoverRow(icon: "laptopcomputer", title: "This Computer", selected: true) {
                        showHostPopover = false
                    }
                    Divider().padding(.vertical, 3)
                    composerPopoverRow(icon: "macwindow.on.rectangle", title: "Remote Control Settings...", selected: false) {
                        showHostPopover = false
                        appState.openSettings(.environments)
                    }
                }
                .padding(6)
                .frame(width: 215)
                .background(palette.surfaceElevated)
                .environment(\.agyPalette, palette)
            }

            Button(action: { showProjectPopover.toggle() }) {
                composerHeaderItem(icon: "folder", text: folderName)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .agyHoverRow(isSelected: showProjectPopover, cornerRadius: 5)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showProjectPopover, arrowEdge: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(appState.projects) { proj in
                        composerPopoverRow(icon: "folder", title: proj.name, selected: proj.path == conv.workingDirectory) {
                            appState.activeProjectId = proj.id
                            appState.updateActiveConversationSettings(workingDirectory: proj.path)
                            showProjectPopover = false
                        }
                    }
                    Divider().padding(.vertical, 3)
                    composerPopoverRow(icon: "folder.badge.plus", title: "Open Folder...", selected: false) {
                        showProjectPopover = false
                        if let url = NativeFilePicker.chooseDirectory(title: "Choose Workspace Folder") {
                            appState.addProject(url: url)
                            appState.updateActiveConversationSettings(workingDirectory: url.path)
                        }
                    }
                }
                .padding(6)
                .frame(width: 225)
                .background(palette.surfaceElevated)
                .environment(\.agyPalette, palette)
            }

            if isEngineeringLayout {
                Button(action: { showCheckoutPopover.toggle() }) {
                    composerHeaderItem(icon: checkoutIcon, text: checkoutText)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .agyHoverRow(isSelected: showCheckoutPopover, cornerRadius: 5)
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showCheckoutPopover, arrowEdge: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        composerPopoverRow(icon: "macwindow", title: "Local Checkout", selected: conv.worktreeInfo == nil) {
                            appState.executionTarget = .localCheckout
                            showCheckoutPopover = false
                        }
                        composerPopoverRow(icon: "arrow.triangle.branch", title: "New Git Worktree", selected: conv.worktreeInfo != nil) {
                            appState.executionTarget = .newWorktree
                            showCheckoutPopover = false
                            if conv.worktreeInfo == nil {
                                appState.createWorktreeConversation(title: conv.title == "新对话" ? "Worktree Thread" : conv.title)
                            }
                        }
                    }
                    .padding(6)
                    .frame(width: 205)
                    .background(palette.surfaceElevated)
                    .environment(\.agyPalette, palette)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    private func composerPopoverRow(icon: String, title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11.5))
                    .foregroundColor(palette.textSecondary)
                    .frame(width: 15)
                Text(title)
                    .font(.system(size: 12.5, weight: selected ? .medium : .regular))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6.5)
            .agyHoverRow(isSelected: selected, cornerRadius: 7)
        }
        .buttonStyle(.plain)
    }

    private func composerInnerWhiteCard(conv: ConversationThread) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if !draftAttachments.isEmpty {
                composerAttachmentStrip
            }

            ZStack(alignment: .topLeading) {
                if draftText.isEmpty {
                    Text(voiceService.isRecording ? "Listening..." : "Ask anything, @ to mention, / for actions")
                        .font(.system(size: 13.5))
                        .foregroundColor(voiceService.isRecording ? palette.red : palette.textMuted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .allowsHitTesting(false)
                }
                ComposerTextView(
                    text: $draftText,
                    dynamicHeight: $composerTextHeight,
                    minHeight: 30,
                    maxHeight: 140,
                    sendWithReturn: appState.preferences.sendWithReturn,
                    onSubmit: { submitDraft() },
                    onPasteImage: { url in
                        draftAttachments.append(NativeFilePicker.makeAttachment(from: url))
                        appState.showToast("已粘贴剪贴板图片")
                    }
                )
                .frame(height: composerTextHeight)
            }
            .onChange(of: draftText) { newVal in
                if newVal.isEmpty { composerTextHeight = 30 }
                updateAutocompletePopovers(for: newVal)
            }

            composerInnerBottomRow(conv: conv)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(palette.surfaceElevated)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(voiceService.isRecording ? palette.red.opacity(0.6) : palette.hairline, lineWidth: 1)
        )
        .padding(3)
    }

    private var composerAttachmentStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(draftAttachments) { att in
                    HStack(spacing: 4) {
                        Image(systemName: att.isImage ? "photo" : "doc")
                            .font(.system(size: 10))
                            .foregroundColor(palette.accent)
                        Text(att.name)
                            .font(.system(size: 11))
                            .foregroundColor(palette.textPrimary)
                            .lineLimit(1)
                        Button(action: { draftAttachments.removeAll { $0.id == att.id } }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(palette.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(palette.surface)
                    .cornerRadius(6)
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)
        }
    }

    private func composerInnerBottomRow(conv: ConversationThread) -> some View {
        HStack(spacing: 10) {
            composerPlusMenu
            composerModelPopoverTrigger(conv: conv)
            Spacer()
            composerPermissionsPopoverTrigger(conv: conv)
            composerPlainMicButton
            composerCircularActionButton
        }
        .padding(.horizontal, 5)
        .padding(.bottom, 2)
    }

    private var composerPlainMicButton: some View {
        Button(action: {
            if !voiceService.isRecording { voiceBaseDraft = draftText }
            voiceService.toggleRecording { transcript in
                draftText = voiceBaseDraft.isEmpty ? transcript : (voiceBaseDraft + " " + transcript)
            }
        }) {
            Image(systemName: voiceService.isRecording ? "mic.fill" : "mic")
                .font(.system(size: 12.5, weight: .regular))
                .foregroundColor(voiceService.isRecording ? palette.red : palette.textSecondary)
                .frame(width: 24, height: 24)
        }
        .buttonStyle(.plain)
        .help(voiceService.isRecording ? "Stop Dictation" : "Voice Dictation")
    }

    // Official Cascading Model + Thinking Effort Popover (Single clean line, zero raw CLI slugs!)
    private func composerModelPopoverTrigger(conv: ConversationThread) -> some View {
        let display = OfficialModelCatalog.composerDisplay(modelId: conv.model, effort: conv.effort)
        return Button(action: {
            hoveredModelId = conv.model
            showModelPopover.toggle()
        }) {
            HStack(spacing: 5) {
                if display.iconStyle == .partnerSun {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: 0xC86A42))
                } else {
                    Image(systemName: "sparkle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(palette.accent)
                }
                Text(display.name)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Text(display.sublabel)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(palette.textMuted)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .agyHoverRow(isSelected: showModelPopover, cornerRadius: 6)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showModelPopover, arrowEdge: .top) {
            OfficialModelSelectorPopover(
                currentModel: conv.model,
                currentEffort: conv.effort,
                cliModels: appState.availableModels,
                onSelect: { modelId, effort in
                    appState.updateActiveConversationSettings(model: modelId, effort: effort)
                },
                onRefreshModels: {
                    Task { await appState.initialRefresh() }
                },
                onViewUsage: {
                    showModelPopover = false
                    appState.openSettings(.modelsUsage)
                },
                onDismiss: {
                    showModelPopover = false
                }
            )
            .environment(\.agyPalette, palette)
        }
    }

    // Official Permissions Popover: Request Review / Turbo / Plan (Matches Screenshot 5!)
    private func composerPermissionsPopoverTrigger(conv: ConversationThread) -> some View {
        let isTurbo = appState.preferences.dangerouslySkipPermissions || (conv.mode == .auto && !conv.sandboxEnabled)
        let labelText = isTurbo ? "Turbo" : (conv.mode == .plan ? "Plan" : "Request Review")
        let iconName = isTurbo ? "exclamationmark.shield" : (conv.mode == .plan ? "map" : "lock")

        return Button(action: { showPermissionsPopover.toggle() }) {
            HStack(spacing: 4) {
                Image(systemName: iconName)
                    .font(.system(size: 11))
                    .foregroundColor(palette.textSecondary)
                Text(labelText)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(palette.textPrimary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(palette.textMuted)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .agyHoverRow(isSelected: showPermissionsPopover, cornerRadius: 6)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showPermissionsPopover, arrowEdge: .top) {
            OfficialPermissionsPopover(
                isTurbo: isTurbo,
                isPlan: conv.mode == .plan,
                onSelectRequestReview: {
                    appState.preferences.dangerouslySkipPermissions = false
                    appState.updateActiveConversationSettings(mode: .acceptEdits, sandbox: true)
                    appState.savePersistedState()
                    showPermissionsPopover = false
                },
                onSelectTurbo: {
                    appState.preferences.dangerouslySkipPermissions = true
                    appState.updateActiveConversationSettings(mode: .auto, sandbox: false)
                    appState.savePersistedState()
                    showPermissionsPopover = false
                },
                onSelectPlan: {
                    appState.preferences.dangerouslySkipPermissions = false
                    appState.updateActiveConversationSettings(mode: .plan, sandbox: true)
                    appState.savePersistedState()
                    showPermissionsPopover = false
                }
            )
            .environment(\.agyPalette, palette)
        }
    }

    private var composerPlusMenu: some View {
        Button(action: { showPlusPopover.toggle() }) {
            Image(systemName: "plus")
                .font(.system(size: 13.5, weight: .regular))
                .foregroundColor(palette.textSecondary)
                .frame(width: 24, height: 24)
                .agyHoverRow(isSelected: showPlusPopover, cornerRadius: 6)
        }
        .buttonStyle(.plain)
        .help("Attach files or insert actions")
        .popover(isPresented: $showPlusPopover, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 2) {
                composerPopoverRow(icon: "paperclip", title: "Attach Images or Files...", selected: false) {
                    showPlusPopover = false
                    for u in NativeFilePicker.chooseFiles() {
                        draftAttachments.append(NativeFilePicker.makeAttachment(from: u))
                    }
                }
                composerPopoverRow(icon: "at", title: "Mention Workspace File (@)", selected: false) {
                    showPlusPopover = false
                    draftText += "@"
                    updateAutocompletePopovers(for: draftText)
                }
                composerPopoverRow(icon: "command", title: "Slash Commands (/)", selected: false) {
                    showPlusPopover = false
                    if !draftText.hasPrefix("/") { draftText = "/" + draftText }
                    showSlashPopover = true
                }
                if isEngineeringLayout {
                    Divider().padding(.vertical, 3)
                    composerPopoverRow(icon: "person.3.sequence", title: "Start Multi-Agent /swarm", selected: false) {
                        showPlusPopover = false
                        draftText = "/swarm " + draftText
                    }
                    composerPopoverRow(icon: "safari", title: "Open Live Browser", selected: false) {
                        showPlusPopover = false
                        appState.selectedInspectorTab = .liveBrowser
                        appState.showInspector = true
                    }
                }
            }
            .padding(6)
            .frame(width: 225)
            .background(palette.surfaceElevated)
            .environment(\.agyPalette, palette)
        }
    }

    private func composerModelMenu(conv: ConversationThread) -> some View {
        Menu {
            Section(header: Text("Model")) {
                Button("CLI Default") { appState.updateActiveConversationSettings(model: "") }
                ForEach(appState.availableModels.filter { !$0.id.isEmpty }) { m in
                    Button(action: { appState.updateActiveConversationSettings(model: m.id) }) {
                        Label(m.displayName, systemImage: conv.model == m.id ? "checkmark" : "")
                    }
                }
            }
            Divider()
            Section(header: Text("Reasoning Effort")) {
                ForEach(ReasoningEffort.allCases) { eff in
                    Button(action: { appState.updateActiveConversationSettings(effort: eff) }) {
                        Label(eff.displayName, systemImage: conv.effort == eff ? "checkmark" : "")
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "sparkle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(palette.accent)
                Text(currentModelShortName(conv.model))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                Text(conv.effort.displayName)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(palette.textMuted)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(palette.textMuted)
            }
        }
        .menuStyle(.borderlessButton)
    }

    private func composerModeMenu(conv: ConversationThread) -> some View {
        Menu {
            ForEach(AgentExecutionMode.allCases) { md in
                Button(action: { appState.updateActiveConversationSettings(mode: md) }) {
                    Label(md.displayName, systemImage: conv.mode == md ? "checkmark" : md.icon)
                }
            }
            Divider()
            Button(action: {
                appState.updateActiveConversationSettings(sandbox: !conv.sandboxEnabled)
            }) {
                Label(
                    conv.sandboxEnabled ? "Sandbox: On" : "Sandbox: Off",
                    systemImage: conv.sandboxEnabled ? "lock.shield.fill" : "lock.open"
                )
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: conv.sandboxEnabled ? "shield" : "shield.slash")
                    .font(.system(size: 11))
                    .foregroundColor(palette.textSecondary)
                Text(conv.mode.displayName)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(palette.textPrimary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundColor(palette.textMuted)
            }
        }
        .menuStyle(.borderlessButton)
    }

    @ViewBuilder
    private var composerCircularActionButton: some View {
        let hasContent = !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !draftAttachments.isEmpty
        if appState.isCurrentConversationRunning {
            Button(action: { appState.stopCurrentGeneration() }) {
                Image(systemName: "stop.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
                    .background(palette.red)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Stop Generation")
        } else if hasContent {
            Button(action: { submitDraft() }) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(palette.ctaFg)
                    .frame(width: 28, height: 28)
                    .background(palette.ctaBg)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Send Message")
        } else {
            Button(action: {
                if !voiceService.isRecording { voiceBaseDraft = draftText }
                voiceService.toggleRecording { transcript in
                    draftText = voiceBaseDraft.isEmpty ? transcript : (voiceBaseDraft + " " + transcript)
                }
            }) {
                Image(systemName: "waveform")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(voiceService.isRecording ? .white : palette.ctaFg)
                    .frame(width: 28, height: 28)
                    .background(voiceService.isRecording ? palette.red : palette.ctaBg)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .help(voiceService.isRecording ? "Stop Voice Input" : "Start Live Voice Input")
        }
    }

    private func composerHeaderItem(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10.5))
                .foregroundColor(palette.textSecondary)
            Text(text)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(palette.textSecondary)
                .lineLimit(1)
            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .medium))
                .foregroundColor(palette.textMuted)
        }
    }

    private func currentModelShortName(_ modelId: String) -> String {
        if modelId.isEmpty { return "Gemini Neon" }
        if let found = appState.availableModels.first(where: { $0.id == modelId }) {
            return found.displayName
        }
        return modelId
    }

    // MARK: - Helpers

    private func submitDraft() {
        if voiceService.isRecording { voiceService.stopRecording() }
        let text = draftText
        let atts = draftAttachments
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !atts.isEmpty else { return }
        draftText = ""
        draftAttachments = []
        showSlashPopover = false
        showMentionPopover = false
        appState.sendMessage(text: text, attachments: atts)
    }

    private func updateAutocompletePopovers(for text: String) {
        showSlashPopover = text.hasPrefix("/") && !text.contains(" ") && !text.contains("\n")
        if let atRange = text.range(of: "@", options: .backwards) {
            let afterAt = String(text[atRange.upperBound...])
            if !afterAt.contains(" ") && !afterAt.contains("\n") && afterAt.count <= 40 {
                mentionFiles = appState.cliService.listWorkspaceFiles(in: appState.activeWorkingDirectory, query: afterAt, limit: 15)
                showMentionPopover = !mentionFiles.isEmpty
                return
            }
        }
        showMentionPopover = false
    }

    private func insertMention(_ relPath: String) {
        if let atRange = draftText.range(of: "@", options: .backwards) {
            draftText = String(draftText[..<atRange.lowerBound]) + "@\(relPath) "
        } else {
            draftText += "@\(relPath) "
        }
        showMentionPopover = false
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                        DispatchQueue.main.async { draftAttachments.append(NativeFilePicker.makeAttachment(from: url)) }
                    } else if let url = item as? URL {
                        DispatchQueue.main.async { draftAttachments.append(NativeFilePicker.makeAttachment(from: url)) }
                    }
                }
            }
        }
        return handled
    }
}

// MARK: - Document-Style Stream Row & Reusable Cards

struct DocumentStreamRow: View {
    @Environment(\.agyPalette) var palette
    let message: ChatMessage
    let fontSize: Double
    var showCodeReviewAnchor: Bool = true
    var verboseSteps: Bool = false
    var onReviewChanges: (() -> Void)? = nil
    var onFork: (() -> Void)? = nil
    var onFeedback: ((Int) -> Void)? = nil
    @State private var expandSteps = false
    @State private var copiedRecently = false

    private var hasSteps: Bool {
        !message.thinking.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !message.toolCalls.isEmpty
    }

    private var workedLabel: String {
        let secs = max(1, Int((message.workedSeconds ?? 1).rounded()))
        if secs >= 60 {
            return "Worked for \(secs / 60)m \(secs % 60)s"
        }
        return "Worked for \(secs)s"
    }

    var body: some View {
        Group {
            switch message.role {
            case .user:
                HStack {
                    Spacer(minLength: 60)
                    VStack(alignment: .trailing, spacing: 6) {
                        if !message.attachments.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(message.attachments) { att in
                                    HStack(spacing: 4) {
                                        Image(systemName: att.isImage ? "photo" : "doc.fill").font(.system(size: 10))
                                        Text(att.name).font(.system(size: 11))
                                    }
                                    .foregroundColor(palette.textSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(palette.surface)
                                    .cornerRadius(6)
                                }
                            }
                        }
                        if !message.text.isEmpty {
                            Text(message.text)
                                .font(.system(size: fontSize))
                                .foregroundColor(palette.textPrimary)
                                .lineSpacing(4)
                                .textSelection(.enabled)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(palette.userBubbleBg)
                                .cornerRadius(15)
                        }
                    }
                }

            case .system:
                HStack(spacing: 8) {
                    Image(systemName: "info.circle").font(.system(size: 12)).foregroundColor(palette.textMuted)
                    MarkdownContentView(markdown: message.text, fontSize: max(12, fontSize - 1.5))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(palette.surface)
                .cornerRadius(9)

            case .assistant:
                VStack(alignment: .leading, spacing: 10) {
                    if !message.text.isEmpty {
                        MarkdownContentView(markdown: message.text, fontSize: fontSize)
                    } else if message.isStreaming && !hasSteps {
                        HStack(spacing: 7) {
                            ProgressView().scaleEffect(0.55).frame(width: 14, height: 14)
                            Text("Thinking...")
                                .font(.system(size: 12.5))
                                .foregroundColor(palette.textMuted)
                        }
                    }

                    // Official "Worked for Xs >" inline collapsible step disclosure (Screenshot 28)
                    if hasSteps || message.workedSeconds != nil {
                        VStack(alignment: .leading, spacing: 8) {
                            Button(action: { expandSteps.toggle() }) {
                                HStack(spacing: 5) {
                                    Text(message.isStreaming ? "Working..." : workedLabel)
                                        .font(.system(size: 12.5, weight: .regular))
                                    Image(systemName: (expandSteps || verboseSteps) ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 9.5, weight: .medium))
                                }
                                .foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)

                            if expandSteps || verboseSteps || (message.isStreaming && !message.toolCalls.isEmpty) {
                                if !message.thinking.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Text(message.thinking)
                                        .font(.system(size: max(12, fontSize - 1.5)))
                                        .foregroundColor(palette.textSecondary)
                                        .lineSpacing(3.5)
                                        .textSelection(.enabled)
                                        .padding(.leading, 12)
                                        .overlay(Rectangle().fill(palette.hairline).frame(width: 2), alignment: .leading)
                                }
                                if !message.toolCalls.isEmpty {
                                    VStack(spacing: 5) {
                                        ForEach(message.toolCalls) { tool in
                                            ToolCallRowCard(tool: tool)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if showCodeReviewAnchor && !message.editedFiles.isEmpty {
                        HStack(spacing: 8) {
                            Text("\(message.editedFiles.count) files changed")
                                .font(.system(size: 12.5, weight: .regular))
                                .foregroundColor(palette.textPrimary)
                            Text(message.editedFiles.prefix(2).map { URL(fileURLWithPath: $0).lastPathComponent }.joined(separator: ", "))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.textMuted)
                                .lineLimit(1)
                            Spacer()
                            Button(action: { onReviewChanges?() }) {
                                HStack(spacing: 5) {
                                    Image(systemName: "doc.badge.plus").font(.system(size: 11))
                                    Text("Review").font(.system(size: 12, weight: .medium))
                                }
                                .foregroundColor(palette.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(palette.surface)
                                .cornerRadius(7)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(palette.hairline, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(palette.surfaceElevated)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))
                    }

                    if let err = message.errorMessage, !err.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(palette.red)
                            MarkdownContentView(markdown: err, fontSize: 12.5)
                        }
                        .padding(11)
                        .background(palette.red.opacity(0.08))
                        .cornerRadius(9)
                    }

                    // Official Assistant Feedback & Action Footer (Copy, Fork, Thumbs Up, Thumbs Down, Relative Age)
                    HStack(spacing: 11) {
                        if message.isStreaming {
                            ProgressView().scaleEffect(0.5).frame(width: 12, height: 12)
                        } else {
                            Button(action: {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(message.text, forType: .string)
                                copiedRecently = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedRecently = false }
                            }) {
                                Image(systemName: copiedRecently ? "checkmark" : "doc.on.doc")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(copiedRecently ? palette.green : palette.textMuted)
                            }
                            .buttonStyle(.plain)
                            .help("Copy response")

                            Button(action: { onFork?() }) {
                                Image(systemName: "arrow.triangle.branch")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(palette.textMuted)
                            }
                            .buttonStyle(.plain)
                            .help("Fork in new Git Worktree")

                            Button(action: { onFeedback?(1) }) {
                                Image(systemName: message.feedback == 1 ? "hand.thumbsup.fill" : "hand.thumbsup")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(message.feedback == 1 ? palette.accent : palette.textMuted)
                            }
                            .buttonStyle(.plain)
                            .help("Good response")

                            Button(action: { onFeedback?(-1) }) {
                                Image(systemName: message.feedback == -1 ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(message.feedback == -1 ? palette.red : palette.textMuted)
                            }
                            .buttonStyle(.plain)
                            .help("Needs improvement")

                            Text(relativeTimeLabel(message.timestamp))
                                .font(.system(size: 11))
                                .foregroundColor(palette.textMuted)
                        }

                        if let tokenInfo = message.tokenInfo, !tokenInfo.isEmpty {
                            Text("· \(tokenInfo)")
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.textMuted)
                        }
                        Spacer()
                    }
                    .padding(.top, 2)
                }
            }
        }
    }

    private func relativeTimeLabel(_ date: Date) -> String {
        let secs = max(0, Int(Date().timeIntervalSince(date)))
        if secs < 60 { return "Just now" }
        let mins = secs / 60
        if mins < 60 { return "\(mins)m ago" }
        let hours = mins / 60
        if hours < 24 { return "\(hours)h ago" }
        return "\(hours / 24)d ago"
    }
}

struct ToolCallRowCard: View {
    @Environment(\.agyPalette) var palette
    let tool: ToolCallItem
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { expanded.toggle() }) {
                HStack(spacing: 7) {
                    Image(systemName: tool.kindIcon)
                        .font(.system(size: 11))
                        .foregroundColor(tool.isSubagentOrSwarm ? palette.purple : palette.textSecondary)
                        .frame(width: 15)
                    if tool.isSubagentOrSwarm {
                        Text("Subagent")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(palette.purple)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(palette.purple.opacity(0.14))
                            .cornerRadius(4)
                    }
                    Text(tool.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    if !tool.locations.isEmpty {
                        Text(tool.locations.first ?? "")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(palette.textMuted)
                            .lineLimit(1)
                    }
                    Circle().fill(tool.status.color).frame(width: 6.5, height: 6.5)
                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9))
                        .foregroundColor(palette.textMuted)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                Rectangle().fill(palette.hairline).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    if !tool.inputSummary.isEmpty {
                        Text("Arguments").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                        Text(tool.inputSummary)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.textSecondary)
                            .textSelection(.enabled)
                    }
                    if !tool.output.isEmpty {
                        Text("Output").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                        ScrollView {
                            Text(tool.output)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(palette.textPrimary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 160)
                    }
                }
                .padding(10)
                .background(palette.codeBg)
            }
        }
        .background(palette.surface)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(tool.isSubagentOrSwarm ? palette.purple.opacity(0.28) : palette.hairline, lineWidth: 1)
        )
    }
}

struct PlanChecklistCard: View {
    @Environment(\.agyPalette) var palette
    let entries: [PlanEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "checklist").foregroundColor(palette.accent).font(.system(size: 12))
                Text("Plan").font(.system(size: 12, weight: .semibold)).foregroundColor(palette.textPrimary)
                Spacer()
                let done = entries.filter { $0.status == "completed" }.count
                Text("\(done)/\(entries.count)")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(palette.textMuted)
            }
            ForEach(entries) { entry in
                HStack(spacing: 7) {
                    Image(systemName: iconFor(entry.status))
                        .font(.system(size: 11))
                        .foregroundColor(colorFor(entry.status))
                    Text(entry.content)
                        .font(.system(size: 12))
                        .strikethrough(entry.status == "completed")
                        .foregroundColor(entry.status == "completed" ? palette.textMuted : palette.textPrimary)
                }
            }
        }
        .padding(12)
        .background(palette.surface)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
    }

    private func iconFor(_ status: String) -> String {
        switch status {
        case "completed": return "checkmark.circle.fill"
        case "in_progress": return "arrow.right.circle.fill"
        default: return "circle"
        }
    }

    private func colorFor(_ status: String) -> Color {
        switch status {
        case "completed": return palette.green
        case "in_progress": return palette.accent
        default: return palette.textMuted
        }
    }
}

struct PermissionRequestCard: View {
    @Environment(\.agyPalette) var palette
    let request: PermissionRequest
    let onRespond: (String?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "hand.raised.fill").foregroundColor(palette.amber)
                Text("Permission Required").font(.system(size: 12.5, weight: .semibold)).foregroundColor(palette.textPrimary)
                Text(request.title).font(.system(size: 12)).foregroundColor(palette.textSecondary).lineLimit(1)
                Spacer()
            }
            if !request.details.isEmpty {
                Text(request.details)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(4)
                    .textSelection(.enabled)
            }
            HStack(spacing: 8) {
                ForEach(request.options) { opt in
                    let isReject = opt.kind.contains("reject")
                    Button(opt.name) { onRespond(opt.id) }
                        .buttonStyle(.borderedProminent)
                        .tint(isReject ? .red : .accentColor)
                        .controlSize(.small)
                }
                Spacer()
                Button("Cancel") { onRespond(nil) }.controlSize(.small)
            }
        }
        .padding(12)
        .background(palette.surfaceElevated)
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.amber.opacity(0.5), lineWidth: 1))
    }
}
