import AppKit
import DeckProtocol
import WebKit

/// Moves what sites ask the user (sheets, notification permission, popups, passwords) into tab state and applies the decisions.
extension Browser {
    func tab(for webView: WKWebView?) -> Tab? {
        guard let webView else { return nil }
        return (tabs + headlessTabs).first { $0.webView === webView }
    }

    /// Shows a sheet and waits for the answer. Headless tabs are invisible to the user, so they are answered with the CLI `deck dialog`.
    func ask(_ tab: Tab, _ d: PendingDialog) async -> PendingDialog.Answer {
        await withCheckedContinuation { (cont: CheckedContinuation<PendingDialog.Answer, Never>) in
            let wrapped = PendingDialog(kind: d.kind, message: d.message, defaultText: d.defaultText, origin: d.origin) { cont.resume(returning: $0) }
            wrapped.detail = d.detail
            wrapped.appIcon = d.appIcon
            wrapped.canSuppress = d.canSuppress
            wrapped.insecure = d.insecure
            tab.present(wrapped)
        }
    }

    // MARK: Permissions

    /// Combines the decision remembered for this site with the sheet answer to decide whether to allow
    func decide(_ tab: Tab, keys: [PermissionKey], host: String, dialog: PendingDialog) async -> Bool {
        let saved = keys.map { permissions.decision($0, host: host) }
        if saved.contains(.block) { return false }
        if !saved.isEmpty, saved.allSatisfy({ $0 == .allow }) { return true }
        let a = await ask(tab, dialog)
        if a.remember, dialog.kind.rememberable { keys.forEach { permissions.set($0, host: host, a.accept ? .allow : .block) } }
        return a.accept
    }

    func setPermission(_ key: PermissionKey, host: String, _ d: PermissionDecision) {
        permissions.set(key, host: host, d)
        if key == .notifications {
            broadcastNotificationDecision(host: host)
            refreshUserScripts()
        }
    }

    // MARK: Notifications

    /// Per-site notification permissions (granted/denied) passed to page scripts. Ask is not included.
    func notificationTable() -> [String: String] {
        var out: [String: String] = [:]
        for (host, row) in permissions.table {
            switch row[PermissionKey.notifications.raw] {
            case .allow: out[host] = "granted"
            case .block: out[host] = "denied"
            default: break
            }
        }
        return out
    }

    func requestNotificationPermission(_ tab: Tab, reply: @escaping (Bool) -> Void) {
        guard let host = tab.url?.host(), !tab.isHeadless, !tab.isSecret else { reply(false); return }
        switch permissions.decision(.notifications, host: host) {
        case .allow: reply(true); return
        case .block: reply(false); return
        case .ask: break
        }
        tab.notificationRequest?.finish(false)
        tab.notificationRequest = NotificationRequest(origin: host) { [weak self] allow in
            self?.setPermission(.notifications, host: host, allow ? .allow : .block)
            reply(allow)
        }
        if tab.id == activeID { addressPopover = .notification }
    }

    func answerNotification(_ tab: Tab, allow: Bool) {
        tab.notificationRequest?.finish(allow)
        tab.notificationRequest = nil
        if addressPopover == .notification { addressPopover = nil }
    }

    func showWebNotification(_ tab: Tab, title: String, body: String) {
        guard let host = tab.url?.host(), permissions.decision(.notifications, host: host) == .allow else { return }
        webNotifications.post(tabID: tab.id, site: SitePermissions.normalize(host), title: title, body: body)
    }

    /// When a notification decision changes, tells open pages of the same site immediately. Newly opened pages read it from the settings.
    private func broadcastNotificationDecision(host: String) {
        let h = SitePermissions.normalize(host)
        let state = switch permissions.decision(.notifications, host: h) { case .allow: "granted"; case .block: "denied"; case .ask: "default" }
        for t in tabs + headlessTabs where t.url?.host().map(SitePermissions.normalize) == h {
            t.webView?.evaluateJavaScript("window.__deckSetNotify && __deckSetNotify('\(state)')")
        }
    }

    // MARK: Popups

    func openBlockedPopup(_ tab: Tab, _ url: URL) {
        tab.blockedPopups.removeAll { $0 == url }
        newTab(url: url, activate: true, after: tab)
        if tab.blockedPopups.isEmpty, addressPopover == .popups { addressPopover = nil }
    }

    // MARK: Passwords

    /// Messages from the login script: form submit (submit), login field focus (focus/blur), list navigation (move/pick)
    func handleLogin(_ tab: Tab, type: String, body: [String: Any]) {
        guard let host = tab.url?.host() else { return }
        switch type {
        case "submit":
            guard !tab.isHeadless, !tab.isSecret, !Credentials.isNeverSaved(host),
                  let password = body["password"] as? String, !password.isEmpty else { return }
            let user = (body["user"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let saved = Credentials.password(host: host, user: user)
            if saved == password { return }
            tab.passwordOffer = PasswordOffer(host: SitePermissions.normalize(host), user: user, password: password, isUpdate: saved != nil)
            if tab.id == activeID { addressPopover = .password }
        case "focus":
            guard !tab.isHeadless, let r = body["rect"] as? [String: Double] else { return }
            let accounts = Credentials.accounts(host: host)
            guard !accounts.isEmpty else { tab.autofill = nil; return }
            let z = tab.webView?.pageZoom ?? 1
            let rect = CGRect(x: (r["x"] ?? 0) * z, y: (r["y"] ?? 0) * z, width: (r["w"] ?? 0) * z, height: (r["h"] ?? 0) * z)
            tab.autofill = AutofillMenu(host: host, accounts: accounts, field: rect)
            setAutofillOpen(tab, true)
        case "blur":
            if tab.autofill != nil { tab.autofill = nil; setAutofillOpen(tab, false) }
        case "move":
            guard var m = tab.autofill, !m.accounts.isEmpty else { return }
            let d = body["d"] as? Int ?? 1
            m.selection = (m.selection + d + m.accounts.count) % m.accounts.count
            tab.autofill = m
        case "pick":
            if let m = tab.autofill { fill(tab, user: m.accounts[m.selection]) }
        default: break
        }
    }

    func fill(_ tab: Tab, user: String) {
        guard let host = tab.autofill?.host ?? tab.url?.host(), let pw = Credentials.password(host: host, user: user) else { return }
        tab.autofill = nil
        tab.webView?.callAsyncJavaScript("return window.__deckFill ? __deckFill(u, p) : false", arguments: ["u": user, "p": pw], in: nil, in: AgentScript.world)
    }

    private func setAutofillOpen(_ tab: Tab, _ open: Bool) {
        tab.webView?.callAsyncJavaScript("window.__deckMenu && __deckMenu(o)", arguments: ["o": open], in: nil, in: AgentScript.world)
    }

    func answerPasswordOffer(_ tab: Tab, save: Bool, never: Bool = false) {
        guard let o = tab.passwordOffer else { return }
        tab.passwordOffer = nil
        if addressPopover == .password { addressPopover = nil }
        if never { Credentials.neverSave(o.host); return }
        guard save else { return }
        if Credentials.save(host: o.host, user: o.user, password: o.password) {
            showToast(ToastItem(icon: .success, text: o.isUpdate ? L("Password updated") : L("Password saved")))
        } else {
            showToast(ToastItem(icon: .failure, text: L("Couldn't save the password to the keychain")))
        }
    }

    // MARK: Site data

    /// Roughly measures the cookies and stored data of this site (including subdomains). WebKit doesn't report sizes, so this only counts records.
    func siteDataRecords(_ tab: Tab) async -> [WKWebsiteDataRecord] {
        guard let host = tab.url?.host(), let store = tab.webView?.configuration.websiteDataStore else { return [] }
        let base = Self.registrableDomain(host)
        let records = await store.dataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes())
        return records.filter { $0.displayName == base || $0.displayName.hasSuffix("." + base) }
    }

    func clearSiteData(_ tab: Tab) async {
        guard let store = tab.webView?.configuration.websiteDataStore else { return }
        let records = await siteDataRecords(tab)
        await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), for: records)
        showToast(ToastItem(icon: .success, emphasis: tab.url?.host().map(SitePermissions.normalize), text: L("Cleared cookies and site data")))
        reload(tab)
    }

    /// Registrable domain, accounting for two-level country domains like example.co.kr. Matches WebKit record names.
    static func registrableDomain(_ host: String) -> String {
        let parts = host.lowercased().split(separator: ".")
        guard parts.count > 2 else { return parts.joined(separator: ".") }
        let second = ["co", "or", "ne", "go", "ac", "com", "net", "org", "gov", "edu"]
        let n = second.contains(String(parts[parts.count - 2])) && parts.last!.count == 2 ? 3 : 2
        return parts.suffix(n).joined(separator: ".")
    }

    // MARK: Downloads folder

    /// Folder for downloaded files. A DECK_HOME isolated run doesn't use the user's Downloads folder.
    static var downloadsFolder: URL {
        if let home = DeckProtocol.isolatedHome {
            let d = home.appendingPathComponent("Downloads", isDirectory: true)
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            return d
        }
        return FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
    }
}
