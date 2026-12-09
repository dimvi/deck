import AppKit
import SwiftUI
import WebKit

/// Keeps the WKWebViews of all live tabs attached and shows only the current one.
/// Background tabs stay attached to the window so the CLI can capture them.
final class WebContainerView: NSView {
    weak var browser: Browser?

    override var isFlipped: Bool { true }

    @MainActor
    func sync() {
        guard let browser else { return }
        let live = browser.tabs.compactMap(\.webView)
        for v in subviews where !live.contains(where: { $0 === v }) { v.removeFromSuperview() }
        for wv in live {
            if wv.superview !== self {
                wv.frame = bounds
                wv.autoresizingMask = [.width, .height]
                addSubview(wv)
            }
        }
        let active = browser.activeTab?.webView
        for wv in live { wv.isHidden = wv !== active }
        if let active {
            addSubview(active, positioned: .above, relativeTo: nil)
            if window?.firstResponder == nil || window?.firstResponder === window { window?.makeFirstResponder(active) }
        }
    }

    /// Captures a background tab by briefly making it visible (layered under the current tab)
    @MainActor
    func snapshot(_ wv: WKWebView) async throws -> NSImage {
        let wasHidden = wv.isHidden
        if wasHidden {
            wv.frame = bounds
            addSubview(wv, positioned: .below, relativeTo: browser?.activeTab?.webView)
            wv.isHidden = false
            try await Task.sleep(for: .milliseconds(250))
        }
        defer { if wasHidden { wv.isHidden = true } }
        let cfg = WKSnapshotConfiguration()
        return try await wv.takeSnapshot(configuration: cfg)
    }
}

struct WebContainer: NSViewRepresentable {
    let browser: Browser
    /// updateNSView is called again when this value changes
    let signature: String

    func makeNSView(context: Context) -> WebContainerView {
        let v = WebContainerView()
        v.browser = browser
        browser.container = v
        DispatchQueue.main.async { v.sync() }
        return v
    }

    func updateNSView(_ v: WebContainerView, context: Context) {
        v.sync()
    }
}
