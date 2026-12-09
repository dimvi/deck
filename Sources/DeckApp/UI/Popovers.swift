import AppKit
import SwiftUI
import WebKit

// Popovers opened from the address bar (site info, save password, notification permission, blocked popups) and the autofill list below login fields.

/// Popover card: raised background and shadow
struct PopoverCard<Content: View>: View {
    var width: CGFloat = 340
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(DeckToken.popoverPad)
            .frame(width: width, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: DeckToken.popoverRadius, style: .continuous).fill(Color.deck.bgRaised))
            .overlay {
                if scheme == .dark {
                    RoundedRectangle(cornerRadius: DeckToken.popoverRadius, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.08), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
            .deckShadow(DeckShadow.level1, cornerRadius: DeckToken.popoverRadius)
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : -6)
            .onAppear { withAnimation(DeckToken.easeOut.animation(DeckToken.durBase)) { shown = true } }
            .accessibilityElement(children: .contain)
    }
}

private struct Divider1: View {
    var body: some View { Rectangle().fill(Color.deck.borderSubtle).frame(height: 1).padding(.vertical, 6).padding(.horizontal, 4) }
}

/// Icon tile with title and description (password, notifications)
private struct PopoverHeading: View {
    let symbol: String
    let title: String
    let detail: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.deck.textPrimary)
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(Color.deck.bgField))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).deckText(DeckType.bodyStrong).foregroundStyle(Color.deck.textPrimary).fixedSize(horizontal: false, vertical: true)
                Text(detail).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 1)
        }
    }
}

// MARK: Save password

struct PasswordPopover: View {
    let tab: Tab
    let offer: PasswordOffer
    @Environment(Browser.self) private var browser
    @State private var reveal = false

    var body: some View {
        PopoverCard {
            VStack(alignment: .leading, spacing: 0) {
                PopoverHeading(symbol: "key", title: offer.isUpdate ? L("Update password?") : L("Save password?"), detail: offer.host)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                    GridRow {
                        Text(L("Username")).deckText(DeckType.caption).foregroundStyle(Color.deck.textSecondary)
                        value(Text(offer.user.isEmpty ? L("(none)") : offer.user))
                    }
                    GridRow {
                        Text(L("Password")).deckText(DeckType.caption).foregroundStyle(Color.deck.textSecondary)
                        value(Text(reveal ? offer.password : String(repeating: "•", count: min(offer.password.count, 14))), trailing: {
                            IconButton(symbol: reveal ? "eye.slash" : "eye", size: 22, iconSize: 12, tint: .deck.textTertiary, help: reveal ? L("Hide") : L("Show")) { reveal.toggle() }
                        })
                    }
                }
                .padding(.top, 14)
                HStack(spacing: DeckToken.s2) {
                    Button(L("Never for This Site")) { browser.answerPasswordOffer(tab, save: false, never: true) }
                        .buttonStyle(DeckButton(kind: .ghost, height: DeckToken.btnHeightSm))
                    Spacer(minLength: 0)
                    SheetButton(title: L("Don't Save")) { browser.answerPasswordOffer(tab, save: false) }
                    SheetButton(title: offer.isUpdate ? L("Update") : L("Save"), kind: .primary) { browser.answerPasswordOffer(tab, save: true) }
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 14)
            }
            .padding(EdgeInsets(top: 6, leading: 6, bottom: 4, trailing: 6))
        }
    }

    private func value(_ t: Text, @ViewBuilder trailing: () -> some View = { EmptyView() }) -> some View {
        HStack(spacing: DeckToken.s2) {
            t.deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.leading, 10).padding(.trailing, 4)
        .frame(height: 30)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(Color.deck.bgField))
    }
}

// MARK: Notification permission

struct NotificationPopover: View {
    let tab: Tab
    @Environment(Browser.self) private var browser
    var body: some View {
        PopoverCard {
            VStack(alignment: .leading, spacing: 0) {
                PopoverHeading(symbol: "bell", title: L("This site wants to send notifications"), detail: L("If you allow it, notifications from this site appear in macOS Notification Center."))
                HStack(spacing: DeckToken.s2) {
                    Spacer(minLength: 0)
                    SheetButton(title: L("Block")) { browser.answerNotification(tab, allow: false) }
                    SheetButton(title: L("Allow"), kind: .primary) { browser.answerNotification(tab, allow: true) }
                }
                .padding(.top, 14)
            }
            .padding(EdgeInsets(top: 6, leading: 6, bottom: 4, trailing: 6))
        }
    }
}

// MARK: Blocked popups

struct PopupsPopover: View {
    let tab: Tab
    @Environment(Browser.self) private var browser

    var body: some View {
        let host = tab.url?.host() ?? ""
        let allowed = Binding(get: { browser.permissions.decision(.popups, host: host) == .allow },
                              set: { browser.setPermission(.popups, host: host, $0 ? .allow : .ask) })
        PopoverCard(width: 320) {
            Text(L("Blocked %d pop-ups", tab.blockedPopups.count)).deckText(DeckType.bodyStrong).foregroundStyle(Color.deck.textPrimary)
                .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 8)
            ForEach(tab.blockedPopups, id: \.self) { url in
                HStack(spacing: 10) {
                    Image(systemName: "arrow.up.forward.square").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.deck.textSecondary)
                    Text(Self.short(url)).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    Button(L("Open")) { browser.openBlockedPopup(tab, url) }.buttonStyle(DeckButton(kind: .secondary, height: DeckToken.btnHeightSm))
                }
                .padding(.leading, 10).padding(.trailing, 6)
                .frame(height: 36)
            }
            Divider1()
            DeckCheckbox(title: L("Always allow pop-ups from %@", SitePermissions.normalize(host)), isOn: allowed)
                .padding(.horizontal, 10).padding(.vertical, 8)
        }
    }

    static func short(_ u: URL) -> String {
        if u.absoluteString == "about:blank" { return L("Blank window") }
        var s = (u.host() ?? "") + u.path
        if let q = u.query { s += "?" + q }
        return s.isEmpty ? u.absoluteString : s
    }
}

// MARK: Site info

struct SiteInfoPopover: View {
    let tab: Tab
    @Environment(Browser.self) private var browser
    @State private var hasData: Bool?

    var body: some View {
        let host = tab.url?.host() ?? ""
        PopoverCard {
            HStack(spacing: 10) {
                Favicon(url: tab.faviconURL)
                VStack(alignment: .leading, spacing: 2) {
                    Text(SitePermissions.normalize(host).isEmpty ? (tab.url?.absoluteString ?? "") : host)
                        .deckText(DeckType.bodyStrong).foregroundStyle(Color.deck.textPrimary).lineLimit(1).truncationMode(.middle)
                    security
                }
            }
            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 8)
            Divider1()
            row("video", L("Camera"), key: .camera, live: tab.usesCamera)
            row("mic", L("Microphone"), key: .microphone, live: tab.usesMicrophone)
            row("location", L("Location"), key: .location)
            row("bell", L("Notifications"), key: .notifications)
            row("macwindow.badge.plus", L("Pop-ups"), key: .popups, choices: [.allow, .ask], labels: [.ask: L("Block")])
            row("arrow.down.to.line", L("Multiple file downloads"), key: .downloads)
            Divider1()
            HStack(spacing: 10) {
                Image(systemName: "externaldrive").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.deck.textSecondary).frame(width: 16)
                Text(L("Cookies and site data")).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary)
                Spacer(minLength: 0)
                if hasData == false { Text(L("None")).deckText(DeckType.caption).foregroundStyle(Color.deck.textTertiary) }
                Button(L("Clear")) { Task { await browser.clearSiteData(tab); hasData = false } }
                    .buttonStyle(DeckButton(kind: .ghost, height: DeckToken.btnHeightSm))
                    .disabled(hasData != true)
            }
            .padding(.leading, 10).padding(.trailing, 6)
            .frame(height: 34)
        }
        .task { hasData = !(await browser.siteDataRecords(tab)).isEmpty }
    }

    @ViewBuilder private var security: some View {
        let insecure = tab.url?.scheme == "http" && !ErrorPage.isLocal(tab.url)
        if tab.isSecret {
            label("eye.slash", L("Private tab · no history is kept"), Color.deck.secret)
        } else if insecure || !tab.isSecure {
            label("lock.open", L("Not secure"), Color.deck.danger)
        } else {
            label("lock", L("Secure connection"), Color.deck.success)
        }
    }

    private func label(_ symbol: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 9, weight: .semibold))
            Text(text).deckText(DeckType.caption)
        }
        .foregroundStyle(color)
    }

    private func row(_ symbol: String, _ title: String, key: PermissionKey, live: Bool = false,
                     choices: [PermissionDecision] = [.ask, .allow, .block], labels: [PermissionDecision: String] = [:]) -> some View {
        let host = tab.url?.host() ?? ""
        let current = browser.permissions.decision(key, host: host)
        return HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.deck.textSecondary).frame(width: 16)
            Text(title).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1)
            if live {
                HStack(spacing: 4) {
                    Circle().fill(Color.deck.danger).frame(width: 6, height: 6)
                    Text(L("In use")).deckText(DeckType.caption).foregroundStyle(Color.deck.danger)
                }
            }
            Spacer(minLength: 0)
            Menu {
                ForEach(choices, id: \.self) { c in
                    Button { browser.setPermission(key, host: host, c) } label: {
                        if c == current { Label(labels[c] ?? c.label, systemImage: "checkmark") } else { Text(labels[c] ?? c.label) }
                    }
                }
            } label: {
                HStack(spacing: 2) {
                    Text(labels[current] ?? current.label).deckText(DeckType.small)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Color.deck.textTertiary)
                }
                .foregroundStyle(Color.deck.textSecondary)
                .padding(.leading, 8).padding(.trailing, 4).frame(height: 24)
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(PressFade())
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel(L("%@ permission", title))
        }
        .padding(.leading, 10).padding(.trailing, 6)
        .frame(height: 34)
    }
}

// MARK: Autofill

/// Saved account list shown right below a login field. Arrow keys, Enter and Esc are received by the page's field and forwarded here.
struct AutofillMenuView: View {
    let tab: Tab
    let menu: AutofillMenu
    @Environment(Browser.self) private var browser

    var body: some View {
        PopoverCard(width: max(menu.field.width, 260)) {
            ForEach(Array(menu.accounts.enumerated()), id: \.offset) { i, account in
                Button { browser.fill(tab, user: account) } label: {
                    HStack(spacing: 10) {
                        Text(String(account.prefix(1)).uppercased()).deckText(DeckType.caption, weight: 600).foregroundStyle(Color.deck.textSecondary)
                            .frame(width: 28, height: 28).background(Circle().fill(Color.deck.bgField))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.isEmpty ? L("(no username)") : account).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1)
                            Text(SitePermissions.normalize(menu.host)).deckText(DeckType.caption).foregroundStyle(Color.deck.textTertiary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(i == menu.selection ? Color.deck.bgHighlight : .clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressFade())
                .accessibilityLabel(account.isEmpty ? L("No username") : account)
                .onHover { if $0 { tab.autofill?.selection = i } }
            }
            Divider1()
            Button { openKeychain() } label: {
                HStack(spacing: 10) {
                    Image(systemName: "key").font(.system(size: 13, weight: .medium)).frame(width: 28)
                    Text(L("Manage Passwords")).deckText(DeckType.body)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Color.deck.textSecondary)
                .padding(.horizontal, 10).frame(height: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressFade())
        }
    }

    private func openKeychain() {
        tab.autofill = nil
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.keychainaccess") {
            NSWorkspace.shared.openApplication(at: app, configuration: .init())
        }
    }
}

/// Drawn by RootView below the address bar for the current popover. Clicking outside closes it.
struct AddressPopoverLayer: View {
    let field: CGRect
    @Environment(Browser.self) private var browser

    var body: some View {
        if let kind = browser.addressPopover, let tab = browser.activeTab, let view = popover(kind, tab) {
            ZStack(alignment: .topLeading) {
                Color.clear.contentShape(Rectangle()).onTapGesture { browser.addressPopover = nil }
                view.offset(x: kind == .siteInfo ? field.minX - 4 : field.maxX - width(kind) - 30, y: field.maxY + 6)
            }
            .onExitCommand { browser.addressPopover = nil }
        }
    }

    private func width(_ k: AddressPopover) -> CGFloat { k == .popups ? 320 : 340 }

    private func popover(_ k: AddressPopover, _ tab: Tab) -> AnyView? {
        switch k {
        case .siteInfo: return tab.url == nil ? nil : AnyView(SiteInfoPopover(tab: tab))
        case .password: return tab.passwordOffer.map { AnyView(PasswordPopover(tab: tab, offer: $0)) }
        case .notification: return tab.notificationRequest == nil ? nil : AnyView(NotificationPopover(tab: tab))
        case .popups: return tab.blockedPopups.isEmpty ? nil : AnyView(PopupsPopover(tab: tab))
        }
    }
}
