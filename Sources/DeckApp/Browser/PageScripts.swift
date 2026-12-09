import AppKit
import UserNotifications
import WebKit

/// Scripts Deck injects into web pages (password saving/autofill, Notification API) and the receiver of their messages.
/// The password script runs in a separate content world that page code can't see; the Notification API is called by the page directly, so it goes in the page world.
@MainActor
enum PageScripts {
    static let loginHandler = "deckLogin"
    static let notifyHandler = "deckNotify"

    /// Detects login form submission to report the account, and reports the field position when a login field gets focus.
    /// Deck fills the form with `__deckFill(user, password)` and tells it whether the list is open with `__deckMenu(open)`.
    static let loginSource = #"""
    (() => {
      if (window.__deckFill) return;
      const post = m => { try { webkit.messageHandlers.deckLogin.postMessage(m); } catch (e) {} };
      const visible = el => !!(el.offsetWidth || el.offsetHeight || el.getClientRects().length);
      const isPw = el => el instanceof HTMLInputElement && el.type === 'password';
      const isUser = el => el instanceof HTMLInputElement && ['text', 'email', 'tel', ''].includes(el.type) && visible(el);
      const scopeOf = el => el.form || document;
      function userFor(pw) {
        const inputs = [...scopeOf(pw).querySelectorAll('input')];
        for (let i = inputs.indexOf(pw) - 1; i >= 0; i--) if (isUser(inputs[i])) return inputs[i];
        return scopeOf(pw).querySelector('input[autocomplete~="username"]');
      }
      const pwIn = scope => [...scope.querySelectorAll('input[type=password]')].filter(visible);
      let last = '';
      function capture(scope) {
        const pw = pwIn(scope || document).find(p => p.value);
        if (!pw) return;
        const u = userFor(pw);
        const key = (u ? u.value : '') + '\u0000' + pw.value;
        if (key === last) return;
        last = key;
        post({ type: 'submit', user: u ? u.value : '', password: pw.value });
      }
      document.addEventListener('submit', e => capture(e.target), true);
      document.addEventListener('click', e => {
        const b = e.target.closest && e.target.closest('button, input[type=submit], [role=button]');
        if (!b) return;
        const form = b.form || b.closest('form');
        if (pwIn(form || document).length) capture(form || document);
      }, true);

      let target = null, menuOpen = false;
      const rect = el => { const r = el.getBoundingClientRect(); return { x: r.left, y: r.top, w: r.width, h: r.height }; };
      function loginField(el) {
        if (isPw(el)) return el;
        if (isUser(el) && pwIn(scopeOf(el)).length) return el;
        return null;
      }
      document.addEventListener('focusin', e => {
        const f = loginField(e.target);
        if (!f) return;
        target = f;
        post({ type: 'focus', rect: rect(f) });
      }, true);
      document.addEventListener('focusout', e => {
        if (e.target !== target) return;
        setTimeout(() => { if (document.activeElement !== target) { target = null; post({ type: 'blur' }); } }, 120);
      }, true);
      const hide = () => { if (menuOpen) post({ type: 'blur' }); };
      window.addEventListener('scroll', hide, true);
      window.addEventListener('resize', hide);
      document.addEventListener('keydown', e => {
        if (menuOpen && e.target === target) {
          if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); e.stopPropagation(); post({ type: 'move', d: e.key === 'ArrowDown' ? 1 : -1 }); return; }
          if (e.key === 'Enter') { e.preventDefault(); e.stopPropagation(); post({ type: 'pick' }); return; }
          if (e.key === 'Escape') { e.preventDefault(); post({ type: 'blur' }); return; }
        }
        if (e.key === 'Enter' && isPw(e.target)) capture(scopeOf(e.target));
      }, true);

      const setValue = (el, v) => {
        const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
        setter.call(el, v);
        el.dispatchEvent(new Event('input', { bubbles: true }));
        el.dispatchEvent(new Event('change', { bubbles: true }));
      };
      window.__deckMenu = open => { menuOpen = open; };
      window.__deckFill = (user, password) => {
        const start = target || document.activeElement;
        const pw = isPw(start) ? start : pwIn(scopeOf(start || document))[0];
        if (!pw) return false;
        const u = userFor(pw);
        if (u) setValue(u, user);
        setValue(pw, password);
        last = user + '\u0000' + password;
        menuOpen = false;
        return true;
      };
    })();
    """#

    static var loginScript: WKUserScript {
        WKUserScript(source: loginSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: AgentScript.world)
    }

    /// Web Notification API. WKWebView has no Notification, so Deck provides its own.
    /// table holds per-site (host) decisions. When a decision changes, open pages are told right away via `__deckSetNotify`.
    static func notificationScript(table: [String: String]) -> WKUserScript {
        let json = (try? JSONSerialization.data(withJSONObject: table)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        let source = #"""
        (() => {
          const H = window.webkit && webkit.messageHandlers && webkit.messageHandlers.deckNotify;
          if (!H) return;
          const table = __TABLE__;
          const state = { perm: table[location.hostname.replace(/^www\./, '')] || 'default' };
          const fire = (t, type) => { const e = new Event(type); t.dispatchEvent(e); const h = t['on' + type]; if (typeof h === 'function') h.call(t, e); };
          class Notification extends EventTarget {
            constructor(title, options = {}) {
              super();
              if (!arguments.length) throw new TypeError("Failed to construct 'Notification': 1 argument required.");
              this.title = String(title); this.body = String(options.body || ''); this.tag = String(options.tag || '');
              this.icon = String(options.icon || ''); this.data = options.data ?? null;
              this.onclick = null; this.onshow = null; this.onclose = null; this.onerror = null;
              if (state.perm !== 'granted') { setTimeout(() => fire(this, 'error')); return; }
              H.postMessage({ type: 'show', title: this.title, body: this.body, tag: this.tag });
              setTimeout(() => fire(this, 'show'));
            }
            close() { setTimeout(() => fire(this, 'close')); }
            static get permission() { return state.perm; }
            static get maxActions() { return 0; }
            static requestPermission(cb) {
              const p = state.perm !== 'default' ? Promise.resolve(state.perm)
                : H.postMessage({ type: 'request' }).then(r => (state.perm = r, r));
              if (typeof cb === 'function') p.then(cb);
              return p;
            }
          }
          Object.defineProperty(window, 'Notification', { value: Notification, writable: true, configurable: true });
          Object.defineProperty(window, '__deckSetNotify', { value: p => { state.perm = p; }, configurable: true });
        })();
        """#.replacingOccurrences(of: "__TABLE__", with: json)
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page)
    }
}

/// Moves messages sent by page scripts into tab state. The web view holds this object, but this object only weakly references the browser.
@MainActor
final class PageMessages: NSObject, WKScriptMessageHandler, WKScriptMessageHandlerWithReply {
    private weak var browser: Browser?
    init(browser: Browser) { self.browser = browser }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let browser, let tab = browser.tab(for: message.webView), message.frameInfo.isMainFrame,
              let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        switch message.name {
        case PageScripts.loginHandler: browser.handleLogin(tab, type: type, body: body)
        case PageScripts.notifyHandler:
            if type == "show" { browser.showWebNotification(tab, title: body["title"] as? String ?? "", body: body["body"] as? String ?? "") }
        default: break
        }
    }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard let browser, let tab = browser.tab(for: message.webView), message.frameInfo.isMainFrame,
              let body = message.body as? [String: Any], body["type"] as? String == "request" else { replyHandler("denied", nil); return }
        browser.requestNotificationPermission(tab) { replyHandler($0 ? "granted" : "denied", nil) }
    }
}

/// Sends web notifications to macOS Notification Center, and brings up the sending tab when one is clicked
@MainActor
final class WebNotifications: NSObject, UNUserNotificationCenterDelegate {
    private weak var browser: Browser?
    private var authorized: Bool?

    init(browser: Browser) {
        self.browser = browser
        super.init()
        // Running without a bundle (launching the binary directly during development) can't use Notification Center
        if Bundle.main.bundleIdentifier != nil { UNUserNotificationCenter.current().delegate = self }
    }

    func post(tabID: Int, site: String, title: String, body: String) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        let send = {
            let c = UNMutableNotificationContent()
            c.title = title.isEmpty ? site : title
            c.subtitle = title.isEmpty ? "" : site
            c.body = body
            c.userInfo = ["tab": tabID]
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
        }
        if authorized == true { send(); return }
        center.requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated {
                self.authorized = ok
                if ok { send() }
            } }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.content.userInfo["tab"] as? Int
        await MainActor.run {
            guard let browser, let id, let t = browser.tabs.first(where: { $0.id == id }) else { return }
            browser.activate(t)
            NSApp.activate(ignoringOtherApps: true)
            NSApp.windows.first { $0.isVisible && $0.canBecomeMain }?.makeKeyAndOrderFront(nil)
        }
    }
}
