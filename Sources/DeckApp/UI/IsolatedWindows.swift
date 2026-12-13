import AppKit
import ObjectiveC

/// Keeps everything an isolated run (DECK_HOME) draws out of the user's sight: windows, menus, tooltips and alerts all stay below the desktop.
/// Off-screen windows can't be captured, so they stay on screen but under the desktop layer, where `screencapture -l` still works.
/// AppKit puts menus at its own higher level, so the level is enforced for every window of the process rather than set window by window.
@MainActor
enum IsolatedWindows {
    static let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)

    /// Call once, before any window exists
    static func install() {
        swap(#selector(setter: NSWindow.level), #selector(NSWindow.deckIsolated_setLevel(_:)))
        swap(#selector(NSWindow.order(_:relativeTo:)), #selector(NSWindow.deckIsolated_order(_:relativeTo:)))
    }

    private static func swap(_ a: Selector, _ b: Selector) {
        guard let x = class_getInstanceMethod(NSWindow.self, a), let y = class_getInstanceMethod(NSWindow.self, b) else { return }
        method_exchangeImplementations(x, y)
    }
}

private extension NSWindow {
    // After the swap, calling these names runs AppKit's original implementation

    @objc func deckIsolated_setLevel(_ level: NSWindow.Level) {
        deckIsolated_setLevel(IsolatedWindows.level)
    }

    /// Windows that never set a level would otherwise appear at the normal one
    @objc func deckIsolated_order(_ place: NSWindow.OrderingMode, relativeTo other: Int) {
        if place != .out, level != IsolatedWindows.level { deckIsolated_setLevel(IsolatedWindows.level) }
        deckIsolated_order(place, relativeTo: other)
    }
}
