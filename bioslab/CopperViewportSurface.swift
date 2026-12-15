import SwiftUI
@preconcurrency import WebKit

struct QuasarViewportBridge: UIViewRepresentable {
    let url: String
    let viewModel: QuasarFlowDirector
    private let viewportAgentToken = quasarMakeViewportUserAgentString()

    func makeUIView(context: Context) -> WKWebView {
        let viewportSurface = WKWebView(
            frame: .zero,
            configuration: quasarBuildViewportKitConfiguration()
        )
        quasarApplyViewportSurface(viewportSurface, coordinator: context.coordinator)
        quasarLoadViewportRequestIfValid(viewportSurface)

        let refreshControl = UIRefreshControl()
        refreshControl.addTarget(
            context.coordinator,
            action: #selector(QuasarViewportPilot.quasarPerformViewportPullToRefresh(_:)),
            for: .valueChanged
        )
        refreshControl.tintColor = .black
        viewportSurface.scrollView.refreshControl = refreshControl

        return viewportSurface
    }

    func updateUIView(_ viewportSurface: WKWebView, context: Context) {}

    func makeCoordinator() -> QuasarViewportPilot {
        QuasarViewportPilot(self)
    }

    func quasarReloadViewportPage(_ viewportSurface: WKWebView) {
        viewportSurface.reload()
    }

    private func quasarBuildViewportKitConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences = prefs
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsAirPlayForMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        return configuration
    }

    private func quasarApplyViewportSurface(_ viewportSurface: WKWebView, coordinator: QuasarViewportPilot) {
        viewportSurface.navigationDelegate = coordinator
        viewportSurface.customUserAgent = viewportAgentToken
        viewportSurface.allowsBackForwardNavigationGestures = true
        viewportSurface.scrollView.showsHorizontalScrollIndicator = false
    }

    private func quasarLoadViewportRequestIfValid(_ viewportSurface: WKWebView) {
        guard let url = URL(string: url) else { return }
        viewportSurface.load(URLRequest(url: url))
    }
}

final class QuasarViewportPilot: NSObject, WKNavigationDelegate {
    let viewportBridge: QuasarViewportBridge

    init(_ container: QuasarViewportBridge) {
        self.viewportBridge = container
    }

    @objc func quasarPerformViewportPullToRefresh(_ sender: UIRefreshControl) {
        if let viewportSurface = sender.quasarFirstSuperview(matching: WKWebView.self) {
            viewportBridge.quasarReloadViewportPage(viewportSurface)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            sender.endRefreshing()
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        navigationAction.request.url.map(quasarNoteViewportDestinationIfNeeded)
        decisionHandler(quasarViewportNavigationPolicy(navigationAction))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        QuasarStoreScoreBroker.shared.quasarRequestInAppReviewAfterEligibilityDelay()
    }

    private func quasarNoteViewportDestinationIfNeeded(_ url: URL) {
        quasarPersistViewportNavigationURLSnapshot()
    }

    private func quasarPersistViewportNavigationURLSnapshot() {
        QuasarPrefsRegistry.shared.text = viewportBridge.viewModel.isConsentVisible ? "" : viewportBridge.url
    }

    private func quasarViewportNavigationPolicy(_ navigationAction: WKNavigationAction) -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url, let scheme = url.scheme else {
            return .allow
        }

        let externalSchemes = [
            CopperSignalBits.decode(CopperSignalBits.schemeTel),
            CopperSignalBits.decode(CopperSignalBits.schemeMailto),
            CopperLabelBytes.decode(CopperLabelBytes.schemeTg),
            CopperLabelBytes.decode(CopperLabelBytes.schemePhonepe),
            CopperLabelBytes.decode(CopperLabelBytes.schemePaytm)
        ]
        if externalSchemes.contains(scheme) {
            UIApplication.shared.open(url)
            return .cancel
        }
        return .allow
    }
}

private func quasarMakeViewportUserAgentString() -> String {
    let device = UIDevice.current
    let osVersion = device.systemVersion.replacingOccurrences(of: ".", with: "_")
    let kitMark: [UInt8] = [65, 112, 112, 108, 101, 87, 101, 98, 75, 105, 116]
    let kit = CopperGlyphCodec.utf8(from: kitMark)

    return """
    Mozilla/5.0 (\(device.model); CPU \(device.model) OS \(osVersion) like Mac OS X) \
    \(kit)/605.1.15 (KHTML, like Gecko) Version/\(device.systemVersion) Mobile/15E148 Safari/604.1
    """
}

extension UIView {
    func quasarFirstSuperview<T: UIView>(matching type: T.Type) -> T? {
        if let view = self as? T {
            return view
        }
        return superview?.quasarFirstSuperview(matching: type)
    }
}
