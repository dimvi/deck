import AppKit
import DeckProtocol

/// Where settings are stored. An isolated run (DECK_HOME) uses its own domain so tests never change the user's settings.
enum Preferences {
    static let store: UserDefaults = DeckProtocol.isolatedHome == nil ? .standard : UserDefaults(suiteName: domain) ?? .standard
    static let domain = DeckProtocol.bundleID + (DeckProtocol.isolatedHome == nil ? "" : ".isolated")

    static func int(_ key: String, default value: Int) -> Int { store.object(forKey: key) as? Int ?? value }
}

/// Search engine used when the address bar input is not an address
enum SearchEngine: String, CaseIterable {
    case google, naver, bing, duckduckgo

    var name: String {
        switch self {
        case .google: "Google"
        case .naver: "Naver"
        case .bing: "Bing"
        case .duckduckgo: "DuckDuckGo"
        }
    }

    func url(for query: String) -> URL? {
        let (base, key) = switch self {
        case .google: ("https://www.google.com/search", "q")
        case .naver: ("https://search.naver.com/search.naver", "query")
        case .bing: ("https://www.bing.com/search", "q")
        case .duckduckgo: ("https://duckduckgo.com/", "q")
        }
        var c = URLComponents(string: base)
        c?.queryItems = [URLQueryItem(name: key, value: query)]
        return c?.url
    }

    static var current: SearchEngine {
        get { Preferences.store.string(forKey: "searchEngine").flatMap(SearchEngine.init) ?? .google }
        set { Preferences.store.set(newValue.rawValue, forKey: "searchEngine") }
    }
}

/// App language. Stored in AppleLanguages, the same per-app key System Settings → Language & Region writes, and read by macOS at launch.
enum AppLanguage {
    /// Languages with translations, named in their own language
    static let all: [(code: String, name: String)] = [
        ("en", "English"), ("ko", "한국어"), ("ja", "日本語"), ("zh-Hans", "简体中文"), ("zh-Hant", "繁體中文"),
        ("es", "Español"), ("fr", "Français"), ("de", "Deutsch"), ("pt-BR", "Português (Brasil)"), ("ru", "Русский"), ("it", "Italiano"),
    ]

    /// Chosen language; nil follows the system
    static var override: String? {
        get { languages(in: Preferences.domain).map(match) }
        set {
            if let newValue { Preferences.store.set([newValue], forKey: "AppleLanguages") } else { Preferences.store.removeObject(forKey: "AppleLanguages") }
        }
    }

    /// The translation the system language list leads to
    static var system: String { match(languages(in: UserDefaults.globalDomain) ?? []) }
    /// The translation this process is showing
    static let running = Bundle.main.preferredLocalizations.first ?? "en"

    static func name(_ code: String) -> String { all.first { $0.code == code }?.name ?? code }

    private static func languages(in domain: String) -> [String]? {
        UserDefaults.standard.persistentDomain(forName: domain)?["AppleLanguages"] as? [String]
    }

    private static func match(_ preferred: [String]) -> String {
        Bundle.preferredLocalizations(from: all.map(\.code), forPreferences: preferred).first ?? "en"
    }
}

/// Quits Deck and opens it again. The helper starts only once Deck is really quitting, so canceling the quit confirmation cancels this too.
@MainActor
enum Relaunch {
    static var pending = false

    static func request() {
        pending = true
        NSApp.terminate(nil)
    }

    /// Called from applicationWillTerminate
    static func startHelperIfPending() {
        guard pending else { return }
        // An isolated run needs its environment, so start its executable directly instead of through `open`
        let isolated = DeckProtocol.isolatedHome != nil
        let target = isolated ? Bundle.main.executableURL : Bundle.main.bundleURL
        guard let target else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while /bin/kill -0 \"$1\" 2>/dev/null; do /bin/sleep 0.1; done; \(isolated ? "exec" : "exec /usr/bin/open") \"$2\"",
                       "deck-relaunch", String(getpid()), target.path]
        try? p.run()
    }
}
