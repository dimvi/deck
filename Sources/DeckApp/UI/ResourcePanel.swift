import SwiftUI

/// Position of the sidebar footer's tab count and memory button. Has a value only while its popover is open.
struct ResourceButtonFrame: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

/// Tab count and memory in the sidebar footer. Clicking opens ResourcePanel.
struct ResourceButton: View {
    @Environment(Browser.self) private var browser
    @Binding var open: Bool
    @State private var hover = false

    var body: some View {
        let label = L("Active tabs %d / %d", browser.liveCount, browser.maxLive) + " · " + L("Memory %@", formatBytes(browser.memoryBytes))
        Button { open.toggle() } label: {
            HStack(spacing: DeckToken.s2_5) {
                stat("square.on.square", "\(browser.liveCount) / \(browser.maxLive)")
                stat("memorychip", formatBytes(browser.memoryBytes))
            }
            .foregroundStyle(open ? Color.deck.textPrimary : Color.deck.textSecondary)
            .padding(.horizontal, DeckToken.s2_5)
            .frame(height: 24)
            .background(RoundedRectangle(cornerRadius: DeckToken.rXs + 2, style: .continuous).fill(open ? Color.deck.bgPressed : hover ? Color.deck.bgHover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .onHover { hover = $0 }
        .anchorPreference(key: ResourceButtonFrame.self, value: .bounds) { open ? $0 : nil }
        .help(label)
        .accessibilityLabel(label)
    }

    private func stat(_ symbol: String, _ value: String) -> some View {
        HStack(spacing: DeckToken.s1) {
            Image(systemName: symbol).font(.system(size: 11, weight: .medium))
            Text(value).monospacedDigit().lineLimit(1)
        }
    }
}

/// Popover listing the tabs that are awake: why each one is, how much memory it uses, and a button to put it to sleep
struct ResourcePanel: View {
    @Environment(Browser.self) private var browser
    let close: () -> Void

    var body: some View {
        // Redraws every second for the countdown to sleep
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let others = browser.sleepableOthers(now: ctx.date)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(L("Active tabs %d / %d", browser.liveCount, browser.maxLive))
                    Spacer()
                    Text(formatBytes(browser.memoryBytes))
                }
                .deckText(DeckType.bodyStrong).monospacedDigit()
                .foregroundStyle(Color.deck.textPrimary)
                .padding(.horizontal, DeckToken.s2_5)
                .padding(.vertical, DeckToken.s2)
                ViewThatFits(in: .vertical) {
                    rows(ctx.date)
                    ScrollView { rows(ctx.date) }
                }
                if !others.isEmpty {
                    Rectangle().fill(Color.deck.borderSubtle).frame(height: 1)
                        .padding(.horizontal, DeckToken.s2_5).padding(.vertical, DeckToken.s1_5)
                    SleepOthersRow(freed: browser.memoryFreed(bySleeping: others)) { browser.sleepAll(others) }
                }
            }
        }
        .padding(DeckToken.popoverPad)
        .frame(width: 340)
        .background(RoundedRectangle(cornerRadius: DeckToken.popoverRadius, style: .continuous).fill(Color.deck.bgRaised))
        .deckShadow(DeckShadow.level1, cornerRadius: DeckToken.popoverRadius)
        .onAppear { browser.refreshMemory() }
    }

    private func rows(_ now: Date) -> some View {
        let items = browser.tabMemory()
        // Room for the moon buttons, only when a row has one. Otherwise the figures line up with the total above.
        let moons = items.contains { browser.canSleepFromPanel($0.tab) }
        return VStack(spacing: 2) {
            ForEach(items) { m in ResourceRow(item: m, now: now, moons: moons, close: close) }
            if !browser.headlessTabs.isEmpty {
                line("rectangle.dashed", "\(L("Headless Tabs")) \(browser.headlessTabs.count)", browser.headlessMemory, moons)
            }
            line("macwindow", L("Deck app"), browser.appMemory, moons)
        }
    }

    private func line(_ symbol: String, _ title: String, _ bytes: UInt64, _ moons: Bool) -> some View {
        HStack(spacing: DeckToken.s2_5) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.deck.textSecondary).frame(width: DeckToken.favSize)
            Text(title).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary)
            Spacer(minLength: 0)
            Text(formatBytes(bytes)).deckText(DeckType.small).monospacedDigit().foregroundStyle(Color.deck.textPrimary)
            if moons { Spacer().frame(width: 24) }
        }
        .padding(.leading, DeckToken.s2_5).padding(.trailing, moons ? DeckToken.s1_5 : DeckToken.s2_5)
        .frame(height: DeckToken.tabHeight)
    }
}

private struct ResourceRow: View {
    let item: TabMemory
    let now: Date
    let moons: Bool
    let close: () -> Void
    @Environment(Browser.self) private var browser
    @State private var hover = false

    var body: some View {
        let tab = item.tab
        HStack(spacing: DeckToken.s2_5) {
            Button { browser.activate(tab); close() } label: {
                HStack(spacing: DeckToken.s2_5) {
                    Favicon(url: tab.faviconURL)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(tab.localizedTitle).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).lineLimit(1)
                        Text(browser.awakeReason(tab, now: now)?.text ?? L("Sleeping soon"))
                            .deckText(DeckType.caption).monospacedDigit().foregroundStyle(Color.deck.textSecondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if item.shared {
                        Text(L("Shared")).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary)
                    } else {
                        Text(item.bytes.map(formatBytes) ?? "–").deckText(DeckType.small).monospacedDigit().foregroundStyle(Color.deck.textPrimary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressFade())
            .help(item.shared ? L("Uses the same memory as the tab above") : tab.url?.absoluteString ?? "")
            if browser.canSleepFromPanel(tab) {
                IconButton(symbol: "moon", size: 24, iconSize: 12, help: L("Sleep")) { browser.sleepAll([tab]) }
                    .accessibilityLabel(L("Sleep"))
            } else if moons {
                Spacer().frame(width: 24)
            }
        }
        .padding(.leading, DeckToken.s2_5).padding(.trailing, moons ? DeckToken.s1_5 : DeckToken.s2_5)
        .padding(.vertical, DeckToken.s1_5)
        .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(hover ? Color.deck.bgHover : .clear))
        .onHover { hover = $0 }
    }
}

private struct SleepOthersRow: View {
    let freed: UInt64
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: DeckToken.s2_5) {
                Image(systemName: "moon").font(.system(size: 12, weight: .medium)).foregroundStyle(Color.deck.textSecondary).frame(width: DeckToken.favSize)
                Text(L("Sleep All Other Tabs")).deckText(DeckType.body).foregroundStyle(Color.deck.textPrimary).fixedSize()
                Spacer(minLength: DeckToken.s2)
                if freed > 0 {
                    // Only the amount where the whole phrase doesn't fit
                    ViewThatFits(in: .horizontal) {
                        Text(L("Frees about %@", formatBytes(freed)))
                        Text(formatBytes(freed))
                    }
                    .deckText(DeckType.small).monospacedDigit().foregroundStyle(Color.deck.textSecondary)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, DeckToken.s2_5)
            .frame(height: DeckToken.tabHeight)
            .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(hover ? Color.deck.bgHover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFade())
        .onHover { hover = $0 }
    }
}

private extension Browser {
    /// Whether the tab's row gets a button to put it to sleep
    func canSleepFromPanel(_ t: Tab) -> Bool { t.id != activeID && t.pendingDialog == nil }
}
