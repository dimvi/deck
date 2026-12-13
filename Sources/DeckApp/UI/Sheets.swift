import AppKit
import SwiftUI

// Sheets shown over the web page: page dialogs, leave confirmation, HTTP login, permission requests, unresponsive page.
// A sheet covers only the web page area and drops down from 44pt below the top. The window-wide sheet (quit confirmation) uses the same card.

extension DeckTextStyle {
    /// Message text sent by the web page. One step larger than body text with wider line spacing so multiple lines read easily.
    static let sheetMessage = DeckTextStyle(weight: 400, size: 14, lineHeight: 22, tracking: -0.14, mono: false)
}

/// Sheet card and scrim. The caller supplies the content.
struct SheetCard<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.deck.bgScrim.contentShape(Rectangle()).onTapGesture {}
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.top, 18).padding(.horizontal, 20).padding(.bottom, 16)
                .frame(maxWidth: 440, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: DeckToken.sheetRadius, style: .continuous).fill(Color.deck.bgRaised))
                .overlay {
                    // In dark mode, a faint highlight on the top edge separates the sheet from a dark web page
                    if scheme == .dark {
                        RoundedRectangle(cornerRadius: DeckToken.sheetRadius, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.08), .clear], startPoint: .top, endPoint: .center), lineWidth: 1)
                            .allowsHitTesting(false)
                    }
                }
                .deckShadow(DeckShadow.level2, cornerRadius: DeckToken.sheetRadius)
                .padding(.top, 44).padding(.horizontal, 24)
                .opacity(shown ? 1 : 0)
                .offset(y: shown ? 0 : -8)
                .scaleEffect(shown ? 1 : 0.985, anchor: .top)
        }
        .accessibilityElement(children: .contain)
        .onAppear { withAnimation(DeckToken.easeOut.animation(DeckToken.durBase)) { shown = true } }
    }
}

/// Source row at the top of the sheet: site icon and address
struct SheetSource: View {
    let faviconURL: URL?
    let host: String
    var body: some View {
        HStack(spacing: DeckToken.s2) {
            Favicon(url: faviconURL)
            Text(host).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary).lineLimit(1).truncationMode(.middle)
        }
        .padding(.bottom, 12)
    }
}

struct SheetTitle: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).deckText(DeckType.title).foregroundStyle(Color.deck.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).deckText(DeckType.body).foregroundStyle(Color.deck.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Sheet button (height 32, minimum width 76)
struct SheetButton: View {
    let title: String
    var kind: DeckButton.Kind = .secondary
    let action: () -> Void
    var body: some View {
        Button(action: action) { Text(title).frame(minWidth: 76 - 2 * DeckToken.s3) }
            .buttonStyle(DeckButton(kind: kind, height: 32))
    }
}

/// Checkbox (remember, stop showing)
struct DeckCheckbox: View {
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: DeckToken.s2) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .fill(isOn ? Color.deck.primary : .clear)
                    if isOn {
                        Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Color.deck.primaryFg)
                    } else {
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous).strokeBorder(Color.deck.textTertiary, lineWidth: 1.5)
                    }
                }
                .frame(width: 16, height: 16)
                Text(title).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary).lineLimit(1).fixedSize()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? L("On") : L("Off"))
        .accessibilityAddTraits(.isToggle)
    }
}

/// Text field inside a sheet (prompt, login)
struct SheetField: View {
    let placeholder: String
    @Binding var text: String
    var secure = false
    var focused: FocusState<Bool>.Binding
    var onSubmit: () -> Void

    var body: some View {
        Group {
            if secure { SecureField(placeholder, text: $text) } else { TextField(placeholder, text: $text) }
        }
        .textFieldStyle(.plain)
        .deckText(DeckTextStyle.sheetMessage)
        .foregroundStyle(Color.deck.textPrimary)
        .focused(focused)
        .onSubmit(onSubmit)
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(RoundedRectangle(cornerRadius: DeckToken.fieldRadius, style: .continuous)
            .fill(focused.wrappedValue ? Color.deck.bgSurface : Color.deck.bgField))
        .overlay {
            if focused.wrappedValue {
                RoundedRectangle(cornerRadius: DeckToken.fieldRadius, style: .continuous)
                    .strokeBorder(Color.deck.focusBorder, lineWidth: 1)
                    .shadow(color: Color.deck.focusHalo, radius: 3)
            }
        }
    }
}

/// Long messages show up to 220pt and scroll. The bottom fades out to hint that there is more.
private struct SheetMessage: View {
    let text: String
    @State private var height: CGFloat = 0
    private let limit: CGFloat = 220

    var body: some View {
        let label = Text(text).deckText(DeckTextStyle.sheetMessage).foregroundStyle(Color.deck.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
        if height > limit {
            ScrollView { label.padding(.trailing, 8).padding(.bottom, 12) }
                .frame(height: limit)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.82), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .padding(.trailing, -8)
        } else {
            label.background(GeometryReader { g in Color.clear.onAppear { height = g.size.height }.onChange(of: g.size.height) { _, h in height = h } })
        }
    }
}

/// The tab's current sheet. Text and buttons differ by kind.
struct DialogSheet: View {
    let tab: Tab
    let dialog: PendingDialog
    @Environment(Browser.self) private var browser
    @State private var text = ""
    @State private var user = ""
    @State private var password = ""
    @State private var remember = false
    @State private var suppress = false
    @FocusState private var fieldFocused: Bool
    @FocusState private var passwordFocused: Bool

    var body: some View {
        SheetCard {
            SheetSource(faviconURL: tab.faviconURL, host: dialog.localizedOrigin)
            content
            actions.padding(.top, 20)
        }
        .onAppear {
            text = dialog.defaultText
            user = dialog.defaultText
            DispatchQueue.main.async { fieldFocused = true }
        }
        .onExitCommand { answer(false) }
    }

    @ViewBuilder private var content: some View {
        let host = dialog.localizedOrigin
        switch dialog.kind {
        case .alert, .confirm:
            SheetMessage(text: dialog.message)
        case .prompt:
            SheetMessage(text: dialog.message)
            SheetField(placeholder: "", text: $text, focused: $fieldFocused) { answer(true) }.padding(.top, 14)
        case .leave:
            SheetTitle(title: L("Leave this page?"), subtitle: L("Changes you made may not be saved."))
        case .login:
            SheetTitle(title: L("Sign in required"), subtitle: L("%@ is asking for a username and password.", host))
            if dialog.insecure { warning("lock.open", L("This connection is not encrypted. The password you enter could be exposed.")) }
            if !dialog.detail.isEmpty { warning("exclamationmark.circle", dialog.detail) }
            label(L("Username"))
            SheetField(placeholder: L("Username"), text: $user, focused: $fieldFocused) { passwordFocused = true }
            label(L("Password"))
            SheetField(placeholder: L("Password"), text: $password, secure: true, focused: $passwordFocused) { answer(true) }
        case .camera:
            tiles(["video"])
            SheetTitle(title: L("This site wants to use your camera"), subtitle: L("If you allow it, this site can see your camera video."))
        case .microphone:
            tiles(["mic"])
            SheetTitle(title: L("This site wants to use your microphone"), subtitle: L("If you allow it, this site can hear your microphone."))
        case .cameraAndMicrophone:
            tiles(["video", "mic"])
            SheetTitle(title: L("This site wants to use your camera and microphone"), subtitle: L("If you allow it, your video and voice will be shared in the call."))
        case .screen:
            tiles(["display"])
            SheetTitle(title: L("This site wants to share your screen"), subtitle: L("If you continue, macOS will ask you to choose a screen or window to share."))
        case .location:
            tiles(["location"])
            SheetTitle(title: L("This site wants to use your location"), subtitle: L("If you allow it, this site can see your Mac's current location."))
        case .externalApp:
            HStack(spacing: 6) {
                if let icon = dialog.appIcon { Image(nsImage: icon).resizable().frame(width: 36, height: 36) }
            }
            .padding(.bottom, 14)
            SheetTitle(title: L("Open the %@ app?", dialog.detail), subtitle: L("%1$@ wants to open the %2$@ app.", host, dialog.detail))
        case .downloads:
            tiles(["arrow.down.to.line"])
            SheetTitle(title: L("This site wants to download multiple files"), subtitle: L("Next file: %@", dialog.detail == "file" ? L("file") : dialog.detail))
        case .unresponsive:
            SheetTitle(title: L("The page is not responding"), subtitle: L("If you reload, any unsaved work on this page will be lost."))
        }
    }

    @ViewBuilder private var actions: some View {
        HStack(spacing: DeckToken.s2) {
            if dialog.canSuppress { DeckCheckbox(title: L("Stop showing dialogs from this page"), isOn: $suppress) }
            if dialog.kind.rememberable { DeckCheckbox(title: L("Remember for this site"), isOn: $remember) }
            Spacer(minLength: 0)
            let (cancel, ok) = titles
            if let cancel {
                SheetButton(title: cancel) { answer(dialog.kind == .unresponsive) }
                    .keyboardShortcut(.cancelAction)
            }
            SheetButton(title: ok, kind: .primary) { answer(dialog.kind != .unresponsive) }
                .keyboardShortcut(.defaultAction)
        }
    }

    /// (cancel-side, confirm-side) button titles. On the unresponsive sheet, Wait is the default (right) and Reload is on the left.
    private var titles: (String?, String) {
        switch dialog.kind {
        case .alert: (nil, L("OK"))
        case .confirm, .prompt: (L("Cancel"), L("OK"))
        case .leave: (L("Stay"), L("Leave"))
        case .login: (L("Cancel"), L("Sign In"))
        case .camera, .microphone, .cameraAndMicrophone, .location: (L("Don't Allow"), L("Allow"))
        case .screen: (L("Don't Allow"), L("Continue"))
        case .externalApp: (L("Cancel"), L("Open %@", dialog.detail))
        case .downloads: (L("Block"), L("Allow"))
        case .unresponsive: (L("Reload Page"), L("Wait"))
        }
    }

    private func answer(_ accept: Bool) {
        // On the unresponsive sheet, Esc means Wait
        tab.answer(PendingDialog.Answer(accept: accept, text: text, user: user, password: password, remember: remember, suppress: suppress))
    }

    private func warning(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol).font(.system(size: 11, weight: .semibold))
            Text(text).deckText(DeckType.small).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.deck.danger)
        .padding(.top, 10)
    }

    private func label(_ t: String) -> some View {
        Text(t).deckText(DeckType.caption).foregroundStyle(Color.deck.textSecondary).padding(.top, 14).padding(.bottom, 6)
    }

    private func tiles(_ symbols: [String]) -> some View {
        HStack(spacing: 6) {
            ForEach(symbols, id: \.self) { s in
                Image(systemName: s).font(.system(size: 16, weight: .medium)).foregroundStyle(Color.deck.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(Color.deck.bgField))
            }
        }
        .padding(.bottom, 14)
    }
}

/// Quit confirmation. Covers the whole window when downloads are in progress.
struct QuitSheet: View {
    @Environment(Browser.self) private var browser
    var body: some View {
        let n = browser.downloadHandler.runningCount
        SheetCard {
            SheetTitle(title: L("Quit Deck?"), subtitle: L("%d downloads in progress will be canceled.", n))
            HStack(spacing: DeckToken.s2) {
                Spacer(minLength: 0)
                SheetButton(title: L("Cancel")) { reply(false) }.keyboardShortcut(.cancelAction)
                SheetButton(title: L("Quit"), kind: .primary) { reply(true) }.keyboardShortcut(.defaultAction)
            }
            .padding(.top, 20)
        }
        .onExitCommand { reply(false) }
    }

    private func reply(_ quit: Bool) {
        browser.confirmingQuit = false
        if quit { browser.downloadHandler.cancelAll() } else { Relaunch.pending = false }
        NSApp.reply(toApplicationShouldTerminate: quit)
    }
}
