import AppKit
import DeckProtocol
import Observation
import WebKit

/// Single source of truth for browser state. Both the UI and CLI commands handle tabs through this object.
@MainActor @Observable
final class Browser {
    static let shared = Browser()

    /// Tabs the user sees (sidebar order). Headless tabs are not included.
    private(set) var tabs: [Tab] = []
    /// Agent-only headless tabs. Excluded from the sidebar, tab switching, sleep and session saving; only CLI tab lookup sees this list.
    private(set) var headlessTabs: [Tab] = []
    private(set) var activeID: Int?
    private(set) var bookmarks: [Bookmark] = []
    private(set) var downloads: [DownloadItem] = []
    /// Upper bound on how many tabs can be alive at once. Even if many tabs are kept awake by exceptions (audio, popups, agents), this number is never exceeded.
    var maxLive: Int = Preferences.int("maxLive", default: 6) {
        didSet { Preferences.store.set(maxLive, forKey: "maxLive"); enforceLiveLimit() }
    }
    /// A tab other than the current one goes to sleep after not being viewed for this many seconds
    var sleepAfter = TimeInterval(Preferences.int("sleepAfter", default: 15)) {
        didSet { Preferences.store.set(Int(sleepAfter), forKey: "sleepAfter") }
    }
    /// Tabs touched by a CLI command stay awake for this many seconds, so page state does not vanish while the agent thinks about its next command.
    @ObservationIgnored let agentKeepAlive: TimeInterval = 120
    /// A headless tab closes by itself after this many seconds without a command
    var headlessIdle = TimeInterval(Preferences.int("headlessIdle", default: 600)) {
        didSet { Preferences.store.set(Int(headlessIdle), forKey: "headlessIdle") }
    }
    /// Number of headless tabs that can be open at once via `deck open --headless`. Popups opened by pages do not count.
    @ObservationIgnored let maxHeadless = 4
    /// When the user presses the Stop button in the sidebar, agent action commands are blocked
    var agentPaused = false
    var sidebarVisible = true
    var memoryBytes: UInt64 = 0
    /// Changes whenever focus is given to the address bar
    var addressFocusRequest = 0
    /// Starts renaming this bookmark in the sidebar
    var bookmarkEditRequest: Int?
    var findVisible = false
    var toast: ToastItem?
    /// Popover opened from the address bar (site info, password saving, notifications, popup blocking)
    var addressPopover: AddressPopover?
    /// Zoom HUD shown briefly right after the zoom level changes. The value is the tab ID.
    var zoomHUD: Int?
    /// Confirming quit because some downloads would be cancelled
    var confirmingQuit = false
    /// Hint shown briefly right after a web page enters full screen
    var fullscreenHint = false

    @ObservationIgnored let favicons = FaviconCache()
    @ObservationIgnored lazy var downloadHandler = DownloadHandler(browser: self)
    @ObservationIgnored weak var container: WebContainerView?
    @ObservationIgnored let headlessHost = HeadlessHost()
    /// Per-site permission decisions (camera, location, notifications, popups, external apps …)
    let permissions = SitePermissions()
    @ObservationIgnored lazy var pageMessages = PageMessages(browser: self)
    @ObservationIgnored lazy var webNotifications = WebNotifications(browser: self)
    @ObservationIgnored private var toastTimer: DispatchWorkItem?
    @ObservationIgnored private var hudTimer: DispatchWorkItem?
    /// Temporary store shared by private tabs. nil when there are no private tabs.
    @ObservationIgnored private var secretStore: WKWebsiteDataStore?
    @ObservationIgnored private var nextTabID = 1
    @ObservationIgnored private var history: [Visit] = []
    /// Result of rankedVisitedSites(). Cleared when history grows
    @ObservationIgnored private var visitedSites: [Site]?
    @ObservationIgnored private(set) var closedTabs: [URL] = []
    @ObservationIgnored private var saveScheduled = false

    var activeTab: Tab? { tabs.first { $0.id == activeID } }
    var liveCount: Int { tabs.filter { !$0.isSleeping && !$0.isBlank }.count }
    var isAgentBusy: Bool { tabs.contains { $0.agentActivity != nil } }

    // MARK: Startup and saving

    func restore() {
        bookmarks = Store.load([Bookmark].self, "bookmarks.json") ?? []
        history = Store.load([Visit].self, "history.json") ?? []
        let session = Store.load(SessionFile.self, "session.json")
        for e in session?.tabs ?? [] {
            let t = Tab(id: takeID(), url: e.url, title: e.title, faviconURL: e.faviconURL, sleeping: e.url != nil, settings: e.settings ?? false)
            t.keepAwake = e.keepAwake ?? false
            tabs.append(t)
        }
        if tabs.isEmpty { _ = newTab(url: nil) }
        let idx = min(max(session?.activeIndex ?? 0, 0), tabs.count - 1)
        activate(tabs[idx])
        for t in tabs where t.keepAwake && t.isSleeping { wake(t) }
        Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.sleepIdleTabs()
                self?.closeIdleHeadless()
                self?.refreshMemory()
            }
        }
        refreshMemory()
    }

    func scheduleSave() {
        guard !saveScheduled else { return }
        saveScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            MainActor.assumeIsolated { self?.saveNow() }
        }
    }

    func saveNow() {
        saveScheduled = false
        let kept = tabs.filter(\.isRecorded)
        let entries = kept.map { SessionFile.Entry(url: $0.url, title: $0.title, faviconURL: $0.faviconURL, keepAwake: $0.keepAwake ? true : nil, settings: $0.isSettings ? true : nil) }
        Store.save(SessionFile(tabs: entries, activeIndex: kept.firstIndex { $0.id == activeID }), "session.json")
        Store.save(bookmarks, "bookmarks.json")
        Store.save(Array(history.suffix(5000)), "history.json")
    }

    private func takeID() -> Int { defer { nextTabID += 1 }; return nextTabID }

    // MARK: Tabs

    /// Opens a new tab. With `after` (⌘-click, popup opened by a page), it inherits that tab's storage and headless flag.
    /// Headless tabs are never shown on the user's screen, regardless of `activate`.
    @discardableResult
    func newTab(url: URL?, activate shouldActivate: Bool = true, after: Tab? = nil, configuration: WKWebViewConfiguration? = nil,
                storage: TabStorage? = nil, headless: Bool? = nil, settings: Bool = false) -> Tab {
        let isHeadless = headless ?? after?.isHeadless ?? false
        let tab = Tab(id: takeID(), url: url, title: "", sleeping: false, storage: storage ?? after?.storage ?? .main, headless: isHeadless, settings: settings)
        if configuration != nil { tab.openerID = after?.id }
        if isHeadless {
            tab.lastAgent = Date()
            headlessTabs.append(tab)
            if url != nil || configuration != nil {
                makeWebView(for: tab, configuration: configuration)
                if let url { tab.webView?.load(URLRequest(url: url)) }
            }
            headlessHost.sync(headlessTabs)
            return tab
        }
        if let after, let i = tabs.firstIndex(where: { $0.id == after.id }) {
            tabs.insert(tab, at: i + 1)
        } else {
            tabs.append(tab)
        }
        if url != nil || configuration != nil {
            makeWebView(for: tab, configuration: configuration)
            if let url { tab.webView?.load(URLRequest(url: url)) }
        }
        if shouldActivate { activate(tab) } else { enforceLiveLimit(); container?.sync() }
        scheduleSave()
        return tab
    }

    /// Shows the settings tab, opening it if there is none
    func openSettings() {
        if let t = tabs.first(where: \.isSettings) { activate(t) } else { newTab(url: nil, settings: true) }
        container?.window?.makeKeyAndOrderFront(nil)
    }

    /// Opens an agent-only headless tab. If login is true it uses the user's logins (default store); otherwise a fresh store of its own.
    func newHeadlessTab(url: URL, login: Bool) -> Tab {
        newTab(url: url, activate: false, storage: login ? .main : .isolated(.nonPersistent()), headless: true)
    }

    func activate(_ tab: Tab) {
        guard !tab.isHeadless else { return }
        if let prev = activeTab, prev.id != tab.id { prev.lastActive = Date() }
        activeID = tab.id
        tab.lastActive = Date()
        if tab.isSleeping { wake(tab) }
        enforceLiveLimit()
        container?.sync()
        scheduleSave()
        // An empty new tab has nothing to show, so let the user type in the address bar right away
        if tab.isEmptyNewTab { addressFocusRequest += 1 }
    }

    func close(_ tab: Tab) {
        if tab.isHeadless {
            guard let i = headlessTabs.firstIndex(where: { $0.id == tab.id }) else { return }
            tab.cancelRequests()
            destroyWebView(tab)
            headlessTabs.remove(at: i)
            headlessHost.sync(headlessTabs)
            return
        }
        guard let i = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        if let url = tab.url, tab.isRecorded { closedTabs.append(url) }
        tab.cancelRequests()
        tab.closeRequested = false
        destroyWebView(tab)
        tabs.remove(at: i)
        if tab.isSecret, !tabs.contains(where: \.isSecret) { secretStore = nil }
        if activeID == tab.id {
            if tabs.isEmpty { _ = newTab(url: nil); return }
            activate(tabs[min(i, tabs.count - 1)])
        } else {
            container?.sync()
        }
        scheduleSave()
    }

    /// When the user closes a tab (close button, ⌘W). If the page blocks it with beforeunload, shows the leave confirmation sheet;
    /// if the user chooses Leave, WebKit calls webViewDidClose and the tab closes. CLI and headless tabs close immediately.
    func requestClose(_ tab: Tab, toast: Bool = true) {
        guard !tab.isHeadless, let wv = tab.webView, tab.loadError == nil, !tab.crashed,
              WebKitSPI.tryClose(wv) == false else {
            close(tab)
            if toast { showClosedToast(tab) }
            return
        }
        tab.closeRequested = true
        tab.closeToast = toast
        // A frozen page never returns a beforeunload result. If no sheet appeared, close without waiting.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self, weak tab] in
            MainActor.assumeIsolated {
                guard let self, let tab, tab.closeRequested, tab.pendingDialog?.kind != .leave else { return }
                self.finishClose(tab)
            }
        }
    }

    /// Called once a tab that went through requestClose is confirmed OK to close (webViewDidClose or timeout)
    func finishClose(_ tab: Tab) {
        let toast = tab.closeToast
        close(tab)
        if toast { showClosedToast(tab) }
    }

    private func showClosedToast(_ tab: Tab) {
        guard tab.isRecorded, tab.url != nil else { return }
        showToast(ToastItem(icon: .closed, text: L("Tab closed"), actionTitle: L("Reopen")) { [weak self] in self?.reopenClosedTab() })
    }

    func reopenClosedTab() {
        guard let url = closedTabs.popLast() else { return }
        newTab(url: url)
    }

    func moveTab(id: Int, before target: Int?) {
        guard id != target, let from = tabs.firstIndex(where: { $0.id == id }) else { return }
        let t = tabs.remove(at: from)
        if let target, let to = tabs.firstIndex(where: { $0.id == target }) { tabs.insert(t, at: to) } else { tabs.append(t) }
        scheduleSave()
    }

    func select(offset: Int) {
        guard let cur = tabs.firstIndex(where: { $0.id == activeID }), !tabs.isEmpty else { return }
        activate(tabs[(cur + offset + tabs.count) % tabs.count])
    }

    /// Interprets address bar input as a URL or a search query and opens it
    func navigate(_ tab: Tab, input: String) {
        guard let url = Self.resolve(input) else { return }
        load(tab, url: url)
    }

    func load(_ tab: Tab, url: URL) {
        tab.isSettings = false
        tab.url = url
        tab.loadError = nil
        if tab.webView == nil { makeWebView(for: tab) }
        tab.isSleeping = false
        tab.webView?.load(URLRequest(url: url))
        if tab.isHeadless { headlessHost.sync(headlessTabs); return }
        enforceLiveLimit()
        container?.sync()
        scheduleSave()
    }

    static func resolve(_ raw: String) -> URL? { interpret(raw)?.url }

    /// Reads input as an address; anything else becomes a search with the chosen engine.
    static func interpret(_ raw: String) -> (url: URL, isSearch: Bool)? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if s.contains("://") || s.hasPrefix("about:") || s.hasPrefix("file:") || s.hasPrefix("data:") { return URL(string: s).map { ($0, false) } }
        let hostLike = !s.contains(" ") && (s.contains(".") || s.hasPrefix("localhost") || s.range(of: #"^[\d.]+(:\d+)?(/.*)?$"#, options: .regularExpression) != nil)
        if hostLike {
            let local = s.hasPrefix("localhost") || s.hasPrefix("127.") || s.hasPrefix("0.0.0.0")
            if let u = URL(string: (local ? "http://" : "https://") + s), u.host() != nil { return (u, false) }
        }
        return SearchEngine.current.url(for: s).map { ($0, true) }
    }

    // MARK: Sleep

    /// Puts the tab to sleep. The tab being viewed sleeps in place: SleepingPage covers it until it is woken.
    func sleep(_ tab: Tab) {
        guard !tab.isHeadless, !tab.isSleeping, !tab.isBlank, tab.pendingDialog == nil else { return }
        tab.savedState = tab.webView?.interactionState
        destroyWebView(tab)
        tab.isSleeping = true
        if tab.keepAwake { tab.keepAwake = false; scheduleSave() }
        tab.isLoading = false
        container?.sync()
    }

    /// Turns Keep Awake on or off. A sleeping tab is woken immediately.
    func toggleKeepAwake(_ tab: Tab) {
        tab.keepAwake.toggle()
        if tab.keepAwake, tab.isSleeping { wake(tab) }
        // A tab with Keep Awake turned off goes to sleep once sleepAfter passes from now
        if !tab.keepAwake { tab.lastActive = Date() }
        enforceLiveLimit()
        scheduleSave()
    }

    func wake(_ tab: Tab) {
        guard tab.isSleeping, let url = tab.url else { tab.isSleeping = false; return }
        makeWebView(for: tab)
        tab.isSleeping = false
        if let state = tab.savedState {
            tab.webView?.interactionState = state
            tab.savedState = nil
        } else {
            tab.webView?.load(URLRequest(url: url))
        }
        container?.sync()
    }

    /// When live tabs exceed the limit, puts tabs to sleep starting with the least recently viewed, skipping the current tab, Keep Awake tabs, tabs under agent actions and tabs showing a dialog
    func enforceLiveLimit() {
        while liveCount > maxLive {
            let candidates = tabs.filter { !$0.isSleeping && !$0.isBlank && $0.id != activeID && !$0.keepAwake && $0.agentActivity == nil && $0.pendingDialog == nil }
            guard let oldest = candidates.min(by: { $0.lastActive < $1.lastActive }) else { return }
            sleep(oldest)
        }
    }

    /// Closes headless tabs that had no command for headlessIdle. A popup stays while its opener is in use. Called every 4 seconds.
    func closeIdleHeadless() {
        let now = Date()
        let idle = headlessTabs.filter { t in
            var last = t.lastAgent
            if let opener = t.openerID, let o = headlessTabs.first(where: { $0.id == opener }) { last = max(last, o.lastAgent) }
            return t.pendingDialog == nil && now.timeIntervalSince(last) > headlessIdle
        }
        idle.forEach(close)
    }

    /// Puts to sleep tabs that are not current and have not been viewed for sleepAfter. Called every 4 seconds.
    func sleepIdleTabs() {
        let now = Date()
        for t in tabs where !t.isSleeping && !t.isBlank && !keepsAwake(t, now: now) { sleep(t) }
    }

    private func keepsAwake(_ t: Tab, now: Date) -> Bool { awakeReason(t, now: now) != nil }

    /// Why a tab stays awake; nil if it can sleep now. A background tab has one only where sleeping would interrupt what the user was doing.
    /// With `ignoringView`, the tab being viewed gets the reasons any other tab would.
    func awakeReason(_ t: Tab, now: Date, ignoringView: Bool = false) -> AwakeReason? {
        if t.id == activeID, !ignoringView { return .viewing }
        if t.pendingDialog != nil { return .dialog }
        if let wv = t.webView {
            if wv.cameraCaptureState != .none || wv.microphoneCaptureState != .none { return .capture }
            if WebKitSPI.isPlayingAudio(wv) { return .audio }
        }
        if t.keepAwake { return .keepAwake }
        // A login popup and the tab that opened it message each other. If the user is viewing either one, keep the other awake too.
        if let opener = t.openerID, opener == activeID { return .popup }
        if activeTab?.openerID == t.id { return .popup }
        if t.agentActivity != nil || now.timeIntervalSince(t.lastAgent) < agentKeepAlive { return .agent }
        let away = now.timeIntervalSince(t.lastActive)
        // A background tab on its first load (⌘-click, deck open --bg) stays until loaded. Pages that load forever are cut off after 1 minute.
        if t.isLoading, away < 60 { return .loading }
        if away < sleepAfter { return .recent(secondsLeft: Int((sleepAfter - away).rounded(.up))) }
        return nil
    }

    /// Tabs that "Sleep All Other Tabs" puts to sleep. Leaves out those where sleeping would lose something: calls, dialogs, sign-ins, agent work and Keep Awake tabs.
    func sleepableOthers(now: Date) -> [Tab] { tabs.filter { sleepsOnRequest($0, now: now, includingViewed: false) } }

    /// Tabs Sleep All Tabs puts to sleep: those Sleep All Other Tabs would, plus the tab being viewed under the same rules
    func sleepableAll(now: Date) -> [Tab] { tabs.filter { sleepsOnRequest($0, now: now, includingViewed: true) } }

    /// Whether a sleep-all button may put the tab to sleep. Sound, a first load and the wait before automatic sleep don't stop it.
    /// Sleep All Tabs also skips the 2 minutes a tab stays awake after a `deck` command, and only spares a command still running.
    private func sleepsOnRequest(_ t: Tab, now: Date, includingViewed: Bool) -> Bool {
        guard !t.isSleeping, !t.isBlank else { return false }
        switch awakeReason(t, now: now, ignoringView: includingViewed) {
        case nil, .audio, .loading, .recent: return true
        case .agent: return includingViewed && t.agentActivity == nil
        case .viewing, .dialog, .capture, .keepAwake, .popup: return false
        }
    }

    func sleepAll(_ list: [Tab]) {
        list.forEach(sleep)
        refreshMemory()
    }

    /// Sleep All Tabs (menu, shortcut): puts every tab to sleep, the one being viewed included, and says how many
    func sleepAllTabs() {
        let list = sleepableAll(now: Date())
        guard !list.isEmpty else { showToast(L("No tabs to put to sleep")); return }
        sleepAll(list)
        showToast(list.count == 1 ? L("1 tab asleep") : L("%d tabs asleep", list.count))
    }

    // MARK: WebView

    func makeConfiguration(for storage: TabStorage) -> WKWebViewConfiguration {
        let c = WKWebViewConfiguration()
        c.websiteDataStore = dataStore(for: storage)
        c.preferences.setValue(true, forKey: "developerExtrasEnabled")
        c.preferences.isElementFullscreenEnabled = true
        addUserScripts(c.userContentController)
        c.userContentController.add(pageMessages, contentWorld: AgentScript.world, name: PageScripts.loginHandler)
        c.userContentController.addScriptMessageHandler(pageMessages, contentWorld: .page, name: PageScripts.notifyHandler)
        WebKitSPI.enableScreenCapture(c.preferences)
        // Keep WebKit from blocking popups first; WebController decides whether there was a user gesture (and reports blocked ones in the address bar)
        c.preferences.javaScriptCanOpenWindowsAutomatically = true
        c.applicationNameForUserAgent = "Version/18.0 Safari/605.1.15"
        return c
    }

    private static var isolatedStoreCache: WKWebsiteDataStore?
    private static func isolatedStore(_ home: URL) -> WKWebsiteDataStore {
        if let s = isolatedStoreCache { return s }
        let hex = DeckProtocol.isolationKey(home).padding(toLength: 32, withPad: "0", startingAt: 0)
        var u = Array(hex.utf8)
        let s = String(decoding: u[0..<8], as: UTF8.self) + "-" + String(decoding: u[8..<12], as: UTF8.self) + "-4" + String(decoding: u[13..<16], as: UTF8.self)
            + "-8" + String(decoding: u[17..<20], as: UTF8.self) + "-" + String(decoding: u[20..<32], as: UTF8.self)
        u.removeAll()
        let store = WKWebsiteDataStore(forIdentifier: UUID(uuidString: s) ?? UUID())
        isolatedStoreCache = store
        return store
    }

    private func addUserScripts(_ ucc: WKUserContentController) {
        ucc.addUserScript(AgentScript.userScript)
        ucc.addUserScript(PageScripts.loginScript)
        ucc.addUserScript(PageScripts.notificationScript(table: notificationTable()))
    }

    /// When a value injected into page scripts changes (such as notification decisions), open web views use the new value from their next page load
    func refreshUserScripts() {
        var seen = Set<ObjectIdentifier>()
        for t in tabs + headlessTabs {
            guard let ucc = t.webView?.configuration.userContentController, seen.insert(ObjectIdentifier(ucc)).inserted else { continue }
            ucc.removeAllUserScripts()
            addUserScripts(ucc)
        }
    }

    /// Store objects are held by the browser (private) and the tab (isolated), not the web view, so logins survive a tab sleeping and waking.
    private func dataStore(for storage: TabStorage) -> WKWebsiteDataStore {
        switch storage {
        case .main:
            // An isolated run uses a store kept separately per DECK_HOME instead of the user's logins (default store)
            if let home = DeckProtocol.isolatedHome { return Self.isolatedStore(home) }
            return .default()
        case .isolated(let store): return store
        case .secret:
            if let s = secretStore { return s }
            let s = WKWebsiteDataStore.nonPersistent()
            secretStore = s
            return s
        }
    }

    @discardableResult
    private func makeWebView(for tab: Tab, configuration: WKWebViewConfiguration? = nil) -> WKWebView {
        let wv = WKWebView(frame: .zero, configuration: configuration ?? makeConfiguration(for: tab.storage))
        wv.allowsBackForwardNavigationGestures = true
        wv.allowsMagnification = true
        wv.isInspectable = true
        wv.pageZoom = tab.zoom
        // Isolated-run windows are off screen, so keep their pages from being treated as occluded
        if DeckProtocol.isolatedHome != nil { WebKitSPI.disableOcclusionDetection(wv) }
        let controller = WebController(tab: tab, browser: self)
        controller.attach(wv)
        tab.webView = wv
        tab.controller = controller
        return wv
    }

    private func destroyWebView(_ tab: Tab) {
        tab.cancelRequests()
        tab.controller?.detach()
        tab.webView?.stopLoading()
        tab.webView?.removeFromSuperview()
        tab.webView = nil
        tab.controller = nil
    }

    // MARK: Bookmarks

    func bookmark(for url: URL?) -> Bookmark? {
        guard let url else { return nil }
        return bookmarks.first { $0.url.absoluteString == url.absoluteString }
    }

    @discardableResult
    /// If shorten is true, keeps only the site name from the page title. A title given by the user is kept as is.
    func addBookmark(url: URL, title: String, faviconURL: URL?, shorten: Bool = true) -> Bookmark {
        if let b = bookmark(for: url) { return b }
        // If the icon URL is unknown, use the site's default location
        let icon = faviconURL ?? url.host().flatMap { URL(string: "\(url.scheme ?? "https")://\($0)/favicon.ico") }
        let b = Bookmark(id: (bookmarks.map(\.id).max() ?? 0) + 1, title: shorten || title.isEmpty ? Self.shortTitle(title, url: url) : title, url: url, faviconURL: icon)
        bookmarks.append(b)
        scheduleSave()
        return b
    }

    /// Shortens a page title. For a site's home page, keeps the site name ("GitHub · Change is constant." → "GitHub");
    /// for a subpage, keeps the first part of the title ("SwiftUI | Apple Developer Documentation" → "SwiftUI").
    static func shortTitle(_ title: String, url: URL) -> String {
        var host = url.host() ?? url.absoluteString
        if host.hasPrefix("www.") { host.removeFirst(4) }
        let parts = title.components(separatedBy: CharacterSet(charactersIn: "·|–—")).flatMap { $0.components(separatedBy: " - ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { return host }
        let site = host.split(separator: ".").first.map { String($0).lowercased() } ?? ""
        let isHome = url.path.isEmpty || url.path == "/"
        let pick = isHome ? (parts.first { $0.lowercased().replacingOccurrences(of: " ", with: "").contains(site) } ?? parts[0]) : parts[0]
        return pick.count > 40 ? String(pick.prefix(40)) + "…" : pick
    }

    func renameBookmark(id: Int, title: String) {
        let t = title.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, let i = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        bookmarks[i].title = t
        scheduleSave()
    }

    /// Reorders bookmarks. If before is nil, moves it to the end.
    func moveBookmark(id: Int, before target: Int?) {
        guard id != target, let from = bookmarks.firstIndex(where: { $0.id == id }) else { return }
        let b = bookmarks.remove(at: from)
        if let target, let to = bookmarks.firstIndex(where: { $0.id == target }) { bookmarks.insert(b, at: to) } else { bookmarks.append(b) }
        scheduleSave()
    }

    func removeBookmark(id: Int) {
        bookmarks.removeAll { $0.id == id }
        scheduleSave()
    }

    func reload(_ tab: Tab) {
        if tab.crashed { tab.crashed = false; tab.crashTimes = [] }
        if let wv = tab.webView { wv.reload() } else { wake(tab) }
    }

    /// Changes the zoom level and briefly shows the zoom HUD. A delta of 0 resets to 100%.
    func zoom(_ tab: Tab, by delta: Double) {
        let steps: [Double] = [0.5, 0.67, 0.75, 0.8, 0.9, 1, 1.1, 1.25, 1.5, 1.75, 2, 2.5, 3]
        let cur = tab.zoom
        if delta == 0 { tab.zoom = 1 }
        else if delta > 0 { tab.zoom = steps.first { $0 > cur + 0.001 } ?? steps.last! }
        else { tab.zoom = steps.last { $0 < cur - 0.001 } ?? steps.first! }
        tab.webView?.pageZoom = tab.zoom
        tab.autofill = nil
        showZoomHUD(tab)
    }

    /// Shows the zoom HUD. Hovering over it restarts the timer.
    func showZoomHUD(_ tab: Tab) {
        zoomHUD = tab.id
        holdZoomHUD()
    }

    func holdZoomHUD() {
        hudTimer?.cancel()
        let w = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.zoomHUD = nil } }
        hudTimer = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: w)
    }

    func copyLink(_ tab: Tab) {
        if let u = tab.url { copyLink(u) }
    }

    func copyLink(_ u: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(u.absoluteString, forType: .string)
        showToast(ToastItem(icon: .link, text: L("Link copied")))
    }

    func duplicate(_ tab: Tab) {
        guard let url = tab.url else { return }
        newTab(url: url, activate: true, after: tab)
    }

    func closeOthers(_ tab: Tab) {
        tabs.filter { $0 !== tab }.forEach(close)
    }

    func closeBelow(_ tab: Tab) {
        guard let i = tabs.firstIndex(where: { $0 === tab }) else { return }
        tabs[(i + 1)...].forEach(close)
    }

    func toggleBookmark(_ tab: Tab) {
        guard let url = tab.url else { return }
        if let b = bookmark(for: url) {
            removeBookmark(id: b.id)
            showToast(ToastItem(icon: .star, text: L("Removed from bookmarks")))
        } else {
            let b = addBookmark(url: url, title: tab.title, faviconURL: tab.faviconURL)
            showToast(ToastItem(icon: .star, text: L("Added to bookmarks"), actionTitle: L("Edit")) { [weak self] in
                self?.sidebarVisible = true
                self?.bookmarkEditRequest = b.id
            })
        }
    }

    /// Clicking a bookmark switches to a tab with the same URL if there is one, otherwise opens a new tab
    func open(_ b: Bookmark) {
        if let t = tabs.first(where: { $0.url?.absoluteString == b.url.absoluteString }) { activate(t) }
        else { newTab(url: b.url) }
    }

    // MARK: History

    func recordVisit(_ tab: Tab) {
        guard tab.isRecorded, let url = tab.url, url.scheme?.hasPrefix("http") == true else { return }
        if let last = history.last, last.url == url { history[history.count - 1].title = tab.title; return }
        history.append(Visit(url: url, title: tab.title, date: Date()))
        visitedSites = nil
        scheduleSave()
    }

    /// Site to autocomplete in the address bar. Among sites whose address starts with the input, picks bookmarks first, then frequently visited sites.
    /// `www.` does not need to be typed.
    func completeSite(_ typed: String) -> (text: String, url: URL)? {
        let q = typed.lowercased()
        guard !q.isEmpty else { return nil }
        let sites = bookmarks.compactMap { Site($0.url) } + rankedVisitedSites()
        for site in sites {
            for name in [site.shortName, site.name] where name.hasPrefix(q) && name != q { return (name, site.url) }
        }
        return nil
    }

    /// Lists visited sites by visit count. Leaves out sites whose home page was never opened and that were visited fewer than three times,
    /// and sites passed through only to log in, since the user would not go to them by address.
    private func rankedVisitedSites() -> [Site] {
        if let visitedSites { return visitedSites }
        var stats: [String: (site: Site, visits: Int, home: Bool)] = [:]
        for v in history {
            guard let site = Site(v.url), !site.isLogin else { continue }
            let old = stats[site.name]
            stats[site.name] = (site, (old?.visits ?? 0) + 1, (old?.home ?? false) || v.url.path.isEmpty || v.url.path == "/")
        }
        let ranked = stats.values.filter { $0.home || $0.visits >= 3 }
            .sorted { ($1.visits, $0.site.name) < ($0.visits, $1.site.name) }
            .map(\.site)
        visitedSites = ranked
        return ranked
    }

    func searchHistory(_ q: String, limit: Int) -> [Visit] {
        var seen = Set<String>()
        let s = q.lowercased()
        return history.reversed().filter { v in
            guard s.isEmpty || v.title.lowercased().contains(s) || v.url.absoluteString.lowercased().contains(s) else { return false }
            return seen.insert(v.url.absoluteString).inserted
        }.prefix(limit).map { $0 }
    }

    // MARK: Downloads

    func track(_ item: DownloadItem) {
        guard item.headlessTab == nil else { return }
        downloads.insert(item, at: 0)
    }

    func clearFinishedDownloads() {
        downloads.removeAll { $0.state != .running }
    }

    // MARK: Memory

    /// Memory of each process in use: this app and the web processes of live tabs
    private(set) var processMemory: [pid_t: UInt64] = [:]

    func refreshMemory() {
        let pids = Set((tabs + headlessTabs).compactMap(Self.process) + [getpid()])
        processMemory = Dictionary(uniqueKeysWithValues: pids.map { ($0, Self.footprint(of: $0)) })
        memoryBytes = processMemory.values.reduce(0, +)
    }

    private static func process(_ t: Tab) -> pid_t? { t.webView.flatMap(WebKitSPI.webProcessID) }

    var appMemory: UInt64 { processMemory[getpid()] ?? 0 }

    /// Memory used only by headless tabs
    var headlessMemory: UInt64 {
        Set(headlessTabs.compactMap(Self.process)).subtracting(tabs.compactMap(Self.process)).reduce(0) { $0 + (processMemory[$1] ?? 0) }
    }

    /// Awake tabs, largest memory first. WebKit can run several tabs of one site in one process; those are listed together and only the first has the figure.
    func tabMemory() -> [TabMemory] {
        let live = tabs.filter { !$0.isSleeping && !$0.isBlank }.map { (tab: $0, pid: Self.process($0)) }
        let sorted = live.enumerated().sorted { a, b in
            let x = a.element.pid.flatMap { processMemory[$0] } ?? 0, y = b.element.pid.flatMap { processMemory[$0] } ?? 0
            if x != y { return x > y }
            let p = a.element.pid ?? 0, q = b.element.pid ?? 0
            return p == q ? a.offset < b.offset : p < q
        }.map(\.element)
        var seen = Set<pid_t>()
        return sorted.map { e in
            TabMemory(tab: e.tab, bytes: e.pid.flatMap { processMemory[$0] }, shared: e.pid.map { !seen.insert($0).inserted } ?? false)
        }
    }

    /// Memory of the processes that only these tabs use
    func memoryFreed(bySleeping list: [Tab]) -> UInt64 {
        let ids = Set(list.map(\.id))
        let kept = Set((tabs + headlessTabs).filter { !ids.contains($0.id) }.compactMap(Self.process))
        return Set(list.compactMap(Self.process)).subtracting(kept).reduce(0) { $0 + (processMemory[$1] ?? 0) }
    }

    private static func footprint(of pid: pid_t) -> UInt64 {
        var info = rusage_info_v2()
        let rc = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
        }
        return rc == 0 ? info.ri_phys_footprint : 0
    }

    // MARK: Agent activity indicator

    /// Call on every action command. The indicator turns off 2.5 seconds after the last command.
    func markAgent(_ tab: Tab, _ text: String, agent: String?) {
        tab.agentActivity = text
        if let agent { tab.agentName = agent }
        tab.agentUntil = Date().addingTimeInterval(2.5)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak tab] in
            MainActor.assumeIsolated {
                guard let tab, Date() >= tab.agentUntil else { return }
                tab.agentActivity = nil
            }
        }
    }

    func showToast(_ text: String) { showToast(ToastItem(icon: .info, text: text)) }

    /// Shows a toast. If it has an action button, it stays longer so there is time to press it.
    func showToast(_ item: ToastItem) {
        toast = item
        toastTimer?.cancel()
        let w = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { if self?.toast?.id == item.id { self?.toast = nil } } }
        toastTimer = w
        DispatchQueue.main.asyncAfter(deadline: .now() + (item.action == nil ? 2.4 : 5), execute: w)
    }

    /// Keeps the toast from disappearing while the mouse is over it
    func holdToast(_ hold: Bool) {
        guard let item = toast else { return }
        toastTimer?.cancel()
        guard !hold else { return }
        let w = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { if self?.toast?.id == item.id { self?.toast = nil } } }
        toastTimer = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
    }
}

/// Site icon cache. Each URL is downloaded only once.
@MainActor @Observable
final class FaviconCache {
    private(set) var images: [URL: NSImage] = [:]
    @ObservationIgnored private var loading = Set<URL>()

    func image(_ url: URL?) -> NSImage? {
        guard let url else { return nil }
        if let img = images[url] { return img }
        if !loading.contains(url) {
            loading.insert(url)
            Task { [weak self] in
                guard let (data, _) = try? await URLSession.shared.data(from: url), let img = NSImage(data: data) else { return }
                self?.images[url] = img
            }
        }
        return nil
    }
}
