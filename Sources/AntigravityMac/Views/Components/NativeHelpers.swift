import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Native macOS translucent sidebar / panel material.
struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .sidebar
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

/// Native NSTextView composer with Return-to-send, Shift+Return newline, clipboard image paste,
/// and exact auto-sizing height (compact 1-line default that grows only when text wraps or has newlines).
struct ComposerTextView: NSViewRepresentable {
    @Binding var text: String
    @Binding var dynamicHeight: CGFloat
    var minHeight: CGFloat = 30
    var maxHeight: CGFloat = 140
    var placeholder: String = "输入消息、/ 斜杠命令或 @ 引用文件..."
    var sendWithReturn: Bool = true
    var onSubmit: () -> Void
    var onPasteImage: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = PasteAwareTextView()
        textView.delegate = context.coordinator
        textView.onSubmitKey = { context.coordinator.parent.onSubmit() }
        textView.onPasteImageURL = { url in context.coordinator.parent.onPasteImage(url) }
        textView.sendWithReturn = sendWithReturn
        textView.isRichText = false
        textView.importsGraphics = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.font = NSFont.systemFont(ofSize: 13.5)
        textView.textColor = NSColor.labelColor
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 4, height: 5)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true

        scrollView.documentView = textView
        DispatchQueue.main.async {
            context.coordinator.recalculateHeight(for: textView)
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? PasteAwareTextView else { return }
        textView.sendWithReturn = sendWithReturn
        if textView.string != text {
            textView.string = text
            DispatchQueue.main.async {
                context.coordinator.recalculateHeight(for: textView)
            }
        }
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ComposerTextView
        init(parent: ComposerTextView) {
            self.parent = parent
        }
        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
            recalculateHeight(for: tv)
        }
        func recalculateHeight(for textView: NSTextView) {
            guard textView.bounds.width > 20,
                  let layoutManager = textView.layoutManager,
                  let textContainer = textView.textContainer else { return }
            layoutManager.ensureLayout(for: textContainer)
            let used = layoutManager.usedRect(for: textContainer).height
            guard used.isFinite && !used.isNaN && used >= 0 else { return }
            let inset = textView.textContainerInset.height * 2
            let measured = ceil(used + inset)
            guard measured.isFinite && !measured.isNaN else { return }
            let clamped = min(max(measured, parent.minHeight), parent.maxHeight)
            if abs(parent.dynamicHeight - clamped) > 0.5 {
                DispatchQueue.main.async {
                    self.parent.dynamicHeight = clamped
                }
            }
        }
    }
}

final class PasteAwareTextView: NSTextView {
    var sendWithReturn: Bool = true
    var onSubmitKey: (() -> Void)?
    var onPasteImageURL: ((URL) -> Void)?

    override func keyDown(with event: NSEvent) {
        let isReturn = (event.keyCode == 36 || event.keyCode == 76)
        if isReturn {
            let hasShift = event.modifierFlags.contains(.shift)
            let hasCmd = event.modifierFlags.contains(.command)
            // Respect IME composition (don't submit while confirming Chinese/Japanese characters)
            if hasMarkedText() {
                super.keyDown(with: event)
                return
            }
            if sendWithReturn && !hasShift {
                onSubmitKey?()
                return
            }
            if !sendWithReturn && hasCmd {
                onSubmitKey?()
                return
            }
        }
        super.keyDown(with: event)
    }

    override func paste(_ sender: Any?) {
        let pb = NSPasteboard.general
        if let image = NSImage(pasteboard: pb),
           let tiff = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiff),
           let png = bitmap.representation(using: .png, properties: [:]) {
            let tmpDir = FileManager.default.temporaryDirectory
            let fileURL = tmpDir.appendingPathComponent("clipboard-\(Int(Date().timeIntervalSince1970)).png")
            if (try? png.write(to: fileURL)) != nil {
                onPasteImageURL?(fileURL)
                return
            }
        }
        super.paste(sender)
    }
}

/// Native NSOpenPanel helpers
enum NativeFilePicker {
    static func chooseDirectory(title: String = "选择工作区目录") -> URL? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        return panel.runModal() == .OK ? panel.url : nil
    }

    static func chooseFiles(title: String = "选择附件或图片") -> [URL] {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        return panel.runModal() == .OK ? panel.urls : []
    }

    static func makeAttachment(from url: URL) -> AttachmentItem {
        let ext = url.pathExtension.lowercased()
        let imageExts: Set<String> = ["png", "jpg", "jpeg", "webp", "gif", "heic", "bmp", "tiff"]
        let isImg = imageExts.contains(ext)
        let mime: String
        switch ext {
        case "png": mime = "image/png"
        case "jpg", "jpeg": mime = "image/jpeg"
        case "webp": mime = "image/webp"
        case "gif": mime = "image/gif"
        case "pdf": mime = "application/pdf"
        default: mime = UTType(filenameExtension: ext)?.preferredMIMEType ?? "application/octet-stream"
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
        return AttachmentItem(name: url.lastPathComponent, path: url.path, mimeType: mime, isImage: isImg, fileSize: size)
    }
}
