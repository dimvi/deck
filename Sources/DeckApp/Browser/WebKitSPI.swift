import AppKit
import WebKit

/// Gathers the private WebKit APIs Deck uses in one place. Every call first checks that the selector responds, so if WebKit changes and a selector disappears,
/// only that feature turns off and the app does not crash.
/// Setters starting with an underscore cannot be found through KVC (see the HeadlessHost comment), so the method implementation is called directly.
@MainActor
enum WebKitSPI {
    /// Turns off the detection that marks pages in occluded windows as hidden. Used for web views attached to off-screen windows (headless, isolated QA).
    static func disableOcclusionDetection(_ wv: WKWebView) {
        callBool(wv, "_setWindowOcclusionDetectionEnabled:", false)
    }

    /// Closes a tab through beforeunload. true means there is no web page, so it can close right away;
    /// false means WebKit runs beforeunload and then calls webViewDidClose if closing is OK.
    /// nil if the selector is missing.
    static func tryClose(_ wv: WKWebView) -> Bool? {
        let sel = NSSelectorFromString("_tryClose")
        guard wv.responds(to: sel) else { return nil }
        typealias Fn = @convention(c) (AnyObject, Selector) -> Bool
        return unsafeBitCast(wv.method(for: sel), to: Fn.self)(wv, sel)
    }

    /// Force-terminates the web content process. Used when reloading an unresponsive page.
    static func killWebProcess(_ wv: WKWebView) {
        callVoid(wv, "_killWebContentProcessAndResetState")
    }

    static func webProcessID(_ wv: WKWebView) -> pid_t? {
        guard wv.responds(to: NSSelectorFromString("_webProcessIdentifier")),
              let pid = wv.value(forKey: "_webProcessIdentifier") as? Int32, pid > 0 else { return nil }
        return pid
    }

    static func isPlayingAudio(_ wv: WKWebView) -> Bool {
        guard wv.responds(to: NSSelectorFromString("_isPlayingAudio")) else { return false }
        return wv.value(forKey: "_isPlayingAudio") as? Bool == true
    }

    /// Mutes the tab. _WKMediaMutedState: 0 none, 1 audio, 2 capture devices, 4 screen capture
    static func setAudioMuted(_ wv: WKWebView, _ muted: Bool) {
        let sel = NSSelectorFromString("_setPageMuted:")
        guard wv.responds(to: sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, UInt) -> Void
        unsafeBitCast(wv.method(for: sel), to: Fn.self)(wv, sel, muted ? 1 : 0)
    }

    /// Whether window.open came from a user gesture such as a click. If it cannot be determined, treated as true (not blocked).
    static func isUserInitiated(_ action: WKNavigationAction) -> Bool {
        guard action.responds(to: NSSelectorFromString("_isUserInitiated")) else { return true }
        return action.value(forKey: "_isUserInitiated") as? Bool ?? true
    }

    /// Enables getDisplayMedia (screen sharing). The public API has no such setting.
    static func enableScreenCapture(_ prefs: WKPreferences) {
        callBool(prefs, "_setScreenCaptureEnabled:", true)
    }

    private static func callBool(_ obj: NSObject, _ name: String, _ value: Bool) {
        let sel = NSSelectorFromString(name)
        guard obj.responds(to: sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(obj.method(for: sel), to: Fn.self)(obj, sel, value)
    }

    private static func callVoid(_ obj: NSObject, _ name: String) {
        let sel = NSSelectorFromString(name)
        guard obj.responds(to: sel) else { return }
        typealias Fn = @convention(c) (AnyObject, Selector) -> Void
        unsafeBitCast(obj.method(for: sel), to: Fn.self)(obj, sel)
    }
}
