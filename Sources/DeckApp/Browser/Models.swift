import AppKit
import Observation
import WebKit

/// Where a tab stores cookies and logins
enum TabStorage {
    /// WebKit's default store. This is where the user's logins live.
    case main
    /// Temporary store shared by all private tabs. Goes away when the last private tab closes.
    case secret
    /// Temporary store used only by one headless tab (and the popups it opened). Goes away when all of those tabs close.
    case isolated(WKWebsiteDataStore)
}

/// A single tab. When webView is nil the tab is asleep (only URL, title and history state are kept).
@MainActor @Observable
final class Tab: Identifiable {
    let id: Int
    let storage: TabStorage
    /// Agent-only tab. Not shown in the sidebar; runs in a hidden off-screen window.
    let isHeadless: Bool
    /// Shows Deck's settings instead of a web page. Ends when an address is opened in the tab.
    var isSettings: Bool
    var url: URL?
    var title: String
    var faviconURL: URL?
    var isLoading = false
    var progress: Double = 0
    var canGoBack = false
    var canGoForward = false
    var isSecure = true
    var isSleeping: Bool
    /// The user set this tab to Keep Awake. Cleared when the user puts it to sleep manually.
    var keepAwake = false
    /// Last time the tab was on screen. Also updated when leaving the current tab.
    var lastActive = Date()
    /// Last time a CLI command touched this tab
    @ObservationIgnored var lastAgent = Date.distantPast
    /// For a popup opened via window.open, the ID of the tab that opened it. The two tabs message each other, as with login popups.
    @ObservationIgnored var openerID: Int?
    var loadError: LoadError?
    var zoom: Double = 1

    /// Text shown while an agent is acting on the tab, e.g. "click · @e12"
    var agentActivity: String?
    var agentName: String?
    @ObservationIgnored var agentUntil = Date.distantPast

    /// The sheet shown right now (dialog, permission, login). The next ones wait in dialogQueue.
    private(set) var pendingDialog: PendingDialog?
    @ObservationIgnored private var dialogQueue: [PendingDialog] = []
    /// Number of JS dialogs the current page has shown. From the second one on, 'stop showing' is offered.
    @ObservationIgnored var dialogsThisPage = 0
    /// The user chose 'stop showing dialogs from this page'. Cleared when a new page loads.
    @ObservationIgnored var suppressDialogs = false
    /// Number of files the current page has downloaded, and whether multiple downloads are allowed
    @ObservationIgnored var downloadsThisPage = 0
    @ObservationIgnored var multipleDownloadsAllowed = false

    // Quiet requests shown in the address bar
    var blockedPopups: [URL] = []
    var notificationRequest: NotificationRequest?
    var passwordOffer: PasswordOffer?
    var autofill: AutofillMenu?

    // Tab status indicators
    var isPlayingAudio = false
    var isMuted = false
    var usesCamera = false
    var usesMicrophone = false
    /// The web content process crashed repeatedly in a short time, so the tab stopped instead of reloading
    var crashed = false
    @ObservationIgnored var crashTimes: [Date] = []
    /// Waiting for the beforeunload result after the user pressed close
    @ObservationIgnored var closeRequested = false
    @ObservationIgnored var closeToast = true
    /// Files preloaded by `deck upload`. Used for the next file chooser request.
    @ObservationIgnored var pendingUploads: [URL]?

    @ObservationIgnored var webView: WKWebView?
    @ObservationIgnored var controller: WebController?
    /// Back/forward list and scroll state saved just before sleep
    @ObservationIgnored var savedState: Any?
    /// Last file downloaded by a headless tab
    @ObservationIgnored var lastDownload: URL?

    init(id: Int, url: URL?, title: String, faviconURL: URL? = nil, sleeping: Bool, storage: TabStorage = .main, headless: Bool = false, settings: Bool = false) {
        self.id = id
        self.storage = storage
        self.isHeadless = headless
        self.isSettings = settings
        self.url = url
        self.title = title
        self.faviconURL = faviconURL
        self.isSleeping = sleeping
    }

    /// Presents a sheet. If one is already shown, waits its turn.
    func present(_ d: PendingDialog) {
        if pendingDialog == nil { pendingDialog = d } else { dialogQueue.append(d) }
    }

    /// Answers the current sheet and moves on to the next one
    func answer(_ a: PendingDialog.Answer) {
        guard let d = pendingDialog else { return }
        pendingDialog = dialogQueue.isEmpty ? nil : dialogQueue.removeFirst()
        d.finish(a)
    }

    /// Withdraws matching sheets without an answer (treated as declined). Used, for example, when an unresponsive sheet goes away because the page responded again.
    func withdrawDialogs(where match: (PendingDialog) -> Bool, answer: PendingDialog.Answer = .init(accept: false)) {
        let gone = dialogQueue.filter(match)
        dialogQueue.removeAll(where: match)
        gone.forEach { $0.finish(answer) }
        if let d = pendingDialog, match(d) {
            pendingDialog = dialogQueue.isEmpty ? nil : dialogQueue.removeFirst()
            d.finish(answer)
        }
    }

    /// Declines all remaining requests when the tab closes or its web view goes away
    func cancelRequests() {
        withdrawDialogs(where: { _ in true })
        notificationRequest?.finish(false)
        notificationRequest = nil
        autofill = nil
    }

    /// Clears per-page state when a new page starts loading
    func resetPageState() {
        dialogsThisPage = 0
        suppressDialogs = false
        downloadsThisPage = 0
        multipleDownloadsAllowed = false
        blockedPopups = []
        autofill = nil
        notificationRequest?.finish(false)
        notificationRequest = nil
    }

    var isBlank: Bool { url == nil }
    /// A blank tab the user opened (⌘T, +). A window a page opened already has a web view, so it is excluded even before its URL arrives.
    var isEmptyNewTab: Bool { url == nil && webView == nil && !isSettings }
    var isSecret: Bool { if case .secret = storage { return true }; return false }
    /// Tabs kept in the session, history and closed-tab list. Private and headless tabs are not kept.
    var isRecorded: Bool { !isHeadless && !isSecret }
    var displayTitle: String {
        if isSettings { return "Settings" }
        if !title.isEmpty { return title }
        return url?.host() ?? "New Tab"
    }

    /// `displayTitle` for the app window. Only the empty-tab fallback is localized; CLI output keeps English.
    var localizedTitle: String {
        if isSettings { return L("Settings") }
        return title.isEmpty && url?.host() == nil ? L("New Tab") : displayTitle
    }
}

/// Why a tab is awake. Shown in the sidebar's memory popover.
enum AwakeReason {
    case viewing, dialog, capture, audio, keepAwake, popup, agent, loading
    /// Left only moments ago
    case recent(secondsLeft: Int)

    var text: String {
        switch self {
        case .viewing: L("Viewing")
        case .dialog: L("A dialog is waiting for a response")
        case .capture: L("Using the camera or microphone")
        case .audio: L("Playing audio")
        case .keepAwake: L("Keep Awake")
        case .popup: L("Connected to the tab you’re viewing")
        case .agent: L("Used by an agent")
        case .loading: L("Loading")
        case .recent(let s): s < 60 ? L("Sleeps in %d s", s) : L("Sleeps in %d min", (s + 59) / 60)
        }
    }
}

/// One awake tab and the memory of its web process
struct TabMemory: Identifiable {
    let tab: Tab
    /// nil until the process has been measured
    let bytes: UInt64?
    /// Uses the same process as the tab listed before it
    let shared: Bool
    var id: Int { tab.id }
}

struct LoadError: Equatable {
    let url: URL?
    let code: Int
    let domain: String
    let message: String
    /// For certificate errors, the certificates the server sent (shown in the details)
    var certificates: [SecCertificate] = []

    var isCertificate: Bool { (-1206 ... -1200).contains(code) || code == NSURLErrorSecureConnectionFailed }
}

/// Something a web page or site asks the user. Shown as a sheet covering the page area; can also be answered with the CLI `deck dialog`.
/// Only one is shown per tab at a time; the rest wait their turn (`Tab.present`).
@MainActor
final class PendingDialog: Identifiable {
    enum Kind: String {
        case alert, confirm, prompt
        /// Leaving a page with unsaved content (beforeunload)
        case leave = "beforeunload"
        /// HTTP basic authentication
        case login
        case camera, microphone
        case cameraAndMicrophone = "camera+microphone"
        case screen, location
        /// Addresses for other apps, such as zoommtg: and slack:
        case externalApp = "external-app"
        /// When the same page tries to download multiple files
        case downloads
        /// When the web page is unresponsive. accept reloads, dismiss keeps waiting
        case unresponsive

        /// Requests whose decision can be remembered per site
        var rememberable: Bool { [.camera, .microphone, .cameraAndMicrophone, .location, .externalApp].contains(self) }
        var isPermission: Bool { [.camera, .microphone, .cameraAndMicrophone, .screen, .location].contains(self) }
    }

    struct Answer {
        var accept: Bool
        /// prompt input
        var text: String? = nil
        /// login account
        var user: String? = nil
        var password: String? = nil
        /// Remember for this site
        var remember = false
        /// Stop showing dialogs from this page
        var suppress = false
    }

    let id = UUID()
    let kind: Kind
    /// The message passed by the web page. For other kinds, a one-line description shown in the CLI.
    let message: String
    let defaultText: String
    /// The requesting site (host). "this page" when the tab has no host; the CLI prints it as is.
    let origin: String
    /// `origin` for the app window, with the no-host fallback localized
    var localizedOrigin: String { origin == "this page" ? L("this page") : origin }
    /// Extra info added to the sheet, such as an external app name or a download file name
    var detail = ""
    var appIcon: NSImage?
    /// If this is the second or later dialog from the same page, offers the 'stop showing' option
    var canSuppress = false
    /// Login request received over an unencrypted connection
    var insecure = false
    private var completion: ((Answer) -> Void)?

    init(kind: Kind, message: String, defaultText: String = "", origin: String, completion: @escaping (Answer) -> Void) {
        self.kind = kind
        self.message = message
        self.defaultText = defaultText
        self.origin = origin
        self.completion = completion
    }

    convenience init(kind: Kind, message: String, defaultText: String = "", origin: String, completion: @escaping (Bool, String?) -> Void) {
        self.init(kind: kind, message: message, defaultText: defaultText, origin: origin) { (a: Answer) in completion(a.accept, a.text) }
    }

    /// Responds only once. Usually called through `Tab.answer` (since it must move on to the next dialog).
    func finish(_ answer: Answer) {
        completion?(answer)
        completion = nil
    }

    func finish(accept: Bool, text: String? = nil) { finish(Answer(accept: accept, text: text)) }
}

/// Notification permission request asked quietly from the bell icon in the address bar
@MainActor
final class NotificationRequest {
    let origin: String
    private var completion: ((Bool) -> Void)?
    init(origin: String, completion: @escaping (Bool) -> Void) { self.origin = origin; self.completion = completion }
    func finish(_ allow: Bool) { completion?(allow); completion = nil }
}

/// Offer to save a password, asked from the key icon in the address bar after a login form is submitted
struct PasswordOffer: Equatable {
    let host: String
    let user: String
    let password: String
    /// The same account is already saved and only the password changed
    let isUpdate: Bool
}

/// List of saved accounts shown below a login field
struct AutofillMenu: Equatable {
    let host: String
    let accounts: [String]
    /// Position of the input field in web view coordinates (pt)
    let field: CGRect
    var selection = 0
}

/// Notice shown briefly at the bottom of the web page. May carry one action button.
@MainActor
struct ToastItem: Identifiable, Equatable {
    enum Icon { case success, failure, closed, link, star, info }
    let id = UUID()
    var icon: Icon
    /// Leading part shown in bold (file name, etc.)
    var emphasis: String? = nil
    var text: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    nonisolated static func == (a: ToastItem, b: ToastItem) -> Bool { a.id == b.id }
}

/// Popover opened from the address bar
enum AddressPopover: Equatable {
    case siteInfo, password, notification, popups
}

struct Bookmark: Codable, Identifiable, Equatable {
    var id: Int
    var title: String
    var url: URL
    var faviconURL: URL?
}

struct Visit: Codable {
    var url: URL
    var title: String
    var date: Date
}

/// One site, the unit of address bar autocomplete (host and port)
struct Site {
    /// Host with the port appended (www.naver.com, 127.0.0.1:8765)
    let name: String
    /// The site's home page
    let url: URL

    init?(_ page: URL) {
        guard let scheme = page.scheme, scheme.hasPrefix("http"), let host = page.host()?.lowercased(), !host.isEmpty else { return nil }
        name = page.port.map { "\(host):\($0)" } ?? host
        guard let url = URL(string: "\(scheme)://\(name)/") else { return nil }
        self.url = url
    }

    var shortName: String { name.hasPrefix("www.") ? String(name.dropFirst(4)) : name }
    var isLogin: Bool { ["accounts", "auth", "login", "nid", "signin", "sso"].contains(name.prefix { $0 != "." }) }
}

@MainActor @Observable
final class DownloadItem: Identifiable {
    enum State: Equatable { case running, done, failed(String) }
    let id = UUID()
    var filename: String
    var destination: URL?
    var state: State = .running
    var fraction: Double = 0
    var receivedBytes: Int64 = 0
    var totalBytes: Int64 = 0
    @ObservationIgnored var download: WKDownload?
    /// URL to download again after a failure
    @ObservationIgnored var sourceURL: URL?
    @ObservationIgnored var observation: NSKeyValueObservation?

    /// The headless tab that downloaded this file, if any. Such files go to a temporary folder instead of the sidebar downloads list.
    @ObservationIgnored weak var headlessTab: Tab?

    init(filename: String) { self.filename = filename }
}
