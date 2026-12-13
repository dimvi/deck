import SwiftUI

/// Address bar state, shared by the toolbar field and the suggestion list below it.
@MainActor @Observable
final class AddressModel {
    struct Suggestion: Identifiable {
        enum Kind { case go, search, tab, bookmark, history }
        let id = UUID()
        let kind: Kind
        let title: String
        let detail: String
        let url: URL?
        let tabID: Int?
        let faviconURL: URL?
    }

    /// What the user typed. Does not include text filled in by autocomplete.
    private(set) var text = ""
    var editing = false
    var selection = 0
    /// Increments each time editing starts. When it changes, the field takes focus and selects all.
    private(set) var session = 0
    /// No autocomplete right after a deletion; refilling what was just deleted would make it impossible to delete.
    private var completes = false
    @ObservationIgnored private var mouseAtEdit = NSPoint.zero

    func begin(with tab: Tab?) {
        edit(tab?.url?.absoluteString ?? "", completes: false)
        session += 1
        editing = true
    }

    func edit(_ text: String, completes: Bool) {
        self.text = text
        self.completes = completes
        selection = 0
        mouseAtEdit = NSEvent.mouseLocation
    }

    /// Hover also fires when the list redraws under a still mouse, so only select once the mouse has moved after typing
    func hover(_ index: Int) {
        if NSEvent.mouseLocation != mouseAtEdit { selection = index }
    }

    private func completion(_ browser: Browser) -> (text: String, url: URL)? {
        completes ? browser.completeSite(text) : nil
    }

    /// Text shown in the field. If the first suggestion is selected, the rest of its address follows what was typed.
    func displayText(_ browser: Browser) -> String {
        guard selection == 0, let c = completion(browser) else { return text }
        return text + c.text.dropFirst(text.count)
    }

    func move(_ d: Int, _ browser: Browser) {
        let n = suggestions(browser).count
        guard n > 0 else { return }
        selection = (selection + d + n) % n
    }

    /// Opens the selected suggestion
    func submit(_ browser: Browser) {
        let list = suggestions(browser)
        commit(browser, list.indices.contains(selection) ? list[selection] : nil)
    }

    func suggestions(_ browser: Browser) -> [Suggestion] {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard editing, !q.isEmpty, q != browser.activeTab?.url?.absoluteString else { return [] }
        var out: [Suggestion] = []
        if let c = completion(browser) {
            out.append(Suggestion(kind: .go, title: c.text, detail: L("Open"), url: c.url, tabID: nil, faviconURL: nil))
        }
        if let (url, isSearch) = Browser.interpret(q) {
            out.append(Suggestion(kind: isSearch ? .search : .go, title: isSearch ? L("Search %@", q) : q, detail: isSearch ? SearchEngine.current.name : L("Open"), url: url, tabID: nil, faviconURL: nil))
        }
        let s = q.lowercased()
        let match = { (t: String, u: String) in t.lowercased().contains(s) || u.lowercased().contains(s) }
        for t in browser.tabs where t.id != browser.activeID && match(t.title, t.url?.absoluteString ?? "") {
            out.append(Suggestion(kind: .tab, title: t.localizedTitle, detail: t.url?.host() ?? "", url: t.url, tabID: t.id, faviconURL: t.faviconURL))
            if out.filter({ $0.kind == .tab }).count >= 3 { break }
        }
        for b in browser.bookmarks where match(b.title, b.url.absoluteString) {
            out.append(Suggestion(kind: .bookmark, title: b.title, detail: b.url.host() ?? "", url: b.url, tabID: nil, faviconURL: b.faviconURL))
            if out.filter({ $0.kind == .bookmark }).count >= 3 { break }
        }
        let taken = Set(out.compactMap { $0.url?.absoluteString })
        for v in browser.searchHistory(q, limit: 8) where !taken.contains(v.url.absoluteString) {
            out.append(Suggestion(kind: .history, title: v.title.isEmpty ? v.url.absoluteString : v.title, detail: v.url.host() ?? "", url: v.url, tabID: nil, faviconURL: nil))
            if out.filter({ $0.kind == .history }).count >= 5 { break }
        }
        return out
    }

    func commit(_ browser: Browser, _ s: Suggestion?) {
        defer { editing = false }
        guard let tab = browser.activeTab else { return }
        if let s, let id = s.tabID, let t = browser.tabs.first(where: { $0.id == id }) { browser.activate(t); return }
        if let s, let url = s.url { browser.load(tab, url: url); return }
        browser.navigate(tab, input: text)
    }
}

/// The toolbar address field
struct AddressField: View {
    @Environment(Browser.self) private var browser
    @Environment(AddressModel.self) private var model
    @State private var hover = false

    var body: some View {
        let tab = browser.activeTab
        HStack(spacing: DeckToken.s2) {
            leadingIcon(tab)
            if model.editing {
                AddressTextField(text: model.displayText(browser), session: model.session)
            } else {
                Text(display(tab))
                    .deckText(DeckType.body)
                    .foregroundStyle(tab?.url == nil && tab?.isSettings != true ? Color.deck.textTertiary : Color.deck.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let tab, !model.editing { AddressIndicators(tab: tab) }
            if tab?.isSecret == true, !model.editing {
                Text(L("Private")).deckText(DeckType.caption).foregroundStyle(Color.deck.secret)
                    .padding(.horizontal, 7).frame(height: 20)
                    .background(Capsule().fill(Color.deck.secretSoft))
            }
            if let tab, tab.url != nil, !model.editing {
                let marked = browser.bookmark(for: tab.url) != nil
                IconButton(symbol: marked ? "star.fill" : "star", size: 24, iconSize: 12,
                           tint: marked ? .deck.primaryText : .deck.textTertiary,
                           help: marked ? L("Remove from Bookmarks (⌘D)") : L("Add to Bookmarks (⌘D)")) { browser.toggleBookmark(tab) }
            }
        }
        .padding(.leading, DeckToken.s2_5)
        .padding(.trailing, DeckToken.s1)
        .frame(height: DeckToken.fieldHeight)
        .background(RoundedRectangle(cornerRadius: DeckToken.fieldRadius, style: .continuous).fill(fieldFill(tab)))
        .overlay {
            if model.editing {
                RoundedRectangle(cornerRadius: DeckToken.fieldRadius, style: .continuous)
                    .strokeBorder(Color.deck.focusBorder, lineWidth: 1)
                    .shadow(color: Color.deck.focusHalo, radius: 3)
            }
        }
        .overlay(alignment: .bottomLeading) { progressBar(tab) }
        .anchorPreference(key: AddressFieldFrame.self, value: .bounds) { $0 }
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { if !model.editing { model.begin(with: tab) } }
        .onChange(of: browser.addressFocusRequest) { model.begin(with: browser.activeTab) }
        // At launch the restored tab is activated before this view exists, so its focus request is missed
        .onAppear { if browser.activeTab?.isEmptyNewTab == true { model.begin(with: browser.activeTab) } }
        // End editing when the tab changes mid-edit (so text typed for the previous tab doesn't linger in the new tab's address).
        // An empty new tab is left alone: activate requests focus for it in the same update, and that restarts editing with empty text.
        .onChange(of: browser.activeID) {
            guard model.editing, browser.activeTab?.isEmptyNewTab != true else { return }
            model.editing = false
            // Let the keyboard work on the page we switched to right away
            if let page = browser.activeTab?.webView { page.window?.makeFirstResponder(page) }
        }
    }

    private func display(_ tab: Tab?) -> String {
        if tab?.isSettings == true { return L("Settings") }
        guard let url = tab?.url else { return L("Address or search") }
        var host = url.host() ?? url.absoluteString
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return host
    }

    private func fieldFill(_ tab: Tab?) -> Color {
        if hover && !model.editing { return Color.deck.bgPressed }
        return tab?.isSecret == true ? Color.deck.secretField : Color.deck.bgField
    }

    /// Lock (or warning / private indicator). When a page is open, clicking it opens site info.
    @ViewBuilder private func leadingIcon(_ tab: Tab?) -> some View {
        let insecure = tab?.url?.scheme == "http" && !ErrorPage.isLocal(tab?.url)
        let secret = tab?.isSecret == true
        let icon = Image(systemName: tab?.isSettings == true && !model.editing ? "gearshape" : secret ? "eye.slash" : model.editing || tab?.url == nil ? "magnifyingglass" : insecure ? "exclamationmark.triangle" : "lock")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(secret ? Color.deck.secret : insecure && !model.editing ? Color.deck.danger : Color.deck.textTertiary)
        if let tab, tab.url != nil, !model.editing {
            let on = browser.addressPopover == .siteInfo
            Button { browser.addressPopover = on ? nil : .siteInfo } label: {
                icon.frame(width: 22, height: 22)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(on ? Color.deck.bgPressed : .clear))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressFade())
            .padding(.leading, -5).padding(.trailing, -4)
            .help(L("Site Information"))
            .accessibilityLabel(L("Site Information"))
        } else {
            icon.frame(width: 14)
        }
    }

    @ViewBuilder private func progressBar(_ tab: Tab?) -> some View {
        if let tab, tab.isLoading, !model.editing {
            GeometryReader { g in
                Capsule().fill(Color.deck.primary)
                    .frame(width: max(8, g.size.width * tab.progress), height: DeckToken.progressHeight)
                    .animation(.easeOut(duration: DeckToken.durBase), value: tab.progress)
            }
            .frame(height: DeckToken.progressHeight)
            .padding(.horizontal, DeckToken.s2)
            .offset(y: -1)
        }
    }
}

/// Text field that reports when it is attached to a window
private final class AddressInput: NSTextField {
    var onAttach: (() -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { onAttach?() }
    }
}

/// Address input. Uses NSTextField so the autocompleted tail can be shown selected (SwiftUI TextField selection control needs macOS 15).
private struct AddressTextField: NSViewRepresentable {
    let text: String
    let session: Int
    @Environment(Browser.self) private var browser
    @Environment(AddressModel.self) private var model

    func makeCoordinator() -> Coordinator { Coordinator(browser: browser, model: model) }

    func makeNSView(context: Context) -> AddressInput {
        let f = AddressInput()
        f.isBordered = false
        f.drawsBackground = false
        f.focusRingType = .none
        f.font = DeckType.body.nsFont
        f.textColor = NSColor(Color.deck.textPrimary)
        f.placeholderString = L("Address or search")
        f.setAccessibilityLabel(L("Address or search"))
        f.isAutomaticTextCompletionEnabled = false
        f.cell?.isScrollable = true
        f.cell?.wraps = false
        f.setContentHuggingPriority(.defaultLow, for: .horizontal)
        f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        f.delegate = context.coordinator
        f.onAttach = { [weak f, weak c = context.coordinator] in
            if let f { c?.scheduleFocus(f) }
        }
        return f
    }

    func updateNSView(_ f: AddressInput, context: Context) {
        context.coordinator.update(f, text: text, session: session)
    }

    @MainActor final class Coordinator: NSObject, NSTextFieldDelegate {
        private let browser: Browser
        private let model: AddressModel
        private var session: Int?
        /// Editing started but focus hasn't been taken yet
        private var needsFocus = false
        private var deleting = false
        /// Autocomplete is changing the text; don't treat it as user typing.
        private var filling = false

        init(browser: Browser, model: AddressModel) {
            self.browser = browser
            self.model = model
        }

        func update(_ f: NSTextField, text: String, session: Int) {
            if self.session != session {
                self.session = session
                f.abortEditing()
                f.stringValue = text
                needsFocus = true
                scheduleFocus(f)
            } else if let editor = f.currentEditor() as? NSTextView {
                show(text, in: editor)
            }
        }

        /// Takes focus after the view update finishes. A newly created field may still not be in a window then; in that case this runs again once it is attached.
        func scheduleFocus(_ f: NSTextField) {
            DispatchQueue.main.async { [weak self, weak f] in
                guard let self, let f, let window = f.window, needsFocus, model.editing else { return }
                needsFocus = false
                // At launch the window already gave the field focus on its own (it is the only text field).
                // Calling makeFirstResponder again would end that editing session and close the address bar, so only select all.
                if let editor = f.currentEditor() { editor.selectAll(nil) } else { window.makeFirstResponder(f) }
            }
        }

        /// Sets the field text to `text` and selects the part filled in after what was typed
        private func show(_ text: String, in editor: NSTextView) {
            guard editor.string != text, !editor.hasMarkedText() else { return }
            let typed = (model.text as NSString).length
            let all = NSRange(location: 0, length: (editor.string as NSString).length)
            filling = true
            defer { filling = false }
            // Change it through the editing path so undo (⌘Z) stays consistent, and break the undo grouping so it doesn't merge with surrounding typing
            editor.breakUndoCoalescing()
            defer { editor.breakUndoCoalescing() }
            guard editor.shouldChangeText(in: all, replacementString: text) else { return }
            editor.textStorage?.replaceCharacters(in: all, with: text)
            editor.didChangeText()
            editor.setSelectedRange(NSRange(location: typed, length: (text as NSString).length - typed))
        }

        func controlTextDidChange(_ n: Notification) {
            guard !filling, let f = n.object as? NSTextField, let editor = f.currentEditor() as? NSTextView else { return }
            let text = editor.string
            let atEnd = editor.selectedRange().location == (text as NSString).length
            let undoing = editor.undoManager.map { $0.isUndoing || $0.isRedoing } ?? false
            // Don't autocomplete while deleting, undoing, or composing Hangul (marked text)
            model.edit(text, completes: !deleting && !undoing && atEnd && text != model.text && !editor.hasMarkedText())
            deleting = false
            show(model.displayText(browser), in: editor)
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            deleting = false
            switch command {
            case #selector(NSResponder.moveDown(_:)): model.move(1, browser)
            case #selector(NSResponder.moveUp(_:)): model.move(-1, browser)
            case #selector(NSResponder.insertNewline(_:)): model.submit(browser)
            case #selector(NSResponder.cancelOperation(_:)): model.editing = false
            default:
                deleting = NSStringFromSelector(command).hasPrefix("delete")
                // With nothing to delete no change notification arrives, so reset after the command so it doesn't affect the next input
                if deleting { DispatchQueue.main.async { [weak self] in self?.deleting = false } }
                return false
            }
            return true
        }

        func controlTextDidEndEditing(_ n: Notification) {
            if model.editing { model.editing = false }
        }
    }
}

/// Suggestion list shown below the address bar
struct SuggestionList: View {
    let width: CGFloat
    @Environment(Browser.self) private var browser
    @Environment(AddressModel.self) private var model

    var body: some View {
        let list = model.suggestions(browser)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, s in
                    if i == 0 || list[i - 1].kind != s.kind, let h = header(s.kind) {
                        Text(h).deckText(DeckType.label).foregroundStyle(Color.deck.textTertiary)
                            .padding(.horizontal, DeckToken.s2_5).padding(.top, DeckToken.s2).padding(.bottom, 2)
                    }
                    row(s, selected: i == model.selection)
                        .onTapGesture { model.commit(browser, s) }
                        .onHover { if $0 { model.hover(i) } }
                }
            }
            .padding(DeckToken.popoverPad)
            .frame(width: width)
            .background(RoundedRectangle(cornerRadius: DeckToken.popoverRadius, style: .continuous).fill(Color.deck.bgRaised))
            .deckShadow(DeckShadow.level1, cornerRadius: DeckToken.popoverRadius)
        }
    }

    private func header(_ k: AddressModel.Suggestion.Kind) -> String? {
        switch k { case .tab: L("Open Tabs"); case .bookmark: L("Bookmarks"); case .history: L("History"); default: nil }
    }

    private func row(_ s: AddressModel.Suggestion, selected: Bool) -> some View {
        HStack(spacing: DeckToken.s2_5) {
            switch s.kind {
            case .go: icon("arrow.right")
            case .search: icon("magnifyingglass")
            case .history: icon("clock")
            case .tab, .bookmark: Favicon(url: s.faviconURL)
            }
            Text(s.title).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1)
            Spacer(minLength: DeckToken.s2)
            Text(selected && (s.kind == .go || s.kind == .search) ? "↵" : s.detail)
                .deckText(DeckType.small).foregroundStyle(Color.deck.textTertiary).lineLimit(1)
        }
        .padding(.horizontal, DeckToken.s2_5)
        .frame(height: DeckToken.tabHeight)
        .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(selected ? Color.deck.bgHighlight : .clear))
        .contentShape(Rectangle())
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.deck.textSecondary).frame(width: DeckToken.favSize)
    }
}
