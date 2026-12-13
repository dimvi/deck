import AppKit
import WebKit

/// Tab lookup, waking, and script execution shared by CLI commands
@MainActor
extension Browser {
    /// Finds a tab by "#3", "3", "current", or part of its title or URL
    func resolveTab(_ raw: String?) throws -> Tab {
        let t = try findTab(raw)
        t.lastAgent = Date()
        return t
    }

    private func findTab(_ raw: String?) throws -> Tab {
        let s = (raw ?? "current").trimmingCharacters(in: .whitespaces)
        if ["current", "active", "."].contains(s.lowercased()) {
            guard let t = activeTab else { throw CommandError("No tabs are open.") }
            return t
        }
        let all = tabs + headlessTabs
        let digits = s.hasPrefix("#") ? String(s.dropFirst()) : s
        if let id = Int(digits) {
            guard let t = all.first(where: { $0.id == id }) else { throw CommandError("No tab #\(id). Run `deck tabs` to see tab numbers.") }
            return t
        }
        let q = s.lowercased()
        let hits = all.filter { $0.title.lowercased().contains(q) || ($0.url?.absoluteString.lowercased().contains(q) ?? false) }
        if hits.count == 1 { return hits[0] }
        if hits.isEmpty { throw CommandError("No tab matches '\(s)'. Check with `deck tabs` or `deck find \(s)`.") }
        throw CommandError("More than one tab matches '\(s)'. Specify it by number:\n" + hits.map(line).joined(separator: "\n"))
    }

    /// One line of the tab list
    func line(_ t: Tab) -> String {
        var parts: [String] = []
        if t.isHeadless {
            parts.append("headless")
            if case .main = t.storage { parts.append("shared login") }
        } else if t.id == activeID {
            parts.append("current")
        } else if t.isSleeping {
            parts.append("asleep")
        }
        if t.keepAwake { parts.append("keep awake") }
        if t.isSecret { parts.append("private") }
        if t.isLoading && !t.isSleeping { parts.append("loading") }
        if t.pendingDialog != nil { parts.append("dialog") }
        if t.crashed { parts.append("crashed") } else if let e = t.loadError { parts.append("error \(e.code)") }
        if !t.blockedPopups.isEmpty { parts.append("popups blocked \(t.blockedPopups.count)") }
        if t.agentActivity != nil && !t.isHeadless { parts.append("agent acting") }
        let state = parts.isEmpty ? "-" : parts.joined(separator: "·")
        let url = t.url.map(Self.short) ?? (t.isSettings ? "(Deck settings)" : "(new tab)")
        var tail = t.id == activeID ? "" : "  (viewed \(Self.ago(t.lastActive)) ago)"
        if t.isHeadless {
            tail = "  (last command \(Self.ago(t.lastAgent)) ago)"
            if let d = t.lastDownload { tail += "  downloaded file: \(d.path)" }
        }
        return "#\(t.id)\t\(state)\t\(t.displayTitle) · \(url)\(tail)"
    }

    /// Shortens very long URLs, such as data: URLs
    static func short(_ u: URL) -> String {
        let s = u.absoluteString
        return s.count > 160 ? String(s.prefix(160)) + "…" : s
    }

    static func ago(_ d: Date) -> String {
        let s = Int(Date().timeIntervalSince(d))
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m" }
        if s < 86400 { return "\(s / 3600)h" }
        return "\(s / 86400)d"
    }

    /// Wakes the tab if it is asleep, then waits until loading finishes
    func ensureLive(_ tab: Tab, timeout: Double = 20) async throws -> WKWebView {
        if tab.isSettings { throw CommandError("#\(tab.id) is Deck's settings tab, not a web page.") }
        if tab.isBlank { throw CommandError("#\(tab.id) is an empty new tab. Open a page first with `deck go \(tab.id) <url>`.") }
        if tab.isSleeping { wake(tab); try await Task.sleep(for: .milliseconds(200)) }
        guard let wv = tab.webView else { throw CommandError("Could not load the page in tab #\(tab.id).") }
        await waitLoad(tab, timeout: timeout)
        return wv
    }

    func waitLoad(_ tab: Tab, timeout: Double) async {
        let end = Date().addingTimeInterval(timeout)
        try? await Task.sleep(for: .milliseconds(150))
        while (tab.webView?.isLoading ?? false) && Date() < end {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Runs a script in the deck-only content world. Refuses first if a dialog is open, because page scripts are paused while it is.
    func js(_ tab: Tab, _ body: String, _ args: [String: Any] = [:]) async throws -> Any? {
        let wv = try await ensureLive(tab)
        try checkDialog(tab)
        do {
            return try await wv.callAsyncJavaScript(AgentScript.source + "\n" + body, arguments: args, in: nil, contentWorld: AgentScript.world)
        } catch {
            let msg = (error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String ?? error.localizedDescription
            throw CommandError(msg.replacingOccurrences(of: "Error: ", with: ""))
        }
    }

    func checkDialog(_ tab: Tab) throws {
        if let d = tab.pendingDialog {
            throw CommandError("Tab #\(tab.id) has an open dialog: \(PageCommands.describe(d))\nHandle it first with `deck dialog \(tab.id) accept` or `deck dialog \(tab.id) dismiss`.")
        }
    }

    /// Captures the tab's view. User tabs are captured from the main window, headless tabs from a hidden window.
    func snapshot(_ tab: Tab) async throws -> NSImage {
        let wv = try await ensureLive(tab)
        if tab.isHeadless { return try await headlessHost.snapshot(wv) }
        guard let container else { throw CommandError("Cannot capture because the window is closed.") }
        return try await container.snapshot(wv)
    }

    func summary(_ tab: Tab) -> String {
        "#\(tab.id) \(tab.displayTitle) · \(tab.url.map(Self.short) ?? "")"
    }
}
