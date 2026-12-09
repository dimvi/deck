import AppKit
import UniformTypeIdentifiers
import WebKit

/// Watches one tab's WKWebView, updates tab state, and handles the page's requests (new windows, dialogs, permissions, login, downloads, file selection).
/// Requests that need to ask the user go to the tab's sheet queue (`Tab.present`). Headless tabs show nothing on screen and leave the answer to the CLI.
@MainActor
final class WebController: NSObject, WKNavigationDelegate, WKUIDelegate {
    private weak var tab: Tab?
    private unowned let browser: Browser
    private weak var webView: WKWebView?
    private var observations: [NSKeyValueObservation] = []
    private var observesAudio = false
    /// Short wait before showing the unresponsive sheet, so pages that freeze briefly and recover don't get a sheet.
    private var unresponsiveSince: Date?
    /// The process was terminated on purpose to reload an unresponsive page. Not counted as a crash.
    private var killedOnPurpose = false

    /// If the process ends this many times in a short period, stop at the crash screen instead of reloading
    private static let crashWindow: TimeInterval = 30

    init(tab: Tab, browser: Browser) {
        self.tab = tab
        self.browser = browser
    }

    func attach(_ wv: WKWebView) {
        webView = wv
        wv.navigationDelegate = self
        wv.uiDelegate = self
        observations = [
            wv.observe(\.title) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.title = wv.title ?? "" } },
            wv.observe(\.url) { [weak self] wv, _ in MainActor.assumeIsolated {
                if let u = wv.url { self?.tab?.url = u }
            } },
            wv.observe(\.isLoading) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.isLoading = wv.isLoading } },
            wv.observe(\.estimatedProgress) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.progress = wv.estimatedProgress } },
            wv.observe(\.canGoBack) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.canGoBack = wv.canGoBack } },
            wv.observe(\.canGoForward) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.canGoForward = wv.canGoForward } },
            wv.observe(\.hasOnlySecureContent) { [weak self] wv, _ in MainActor.assumeIsolated {
                self?.tab?.isSecure = wv.hasOnlySecureContent || wv.url?.scheme != "http"
            } },
            wv.observe(\.cameraCaptureState) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.usesCamera = wv.cameraCaptureState != .none } },
            wv.observe(\.microphoneCaptureState) { [weak self] wv, _ in MainActor.assumeIsolated { self?.tab?.usesMicrophone = wv.microphoneCaptureState != .none } },
            wv.observe(\.fullscreenState) { [weak self] wv, _ in MainActor.assumeIsolated {
                guard let self, let tab = self.tab, !tab.isHeadless, wv.fullscreenState == .inFullscreen else { return }
                FullscreenHint.show(near: wv)
            } },
        ]
        // Whether audio is playing is a private property, but it supports KVO
        if wv.responds(to: NSSelectorFromString("_isPlayingAudio")) {
            wv.addObserver(self, forKeyPath: "_isPlayingAudio", options: [.new], context: nil)
            observesAudio = true
        }
    }

    func detach() {
        observations.removeAll()
        if observesAudio, let wv = webView { wv.removeObserver(self, forKeyPath: "_isPlayingAudio") }
        observesAudio = false
    }

    override nonisolated func observeValue(forKeyPath keyPath: String?, of object: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        guard keyPath == "_isPlayingAudio" else { return }
        let playing = (change?[.newKey] as? Bool) ?? false
        DispatchQueue.main.async { MainActor.assumeIsolated { self.tab?.isPlayingAudio = playing } }
    }

    // MARK: Navigation

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        tab?.loadError = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard let tab else { return }
        tab.crashed = false
        tab.resetPageState()
        if browser.addressPopover == .popups || browser.addressPopover == .notification { browser.addressPopover = nil }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let tab else { return }
        browser.recordVisit(tab)
        browser.scheduleSave()
        webView.callAsyncJavaScript("return window.__deck ? __deck.icon() : null", arguments: [:], in: nil, in: AgentScript.world) { [weak self] result in
            MainActor.assumeIsolated {
                if case .success(let v) = result, let s = v as? String, let u = URL(string: s) { self?.tab?.faviconURL = u }
            }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    private func fail(_ error: Error) {
        let e = error as NSError
        // No error page when the user stopped the load, it turned into a download, or it was handed to an external app
        if e.code == NSURLErrorCancelled || (e.domain == "WebKitErrorDomain" && (e.code == 101 || e.code == 102 || e.code == 204)) { return }
        let url = (e.userInfo[NSURLErrorFailingURLErrorKey] as? URL) ?? tab?.url
        var err = LoadError(url: url, code: e.code, domain: e.domain, message: e.localizedDescription)
        if let trust = e.userInfo[NSURLErrorFailingURLPeerTrustErrorKey] {
            let t = trust as! SecTrust
            err.certificates = (SecTrustCopyCertificateChain(t) as? [SecCertificate]) ?? []
        }
        tab?.loadError = err
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        // ⌘-click opens a new background tab
        if navigationAction.navigationType == .linkActivated, navigationAction.modifierFlags.contains(.command), let url = navigationAction.request.url {
            browser.newTab(url: url, activate: false, after: tab)
            return (.cancel, preferences)
        }
        if navigationAction.shouldPerformDownload {
            let name = navigationAction.request.url?.lastPathComponent ?? "file"
            return (await allowDownload(name) ? .download : .cancel, preferences)
        }
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "file", "data", "blob", "javascript"].contains(scheme) {
            await openExternal(url, scheme: scheme, userClicked: navigationAction.navigationType == .linkActivated, from: navigationAction.sourceFrame)
            return (.cancel, preferences)
        }
        return (.allow, preferences)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        var download = !navigationResponse.canShowMIMEType
        if let r = navigationResponse.response as? HTTPURLResponse,
           (r.value(forHTTPHeaderField: "Content-Disposition") ?? "").lowercased().hasPrefix("attachment") { download = true }
        guard download else { return .allow }
        let name = navigationResponse.response.suggestedFilename ?? navigationResponse.response.url?.lastPathComponent ?? "file"
        return await allowDownload(name) ? .download : .cancel
    }

    /// From the second download on a page, asks whether the site may download multiple files
    private func allowDownload(_ filename: String) async -> Bool {
        guard let tab else { return false }
        defer { tab.downloadsThisPage += 1 }
        guard tab.downloadsThisPage >= 1, !tab.multipleDownloadsAllowed, !tab.isHeadless, let host = tab.url?.host() else { return true }
        switch browser.permissions.decision(.downloads, host: host) {
        case .allow: return true
        case .block: return false
        case .ask: break
        }
        let d = PendingDialog(kind: .downloads, message: "Download multiple files: \(filename)", origin: host) { (_: PendingDialog.Answer) in }
        d.detail = filename
        let a = await browser.ask(tab, d)
        tab.multipleDownloadsAllowed = a.accept
        if !a.accept { tab.downloadsThisPage = 0 } // If declined, ask again on the next request
        return a.accept
    }

    /// Addresses like zoommtg: and slack: are opened by other apps. Asks before a site launches another app.
    private func openExternal(_ url: URL, scheme: String, userClicked: Bool, from frame: WKFrameInfo) async {
        // Headless tabs don't launch other apps on the user's screen
        guard let tab, !tab.isHeadless else { return }
        guard let app = NSWorkspace.shared.urlForApplication(toOpen: url) else {
            browser.showToast(ToastItem(icon: .failure, text: L("No app can open this address")))
            return
        }
        // Mail and phone links the user clicked directly are not asked about
        if userClicked, ["mailto", "tel"].contains(scheme) { NSWorkspace.shared.open(url); return }
        let host = frame.securityOrigin.host.isEmpty ? (tab.url?.host() ?? "") : frame.securityOrigin.host
        let name = FileManager.default.displayName(atPath: app.path).replacingOccurrences(of: ".app", with: "")
        let d = PendingDialog(kind: .externalApp, message: "Open \(name): \(url.absoluteString.prefix(120))", origin: host) { (_: PendingDialog.Answer) in }
        d.detail = name
        d.appIcon = NSWorkspace.shared.icon(forFile: app.path)
        if await browser.decide(tab, keys: [.externalApp(scheme: scheme)], host: host, dialog: d) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: Web content process

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let tab else { return }
        tab.cancelRequests()
        unresponsiveSince = nil
        if killedOnPurpose { killedOnPurpose = false; webView.reload(); return }
        let now = Date()
        tab.crashTimes = tab.crashTimes.filter { now.timeIntervalSince($0) < Self.crashWindow } + [now]
        if tab.crashTimes.count >= 2 {
            tab.crashed = true
            tab.isLoading = false
        } else {
            webView.reload()
        }
    }

    @objc(_webViewWebProcessDidBecomeUnresponsive:)
    func webProcessDidBecomeUnresponsive(_ webView: WKWebView) {
        guard let tab, unresponsiveSince == nil else { return }
        let since = Date()
        unresponsiveSince = since
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, let tab = self.tab, self.unresponsiveSince == since,
                      tab.pendingDialog?.kind != .unresponsive else { return }
                let host = tab.url?.host() ?? "this page"
                let d = PendingDialog(kind: .unresponsive, message: "Page is not responding", origin: host) { [weak self] (a: PendingDialog.Answer) in
                    guard a.accept, let self, let wv = self.webView else { return }
                    self.unresponsiveSince = nil
                    self.killedOnPurpose = true
                    WebKitSPI.killWebProcess(wv)
                }
                tab.present(d)
            }
        }
        _ = tab
    }

    @objc(_webViewWebProcessDidBecomeResponsive:)
    func webProcessDidBecomeResponsive(_ webView: WKWebView) {
        unresponsiveSince = nil
        tab?.withdrawDialogs(where: { $0.kind == .unresponsive })
    }

    // MARK: New window → new tab

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        // Windows opened without a user gesture such as a click are blocked and reported in the address bar. Headless tabs (agents) are not blocked.
        if let tab, !tab.isHeadless, !WebKitSPI.isUserInitiated(navigationAction) {
            let host = tab.url?.host() ?? ""
            if browser.permissions.decision(.popups, host: host) != .allow {
                if let u = navigationAction.request.url, u.absoluteString != "about:blank", !tab.blockedPopups.contains(u) {
                    tab.blockedPopups.append(u)
                } else if navigationAction.request.url == nil || navigationAction.request.url?.absoluteString == "about:blank" {
                    tab.blockedPopups.append(URL(string: "about:blank")!)
                }
                return nil
            }
        }
        let t = browser.newTab(url: nil, activate: true, after: tab, configuration: configuration)
        t.url = navigationAction.request.url
        return t.webView
    }

    func webViewDidClose(_ webView: WKWebView) {
        guard let tab else { return }
        if tab.closeRequested { browser.finishClose(tab) } else { browser.close(tab) }
    }

    // MARK: Dialogs

    private var origin: String { tab?.url?.host() ?? "this page" }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        presentJS(.alert, message: message) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        presentJS(.confirm, message: message) { completionHandler($0.accept) }
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        presentJS(.prompt, message: prompt, defaultText: defaultText ?? "") { completionHandler($0.accept ? ($0.text ?? "") : nil) }
    }

    /// alert/confirm/prompt. From the second one on the same page, 'stop showing' can be chosen; once chosen, that page's dialogs are cancelled immediately.
    private func presentJS(_ kind: PendingDialog.Kind, message: String, defaultText: String = "", completion: @escaping (PendingDialog.Answer) -> Void) {
        guard let tab else { completion(.init(accept: false)); return }
        if tab.suppressDialogs { completion(.init(accept: false)); return }
        tab.dialogsThisPage += 1
        let d = PendingDialog(kind: kind, message: message, defaultText: defaultText, origin: origin) { [weak tab] (a: PendingDialog.Answer) in
            if a.suppress { tab?.suppressDialogs = true }
            completion(a)
        }
        d.canSuppress = tab.dialogsThisPage >= 2 && !tab.isHeadless
        tab.present(d)
    }

    /// Before leaving a page with unsaved content (beforeunload). There is no public API, so this uses a private WebKit delegate.
    @objc(_webView:runBeforeUnloadConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func runBeforeUnload(_ webView: WKWebView, message: String, frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard let tab else { completionHandler(true); return }
        let d = PendingDialog(kind: .leave, message: "Leave this page?", origin: origin) { [weak tab] (a: PendingDialog.Answer) in
            if !a.accept { tab?.closeRequested = false }
            completionHandler(a.accept)
        }
        tab.present(d)
    }

    // MARK: HTTP login

    func webView(_ webView: WKWebView, respondTo challenge: URLAuthenticationChallenge) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let method = challenge.protectionSpace.authenticationMethod
        guard [NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest, NSURLAuthenticationMethodNTLM].contains(method),
              let tab else { return (.performDefaultHandling, nil) }
        if challenge.previousFailureCount >= 3 { return (.cancelAuthenticationChallenge, nil) }
        let space = challenge.protectionSpace
        let host = space.port == 80 || space.port == 443 || space.port == 0 ? space.host : "\(space.host):\(space.port)"
        let d = PendingDialog(kind: .login, message: "Login required", defaultText: challenge.proposedCredential?.user ?? "", origin: host) { (_: PendingDialog.Answer) in }
        d.insecure = !space.receivesCredentialSecurely
        d.detail = challenge.previousFailureCount > 0 ? L("Incorrect username or password. Please try again.") : ""
        let a = await browser.ask(tab, d)
        guard a.accept, let user = a.user else { return (.cancelAuthenticationChallenge, nil) }
        return (.useCredential, URLCredential(user: user, password: a.password ?? "", persistence: .forSession))
    }

    // MARK: File selection

    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        if let files = tab?.pendingUploads {
            tab?.pendingUploads = nil
            completionHandler(parameters.allowsMultipleSelection ? files : Array(files.prefix(1)))
            return
        }
        // Headless tabs don't show a file chooser on the user's screen. Files are preloaded with `deck upload`.
        if tab?.isHeadless == true { completionHandler(nil); return }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.canChooseFiles = true
        if let window = webView.window {
            panel.beginSheetModal(for: window) { r in completionHandler(r == .OK ? panel.urls : nil) }
        } else {
            completionHandler(panel.runModal() == .OK ? panel.urls : nil)
        }
    }

    // MARK: Permissions

    func webView(_ webView: WKWebView, decideMediaCapturePermissionsFor origin: WKSecurityOrigin, initiatedBy frame: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision {
        guard let tab, !tab.isHeadless else { return .deny }
        let host = origin.host
        let (kind, keys): (PendingDialog.Kind, [PermissionKey]) = switch type {
        case .camera: (.camera, [.camera])
        case .microphone: (.microphone, [.microphone])
        default: (.cameraAndMicrophone, [.camera, .microphone])
        }
        let d = PendingDialog(kind: kind, message: "\(kind.rawValue) access request", origin: host) { (_: PendingDialog.Answer) in }
        return await browser.decide(tab, keys: keys, host: host, dialog: d) ? .grant : .deny
    }

    /// Screen sharing (getDisplayMedia). If allowed, macOS lets the user pick a screen or window to share.
    /// WKDisplayCapturePermissionDecision: 0 deny, 1 pick a screen, 2 pick a window
    @objc(_webView:requestDisplayCapturePermissionForOrigin:initiatedByFrame:withSystemAudio:decisionHandler:)
    func requestDisplayCapture(_ webView: WKWebView, origin: WKSecurityOrigin, frame: WKFrameInfo, withSystemAudio: Bool, decisionHandler: @escaping (Int) -> Void) {
        guard let tab, !tab.isHeadless else { decisionHandler(0); return }
        let d = PendingDialog(kind: .screen, message: "Screen sharing request", origin: origin.host) { (a: PendingDialog.Answer) in decisionHandler(a.accept ? 1 : 0) }
        tab.present(d)
    }

    /// Location (navigator.geolocation). There is no public API, so this uses a private WebKit delegate.
    @objc(_webView:requestGeolocationPermissionForOrigin:initiatedByFrame:decisionHandler:)
    func requestGeolocation(_ webView: WKWebView, origin: WKSecurityOrigin, frame: WKFrameInfo, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        guard let tab, !tab.isHeadless else { decisionHandler(.deny); return }
        let host = origin.host
        let d = PendingDialog(kind: .location, message: "Location access request", origin: host) { (_: PendingDialog.Answer) in }
        Task { decisionHandler(await browser.decide(tab, keys: [.location], host: host, dialog: d) ? .grant : .deny) }
    }

    // MARK: Downloads

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { begin(download) }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { begin(download) }

    private func begin(_ download: WKDownload) {
        browser.downloadHandler.begin(download, tab: tab)
    }
}

/// Download delegate. The browser holds a single one, so progress keeps showing even after the tab that started the download closes.
@MainActor
final class DownloadHandler: NSObject, WKDownloadDelegate {
    unowned let browser: Browser
    init(browser: Browser) { self.browser = browser }

    /// Downloads in progress. Files downloaded by headless tabs are not added to `Browser.downloads` (the sidebar list), so they are looked up here.
    private var items: [DownloadItem] = []

    var runningCount: Int { items.filter { $0.headlessTab == nil && $0.state == .running }.count }

    func begin(_ download: WKDownload, tab: Tab?) {
        download.delegate = self
        let item = DownloadItem(filename: download.originalRequest?.url?.lastPathComponent ?? "download")
        item.download = download
        item.sourceURL = download.originalRequest?.url
        if tab?.isHeadless == true { item.headlessTab = tab }
        items.append(item)
        item.observation = download.progress.observe(\.fractionCompleted) { [weak item] p, _ in
            let f = p.fractionCompleted, done = p.completedUnitCount, total = p.totalUnitCount
            DispatchQueue.main.async { MainActor.assumeIsolated {
                item?.fraction = f; item?.receivedBytes = done; item?.totalBytes = total
            } }
        }
        browser.track(item)
    }

    private func item(_ download: WKDownload) -> DownloadItem? { items.first { $0.download === download } }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String) async -> URL? {
        let headless = item(download)?.headlessTab != nil
        let dir = headless
            ? FileManager.default.temporaryDirectory.appendingPathComponent("deck/downloads", isDirectory: true)
            : Browser.downloadsFolder
        if headless { try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) }
        var dest = dir.appendingPathComponent(suggestedFilename)
        let base = dest.deletingPathExtension().lastPathComponent, ext = dest.pathExtension
        var n = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = dir.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
            n += 1
        }
        if let item = item(download) {
            item.filename = dest.lastPathComponent
            item.destination = dest
            item.headlessTab?.lastDownload = dest
        }
        return dest
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let item = item(download) else { return }
        items.removeAll { $0 === item }
        item.state = .done
        item.fraction = 1
        guard item.headlessTab == nil else { return }
        browser.showToast(ToastItem(icon: .success, emphasis: item.filename, text: L("Download complete"), actionTitle: L("Show in Finder")) { [weak item] in
            if let d = item?.destination { NSWorkspace.shared.activateFileViewerSelecting([d]) }
        })
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        guard let item = item(download) else { return }
        items.removeAll { $0 === item }
        item.state = .failed(error.localizedDescription)
        // Don't notify if the user cancelled or the app is quitting
        guard item.headlessTab == nil, (error as NSError).code != NSURLErrorCancelled else { return }
        browser.showToast(ToastItem(icon: .failure, emphasis: item.filename, text: L("Download failed"), actionTitle: item.sourceURL == nil ? nil : L("Try Again")) { [weak self, weak item] in
            guard let self, let url = item?.sourceURL else { return }
            self.retry(url)
        })
    }

    /// Retries a failed download. The original tab may have closed, so this uses the current tab's web view.
    private func retry(_ url: URL) {
        guard let wv = browser.activeTab?.webView ?? browser.tabs.first(where: { $0.webView != nil })?.webView else { return }
        wv.startDownload(using: URLRequest(url: url)) { [weak self] d in
            MainActor.assumeIsolated { self?.begin(d, tab: nil) }
        }
    }

    /// Cancels all in-progress downloads before the app quits
    func cancelAll() {
        for i in items where i.state == .running { i.download?.cancel { _ in } }
    }
}
