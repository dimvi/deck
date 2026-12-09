import AppKit
import SecurityInterface
import SwiftUI

// Deck screens shown in place of a web page: connection errors, repeated crashes.
// A narrow left-aligned body (max 400pt) centered in the web page area.

/// Shared frame for system pages: icon, title, description, error code, buttons
private struct SystemPage<Description: View, Actions: View>: View {
    let symbol: String
    var danger = false
    let title: String
    @ViewBuilder let description: Description
    let code: String
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Image(systemName: symbol).font(.system(size: 18, weight: .medium))
                .foregroundStyle(danger ? Color.deck.danger : Color.deck.textSecondary)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: DeckToken.rMd, style: .continuous).fill(danger ? Color.deck.dangerSubtle : Color.deck.bgField))
                .padding(.bottom, 20)
            Text(title).deckText(DeckType.display).foregroundStyle(Color.deck.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)
            description
                .deckText(DeckType.body).foregroundStyle(Color.deck.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 12)
            Text(code).deckText(DeckType.mono).foregroundStyle(Color.deck.textTertiary).padding(.bottom, 24)
            HStack(spacing: DeckToken.s2) { actions }
        }
        .frame(maxWidth: 400, alignment: .leading)
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.deck.bgSurface)
    }
}

/// Description sentence with the address shown in bold.
/// `format` is a localized string with one `%@` for the host; a Korean particle marker right after it is resolved for the host.
private func sentence(_ format: String, host: String) -> Text {
    hostText(format, host: host) { Text($0).foregroundColor(Color.deck.textPrimary).fontWeight(.medium) }
}

/// Splits `format` around its `%@`, styles the host with `styled`, and resolves a Korean particle marker after it
private func hostText(_ format: String, host: String, styled: (String) -> Text) -> Text {
    guard let r = format.range(of: "%@") else { return Text(format) }
    let before = String(format[..<r.lowerBound])
    let after = Korean.resolveParticle(after: host, in: String(format[r.upperBound...]))
    return Text(before) + styled(host) + Text(after)
}

struct ErrorPage: View {
    let tab: Tab
    let error: LoadError
    @Environment(Browser.self) private var browser

    var body: some View {
        let host = error.url.map(Self.displayHost) ?? L("This page")
        SystemPage(symbol: symbol, danger: error.isCertificate, title: title, description: { description(host) },
                   code: "\(error.domain) · \(error.code)") {
            if error.isCertificate {
                // Always leave one way off this page: if there is nowhere to go back to, close the tab
                if tab.canGoBack { SheetButton(title: L("Back"), kind: .primary) { back() } }
                else { SheetButton(title: L("Close Tab"), kind: .primary) { browser.close(tab) } }
                if !error.certificates.isEmpty { SheetButton(title: L("Details"), kind: .ghost) { showCertificate() } }
            } else {
                Button { retry() } label: { Label(L("Try Again"), systemImage: "arrow.clockwise") }
                    .buttonStyle(DeckButton(kind: .primary, height: 32))
                if tab.canGoBack { SheetButton(title: L("Back")) { back() } }
            }
        }
    }

    private var offline: Bool { [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed].contains(error.code) }

    private var symbol: String {
        if offline { return "wifi.slash" }
        if error.isCertificate { return "exclamationmark.shield" }
        switch error.code {
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed: return "magnifyingglass"
        case NSURLErrorCannotConnectToHost: return "powerplug"
        case NSURLErrorTimedOut: return "clock"
        default: return "exclamationmark.triangle"
        }
    }

    private var title: String {
        if offline { return L("You’re not connected to the internet") }
        if error.isCertificate { return L("Can’t connect securely") }
        switch error.code {
        case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed: return L("Can’t find this site")
        case NSURLErrorTimedOut: return L("The connection timed out")
        default: return L("Can’t connect")
        }
    }

    @ViewBuilder private func description(_ host: String) -> some View {
        if offline {
            sentence(L("%@ couldn’t be opened. Check your Wi-Fi or network cable, then try again."), host: host)
        } else if error.isCertificate {
            sentence(certificateReason, host: host)
        } else {
            switch error.code {
            case NSURLErrorCannotFindHost, NSURLErrorDNSLookupFailed:
                if let s = suggestion {
                    VStack(alignment: .leading, spacing: 10) {
                        sentence(L("The server for %@ couldn’t be found. Check the address for typos."), host: host)
                        Button { browser.load(tab, url: s) } label: {
                            hostText(L("Go to %@"), host: Self.displayHost(s)) { Text($0).underline() }
                                .foregroundStyle(Color.deck.primaryText).fontWeight(.medium)
                        }
                        .buttonStyle(PressFade())
                    }
                } else {
                    sentence(L("The server for %@ couldn’t be found. Check the address for typos."), host: host)
                }
            case NSURLErrorCannotConnectToHost:
                if Self.isLocal(error.url) {
                    sentence(L("%@ refused the connection. Check that the development server is running."), host: host)
                } else {
                    sentence(L("%@ refused the connection. Try again in a moment."), host: host)
                }
            case NSURLErrorTimedOut:
                sentence(L("%@ didn’t respond in time. The site may be busy or your network may be slow."), host: host)
            default:
                Text(error.message)
            }
        }
    }

    /// Localized sentence with one `%@` for the host
    private var certificateReason: String {
        switch error.code {
        case NSURLErrorServerCertificateHasBadDate: L("The certificate for %@ has expired or isn’t valid yet. Passwords or card details you send to this site could be exposed.")
        case NSURLErrorServerCertificateUntrusted, NSURLErrorServerCertificateHasUnknownRoot: L("The certificate for %@ can’t be trusted. Passwords or card details you send to this site could be exposed.")
        case NSURLErrorClientCertificateRequired, NSURLErrorClientCertificateRejected: L("%@ requires a client certificate.")
        default: L("A secure connection to %@ couldn’t be made. Information you send to this site could be exposed.")
        }
    }

    /// Finds a site in history whose address differs by one or two characters (exmaple.com → example.com)
    private var suggestion: URL? {
        guard let url = error.url, let host = url.host()?.lowercased() else { return nil }
        var best: (URL, Int)?
        var seen = Set<String>()
        for v in browser.searchHistory("", limit: 2000) {
            guard let h = v.url.host()?.lowercased(), h != host, seen.insert(h).inserted else { continue }
            let d = Self.distance(h, host)
            if d <= 2, d < (best?.1 ?? .max) {
                var c = URLComponents(url: url, resolvingAgainstBaseURL: false)
                c?.host = h
                c?.scheme = v.url.scheme
                if let u = c?.url { best = (u, d) }
            }
        }
        return best?.0
    }

    private func retry() {
        if let u = error.url ?? tab.url { browser.load(tab, url: u) }
    }

    private func back() {
        tab.loadError = nil
        tab.webView?.goBack()
    }

    private func showCertificate() {
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow else { return }
        SFCertificatePanel.shared().beginSheet(for: window, modalDelegate: nil, didEnd: nil, contextInfo: nil,
                                               certificates: error.certificates, showGroup: true)
    }

    static func displayHost(_ url: URL) -> String {
        guard let h = url.host() else { return url.absoluteString }
        if let p = url.port { return "\(h):\(p)" }
        return h
    }

    static func isLocal(_ url: URL?) -> Bool {
        guard let h = url?.host() else { return false }
        return h == "localhost" || h.hasPrefix("127.") || h == "0.0.0.0" || h == "::1" || h.hasSuffix(".local")
    }

    /// Edit distance (insert, delete, substitute, swap adjacent characters)
    static func distance(_ a: String, _ b: String) -> Int {
        let a = Array(a), b = Array(b)
        if abs(a.count - b.count) > 2 { return 3 }
        var d = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in 0...a.count { d[i][0] = i }
        for j in 0...b.count { d[0][j] = j }
        for i in stride(from: 1, through: a.count, by: 1) {
            for j in stride(from: 1, through: b.count, by: 1) {
                let cost = a[i - 1] == b[j - 1] ? 0 : 1
                d[i][j] = min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] { d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1) }
            }
        }
        return d[a.count][b.count]
    }
}

/// Shown when the web content process exits repeatedly in a short time, so the page is not reloaded automatically
struct CrashPage: View {
    let tab: Tab
    @Environment(Browser.self) private var browser

    var body: some View {
        let host = tab.url?.host() ?? L("This page")
        SystemPage(symbol: "exclamationmark.triangle", title: L("The web page quit unexpectedly"), description: {
            sentence(L("%@ quit twice in a short time, so it wasn’t reloaded automatically. Anything you were typing may not be recovered."), host: host)
        }, code: L("WebContent process terminated")) {
            Button { browser.reload(tab) } label: { Label(L("Reload Page"), systemImage: "arrow.clockwise") }
                .buttonStyle(DeckButton(kind: .primary, height: 32))
            SheetButton(title: L("Close Tab")) { browser.close(tab) }
        }
    }
}

/// Picks the Korean particle that follows a Latin-script address, based on whether the spoken ending of the address
/// has a final consonant (example.com takes eul, photos.example.dev takes reul, localhost:3000 takes i).
enum Korean {
    /// Particle markers a Korean translation may put right after `%@`, written "A(B)": A after a final consonant, B otherwise.
    /// The eu-ro(ro) marker also uses the vowel form ro after a final rieul.
    /// Hangul is escaped to keep the source ASCII: eu-ro(ro), eul(reul), i(ga), gwa(wa).
    private static let markers: [(marker: String, withFinal: String, withoutFinal: String, rieul: String?)] = [
        ("\u{C73C}\u{B85C}(\u{B85C})", "\u{C73C}\u{B85C}", "\u{B85C}", "\u{B85C}"),
        ("\u{C744}(\u{B97C})", "\u{C744}", "\u{B97C}", nil),
        ("\u{C774}(\u{AC00})", "\u{C774}", "\u{AC00}", nil),
        ("\u{ACFC}(\u{C640})", "\u{ACFC}", "\u{C640}", nil),
    ]

    /// Replaces a particle marker at the start of `text` with the particle that fits `word`. English text has no markers and passes through unchanged.
    static func resolveParticle(after word: String, in text: String) -> String {
        for m in markers where text.hasPrefix(m.marker) {
            return josa(word, m.withFinal, m.withoutFinal, rieul: m.rieul) + text.dropFirst(m.marker.count)
        }
        return text
    }

    static func josa(_ word: String, _ withFinal: String, _ withoutFinal: String, rieul: String? = nil) -> String {
        switch final(word) {
        case .none: withoutFinal
        case .rieul: rieul ?? withFinal
        case .other: withFinal
        }
    }

    private enum Final { case none, rieul, other }

    private static let words: [String: Final] = [
        "com": .other, "net": .other, "org": .none, "dev": .none, "io": .none, "app": .other, "kr": .rieul, "co": .none,
        "ai": .none, "me": .none, "local": .rieul, "localhost": .none, "us": .none, "jp": .none, "cn": .other, "info": .none,
        "site": .none, "page": .none, "so": .none, "tv": .none, "xyz": .none, "edu": .none, "gov": .none,
    ]

    private static func final(_ word: String) -> Final {
        let w = word.lowercased()
        let tail = String(w.split(whereSeparator: { $0 == "." || $0 == "/" }).last ?? Substring(w))
        if let c = tail.last, let s = c.unicodeScalars.first, (0xAC00...0xD7A3).contains(s.value) {
            let jong = (s.value - 0xAC00) % 28
            return jong == 0 ? .none : jong == 8 ? .rieul : .other
        }
        if let c = tail.last, c.isNumber {
            // Korean digit names: yeong il i sam sa o yuk chil pal gu
            return ["0": .other, "1": .rieul, "2": .none, "3": .other, "4": .none, "5": .none, "6": .other, "7": .rieul, "8": .rieul, "9": .none][c] ?? .none
        }
        if let f = words[tail] { return f }
        // Read as letter names: only L, M, N and R end in a final consonant
        switch tail.last {
        case "l", "r": return .rieul
        case "m", "n": return .other
        default: return .none
        }
    }
}
