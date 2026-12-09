import AppKit
import WebKit

/// Hidden off-screen window that holds the web views of headless tabs.
/// A WKWebView needs a window for layout, timers and screen capture to work normally. This window sits outside screen coordinates,
/// never becomes key, and does not appear in the window list, Mission Control or the ⌘` cycle.
@MainActor
final class HeadlessHost {
    static let size = NSSize(width: 1280, height: 820)
    private var window: NSWindow?

    /// Attaches web views of live headless tabs and detaches those of closed tabs. Orders the window out when there are no tabs.
    func sync(_ tabs: [Tab]) {
        let live = tabs.compactMap(\.webView)
        if live.isEmpty {
            window?.contentView?.subviews.forEach { $0.removeFromSuperview() }
            window?.orderOut(nil)
            return
        }
        let w = window ?? makeWindow()
        guard let root = w.contentView else { return }
        for v in root.subviews where !live.contains(where: { $0 === v }) { v.removeFromSuperview() }
        for wv in live where wv.superview !== root {
            wv.frame = root.bounds
            wv.autoresizingMask = [.width, .height]
            // WebKit treats an off-screen window as occluded and makes the page hidden (timers and animations slow down).
            // With occlusion detection off, the page behaves as visible while attached to the window.
            WebKitSPI.disableOcclusionDetection(wv)
            root.addSubview(wv)
        }
        if !w.isVisible { w.orderBack(nil) }
    }

    func snapshot(_ wv: WKWebView) async throws -> NSImage {
        try await wv.takeSnapshot(configuration: WKSnapshotConfiguration())
    }

    private func makeWindow() -> NSWindow {
        let origin = NSPoint(x: -30000, y: -30000)
        let w = NSWindow(contentRect: NSRect(origin: origin, size: Self.size), styleMask: [.borderless], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.isExcludedFromWindowsMenu = true
        w.ignoresMouseEvents = true
        w.hasShadow = false
        w.collectionBehavior = [.transient, .ignoresCycle]
        w.contentView = NSView(frame: NSRect(origin: .zero, size: Self.size))
        w.setFrameOrigin(origin)
        window = w
        return w
    }
}
