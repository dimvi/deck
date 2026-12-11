import AppKit
import DeckProtocol
import SwiftUI

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    // An isolated run (DECK_HOME) stays out of the Dock and its window sits on the layer just above the desktop. QA tools capture the window and click through the accessibility API.
    app.setActivationPolicy(DeckProtocol.isolatedHome == nil ? .regular : .accessory)
    // An isolated run can pick its appearance with DECK_APPEARANCE=light|dark regardless of system settings (for light/dark QA)
    if DeckProtocol.isolatedHome != nil, let a = ProcessInfo.processInfo.environment["DECK_APPEARANCE"] {
        app.appearance = NSAppearance(named: a == "light" ? .aqua : .darkAqua)
    }
    app.run()
}

/// ⌘↑/⌘↓ (previous/next tab) go to the menu first. Otherwise the web page would take them as scroll-to-top/bottom, or a text field as cursor movement.
final class DeckWindow: NSWindow {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.type == .keyDown, event.specialKey == .upArrow || event.specialKey == .downArrow,
           event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command,
           NSApp.mainMenu?.performKeyEquivalent(with: event) == true { return true }
        return super.performKeyEquivalent(with: event)
    }

    /// WKWebView ignores the mouse's side buttons (buttons 4 and 5); Safari handles them itself, so Deck has to as well.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .otherMouseDown, event.buttonNumber == 3 || event.buttonNumber == 4,
           let wv = Browser.shared.activeTab?.webView {
            if event.buttonNumber == 3 { wv.goBack() } else { wv.goForward() }
            return
        }
        super.sendEvent(event)
    }

    /// A background tab's web view stays in the window but hidden. When its page calls focus() (for example a chat composer
    /// autofocusing after load), WebKit asks the window to make it first responder, which would pull keyboard focus away from
    /// the address bar or the visible page. A hidden view can never be typed into, so refuse it.
    override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        if let view = responder as? NSView, view.isHiddenOrHasHiddenAncestor { return false }
        return super.makeFirstResponder(responder)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow!
    private let browser = Browser.shared
    private let address = AddressModel()
    private var server: ControlServer?
    private var pendingURLs: [URL] = []
    private var launched = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        DeckFonts.register()
        browser.restore()
        makeWindow()
        NSApp.mainMenu = MainMenu.build(browser: browser)
        server = ControlServer(registry: CommandRegistry.standard(browser: browser))
        server?.start()
        launched = true
        pendingURLs.forEach(openExternal)
        pendingURLs.removeAll()
        if DeckProtocol.isolatedHome == nil { NSApp.activate(ignoringOtherApps: true) }
    }

    /// If downloads are in progress, shows a quit confirmation sheet over the window and waits for the answer
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard browser.downloadHandler.runningCount > 0, !browser.confirmingQuit else { return .terminateNow }
        if DeckProtocol.isolatedHome == nil {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        browser.confirmingQuit = true
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        browser.saveNow()
        server?.stop()
    }

    /// Checks for a new version each time Deck comes to the front (at most once an hour, see Updater)
    func applicationDidBecomeActive(_ notification: Notification) {
        Updater.shared.checkIfDue()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        window.makeKeyAndOrderFront(nil)
        return true
    }

    /// When Deck is the default browser, links from other apps arrive here
    func application(_ application: NSApplication, open urls: [URL]) {
        if launched { urls.forEach(openExternal) } else { pendingURLs += urls }
    }

    private func openExternal(_ url: URL) {
        if let blank = browser.activeTab, blank.isBlank { browser.load(blank, url: url) } else { browser.newTab(url: url) }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeWindow() {
        window = DeckWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 820),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "Deck"
        window.isMovableByWindowBackground = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: RootView().environment(browser).environment(address))
        if DeckProtocol.isolatedHome != nil {
            // Keep it behind the desktop so it neither moves the user's Deck window nor shows up to the user.
            // Off-screen windows can't be captured, so keep it on screen but below the desktop layer.
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
            window.collectionBehavior = [.stationary, .ignoresCycle]
            if let screen = NSScreen.main { window.setFrameOrigin(NSPoint(x: screen.visibleFrame.minX, y: screen.visibleFrame.minY)) }
            window.orderFrontRegardless()
        } else {
            window.setFrameAutosaveName("deck.main")
            if !window.setFrameUsingName("deck.main") { window.center() }
            window.makeKeyAndOrderFront(nil)
        }
        placeTrafficLights()
    }

    /// Centers the traffic-light buttons vertically in the top toolbar row (topBarHeight).
    /// Sizing it with an empty NSToolbar makes macOS draw a separate bar background behind the traffic lights, which looks pasted on.
    private func placeTrafficLights() {
        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        guard let close = window.standardWindowButton(.closeButton), let bar = close.superview?.superview else { return }
        let h = DeckToken.topBarHeight
        bar.frame = NSRect(x: bar.frame.minX, y: window.frame.height - h, width: bar.frame.width, height: h)
        for (i, type) in buttons.enumerated() {
            guard let b = window.standardWindowButton(type) else { continue }
            b.setFrameOrigin(NSPoint(x: 14 + CGFloat(i) * 20, y: ((h - b.frame.height) / 2).rounded()))
        }
    }

    func windowDidResize(_ notification: Notification) { placeTrafficLights() }
    func windowDidExitFullScreen(_ notification: Notification) { placeTrafficLights() }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        // The app stays alive after its window closes so the CLI can keep using it
        sender.orderOut(nil)
        return false
    }
}

