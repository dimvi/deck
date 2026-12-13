import SwiftUI

struct RootView: View {
    @Environment(Browser.self) private var browser
    @Environment(AddressModel.self) private var address
    @State private var headlessOpen = false
    @State private var resourcesOpen = false

    var body: some View {
        let secret = browser.activeTab?.isSecret == true
        HStack(spacing: 0) {
            if browser.sidebarVisible {
                Sidebar(headlessOpen: $headlessOpen, resourcesOpen: $resourcesOpen).transition(.move(edge: .leading))
            }
            VStack(spacing: 0) {
                TopBar().zIndex(1)
                WebArea()
            }
            .padding(.bottom, DeckToken.pageInset)
            .padding(.trailing, DeckToken.pageInset)
            .padding(.leading, browser.sidebarVisible ? 0 : DeckToken.pageInset)
        }
        // The address suggestion list must float above the web page, so draw it at the outermost level, aligned to the address bar
        .overlayPreferenceValue(AddressFieldFrame.self) { anchor in
            GeometryReader { g in
                if address.editing, let anchor {
                    let r = g[anchor]
                    SuggestionList(width: r.width).offset(x: r.minX, y: r.maxY + 6)
                } else if let anchor {
                    AddressPopoverLayer(field: g[anchor])
                }
            }
        }
        // The headless tab popover also floats above the web page, so draw it at the outermost level. Clicking outside closes it.
        .overlayPreferenceValue(HeadlessRowFrame.self) { anchor in
            GeometryReader { g in
                if let anchor {
                    let r = g[anchor]
                    Color.clear.contentShape(Rectangle()).onTapGesture { headlessOpen = false }
                    HeadlessPanel().offset(x: r.maxX + DeckToken.s2, y: r.minY - DeckToken.s2)
                }
            }
        }
        // Tab and memory popover, above the sidebar footer
        .overlayPreferenceValue(ResourceButtonFrame.self) { anchor in
            GeometryReader { g in
                if let anchor {
                    let r = g[anchor]
                    Color.clear.contentShape(Rectangle()).onTapGesture { resourcesOpen = false }
                    ResourcePanel { resourcesOpen = false }
                        .frame(height: max(0, r.minY - DeckToken.s2 - DeckToken.topBarHeight), alignment: .bottom)
                        .offset(x: r.minX, y: DeckToken.topBarHeight)
                }
            }
        }
        .onChange(of: browser.sidebarVisible) { resourcesOpen = false }
        // The quit confirmation covers the whole window
        .overlay { if browser.confirmingQuit { QuitSheet() } }
        .onChange(of: browser.activeID) { browser.addressPopover = nil }
        .onChange(of: browser.headlessTabs.isEmpty) { _, empty in if empty { headlessOpen = false } }
        // While a private tab is shown, tint the window background (sidebar, toolbar) dark purple
        .background {
            ZStack {
                DeckMaterialView(spec: DeckMaterial.chrome)
                Color.deck.secretChrome.opacity(secret ? 1 : 0)
            }
            .animation(DeckToken.ease.animation(DeckToken.durBase), value: secret)
        }
        .ignoresSafeArea()
        .frame(minWidth: 720, minHeight: 480)
    }
}

/// Toolbar above the web page: back, forward, reload and the address bar. When the sidebar is hidden, the traffic-light space and sidebar button move here too.
struct TopBar: View {
    @Environment(Browser.self) private var browser

    var body: some View {
        let tab = browser.activeTab
        HStack(spacing: 2) {
            if !browser.sidebarVisible {
                Spacer().frame(width: 70)
                IconButton(symbol: "sidebar.left", help: L("Sidebar (⌘S)")) { withAnimation(DeckToken.ease.animation(DeckToken.durBase)) { browser.sidebarVisible.toggle() } }
                    .padding(.trailing, DeckToken.s1)
            }
            IconButton(symbol: "chevron.left", disabled: !(tab?.canGoBack ?? false), help: L("Back (⌘[)")) { tab?.webView?.goBack() }
            IconButton(symbol: "chevron.right", disabled: !(tab?.canGoForward ?? false), help: L("Forward (⌘])")) { tab?.webView?.goForward() }
            IconButton(symbol: tab?.isLoading == true ? "xmark" : "arrow.clockwise", disabled: tab?.url == nil, help: L("Reload (⌘R)")) {
                if tab?.isLoading == true { tab?.webView?.stopLoading() } else { reload(tab) }
            }
            AddressField()
                .frame(maxWidth: .infinity)
                .padding(.leading, DeckToken.s2)
            // With the sidebar hidden, its update tile can't be seen: this opens the sidebar to show it
            if !browser.sidebarVisible, Updater.shared.available != nil {
                IconButton(symbol: "arrow.down.circle.fill", tint: .deck.primaryText, help: L("Update Available")) {
                    withAnimation(DeckToken.ease.animation(DeckToken.durBase)) { browser.sidebarVisible = true }
                }
                .padding(.leading, DeckToken.s1)
            }
        }
        .frame(height: DeckToken.topBarHeight)
        .background(WindowDragArea())
    }

    private func reload(_ tab: Tab?) {
        guard let tab else { return }
        if tab.loadError != nil, let url = tab.loadError?.url ?? tab.url { browser.load(tab, url: url) } else { browser.reload(tab) }
    }
}

/// The address bar's frame, used to place the suggestion list right below it.
struct AddressFieldFrame: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}
