import AppKit
import SwiftUI
import WebKit

// Transient overlays on the web page: toasts, zoom HUD, full-screen hint, find bar. Plus the status indicators at the right of the address bar.

/// Background for small floating bars (toast, find bar, zoom HUD)
private struct FloatingBar: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: DeckToken.rMd, style: .continuous).fill(Color.deck.bgRaised))
            .deckShadow(DeckShadow.level1, cornerRadius: DeckToken.rMd)
    }
}

extension View {
    fileprivate func floatingBar() -> some View { modifier(FloatingBar()) }
}

// MARK: Toast

struct ToastView: View {
    let item: ToastItem
    @Environment(Browser.self) private var browser

    var body: some View {
        HStack(spacing: 10) {
            icon.font(.system(size: 14, weight: .semibold))
            (item.emphasis.map { Text($0).fontWeight(.medium) + Text(" ") } ?? Text(""))
                .foregroundColor(Color.deck.textPrimary)
            + Text(item.text).foregroundColor(Color.deck.textPrimary)
            if let title = item.actionTitle, let action = item.action {
                Button(title) { browser.toast = nil; action() }
                    .buttonStyle(ToastActionStyle())
                    .padding(.leading, 6)
            }
        }
        .deckText(DeckType.body)
        .lineLimit(1)
        .padding(.leading, 12)
        .padding(.trailing, item.actionTitle == nil ? 14 : 8)
        .padding(.vertical, 8)
        .frame(minHeight: 40)
        .floatingBar()
        .onHover { browser.holdToast($0) }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var icon: some View {
        switch item.icon {
        case .success: Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.deck.success)
        case .failure: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Color.deck.danger)
        case .closed: Image(systemName: "xmark").foregroundStyle(Color.deck.textSecondary)
        case .link: Image(systemName: "link").foregroundStyle(Color.deck.textSecondary)
        case .star: Image(systemName: "star.fill").foregroundStyle(Color.deck.primaryText)
        case .info: Image(systemName: "info.circle").foregroundStyle(Color.deck.textSecondary)
        }
    }
}

/// Action button inside a toast: accent-colored text, no background
private struct ToastActionStyle: ButtonStyle {
    @State private var hover = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .deckText(DeckType.small, weight: 600)
            .foregroundStyle(Color.deck.primaryText)
            .padding(.horizontal, DeckToken.s2_5)
            .frame(height: DeckToken.btnHeightSm)
            .background(RoundedRectangle(cornerRadius: DeckToken.btnRadius, style: .continuous)
                .fill(configuration.isPressed ? Color.deck.bgPressed : hover ? Color.deck.bgHover : .clear))
            .onHover { hover = $0 }
            .contentShape(Rectangle())
    }
}

// MARK: Zoom HUD

struct ZoomHUD: View {
    let tab: Tab
    @Environment(Browser.self) private var browser
    var body: some View {
        HStack(spacing: 2) {
            IconButton(symbol: "minus", size: 26, iconSize: 13, tint: .deck.textPrimary, help: L("Zoom Out (⌘-)")) { browser.zoom(tab, by: -1) }
            Text("\(Int((tab.zoom * 100).rounded()))%").deckText(DeckType.bodyStrong).monospacedDigit()
                .foregroundStyle(Color.deck.textPrimary).frame(minWidth: 52)
            IconButton(symbol: "plus", size: 26, iconSize: 13, tint: .deck.textPrimary, help: L("Zoom In (⌘=)")) { browser.zoom(tab, by: 1) }
            Rectangle().fill(Color.deck.borderSubtle).frame(width: 1, height: 16).padding(.horizontal, 4)
            Button(L("Reset")) { browser.zoom(tab, by: 0) }.buttonStyle(DeckButton(kind: .ghost, height: DeckToken.btnHeightSm))
        }
        .padding(4)
        .floatingBar()
        .onHover { if $0 { browser.holdZoomHUD() } }
    }
}

// MARK: Full-screen hint

/// When a web page enters full screen, briefly shows an 'esc' hint at the top of the screen.
/// WebKit draws full screen in a separate window, so this uses a panel floating above it.
@MainActor
enum FullscreenHint {
    private static var panel: NSPanel?
    private static var hideWork: DispatchWorkItem?

    static func show(near webView: WKWebView) {
        // Pick the screen once the full-screen window has settled
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            MainActor.assumeIsolated { present(on: webView.window?.screen ?? NSScreen.main) }
        }
    }

    private static func present(on screen: NSScreen?) {
        guard let screen else { return }
        let host = NSHostingView(rootView: HintView().environment(\.colorScheme, .dark))
        let size = host.fittingSize
        let p = panel ?? {
            let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.level = .screenSaver
            p.ignoresMouseEvents = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
            panel = p
            return p
        }()
        p.contentView = host
        let f = screen.frame
        p.setFrame(NSRect(x: f.midX - size.width / 2, y: f.maxY - size.height - 24, width: size.width, height: size.height), display: true)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.18; p.animator().alphaValue = 1 }
        hideWork?.cancel()
        let w = DispatchWorkItem {
            MainActor.assumeIsolated {
                NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; p.animator().alphaValue = 0 }, completionHandler: {
                    MainActor.assumeIsolated { p.orderOut(nil) }
                })
            }
        }
        hideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: w)
    }

    private struct HintView: View {
        var body: some View {
            // The localized sentence has one %@ where the esc key badge goes
            let parts = L("Press %@ to exit full screen").components(separatedBy: "%@").map { $0.trimmingCharacters(in: .whitespaces) }
            HStack(spacing: 8) {
                if let before = parts.first, !before.isEmpty {
                    Text(before).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary)
                }
                Text("esc").deckText(DeckType.caption, weight: 600).foregroundStyle(Color.deck.textPrimary)
                    .padding(.horizontal, 6).frame(minWidth: 20, minHeight: 20)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.deck.bgField))
                if parts.count > 1, !parts[1].isEmpty {
                    Text(parts[1]).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .floatingBar()
            .padding(24) // keep the shadow from being clipped
        }
    }
}

// MARK: Find bar

/// Find in page (⌘F)
struct FindBar: View {
    let tab: Tab
    @Environment(Browser.self) private var browser
    @State private var query = ""
    @State private var total = 0
    @State private var index = 0
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 2) {
            HStack(spacing: DeckToken.s2) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.deck.textTertiary)
                TextField(L("Find in Page"), text: $query)
                    .textFieldStyle(.plain).deckText(DeckType.body).focused($focused)
                    .onSubmit { step(NSEvent.modifierFlags.contains(.shift) ? -1 : 1) }
                    .onKeyPress(.escape) { close(); return .handled }
                    .onChange(of: query) { search() }
                Text(query.isEmpty ? "" : "\(total == 0 ? 0 : index + 1) / \(total)")
                    .deckText(DeckType.caption).monospacedDigit()
                    .foregroundStyle(total == 0 && !query.isEmpty ? Color.deck.danger : Color.deck.textTertiary)
            }
            .padding(.horizontal, 10)
            .frame(width: 220, height: 28)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.deck.bgField))
            .padding(.trailing, 4)
            IconButton(symbol: "chevron.up", size: 26, iconSize: 13, disabled: total == 0, help: L("Previous (⇧↩)")) { step(-1) }
            IconButton(symbol: "chevron.down", size: 26, iconSize: 13, disabled: total == 0, help: L("Next (↩)")) { step(1) }
            IconButton(symbol: "xmark", size: 26, iconSize: 13, help: L("Close (esc)")) { close() }
        }
        .padding(4)
        .floatingBar()
        .onAppear { focused = true }
    }

    private func search() {
        index = 0
        guard !query.isEmpty, let wv = tab.webView else { total = 0; return }
        wv.callAsyncJavaScript("return __deck.count(q).count", arguments: ["q": query], in: nil, in: AgentScript.world) { r in
            MainActor.assumeIsolated { if case .success(let v) = r { total = (v as? Int) ?? 0 } }
        }
        step(0)
    }

    private func step(_ d: Int) {
        guard !query.isEmpty, let wv = tab.webView else { return }
        let cfg = WKFindConfiguration()
        cfg.backwards = d < 0
        cfg.wraps = true
        cfg.caseSensitive = false
        if d != 0, total > 0 { index = (index + d + total) % total }
        wv.find(query, configuration: cfg) { _ in }
    }

    private func close() {
        browser.findVisible = false
        tab.webView?.evaluateJavaScript("window.getSelection().removeAllRanges()")
    }
}

// MARK: Address bar indicators

/// Status indicators at the right of the address bar: camera/mic in use, save-password offer, notification request, blocked pop-ups, zoom level
struct AddressIndicators: View {
    let tab: Tab
    @Environment(Browser.self) private var browser

    var body: some View {
        HStack(spacing: 4) {
            if tab.usesCamera || tab.usesMicrophone {
                chip(tab.usesCamera ? "video.fill" : "mic.fill", tint: .deck.danger, help: tab.usesCamera ? L("Camera in Use") : L("Microphone in Use"), popover: .siteInfo)
            }
            if tab.passwordOffer != nil { chip("key", help: L("Save Password"), popover: .password) }
            if tab.notificationRequest != nil { chip("bell", help: L("Notification Permission Request"), popover: .notification) }
            if !tab.blockedPopups.isEmpty { chip("macwindow.badge.plus", label: "\(tab.blockedPopups.count)", help: L("Blocked Pop-ups"), popover: .popups) }
            if abs(tab.zoom - 1) > 0.001 {
                Button { browser.showZoomHUD(tab) } label: {
                    Text("\(Int((tab.zoom * 100).rounded()))%").deckText(DeckType.caption).monospacedDigit()
                        .foregroundStyle(Color.deck.textSecondary).padding(.horizontal, 6).frame(height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressFade())
                .help(L("Zoom Level"))
            }
        }
    }

    private func chip(_ symbol: String, label: String? = nil, tint: Color = .deck.textSecondary, help: String, popover: AddressPopover) -> some View {
        let on = browser.addressPopover == popover
        return Button { browser.addressPopover = on ? nil : popover } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
                if let label { Text(label).deckText(DeckType.caption) }
            }
            .foregroundStyle(on && tint != .deck.danger ? Color.deck.textPrimary : tint)
            .padding(.horizontal, 6).frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(on ? Color.deck.bgPressed : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .help(help)
        .accessibilityLabel(help)
    }
}
