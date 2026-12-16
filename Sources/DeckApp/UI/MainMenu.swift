import AppKit
import DeckProtocol

/// Menu bar and keyboard shortcuts. Menu items run closures.
@MainActor
enum MainMenu {
    final class Item: NSMenuItem {
        private var handler: (() -> Void)?
        convenience init(_ title: String, _ key: String = "", _ mods: NSEvent.ModifierFlags = .command, _ handler: @escaping () -> Void) {
            self.init(title: title, action: #selector(run), keyEquivalent: key)
            keyEquivalentModifierMask = mods
            self.handler = handler
            target = self
        }
        @objc private func run() { handler?() }
    }

    /// Menu items whose shortcut can be changed in Settings
    static var shortcutItems: [ShortcutAction: NSMenuItem] = [:]

    /// Gives those items the shortcuts stored in Shortcuts
    static func applyShortcuts() {
        for (action, item) in shortcutItems {
            let s = Shortcuts.get(action)
            item.keyEquivalent = s?.key ?? ""
            item.keyEquivalentModifierMask = s?.modifiers ?? []
        }
    }

    static func build(browser b: Browser) -> NSMenu {
        let main = NSMenu()
        func menu(_ title: String, _ items: [NSMenuItem]) {
            let m = NSMenu(title: title)
            items.forEach(m.addItem)
            let top = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            top.submenu = m
            main.addItem(top)
        }
        let tab = { b.activeTab }

        menu("Deck", [
            NSMenuItem(title: L("About Deck"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""),
            Item(L("Check for Updates…")) { Updater.shared.checkNow() },
            .separator(),
            Item(L("Settings…"), ",") { b.openSettings() },
            .separator(),
            Item(L("Set as Default Browser")) { setDefaultBrowser() },
            Item(L("Install Command Line Tool…")) { installCommandLineTool() },
            .separator(),
            NSMenuItem(title: L("Hide Deck"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"),
            NSMenuItem(title: L("Quit Deck"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"),
        ])
        menu(L("File"), [
            Item(L("New Tab"), "t") { b.newTab(url: nil) },
            Item(L("New Private Tab"), "n", [.command, .shift]) { b.newTab(url: nil, storage: .secret) },
            Item(L("Open Location"), "l") { b.addressFocusRequest += 1 },
            Item(L("Reopen Closed Tab"), "t", [.command, .shift]) { b.reopenClosedTab() },
            .separator(),
            Item(L("Close Tab"), "w") { if let t = tab() { b.requestClose(t) } },
            Item(L("Close Window"), "w", [.command, .shift]) { NSApp.keyWindow?.performClose(nil) },
        ])
        menu(L("Edit"), [
            NSMenuItem(title: L("Undo"), action: Selector(("undo:")), keyEquivalent: "z"),
            {
                let i = NSMenuItem(title: L("Redo"), action: Selector(("redo:")), keyEquivalent: "z")
                i.keyEquivalentModifierMask = [.command, .shift]
                return i
            }(),
            .separator(),
            NSMenuItem(title: L("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
            NSMenuItem(title: L("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"),
            NSMenuItem(title: L("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v"),
            NSMenuItem(title: L("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"),
            .separator(),
            Item(L("Copy Link"), "c", [.command, .shift]) { if let t = tab() { b.copyLink(t) } },
            Item(L("Find"), "f") { if tab()?.webView != nil { b.findVisible = true } },
        ])
        menu(L("View"), [
            Item(L("Reload"), "r") { if let t = tab() { b.reload(t) } },
            Item(L("Reload Ignoring Cache"), "r", [.command, .shift]) { tab()?.webView?.reloadFromOrigin() },
            .separator(),
            Item(L("Zoom In"), "=") { if let t = tab() { b.zoom(t, by: 1) } },
            Item(L("Zoom Out"), "-") { if let t = tab() { b.zoom(t, by: -1) } },
            Item(L("Actual Size"), "0") { if let t = tab() { b.zoom(t, by: 0) } },
            .separator(),
            Item(L("Toggle Sidebar"), "s") { b.sidebarVisible.toggle() },
            Item(L("Developer Tools Help"), "i", [.command, .option]) {
                b.showToast(L("Right-click the web page → Inspect Element"))
            },
        ])
        menu(L("History"), [
            Item(L("Back"), "[") { tab()?.webView?.goBack() },
            Item(L("Forward"), "]") { tab()?.webView?.goForward() },
        ])
        menu(L("Bookmarks"), [
            Item(L("Add or Remove Bookmark"), "d") { if let t = tab() { b.toggleBookmark(t) } },
        ])
        var tabItems: [NSMenuItem] = [
            Item(L("Tab Above"), "\u{F700}") { b.select(offset: -1) },
            Item(L("Tab Below"), "\u{F701}") { b.select(offset: 1) },
            Item(L("Next Tab"), "\t", .control) { b.select(offset: 1) },
            Item(L("Previous Tab"), "\t", [.control, .shift]) { b.select(offset: -1) },
            Item(L("Sleep Tab"), "s", [.command, .option]) { if let t = tab() { b.sleep(t) } },
            {
                let i = Item(L("Sleep All Tabs")) { b.sleepAllTabs() }
                shortcutItems[.sleepAll] = i
                return i
            }(),
            .separator(),
        ]
        for n in 1...9 {
            tabItems.append(Item(L("Tab %d", n), "\(n)") {
                guard !b.tabs.isEmpty else { return }
                b.activate(n == 9 ? b.tabs[b.tabs.count - 1] : b.tabs[min(n - 1, b.tabs.count - 1)])
            })
        }
        menu(L("Tab"), tabItems)
        menu(L("Window"), [
            NSMenuItem(title: L("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"),
            NSMenuItem(title: L("Zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: ""),
        ])
        applyShortcuts()
        return main
    }

    static func setDefaultBrowser() {
        let appURL = Bundle.main.bundleURL
        for scheme in ["http", "https"] {
            NSWorkspace.shared.setDefaultApplication(at: appURL, toOpenURLsWithScheme: scheme) { _ in }
        }
    }

    /// Whether ~/.local/bin/deck leads to this app's CLI
    static var commandLineToolInstalled: Bool {
        let link = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/deck")
        let cli = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/deck-cli")
        return link.resolvingSymlinksInPath().path == cli.resolvingSymlinksInPath().path
    }

    /// Links ~/.local/bin/deck to the CLI inside this app and, if Claude Code is installed, links the skill
    /// bundled in the app to ~/.claude/skills/deck. For people who installed a release instead of running scripts/install.sh.
    /// Existing symlinks are replaced; real files or folders are left alone and reported.
    static func installCommandLineTool() {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var done: [String] = []
        var skipped: [String] = []

        func link(_ dest: URL, to target: URL) -> Bool {
            let isLink = (try? fm.destinationOfSymbolicLink(atPath: dest.path)) != nil
            if fm.fileExists(atPath: dest.path) && !isLink { return false }
            if isLink { try? fm.removeItem(at: dest) }
            try? fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
            return (try? fm.createSymbolicLink(at: dest, withDestinationURL: target)) != nil
        }

        let cli = Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/deck-cli")
        let cliDest = home.appendingPathComponent(".local/bin/deck")
        if link(cliDest, to: cli) { done.append(L("Command: %@", "~/.local/bin/deck")) }
        else { skipped.append(L("%@ already exists and is not a link, so it was left alone.", "~/.local/bin/deck")) }

        if let skill = Bundle.main.resourceURL?.appendingPathComponent("skill/deck"), fm.fileExists(atPath: skill.path) {
            if fm.fileExists(atPath: home.appendingPathComponent(".claude").path) {
                if link(home.appendingPathComponent(".claude/skills/deck"), to: skill) { done.append(L("Claude skill: %@", "~/.claude/skills/deck")) }
                else { skipped.append(L("%@ already exists and is not a link, so it was left alone.", "~/.claude/skills/deck")) }
            } else {
                skipped.append(L("Claude Code was not found (~/.claude), so the skill was not installed."))
            }
        }

        let alert = NSAlert()
        alert.messageText = done.isEmpty ? L("Nothing was installed") : L("Command line tool installed")
        alert.informativeText = (done + skipped).joined(separator: "\n") + "\n\n" + L("Make sure ~/.local/bin is on your PATH, then run: deck help")
        alert.runModal()
    }
}
