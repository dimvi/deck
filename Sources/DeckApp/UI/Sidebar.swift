import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Traffic-light button row: sidebar toggle, back, forward, reload
/// Top row of the sidebar: space for the traffic lights and the sidebar button
struct HeadRow: View {
    @Environment(Browser.self) private var browser
    var body: some View {
        HStack(spacing: 2) {
            Spacer().frame(width: 70)
            IconButton(symbol: "sidebar.left", help: L("Sidebar (⌘S)")) { withAnimation(DeckToken.ease.animation(DeckToken.durBase)) { browser.sidebarVisible.toggle() } }
            Spacer(minLength: 0)
        }
        .frame(height: DeckToken.topBarHeight)
        .background(WindowDragArea())
    }
}

struct Sidebar: View {
    @Environment(Browser.self) private var browser
    @Binding var headlessOpen: Bool
    @Binding var resourcesOpen: Bool
    @Binding var downloadsOpen: Bool
    @State private var tailDrop: VerticalEdge?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HeadRow()
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    BookmarkSection()
                    SectionTitle(text: L("Tabs"), count: browser.tabs.count)
                        // Between the last bookmark and the first tab. A bookmark goes to the end of bookmarks; a tab goes to the start of tabs
                        .sidebarDrop { item, _ in
                            switch item {
                            case .bookmark(let id): SidebarDrop(line: .top) { browser.moveBookmark(id: id, before: nil) }
                            case .tab(let id): SidebarDrop(line: .bottom) { browser.moveTab(id: id, before: browser.tabs.first?.id) }
                            }
                        }
                    ForEach(browser.tabs) { t in TabRow(tab: t) }
                    NewTabRow().dropLine(tailDrop)
                    if !browser.headlessTabs.isEmpty { HeadlessRow(open: $headlessOpen) }
                }
                .padding(.bottom, DeckToken.s4)
            }
            // A tab dropped on the "New Tab" row or the empty space below it goes to the end
            .onDrop(of: [SidebarDrag.type], delegate: SidebarDropDelegate(line: $tailDrop) { item, _ in
                guard case .tab(let id) = item else { return nil }
                return SidebarDrop(line: .top) { browser.moveTab(id: id, before: nil) }
            })
            Footer(showDownloads: $downloadsOpen, resourcesOpen: $resourcesOpen)
        }
        .padding(.horizontal, DeckToken.sidebarPad)
        .frame(width: DeckToken.sidebarWidth)
    }
}

/// Bookmarks section. Visible even when empty; add via the + button in the title, the address bar star, ⌘D, or by dragging a tab.
struct BookmarkSection: View {
    @Environment(Browser.self) private var browser
    @State private var dropping: VerticalEdge?

    var body: some View {
        let tab = browser.activeTab
        let canAdd = tab?.url != nil && browser.bookmark(for: tab?.url) == nil
        VStack(alignment: .leading, spacing: 2) {
            SectionTitle(text: L("Bookmarks")) {
                IconButton(symbol: "plus", size: 20, iconSize: 11, tint: .deck.textTertiary,
                           help: L("Add Current Tab to Bookmarks (⌘D)")) { if let tab { browser.toggleBookmark(tab) } }
                    .disabled(!canAdd)
                    .opacity(canAdd ? 1 : 0.4)
            }
            .sidebarDrop { item, _ in
                SidebarDrop(line: .bottom) { browser.dropOnBookmarks(item, before: browser.bookmarks.first?.id) }
            }
            if browser.bookmarks.isEmpty {
                Text(L("Drag a tab here or press ⌘D"))
                    .deckText(DeckType.small)
                    .foregroundStyle(Color.deck.textTertiary)
                    .padding(.horizontal, DeckToken.s2_5)
                    .frame(maxWidth: .infinity, minHeight: DeckToken.tabHeight, maxHeight: DeckToken.tabHeight, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: DeckToken.tabRadius, style: .continuous)
                        .strokeBorder(Color.deck.focusBorder, lineWidth: dropping == nil ? 0 : 1))
                    .contentShape(Rectangle())
                    .onDrop(of: [SidebarDrag.type], delegate: SidebarDropDelegate(line: $dropping) { item, _ in
                        SidebarDrop(line: .top) { browser.dropOnBookmarks(item, before: nil) }
                    })
            }
            ForEach(browser.bookmarks) { b in BookmarkRow(bookmark: b) }
        }
    }
}

struct SectionTitle<Accessory: View>: View {
    let text: String
    var count: Int? = nil
    @ViewBuilder var accessory: () -> Accessory

    init(text: String, count: Int? = nil, @ViewBuilder accessory: @escaping () -> Accessory) {
        self.text = text; self.count = count; self.accessory = accessory
    }

    var body: some View {
        HStack(spacing: DeckToken.s1) {
            Text(text)
            Spacer()
            if let count { Text("\(count)").monospacedDigit().fontWeight(.medium) }
            accessory()
        }
        .frame(height: 20)
        .deckText(DeckType.label)
        .foregroundStyle(Color.deck.textTertiary)
        .padding(.leading, DeckToken.s2_5)
        .padding(.trailing, DeckToken.s1)
        .padding(.top, DeckToken.s4 - 4)
        .padding(.bottom, DeckToken.s1_5 - 4)
    }
}

extension SectionTitle where Accessory == EmptyView {
    init(text: String, count: Int? = nil) { self.init(text: text, count: count) { EmptyView() } }
}

/// Tab row. Status icons on the right (agent badge, sleep moon) are always shown; the Keep Awake and close buttons appear next to them on hover.
struct TabRow: View {
    let tab: Tab
    @Environment(Browser.self) private var browser
    @State private var hover = false

    var body: some View {
        let active = browser.activeID == tab.id
        HStack(spacing: DeckToken.s2_5) {
            Group {
                if tab.isSettings { Image(systemName: "gearshape").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.deck.textSecondary) }
                else if tab.isLoading && !tab.isSleeping { Spinner() } else { Favicon(url: tab.faviconURL, dimmed: tab.isSleeping) }
            }
            .frame(width: DeckToken.favSize, height: DeckToken.favSize)
            Text(tab.localizedTitle)
                .deckText(DeckType.body, weight: active ? 500 : 400)
                .foregroundStyle(tab.isSleeping ? Color.deck.textSecondary : Color.deck.textPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 2) {
                if tab.agentActivity != nil { AgentBadge().frame(width: 24, height: 24) }
                if tab.crashed { status("exclamationmark.triangle", tint: .deck.danger).help(L("The web page quit unexpectedly")) }
                if tab.pendingDialog != nil { status("ellipsis.bubble", tint: .deck.primaryText).help(L("A dialog is waiting for a response")) }
                if tab.usesCamera || tab.usesMicrophone {
                    status(tab.usesCamera ? "video.fill" : "mic.fill", tint: .deck.danger).help(tab.usesCamera ? L("Camera in use") : L("Microphone in use"))
                } else if tab.isPlayingAudio || tab.isMuted {
                    IconButton(symbol: tab.isMuted ? "speaker.slash" : "speaker.wave.2", size: 24, iconSize: DeckToken.iconSm,
                               tint: .deck.textTertiary, help: tab.isMuted ? L("Unmute") : L("Mute")) { toggleMute() }
                }
                if tab.isSecret { status("eye.slash", tint: .deck.secret).help(L("Private tab: no cookies or history are kept")) }
                if tab.isSleeping { status("moon") }
                // When on, it stays visible without hover so you can see which tabs never sleep
                if tab.keepAwake || (hover && !tab.isBlank) {
                    IconButton(symbol: tab.keepAwake ? "cup.and.saucer.fill" : "cup.and.saucer", size: 24, iconSize: 11,
                               tint: tab.keepAwake ? .deck.primaryText : .deck.textTertiary,
                               help: tab.keepAwake ? L("Keep Awake is on (click to turn off)") : L("Keep This Tab Awake")) { browser.toggleKeepAwake(tab) }
                }
                if hover { IconButton(symbol: "xmark", size: 24, iconSize: 11, tint: .deck.textTertiary, help: L("Close Tab (⌘W)")) { browser.requestClose(tab) } }
            }
        }
        .padding(.leading, DeckToken.s2_5)
        .padding(.trailing, DeckToken.s1_5)
        .frame(height: DeckToken.tabHeight)
        .background(background(active))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { browser.activate(tab) }
        .onDrag { SidebarDrag.begin(.tab(tab.id)) } preview: { Text(tab.localizedTitle).deckText(DeckType.body).padding(6) }
        .sidebarDrop { item, edge in
            guard case .tab(let id) = item, id != tab.id else { return nil }
            return SidebarDrop(line: edge) {
                browser.moveTab(id: id, before: edge == .top ? tab.id : browser.tabs.element(after: tab.id)?.id)
            }
        }
        .contextMenu { TabMenu(tab: tab) }
        .help(tab.url?.absoluteString ?? "")
    }

    private func toggleMute() {
        guard let wv = tab.webView else { return }
        tab.isMuted.toggle()
        WebKitSPI.setAudioMuted(wv, tab.isMuted)
    }

    private func status(_ symbol: String, tint: Color = .deck.textTertiary) -> some View {
        Image(systemName: symbol)
            .font(.system(size: DeckToken.iconSm, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: 24, height: 24)
    }

    @ViewBuilder private func background(_ active: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: DeckToken.tabRadius, style: .continuous)
        if active && tab.isSecret {
            // While a private tab is shown the window background turns purple, so the active tab uses a purple fill instead of white
            shape.fill(Color.deck.secretSoft)
        } else if active {
            shape.fill(Color.deck.tabBgActive).deckShadow(DeckShadow.xs, cornerRadius: DeckToken.tabRadius)
        } else if tab.agentActivity != nil {
            shape.fill(Color.deck.bgHighlight)
        } else {
            shape.fill(hover ? Color.deck.tabBgHover : .clear)
        }
    }
}

/// The tab or bookmark being dragged in the sidebar.
/// The drop position must be shown while dragging, so the value is kept in the app; the drag data only carries a type known to this app.
@MainActor
enum SidebarDrag {
    enum Item: Equatable { case tab(Int), bookmark(Int) }

    nonisolated static let type = UTType(exportedAs: "dev.deck.sidebar-item")
    static var item: Item?

    static func begin(_ item: Item) -> NSItemProvider {
        self.item = item
        return NSItemProvider(item: Data() as NSData, typeIdentifier: type.identifier)
    }
}

/// What to do if dropped here, and where to draw the line marking the spot
struct SidebarDrop {
    let line: VerticalEdge
    let run: () -> Void
}

struct SidebarDropDelegate: DropDelegate {
    @Binding var line: VerticalEdge?
    /// Returns nil if the drop is not accepted. The second value is whether the pointer is in the top or bottom half of the row.
    let plan: (SidebarDrag.Item, VerticalEdge) -> SidebarDrop?

    private func drop(_ info: DropInfo) -> SidebarDrop? {
        SidebarDrag.item.flatMap { plan($0, info.location.y < DeckToken.tabHeight / 2 + 1 ? .top : .bottom) }
    }

    func dropEntered(info: DropInfo) { line = drop(info)?.line }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        let d = drop(info)
        if line != d?.line { line = d?.line }
        return DropProposal(operation: d == nil ? .cancel : .move)
    }

    func dropExited(info: DropInfo) { line = nil }

    func performDrop(info: DropInfo) -> Bool {
        line = nil
        guard let d = drop(info) else { return false }
        d.run()
        return true
    }
}

private struct SidebarDropTarget: ViewModifier {
    let plan: (SidebarDrag.Item, VerticalEdge) -> SidebarDrop?
    @State private var line: VerticalEdge?

    func body(content: Content) -> some View {
        content
            .dropLine(line)
            // Extend 1pt up and down so a drop in the 2pt gap between rows lands on the nearest row
            .padding(.vertical, 1)
            .contentShape(Rectangle())
            .onDrop(of: [SidebarDrag.type], delegate: SidebarDropDelegate(line: $line, plan: plan))
            .padding(.vertical, -1)
    }
}

private extension View {
    func sidebarDrop(_ plan: @escaping (SidebarDrag.Item, VerticalEdge) -> SidebarDrop?) -> some View {
        modifier(SidebarDropTarget(plan: plan))
    }

    /// Draws the drop position as a line in the gap between rows
    func dropLine(_ edge: VerticalEdge?) -> some View {
        overlay(alignment: edge == .bottom ? .bottom : .top) {
            if let edge { Capsule().fill(Color.deck.primary).frame(height: 2).offset(y: edge == .top ? -2 : 2).allowsHitTesting(false) }
        }
    }
}

private extension Array where Element: Identifiable {
    func element(after id: Element.ID) -> Element? {
        guard let i = firstIndex(where: { $0.id == id }), i + 1 < count else { return nil }
        return self[i + 1]
    }
}

private extension Browser {
    /// Dropped on the bookmarks section: a bookmark is reordered, a tab is added as a bookmark at that spot
    func dropOnBookmarks(_ item: SidebarDrag.Item, before target: Int?) {
        switch item {
        case .bookmark(let id): moveBookmark(id: id, before: target)
        case .tab(let id):
            guard let t = tabs.first(where: { $0.id == id }), let url = t.url else { return }
            moveBookmark(id: addBookmark(url: url, title: t.title, faviconURL: t.faviconURL).id, before: target)
        }
    }
}

/// Bookmark row. Click to open (⌘-click opens a new background tab); a remove button appears at the right on hover.
/// Drag to reorder; right-click → Rename to edit the title.
struct BookmarkRow: View {
    let bookmark: Bookmark
    @Environment(Browser.self) private var browser
    @State private var hover = false
    @State private var editing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        let current = browser.activeTab?.url?.absoluteString == bookmark.url.absoluteString
        HStack(spacing: DeckToken.s2_5) {
            Favicon(url: bookmark.faviconURL)
            if editing {
                TextField(L("Name"), text: $draft)
                    .textFieldStyle(.plain)
                    .deckText(DeckType.body)
                    .foregroundStyle(Color.deck.textPrimary)
                    .focused($focused)
                    .onSubmit { commit() }
                    .onKeyPress(.escape) { editing = false; return .handled }
                    .onChange(of: focused) { _, f in if !f { commit() } }
            } else {
                Text(bookmark.title)
                    .deckText(DeckType.body, weight: current ? 500 : 400)
                    .foregroundStyle(Color.deck.textPrimary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if hover && !editing {
                IconButton(symbol: "xmark", size: 24, iconSize: 11, tint: .deck.textTertiary, help: L("Remove from Bookmarks")) {
                    browser.removeBookmark(id: bookmark.id)
                }
            }
        }
        .padding(.leading, DeckToken.s2_5)
        .padding(.trailing, DeckToken.s1_5)
        .frame(height: DeckToken.tabHeight)
        .background(RoundedRectangle(cornerRadius: DeckToken.tabRadius, style: .continuous)
            .fill(editing ? Color.deck.bgField : hover ? Color.deck.tabBgHover : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture {
            guard !editing else { return }
            if NSEvent.modifierFlags.contains(.command) { browser.newTab(url: bookmark.url, activate: false) } else { browser.open(bookmark) }
        }
        .onDrag { SidebarDrag.begin(.bookmark(bookmark.id)) } preview: { Text(bookmark.title).deckText(DeckType.body).padding(6) }
        .sidebarDrop { item, edge in
            guard item != .bookmark(bookmark.id) else { return nil }
            return SidebarDrop(line: edge) {
                browser.dropOnBookmarks(item, before: edge == .top ? bookmark.id : browser.bookmarks.element(after: bookmark.id)?.id)
            }
        }
        .contextMenu { Group {
            Button { browser.open(bookmark) } label: { Label(L("Open"), systemImage: "arrow.up.right.square") }
            Button { browser.newTab(url: bookmark.url, activate: false) } label: { Label(L("Open in New Background Tab"), systemImage: "plus.square.on.square") }
            Divider()
            Button { startEditing() } label: { Label(L("Rename"), systemImage: "pencil") }
            Button { browser.copyLink(bookmark.url) } label: { Label(L("Copy Link"), systemImage: "link") }
            Divider()
            Button(role: .destructive) { browser.removeBookmark(id: bookmark.id) } label: { Label(L("Remove from Bookmarks"), systemImage: "star.slash") }
        }.labelStyle(.titleAndIcon) }
        .help(bookmark.url.absoluteString)
        .onChange(of: browser.bookmarkEditRequest) { _, id in
            if id == bookmark.id { browser.bookmarkEditRequest = nil; startEditing() }
        }
    }

    private func startEditing() {
        draft = bookmark.title
        editing = true
        DispatchQueue.main.async { focused = true }
    }

    private func commit() {
        guard editing else { return }
        editing = false
        browser.renameBookmark(id: bookmark.id, title: draft)
    }
}

struct NewTabRow: View {
    @Environment(Browser.self) private var browser
    @State private var hover = false
    var body: some View {
        HStack(spacing: DeckToken.s2_5) {
            Image(systemName: "plus").font(.system(size: 13, weight: .medium)).frame(width: DeckToken.favSize)
            Text(L("New Tab")).deckText(DeckType.body)
            Spacer()
            IconButton(symbol: "eye.slash", size: 24, iconSize: 12, tint: .deck.textTertiary, help: L("New Private Tab (⇧⌘N)")) {
                browser.newTab(url: nil, storage: .secret)
            }
        }
        .foregroundStyle(Color.deck.textSecondary)
        .padding(.leading, DeckToken.s2_5)
        .padding(.trailing, DeckToken.s1_5)
        .frame(height: DeckToken.tabHeight)
        .background(RoundedRectangle(cornerRadius: DeckToken.tabRadius, style: .continuous).fill(hover ? Color.deck.tabBgHover : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { browser.newTab(url: nil) }
    }
}

/// "Headless Tabs" row below the tab list. Shown only when an agent has tabs open off screen; clicking it opens the headless tab popover to the right.
/// The popover must float above the web page, so RootView draws it at this row's position (HeadlessRowFrame).
struct HeadlessRow: View {
    @Environment(Browser.self) private var browser
    @Binding var open: Bool
    @State private var hover = false
    var body: some View {
        HStack(spacing: DeckToken.s2_5) {
            Image(systemName: "rectangle.dashed").font(.system(size: 13, weight: .medium)).frame(width: DeckToken.favSize)
            Text(L("Headless Tabs")).deckText(DeckType.body)
            Spacer()
            Text("\(browser.headlessTabs.count)").deckText(DeckType.caption).monospacedDigit()
                .foregroundStyle(Color.deck.textTertiary)
                .frame(minWidth: 24)
        }
        .foregroundStyle(open ? Color.deck.textPrimary : Color.deck.textSecondary)
        .padding(.leading, DeckToken.s2_5)
        .padding(.trailing, DeckToken.s1_5)
        .frame(height: DeckToken.tabHeight)
        .background(RoundedRectangle(cornerRadius: DeckToken.tabRadius, style: .continuous)
            .fill(open ? Color.deck.bgPressed : hover ? Color.deck.tabBgHover : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { open.toggle() }
        .anchorPreference(key: HeadlessRowFrame.self, value: .bounds) { open ? $0 : nil }
        .help(L("Tabs the agent uses outside your view"))
    }
}

/// Position of the headless tab row. Has a value only while open.
struct HeadlessRowFrame: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

/// Headless tab popover: title, address and storage kind per tab, with Close All and Stop Agent Actions at the bottom
struct HeadlessPanel: View {
    @Environment(Browser.self) private var browser
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(L("Headless tabs · not visible on your screen"))
                Spacer()
                Text("\(browser.headlessTabs.count)").monospacedDigit().fontWeight(.medium)
            }
            .deckText(DeckType.label)
            .foregroundStyle(Color.deck.textTertiary)
            .padding(.horizontal, DeckToken.s2_5)
            .padding(.top, DeckToken.s2)
            .padding(.bottom, DeckToken.s1)
            ForEach(browser.headlessTabs) { t in HeadlessPanelRow(tab: t) }
            Rectangle().fill(Color.deck.borderSubtle).frame(height: 1).padding(.top, DeckToken.s1)
            HStack(spacing: DeckToken.s1_5) {
                Spacer()
                Button { browser.headlessTabs.forEach(browser.close) } label: {
                    Label(L("Close All"), systemImage: "xmark")
                }
                .buttonStyle(DeckButton(kind: .ghost, height: DeckToken.btnHeightSm))
                Button { browser.agentPaused.toggle() } label: {
                    Label(browser.agentPaused ? L("Resume Agent Actions") : L("Stop Agent Actions"), systemImage: browser.agentPaused ? "play.fill" : "stop")
                }
                .buttonStyle(DeckButton(kind: .secondary, height: DeckToken.btnHeightSm))
            }
            .padding(.horizontal, DeckToken.s1_5)
            .padding(.top, DeckToken.s2)
            .padding(.bottom, DeckToken.s1)
        }
        .padding(DeckToken.popoverPad)
        .frame(width: 340)
        .background(RoundedRectangle(cornerRadius: DeckToken.popoverRadius, style: .continuous).fill(Color.deck.bgRaised))
        .deckShadow(DeckShadow.level1, cornerRadius: DeckToken.popoverRadius)
    }
}

struct HeadlessPanelRow: View {
    let tab: Tab
    @Environment(Browser.self) private var browser
    @State private var hover = false

    private var tag: String {
        if tab.openerID != nil { return L("Popup") }
        if case .main = tab.storage { return L("Shared login") }
        return L("Empty storage")
    }

    var body: some View {
        HStack(spacing: DeckToken.s2_5) {
            Group {
                if tab.isLoading { Spinner() } else { Favicon(url: tab.faviconURL) }
            }
            .frame(width: 32, height: 32)
            .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(Color.deck.bgField))
            VStack(alignment: .leading, spacing: 3) {
                Text(tab.localizedTitle).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1)
                Text(tab.url.map { u in u.host().map { $0 + u.path } ?? u.absoluteString } ?? "")
                    .deckText(DeckType.mono).foregroundStyle(Color.deck.textTertiary).lineLimit(1).truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if hover {
                IconButton(symbol: "xmark", size: 24, iconSize: 11, tint: .deck.textTertiary, help: L("Close Headless Tab")) { browser.close(tab) }
            } else {
                Text(tag).deckText(DeckType.caption).foregroundStyle(Color.deck.textSecondary)
                    .padding(.horizontal, 7).frame(height: 20)
                    .background(Capsule().fill(Color.deck.bgField))
            }
        }
        .padding(.horizontal, DeckToken.s2_5)
        .padding(.vertical, DeckToken.s2)
        .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(hover ? Color.deck.bgHover : .clear))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .help(tab.url?.absoluteString ?? "")
    }
}

/// Sidebar footer: agent activity tile and resource info
struct Footer: View {
    @Environment(Browser.self) private var browser
    @Binding var showDownloads: Bool
    @Binding var resourcesOpen: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DeckToken.s2) {
            if browser.agentPaused {
                tile(title: L("Agent actions stopped"), detail: L("Blocking control commands from the CLI"), button: L("Resume"), symbol: "play.fill") { browser.agentPaused = false }
            } else if let t = browser.tabs.first(where: { $0.agentActivity != nil }) {
                tile(title: agentTitle(t.agentName), detail: "\(t.localizedTitle) · \(t.agentActivity ?? "")", button: L("Stop"), symbol: "stop.fill", badge: true) {
                    browser.agentPaused = true
                    for tab in browser.tabs { tab.agentActivity = nil }
                }
            }
            if let release = Updater.shared.available { updateTile(release) }
            HStack(spacing: DeckToken.s0_5) {
                ResourceButton(open: $resourcesOpen)
                Spacer(minLength: 0)
                if browser.downloads.contains(where: { $0.state == .running }) {
                    Button { showDownloads.toggle() } label: { Spinner(size: 13).frame(width: 24, height: 24).contentShape(Rectangle()) }
                        .buttonStyle(PressFade()).help(L("Downloads"))
                } else if !browser.downloads.isEmpty {
                    IconButton(symbol: "arrow.down.circle", size: 24, iconSize: 13, help: L("Downloads")) { showDownloads.toggle() }
                }
                IconButton(symbol: "gearshape", size: 24, iconSize: 13, help: L("Settings (⌘,)")) { browser.openSettings() }
            }
            .anchorPreference(key: DownloadsButtonFrame.self, value: .bounds) { showDownloads ? $0 : nil }
            .deckText(DeckType.caption)
            .foregroundStyle(Color.deck.textSecondary)
            .padding(.trailing, DeckToken.s1)
            .frame(height: 28)
        }
        .padding(.bottom, DeckToken.s1)
        .animation(DeckToken.ease.animation(DeckToken.durBase), value: browser.isAgentBusy)
        .animation(DeckToken.ease.animation(DeckToken.durBase), value: Updater.shared.available)
    }

    /// New version tile: Update downloads, verifies and restarts; progress and errors show in the same tile.
    /// The button sits on its own row so the title and button text fit the sidebar in every language.
    @ViewBuilder private func updateTile(_ release: Updater.Release) -> some View {
        let updater = Updater.shared
        let title = L("Deck %@ is available", release.version)
        switch updater.phase {
        case .idle:
            updateCard(title: title, detail: L("Deck restarts and your tabs come back"), icon: "arrow.down.circle.fill",
                       button: L("Update"), symbol: "arrow.down", kind: .primary) { updater.install() }
        case .downloading(let f):
            updateCard(title: title, detail: L("Downloading… %d%%", Int(f * 100)), spinning: true)
        case .installing:
            updateCard(title: title, detail: L("Restarting Deck…"), spinning: true)
        case .failed(let message):
            updateCard(title: L("Update failed"), detail: message, icon: "exclamationmark.circle.fill",
                       button: L("Try Again"), symbol: "arrow.clockwise") { updater.install() }
        }
    }

    private func updateCard(title: String, detail: String, icon: String = "", spinning: Bool = false, button: String? = nil,
                            symbol: String = "", kind: DeckButton.Kind = .secondary, action: @escaping () -> Void = {}) -> some View {
        VStack(alignment: .leading, spacing: DeckToken.s2) {
            HStack(alignment: .top, spacing: DeckToken.s2_5) {
                if spinning { Spinner(size: 18) } else { Image(systemName: icon).font(.system(size: 18)).foregroundStyle(Color.deck.primaryText) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).deckText(DeckType.body, weight: 600).foregroundStyle(Color.deck.textPrimary).lineLimit(2)
                    Text(detail).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary).lineLimit(3)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            if let button {
                Button(action: action) {
                    HStack(spacing: 5) { Image(systemName: symbol).font(.system(size: 9, weight: .semibold)); Text(button) }
                        .frame(maxWidth: .infinity)
                }.buttonStyle(DeckButton(kind: kind, height: DeckToken.btnHeightSm))
            }
        }
        .padding(DeckToken.s2_5)
        .background(RoundedRectangle(cornerRadius: DeckToken.rMd, style: .continuous).fill(Color.deck.bgHighlight))
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    /// Tile title naming the agent in control. One key per known agent so translations can inflect the name.
    private func agentTitle(_ name: String?) -> String {
        switch name {
        case "claude": L("Claude is in control")
        case "codex": L("Codex is in control")
        case "cursor": L("Cursor is in control")
        case "gemini": L("Gemini is in control")
        case let n?:
            // The Korean value carries a particle marker after %@ (see Korean.resolveParticle)
            {
                let format = L("%@ is in control")
                guard format.hasPrefix("%@") else { return String(format: format, n) }
                return n + Korean.resolveParticle(after: n, in: String(format.dropFirst(2)))
            }()
        case nil: L("An agent is in control")
        }
    }

    private func tile(title: String, detail: String, button: String, symbol: String, badge: Bool = false, action: @escaping () -> Void) -> some View {
        HStack(spacing: DeckToken.s2_5) {
            if badge { AgentBadge() } else { Image(systemName: "pause.circle.fill").font(.system(size: 18)).foregroundStyle(Color.deck.primaryText) }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).deckText(DeckType.body, weight: 600).foregroundStyle(Color.deck.textPrimary).lineLimit(1)
                Text(detail).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button(action: action) {
                HStack(spacing: 5) { Image(systemName: symbol).font(.system(size: 8)); Text(button) }
            }.buttonStyle(DeckButton(kind: .secondary, height: DeckToken.btnHeightSm))
        }
        .padding(DeckToken.s2_5)
        .background(RoundedRectangle(cornerRadius: DeckToken.rMd, style: .continuous).fill(Color.deck.bgHighlight))
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }
}

/// Position of the sidebar footer row that holds the downloads button. Has a value only while the downloads popover is open.
struct DownloadsButtonFrame: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

struct DownloadsPanel: View {
    @Environment(Browser.self) private var browser
    @Binding var visible: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(L("Downloads")).deckText(DeckType.label).foregroundStyle(Color.deck.textTertiary)
                Spacer()
                Button(L("Clear")) { browser.clearFinishedDownloads(); if browser.downloads.isEmpty { visible = false } }
                    .buttonStyle(DeckButton(kind: .ghost, height: DeckToken.btnHeightSm))
            }
            .padding(.leading, DeckToken.s2_5)
            // Rows that no longer fit between the footer and the top bar scroll
            ViewThatFits(in: .vertical) {
                rows
                ScrollView(showsIndicators: false) { rows }
            }
        }
        .padding(DeckToken.popoverPad)
        .frame(width: 320)
        .background(RoundedRectangle(cornerRadius: DeckToken.popoverRadius, style: .continuous).fill(Color.deck.bgRaised))
        .deckShadow(DeckShadow.level1, cornerRadius: DeckToken.popoverRadius)
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(browser.downloads) { d in DownloadRow(item: d) }
        }
    }
}

struct DownloadRow: View {
    let item: DownloadItem
    var body: some View {
        HStack(spacing: DeckToken.s2_5) {
            Image(systemName: "doc").font(.system(size: 14)).foregroundStyle(Color.deck.textSecondary)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(Color.deck.bgField))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.filename).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1).truncationMode(.middle)
                switch item.state {
                case .running:
                    ProgressView(value: item.fraction).progressViewStyle(.linear).tint(Color.deck.primary)
                case .done:
                    Text(L("Done · %@", formatBytes(UInt64(max(item.totalBytes, item.receivedBytes))))).deckText(DeckType.small).foregroundStyle(Color.deck.success)
                case .failed(let m):
                    Text(L("Failed · %@", m)).deckText(DeckType.small).foregroundStyle(Color.deck.danger).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if item.state == .done, let dest = item.destination {
                IconButton(symbol: "folder", size: 24, iconSize: 12, help: L("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([dest]) }
            } else if item.state == .running {
                IconButton(symbol: "xmark", size: 24, iconSize: 11, help: L("Cancel")) { item.download?.cancel(nil) }
            }
        }
        .padding(DeckToken.s1_5)
    }
}

/// Tab context menu. Shortcut hints match the same actions in the menu bar.
struct TabMenu: View {
    let tab: Tab
    @Environment(Browser.self) private var browser

    var body: some View {
        let marked = browser.bookmark(for: tab.url) != nil
        let index = browser.tabs.firstIndex { $0 === tab } ?? 0
        Group {
            Button { browser.reload(tab) } label: { Label(L("Reload"), systemImage: "arrow.clockwise") }
                .keyboardShortcut("r").disabled(tab.isBlank)
            Button { browser.duplicate(tab) } label: { Label(L("Duplicate Tab"), systemImage: "plus.square.on.square") }
                .disabled(tab.isBlank)
            Button { browser.copyLink(tab) } label: { Label(L("Copy Link"), systemImage: "link") }
                .keyboardShortcut("c", modifiers: [.command, .shift]).disabled(tab.url == nil)
            Divider()
            Button { browser.toggleBookmark(tab) } label: { Label(marked ? L("Remove from Bookmarks") : L("Add to Bookmarks"), systemImage: marked ? "star.slash" : "star") }
                .keyboardShortcut("d").disabled(tab.url == nil)
            Button { tab.isSleeping ? browser.wake(tab) : browser.sleep(tab) } label: { Label(tab.isSleeping ? L("Wake") : L("Sleep"), systemImage: tab.isSleeping ? "sun.max" : "moon") }
                .keyboardShortcut("s", modifiers: [.command, .option]).disabled(tab.isBlank)
            Button { browser.toggleKeepAwake(tab) } label: { Label(tab.keepAwake ? L("Allow Sleep") : L("Keep Awake"), systemImage: "cup.and.saucer") }
                .disabled(tab.isBlank)
            Divider()
            Button { browser.closeOthers(tab) } label: { Label(L("Close Other Tabs"), systemImage: "xmark.square") }
                .disabled(browser.tabs.count < 2)
            Button { browser.closeBelow(tab) } label: { Label(L("Close Tabs Below"), systemImage: "arrow.down.to.line") }
                .disabled(index >= browser.tabs.count - 1)
            Button { browser.requestClose(tab) } label: { Label(L("Close Tab"), systemImage: "xmark") }
                .keyboardShortcut("w")
        }
        .labelStyle(.titleAndIcon)
    }
}
