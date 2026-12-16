import AppKit
import SwiftUI

/// A key with modifiers, as a menu item's key equivalent
struct Shortcut: Equatable {
    /// Menu key equivalent, lowercase. Shift is in `modifiers`.
    let key: String
    let modifiers: NSEvent.ModifierFlags

    static let modifierMask: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    init(key: String, modifiers: NSEvent.ModifierFlags) {
        self.key = key.lowercased()
        self.modifiers = modifiers.intersection(Self.modifierMask)
    }

    /// From a key press. nil without ⌘, ⌥ or ⌃: a bare key would fire while typing.
    init?(event: NSEvent) {
        let mods = event.modifierFlags.intersection(Self.modifierMask)
        // The key without Shift or Option applied, so ⇧⌘1 is stored as "1" and not "!"
        guard !mods.intersection([.command, .option, .control]).isEmpty,
              let chars = event.characters(byApplyingModifiers: []), chars.count == 1 else { return nil }
        self.init(key: chars, modifiers: mods)
    }

    /// As menus show it, e.g. ⇧⌘S
    var display: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s + Self.keyName(key)
    }

    private static func keyName(_ k: String) -> String {
        switch k {
        case "\u{F700}": return "↑"
        case "\u{F701}": return "↓"
        case "\u{F702}": return "←"
        case "\u{F703}": return "→"
        case "\t": return "⇥"
        case "\r": return "↩"
        case " ": return L("Space")
        case "\u{7F}": return "⌫"
        case "\u{F728}": return "⌦"
        default:
            // Function keys F1–F35
            if let u = k.unicodeScalars.first, (0xF704...0xF726).contains(u.value) { return "F\(u.value - 0xF703)" }
            return k.uppercased()
        }
    }
}

/// Menu commands whose shortcut can be changed in Settings
enum ShortcutAction: String, CaseIterable {
    case sleepAll

    var title: String {
        switch self {
        case .sleepAll: L("Sleep All Tabs")
        }
    }

    var note: String {
        switch self {
        case .sleepAll: L("Puts every tab to sleep, including the one you’re viewing")
        }
    }

    var defaultShortcut: Shortcut {
        switch self {
        case .sleepAll: Shortcut(key: ".", modifiers: [.command])
        }
    }
}

/// Where changed shortcuts are stored. An unchanged shortcut stores nothing, so a new default reaches it.
@MainActor
enum Shortcuts {
    private static func storeKey(_ a: ShortcutAction) -> String { "shortcut.\(a.rawValue)" }

    /// nil when the user removed the shortcut
    static func get(_ a: ShortcutAction) -> Shortcut? {
        guard let d = Preferences.store.dictionary(forKey: storeKey(a)) else { return a.defaultShortcut }
        guard let key = d["key"] as? String, !key.isEmpty, let mods = d["modifiers"] as? Int else { return nil }
        return Shortcut(key: key, modifiers: NSEvent.ModifierFlags(rawValue: UInt(mods)))
    }

    static func set(_ a: ShortcutAction, _ s: Shortcut?) {
        if s == a.defaultShortcut {
            Preferences.store.removeObject(forKey: storeKey(a))
        } else {
            Preferences.store.set(["key": s?.key ?? "", "modifiers": Int(s?.modifiers.rawValue ?? 0)], forKey: storeKey(a))
        }
        MainMenu.applyShortcuts()
    }

    /// Title of another menu item that already uses this shortcut
    static func conflict(_ s: Shortcut, excluding a: ShortcutAction) -> String? {
        let own = MainMenu.shortcutItems[a]
        func search(_ menu: NSMenu) -> String? {
            for item in menu.items {
                if let sub = item.submenu, let found = search(sub) { return found }
                guard item !== own, !item.keyEquivalent.isEmpty else { continue }
                // An uppercase key equivalent means Shift in AppKit
                var mods = item.keyEquivalentModifierMask.intersection(Shortcut.modifierMask)
                if item.keyEquivalent != item.keyEquivalent.lowercased() { mods.insert(.shift) }
                if Shortcut(key: item.keyEquivalent, modifiers: mods) == s { return item.title }
            }
            return nil
        }
        return NSApp.mainMenu.flatMap(search)
    }
}

/// Settings row for one shortcut. Click the shortcut, then press the new keys. Esc cancels, Delete removes it.
struct ShortcutRow: View {
    let action: ShortcutAction
    var last = false
    @State private var shortcut: Shortcut?
    @State private var recording = false
    @State private var monitor: Any?
    /// Why the keys just pressed were refused. Shown while recording.
    @State private var problem: String?

    var body: some View {
        SettingsRow(title: action.title, note: problem ?? (recording ? L("Press the new shortcut. Esc cancels, Delete removes it.") : action.note), last: last) {
            if !recording && shortcut != action.defaultShortcut {
                IconButton(symbol: "arrow.counterclockwise", size: 26, iconSize: 11, help: L("Restore Default (%@)", action.defaultShortcut.display)) {
                    save(action.defaultShortcut)
                }
                .accessibilityLabel(L("Restore Default (%@)", action.defaultShortcut.display))
            }
            Button(recording ? L("Type Shortcut…") : shortcut?.display ?? L("None")) { recording ? stop() : start() }
                .buttonStyle(DeckButton(kind: recording ? .primary : .secondary))
                .frame(minWidth: 72)
        }
        .onAppear { shortcut = Shortcuts.get(action) }
        .onDisappear { stop() }
    }

    private func start() {
        problem = nil
        recording = true
        // Takes every key press while recording, so menu shortcuts and the page don't react to it
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { handle(event) }
            return nil
        }
    }

    private func handle(_ e: NSEvent) {
        let bare = e.modifierFlags.intersection(Shortcut.modifierMask).isEmpty
        if bare, e.keyCode == 53 { stop(); return }                            // Esc
        if bare, e.keyCode == 51 || e.keyCode == 117 { save(nil); return }    // Delete, Forward Delete
        guard let s = Shortcut(event: e) else { problem = L("Include ⌘, ⌥ or ⌃ in the shortcut."); return }
        if let other = Shortcuts.conflict(s, excluding: action) { problem = L("%@ is already used by %@.", s.display, other); return }
        save(s)
    }

    private func save(_ s: Shortcut?) {
        Shortcuts.set(action, s)
        shortcut = s
        stop()
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
        problem = nil
    }
}
