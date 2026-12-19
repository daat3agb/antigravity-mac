import SwiftUI
import WebKit
import AppKit

struct WebHubView: View {
    @EnvironmentObject var appState: AppState
    @State private var reloadToken = UUID()

    private var hubURL: URL {
        URL(string: "http://127.0.0.1:\(appState.preferences.hubPort)")!
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "globe")
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text("官方 Antigravity Web Hub (`agy --hub`)")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(hubURL.absoluteString)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                Spacer()

                Button(action: {
                    appState.toggleHub()
                    if appState.isHubRunning {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            reloadToken = UUID()
                        }
                    }
                }) {
                    Label(appState.isHubRunning ? "停止 Hub" : "启动 Hub", systemImage: appState.isHubRunning ? "stop.fill" : "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(appState.isHubRunning ? .red : .accentColor)

                Button(action: { reloadToken = UUID() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .help("刷新 Web Hub")

                Button(action: {
                    NSWorkspace.shared.open(hubURL)
                }) {
                    Image(systemName: "arrow.up.right.square")
                }
                .help("在默认浏览器中打开")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()

            if appState.isHubRunning {
                HubWebViewRepresentable(url: hubURL, reloadToken: reloadToken)
            } else {
                VStack(spacing: 14) {
                    Spacer()
                    Image(systemName: "safari")
                        .font(.system(size: 40))
                        .foregroundColor(.accentColor)
                    Text("内嵌官方 Web Hub 视图")
                        .font(.system(size: 17, weight: .bold))
                    Text("点击右上角「启动 Hub」，将在本地端口 \(appState.preferences.hubPort) 运行 `agy --hub` 并在当前窗口直接加载官方界面。\n这让你在 macOS 12 上可以同时使用原生 SwiftUI 界面与官方 Web Hub。")
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                    Button(action: {
                        appState.toggleHub()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            reloadToken = UUID()
                        }
                    }) {
                        Label("立即启动官方 Web Hub", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct HubWebViewRepresentable: NSViewRepresentable {
    let url: URL
    let reloadToken: UUID

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if context.coordinator.lastToken != reloadToken {
            context.coordinator.lastToken = reloadToken
            webView.load(URLRequest(url: url))
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(lastToken: reloadToken)
    }

    class Coordinator {
        var lastToken: UUID
        init(lastToken: UUID) { self.lastToken = lastToken }
    }
}
