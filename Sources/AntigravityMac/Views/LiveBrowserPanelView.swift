import SwiftUI
import WebKit
import AppKit

/// Controller bridging SwiftUI toolbar actions with WKWebView for the Antigravity 2.0 Live Browser pane.
final class LiveBrowserController: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var currentURLString: String = "http://localhost:3000"
    @Published var pageTitle: String = ""
    @Published var isLoading: Bool = false
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false

    weak var webView: WKWebView?

    func load(urlString: String) {
        var trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !trimmed.contains("://") {
            if trimmed.hasPrefix("localhost") || trimmed.hasPrefix("127.0.0.1") {
                trimmed = "http://\(trimmed)"
            } else {
                trimmed = "https://\(trimmed)"
            }
        }
        currentURLString = trimmed
        guard let url = URL(string: trimmed) else { return }
        webView?.load(URLRequest(url: url))
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }

    func findInPage(_ query: String) {
        let escaped = query
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
        webView?.evaluateJavaScript("window.find('\(escaped)', false, false, true)", completionHandler: nil)
    }

    func captureSelection(completion: @escaping (String, String) -> Void) {
        let urlStr = webView?.url?.absoluteString ?? currentURLString
        webView?.evaluateJavaScript("window.getSelection ? window.getSelection().toString() : ''") { result, _ in
            let text = (result as? String) ?? ""
            DispatchQueue.main.async {
                completion(urlStr, text)
            }
        }
    }

    func takeScreenshot(completion: @escaping (URL?) -> Void) {
        guard let wv = webView else {
            completion(nil)
            return
        }
        wv.takeSnapshot(with: nil) { image, _ in
            guard let image = image,
                  let tiff = image.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: tiff),
                  let png = bitmap.representation(using: .png, properties: [:]) else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("browser-preview-\(Int(Date().timeIntervalSince1970)).png")
            do {
                try png.write(to: fileURL)
                DispatchQueue.main.async { completion(fileURL) }
            } catch {
                DispatchQueue.main.async { completion(nil) }
            }
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        DispatchQueue.main.async {
            self.isLoading = true
            self.updateNavState(webView)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.async {
            self.isLoading = false
            self.updateNavState(webView)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.async {
            self.isLoading = false
            self.updateNavState(webView)
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.async {
            self.isLoading = false
            self.updateNavState(webView)
        }
    }

    private func updateNavState(_ webView: WKWebView) {
        if let u = webView.url?.absoluteString {
            currentURLString = u
        }
        pageTitle = webView.title ?? ""
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }
}

struct LiveBrowserPanelView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var controller = LiveBrowserController()
    @State private var addressInput: String = "http://localhost:3000"
    @State private var showFindBar: Bool = false
    @State private var findText: String = ""

    var body: some View {
        VStack(spacing: 0) {
            // Navigation & Address Bar
            HStack(spacing: 5) {
                Button(action: { controller.goBack() }) {
                    Image(systemName: "chevron.left").font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .disabled(!controller.canGoBack)

                Button(action: { controller.goForward() }) {
                    Image(systemName: "chevron.right").font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .disabled(!controller.canGoForward)

                Button(action: { controller.reload() }) {
                    Image(systemName: controller.isLoading ? "xmark" : "arrow.clockwise").font(.system(size: 11))
                }
                .buttonStyle(.borderless)

                TextField("输入预览网址 (如 http://localhost:3000)", text: $addressInput, onCommit: {
                    appState.liveBrowserURL = addressInput
                    controller.load(urlString: addressInput)
                })
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11.5, design: .monospaced))

                Menu {
                    Button("localhost:3000 (Next/React)") { navigateTo("http://localhost:3000") }
                    Button("localhost:5173 (Vite)") { navigateTo("http://localhost:5173") }
                    Button("localhost:8080 (Web App)") { navigateTo("http://localhost:8080") }
                    Button("localhost:4400 (Antigravity Hub)") { navigateTo("http://127.0.0.1:4400") }
                    Divider()
                    Button("Antigravity 文档") { navigateTo("https://antigravity.google/docs") }
                } label: {
                    Image(systemName: "bookmark")
                        .font(.system(size: 11))
                }
                .menuStyle(.borderlessButton)
                .frame(width: 22)
                .help("常用本地预览地址")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)

            // Antigravity 2.0 Verification Action Bar (Quote to Prompt / Screenshot / Find)
            HStack(spacing: 6) {
                Button(action: {
                    controller.captureSelection { url, selection in
                        appState.quoteFromBrowserToComposer(url: url, selection: selection)
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "text.quote")
                        Text("引用到对话")
                    }
                    .font(.system(size: 10.5, weight: .medium))
                }
                .controlSize(.small)
                .help("将页面选中文本和链接引用到输入框 (Quote to Prompt)")

                Button(action: {
                    controller.takeScreenshot { url in
                        if let u = url {
                            appState.attachScreenshotToComposer(NativeFilePicker.makeAttachment(from: u))
                        } else {
                            appState.showToast("当前页面无法截图")
                        }
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: "camera")
                        Text("截图发给 Agent")
                    }
                    .font(.system(size: 10.5, weight: .medium))
                }
                .controlSize(.small)
                .help("截取当前页面作为图片附件放入对话框进行视觉排查")

                Spacer()

                Button(action: { showFindBar.toggle() }) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(showFindBar ? .accentColor : .secondary)
                }
                .buttonStyle(.borderless)
                .help("页内查找")

                Button(action: {
                    if let url = URL(string: controller.currentURLString) {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .help("在外部浏览器中打开")
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

            if showFindBar {
                HStack(spacing: 6) {
                    TextField("页内查找文字...", text: $findText, onCommit: {
                        controller.findInPage(findText)
                    })
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5))
                    Button("查找") { controller.findInPage(findText) }
                        .controlSize(.small)
                    Button(action: { showFindBar = false }) {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 6)
            }

            Divider()

            LiveBrowserWebViewRepresentable(controller: controller, initialURL: addressInput)
        }
        .onAppear {
            let initial = appState.liveBrowserURL.isEmpty ? appState.preferences.defaultBrowserURL : appState.liveBrowserURL
            addressInput = initial
            controller.load(urlString: initial)
        }
        .onChange(of: controller.currentURLString) { newURL in
            if !newURL.isEmpty {
                addressInput = newURL
            }
        }
    }

    private func navigateTo(_ url: String) {
        addressInput = url
        appState.liveBrowserURL = url
        controller.load(urlString: url)
    }
}

private struct LiveBrowserWebViewRepresentable: NSViewRepresentable {
    let controller: LiveBrowserController
    let initialURL: String

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = controller
        controller.webView = webView
        if let url = URL(string: initialURL) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        controller.webView = nsView
    }
}
