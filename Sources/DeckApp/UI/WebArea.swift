import AppKit
import SwiftUI
import WebKit

/// The web page card on the right: web view + system pages + find bar + dialogs + agent indicator
struct WebArea: View {
    @Environment(Browser.self) private var browser

    var body: some View {
        let tab = browser.activeTab
        let signature = browser.tabs.map { "\($0.id):\($0.isSleeping):\($0.webView == nil)" }.joined(separator: ",") + "|\(browser.activeID ?? 0)"
        let shape = RoundedRectangle(cornerRadius: DeckToken.pageRadius, style: .continuous)
        let covered = tab?.isBlank != false || tab?.loadError != nil || tab?.crashed == true
        ZStack(alignment: .topLeading) {
            Color.deck.bgSurface
            WebContainer(browser: browser, signature: signature)
                .opacity(covered ? 0 : 1)
            if let tab, tab.isSettings { SettingsPage() } else if let tab, tab.isBlank { NewTabPage() } else if let tab, tab.isSleeping { SleepingPage(tab: tab) }
            if let tab, tab.crashed { CrashPage(tab: tab) }
            else if let tab, let err = tab.loadError { ErrorPage(tab: tab, error: err) }
            if let tab, let m = tab.autofill, tab.pendingDialog == nil {
                AutofillMenuView(tab: tab, menu: m).offset(x: m.field.minX, y: m.field.maxY + 4)
            }
            if let tab, let d = tab.pendingDialog { DialogSheet(tab: tab, dialog: d).id(d.id) }
        }
        .overlay(alignment: .topTrailing) { if browser.findVisible, let tab, tab.webView != nil { FindBar(tab: tab).padding(10) } }
        .overlay(alignment: .top) {
            if let tab, browser.zoomHUD == tab.id, tab.pendingDialog == nil {
                ZoomHUD(tab: tab).padding(.top, 12).transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) {
            if let t = browser.toast { ToastView(item: t).padding(.bottom, 20).transition(.opacity.combined(with: .offset(y: 8))) }
        }
        .clipShape(shape)
        .overlay { if tab?.agentActivity != nil { AgentGlow(cornerRadius: DeckToken.pageRadius) } }
        .deckShadow(DeckShadow.xs, cornerRadius: DeckToken.pageRadius)
        .animation(DeckToken.ease.animation(DeckToken.durBase), value: browser.toast)
        .animation(DeckToken.ease.animation(DeckToken.durFast), value: browser.zoomHUD)
    }
}

/// Yellow border and inner glow on a page an agent is driving
struct AgentGlow: View {
    let cornerRadius: CGFloat
    @State private var on = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape.stroke(Color.deck.agentGlow, lineWidth: 24).blur(radius: 12).clipShape(shape)
                .opacity(on ? 1 : 0.55)
                .animation(.easeInOut(duration: DeckToken.durPulse).repeatForever(autoreverses: true), value: on)
            shape.strokeBorder(Color.deck.agentEdge, lineWidth: 1.5)
        }
        .allowsHitTesting(false)
        .onAppear { on = true }
    }
}

/// The tab being viewed while it sleeps (Sleep Tab, Sleep All Tabs): the new tab page's clock and bookmarks with a sleep note.
/// Clicking anywhere but a bookmark wakes it.
struct SleepingPage: View {
    let tab: Tab
    @Environment(Browser.self) private var browser

    var body: some View {
        VStack(spacing: 0) {
            ClockFace()
            Label(L("This tab is asleep") + " · " + L("Click to wake it"), systemImage: "moon")
                .deckText(DeckType.small)
                .foregroundStyle(Color.deck.textTertiary)
                .padding(.top, DeckToken.s4)
            BookmarkDock()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { browser.wake(tab) }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: L("Wake")) { browser.wake(tab) }
    }
}

/// New tab page. Type an address or search term right away; the suggestion list appears below.
/// Empty new tab page: a large time and date, with a bar of bookmark icons below.
/// Only the toolbar address bar takes input; Browser.activate gives that address bar focus.
struct NewTabPage: View {
    @Environment(Browser.self) private var browser

    var body: some View {
        VStack(spacing: 0) {
            ClockFace()
            if browser.activeTab?.isSecret == true {
                Label(L("Private Tab · Cookies and history aren’t saved"), systemImage: "eye.slash")
                    .deckText(DeckType.small)
                    .foregroundStyle(Color.deck.textTertiary)
                    .padding(.top, DeckToken.s4)
            }
            BookmarkDock()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Large time and date, shared by the new tab page and the sleeping page
private struct ClockFace: View {
    private static let time: DateFormatter = {          // 21:40
        let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = "HH:mm"; return d
    }()
    /// Month, day and weekday in the app's UI language ("Tuesday, December 2")
    private static let day: DateFormatter = {
        let d = DateFormatter()
        d.locale = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
        d.setLocalizedDateFormatFromTemplate("MMMMdEEEE")
        return d
    }()

    var body: some View {
        TimelineView(.everyMinute) { ctx in
            VStack(spacing: DeckToken.s2_5) {
                Text(Self.time.string(from: ctx.date))
                    .deckText(DeckType.clock)
                    .monospacedDigit()
                    .foregroundStyle(Color.deck.textPrimary)
                Text(Self.day.string(from: ctx.date))
                    .deckText(DeckType.title, weight: 500)
                    .foregroundStyle(Color.deck.textSecondary)
            }
        }
    }
}

/// Bar of bookmark icons under the clock. Hidden when there are no bookmarks.
private struct BookmarkDock: View {
    @Environment(Browser.self) private var browser

    var body: some View {
        if !browser.bookmarks.isEmpty {
            HStack(spacing: DeckToken.s0_5) {
                ForEach(browser.bookmarks.prefix(10)) { b in BookmarkDockItem(bookmark: b) }
            }
            .padding(DeckToken.s1_5)
            .background(RoundedRectangle(cornerRadius: DeckToken.rLg, style: .continuous).fill(Color.deck.bgField))
            .padding(.top, DeckToken.s10)
        }
    }
}

/// One icon in the new tab bookmark bar. The name is shown as a tooltip.
private struct BookmarkDockItem: View {
    let bookmark: Bookmark
    @Environment(Browser.self) private var browser
    @State private var hover = false

    var body: some View {
        Button {
            // Clicked from a private new tab, open it in that private tab
            if let t = browser.activeTab, t.isSecret, t.isBlank { browser.load(t, url: bookmark.url) } else { browser.open(bookmark) }
        } label: {
            Favicon(url: bookmark.faviconURL)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(hover ? Color.deck.bgPressed : .clear))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .onHover { hover = $0 }
        .help(bookmark.title)
    }
}
