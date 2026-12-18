import SwiftUI
import WebKit

/// 应用内浏览器界面：承载 Agent 可驱动的共享 WKWebView。
/// Agent 的 `browser` 工具与用户看到的是**同一个** webView。
struct BrowserView: View {

    @ObservedObject private var browser = WebBrowserService.shared
    @State private var address: String = ""

    var body: some View {
        Group {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    TextField(t("输入网址"), text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.go)
                        .font(.callout)
                        .padding(.horizontal, 10).padding(.vertical, 10)
                        .background(.regularMaterial, in: Capsule())
                        .onSubmit { go() }
                    Button { go() } label: {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                    .disabled(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityLabel(t("前往"))
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.bar)

                ZStack(alignment: .top) {
                    WebViewContainer(webView: browser.webView)
                    if browser.isLoading {
                        ProgressView().padding(.horizontal, 12).padding(.vertical, 8)
                            .background(.thinMaterial, in: Capsule())
                            .padding(.top, 6)
                    }
                }

                HStack(spacing: 8) {
                    browserControl("chevron.left", label: "后退") { _ = browser.back() }
                    browserControl("chevron.right", label: "前进") { _ = browser.forward() }
                    browserControl("arrow.clockwise", label: "重新载入") { _ = browser.reload() }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(browser.pageTitle.isEmpty ? t("网页浏览") : browser.pageTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text(URL(string: browser.currentURL)?.host ?? browser.currentURL)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(.bar)
            }
            .navigationTitle(t("浏览器"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { if address.isEmpty { address = browser.currentURL } }
        .onChange(of: browser.currentURL) { _, u in if !u.isEmpty { address = u } }
    }

    private func go() {
        let s = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        Task { _ = await browser.open(s) }
    }

    private func browserControl(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t(label))
    }
}

/// 把共享的 WKWebView 挂到 SwiftUI 视图树上（视图只是展示，所有权在单例）。
struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
