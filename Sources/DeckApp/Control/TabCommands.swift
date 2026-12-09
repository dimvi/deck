import AppKit
import Foundation

/// Commands to list, open, close, navigate, and sleep tabs
@MainActor
enum TabCommands {
    static func register(in r: CommandRegistry, browser b: Browser) {
        r.register(Command(name: "status", group: "Basics", usage: "status", summary: "Browser status: tab count, live tabs, memory, whether agent actions are stopped, and the current tab.") { _ in
            """
            \(b.tabs.count) tabs · live tabs \(b.liveCount) / limit \(b.maxLive) · \(b.headlessTabs.count) headless tabs · memory \(formatBytes(b.memoryBytes))
            Sleep: tabs other than the current one after \(Int(b.sleepAfter))s, tabs handled by commands after \(Int(b.agentKeepAlive))s
            Agent actions: \(b.agentPaused ? "stopped by the user" : "allowed")
            Current tab: \(b.activeTab.map(b.summary) ?? "none")
            """
        })

        r.register(Command(name: "quit", group: "Basics", usage: "quit", summary: "Saves the tabs and quits the app. The next CLI call starts the app again.") { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { NSApp.terminate(nil) }
            return "Quitting."
        })

        r.register(Command(name: "tabs", group: "Tabs", usage: "tabs", summary: "Lists all open tabs, including asleep tabs and headless tabs.",
                           details: ["Columns: number, state (current/asleep/keep awake/private/loading/dialog/agent acting), title · URL, when it was last viewed.",
                                     "When the user says \"this\" or \"that one from before\", look first at the tab whose state is 'current' and at recently viewed tabs.",
                                     "Headless tabs are listed separately after the user's tabs."]) { _ in
            var out = b.tabs.map(b.line).joined(separator: "\n")
            if !b.headlessTabs.isEmpty {
                out += "\n\nHeadless tabs (not shown on the user's screen)\n" + b.headlessTabs.map(b.line).joined(separator: "\n")
            }
            return out
        })

        r.register(Command(name: "open", group: "Tabs", usage: "open <url|query> [--bg | --headless [--login]] [--no-wait]", summary: "Opens a new tab. By default it is shown on the user's screen; with --bg it opens in the background.",
                           details: ["Waits until loading finishes, then reports the tab number. With --no-wait it returns immediately.",
                                     "--headless: opens a headless tab separate from the user's screen. It does not appear in the sidebar and shows no yellow marker.",
                                     "  Do checks and tests unrelated to the tabs the user is viewing in a headless tab. Other commands work the same with its tab number.",
                                     "  By default it uses an empty store of its own (no cookies or logins). Add --login to share the user's logins.",
                                     "  Up to \(b.maxHeadless) can be open, and one closes by itself after \(Int(b.headlessIdle / 60)) minutes without a command. Close it with deck close when you are done.",
                                     "  Downloaded files are saved to a temporary folder and their paths appear in deck tabs. File pickers can only be filled with deck upload."],
                           examples: ["deck open github.com --bg", "deck open \"swift concurrency\"", "deck open localhost:3000 --headless"], mutates: true) { inv in
            let input = inv.positional.joined(separator: " ")
            guard let url = Browser.resolve(input) else { throw CommandError("Missing a URL or search query to open.") }
            if inv.has("headless") {
                let opened = b.headlessTabs.filter { $0.openerID == nil }
                if opened.count >= b.maxHeadless, let oldest = opened.min(by: { $0.lastAgent < $1.lastAgent }) {
                    throw CommandError("At most \(b.maxHeadless) headless tabs can be open. Close the ones you are done with. Least recently used: \(b.summary(oldest))")
                }
                let t = b.newHeadlessTab(url: url, login: inv.has("login"))
                if !inv.has("no-wait") { await b.waitLoad(t, timeout: 20) }
                return "Opened headless tab: \(b.summary(t))"
            }
            if inv.has("login") { throw CommandError("--login only works together with --headless.") }
            let t = b.newTab(url: url, activate: !inv.has("bg"))
            t.lastAgent = Date()
            b.markAgent(t, L("Open"), agent: inv.agent)
            if !inv.has("no-wait") { await b.waitLoad(t, timeout: 20) }
            return "Opened: \(b.summary(t))"
        })

        r.register(Command(name: "go", group: "Tabs", usage: "go <tab> <url|query> [--no-wait]", summary: "Navigates the tab to another URL.",
                           examples: ["deck go 3 https://example.com"], mutates: true) { inv in
            let t = try b.resolveTab(try inv.arg(0, "tab"))
            let input = inv.positional.dropFirst().joined(separator: " ")
            guard let url = Browser.resolve(input) else { throw CommandError("Missing a URL or search query to go to.") }
            b.markAgent(t, L("Navigate"), agent: inv.agent)
            b.load(t, url: url)
            if !inv.has("no-wait") { await b.waitLoad(t, timeout: 20) }
            return "Navigated: \(b.summary(t))"
        })

        r.register(Command(name: "show", group: "Tabs", usage: "show <tab>", summary: "Brings that tab up on the user's screen (switches tabs).", mutates: true) { inv in
            let t = try b.resolveTab(inv.positional.first)
            if t.isHeadless { throw CommandError("#\(t.id) is a headless tab and cannot be shown on the user's screen. If you need to see it, use deck shot \(t.id).") }
            b.activate(t)
            return "Shown on screen: \(b.summary(t))"
        })

        r.register(Command(name: "close", group: "Tabs", usage: "close <tab> [<tab> …] [--force]",
                           summary: "Closes tabs. A page with unsaved input shows a leave confirmation; --force closes without asking.",
                           mutates: true) { inv in
            guard !inv.positional.isEmpty else { throw CommandError("Missing a tab to close.") }
            let ts = try inv.positional.map(b.resolveTab)
            let summaries = ts.map { ($0, b.summary($0)) }
            if inv.switches.contains("force") { ts.forEach(b.close) } else { ts.forEach { b.requestClose($0, toast: false) } }
            // Briefly wait for the beforeunload result
            if !inv.switches.contains("force") { try? await Task.sleep(for: .milliseconds(600)) }
            return summaries.map { t, s in
                let open = (b.tabs + b.headlessTabs).contains { $0 === t }
                if !open { return "Closed: \(s)" }
                if t.pendingDialog?.kind == .leave {
                    return "Not closed: \(s)\nThe page has unsaved input and showed a leave confirmation → `deck dialog \(t.id) accept` (leave) or dismiss (stay). To close without asking, use --force"
                }
                return "Closing: \(s)"
            }.joined(separator: "\n")
        })

        r.register(Command(name: "sleep", group: "Tabs", usage: "sleep <tab>", summary: "Puts the tab to sleep to free memory. Its URL and history are kept.") { inv in
            let t = try b.resolveTab(inv.positional.first)
            if t.isHeadless { throw CommandError("Headless tabs do not sleep. If you are done with it, close it with deck close \(t.id).") }
            b.sleep(t)
            return "Put to sleep: \(b.summary(t))"
        })

        r.register(Command(name: "wake", group: "Tabs", usage: "wake <tab>", summary: "Wakes an asleep tab and reloads its page. Does not bring it up on screen.") { inv in
            let t = try b.resolveTab(inv.positional.first)
            _ = try await b.ensureLive(t)
            return "Woke: \(b.summary(t))"
        })

        for (name, label, summary) in [("back", "Back", "Goes back in the tab."), ("forward", "Forward", "Goes forward in the tab."), ("reload", "Reload", "Reloads the tab.")] {
            r.register(Command(name: name, group: "Tabs", usage: "\(name) <tab>", summary: summary, mutates: true) { inv in
                let t = try b.resolveTab(inv.positional.first)
                let wv = try await b.ensureLive(t)
                b.markAgent(t, L(label), agent: inv.agent)
                switch name {
                case "back": guard wv.canGoBack else { throw CommandError("No page to go back to.") }; wv.goBack()
                case "forward": guard wv.canGoForward else { throw CommandError("No page to go forward to.") }; wv.goForward()
                default: wv.reload()
                }
                await b.waitLoad(t, timeout: 20)
                return "\(label): \(b.summary(t))"
            })
        }
    }
}
