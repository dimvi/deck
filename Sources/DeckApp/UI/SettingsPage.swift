import AppKit
import DeckProtocol
import SwiftUI

/// Settings that live outside Browser
@MainActor @Observable
final class SettingsModel {
    var language: String? = AppLanguage.override { didSet { if language != oldValue { AppLanguage.override = language } } }
    var engine = SearchEngine.current { didSet { SearchEngine.current = engine } }
    private(set) var isDefaultBrowser = false
    private(set) var toolInstalled = false

    var needsRelaunch: Bool { (language ?? AppLanguage.system) != AppLanguage.running }

    func refresh() {
        language = AppLanguage.override
        let handler = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!)
        isDefaultBrowser = handler.flatMap { Bundle(url: $0)?.bundleIdentifier } == DeckProtocol.bundleID
        toolInstalled = MainMenu.commandLineToolInstalled
    }
}

/// Settings, shown in a tab of its own (Browser.openSettings)
struct SettingsPage: View {
    @Environment(Browser.self) private var browser
    @State private var model = SettingsModel()

    var body: some View {
        @Bindable var model = model
        @Bindable var browser = browser
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(L("Settings")).deckText(DeckType.display).foregroundStyle(Color.deck.textPrimary)
                section(L("General")) {
                    SettingsRow(title: L("Language"), note: L("Applies after Deck reopens")) {
                        if model.needsRelaunch { Button(L("Reopen")) { Relaunch.request() }.buttonStyle(DeckButton(kind: .primary)) }
                        SettingsMenu(selection: $model.language,
                                     options: [(nil, L("System (%@)", AppLanguage.name(AppLanguage.system)))] + AppLanguage.all.map { ($0.code, $0.name) })
                    }
                    SettingsRow(title: L("Search engine"), note: L("Used when you type a search in the address bar")) {
                        SettingsMenu(selection: $model.engine, options: SearchEngine.allCases.map { ($0, $0.name) })
                    }
                    SettingsRow(title: L("Default browser"), note: L("Opens links from other apps in Deck"), last: true) {
                        if model.isDefaultBrowser { SettingsStatus(text: L("Deck is the default")) } else {
                            Button(L("Make Default")) { MainMenu.setDefaultBrowser() }.buttonStyle(DeckButton())
                        }
                    }
                }
                section(L("Tabs")) {
                    SettingsRow(title: L("Sleep tabs after"), note: L("Tabs you aren’t viewing sleep to free memory")) {
                        SettingsMenu(selection: $browser.sleepAfter, options: durations([15, 30, 60, 300, 900], current: browser.sleepAfter))
                    }
                    SettingsRow(title: L("Active tab limit"), note: L("How many tabs can stay awake at once"), last: true) {
                        SettingsStepper(value: $browser.maxLive, range: 1...30)
                    }
                }
                section(L("Keyboard Shortcuts")) {
                    ForEach(Array(ShortcutAction.allCases.enumerated()), id: \.element) { i, action in
                        ShortcutRow(action: action, last: i == ShortcutAction.allCases.count - 1)
                    }
                }
                section(L("Agents")) {
                    SettingsRow(title: L("Command line tool"), note: L("The deck command and Claude skill that agents use")) {
                        if model.toolInstalled { SettingsStatus(text: L("Installed")) } else {
                            Button(L("Install")) { MainMenu.installCommandLineTool(); model.refresh() }.buttonStyle(DeckButton())
                        }
                    }
                    SettingsRow(title: L("Close headless tabs after"), note: L("Time without a command before they close"), last: true) {
                        SettingsMenu(selection: $browser.headlessIdle, options: durations([300, 600, 1200, 1800, 3600], current: browser.headlessIdle))
                    }
                }
                section(L("About")) {
                    SettingsRow(title: "Deck \(Updater.currentVersion)", note: Updater.shared.available.map { L("Deck %@ is available", $0.version) }, last: true) {
                        if Updater.shared.available != nil {
                            // Progress and errors show in the sidebar's update tile
                            Button(L("Update")) { browser.sidebarVisible = true; Updater.shared.install() }.buttonStyle(DeckButton(kind: .primary))
                        } else {
                            Button(L("Check for Updates…")) { Updater.shared.checkNow() }.buttonStyle(DeckButton())
                        }
                    }
                }
            }
            .frame(maxWidth: 560)
            .padding(.horizontal, DeckToken.s6)
            .padding(.vertical, DeckToken.s8)
            .frame(maxWidth: .infinity)
        }
        .onAppear { model.refresh() }
        // Default browser and command line tool can change outside Deck, so look again whenever Deck comes forward
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.refresh() }
    }

    private func section(_ title: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: DeckToken.s2) {
            Text(title).deckText(DeckType.label).foregroundStyle(Color.deck.textSecondary).padding(.leading, DeckToken.s1)
            VStack(spacing: 0) { rows() }
                .padding(.horizontal, DeckToken.s4)
                .background(RoundedRectangle(cornerRadius: DeckToken.rLg, style: .continuous).fill(Color.deck.bgField))
        }
        .padding(.top, DeckToken.s5)
    }

    /// Menu options for a number of seconds. A value set with `defaults write` that is not in the list is added to it.
    private func durations(_ seconds: [Int], current: TimeInterval) -> [(TimeInterval, String)] {
        let f = DateComponentsFormatter()
        f.unitsStyle = .full
        f.allowedUnits = [.hour, .minute, .second]
        f.calendar?.locale = Locale(identifier: AppLanguage.running)
        return Set(seconds + [Int(current)]).sorted().map { (TimeInterval($0), f.string(from: TimeInterval($0)) ?? "\($0)") }
    }
}

struct SettingsRow<Control: View>: View {
    let title: String
    var note: String?
    var last = false
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: DeckToken.s2) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).deckText(DeckType.body, weight: 500).foregroundStyle(Color.deck.textPrimary)
                if let note { Text(note).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: DeckToken.s4)
            control.fixedSize()
        }
        .padding(.vertical, DeckToken.s2)
        .frame(minHeight: 52)
        .overlay(alignment: .bottom) { if !last { Rectangle().fill(Color.deck.borderSubtle).frame(height: 1) } }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// Drop-down that opens a native menu
struct SettingsMenu<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [(value: Value, name: String)]

    var body: some View {
        Menu {
            Picker("", selection: $selection) {
                ForEach(options, id: \.value) { Text($0.name).tag($0.value) }
            }
            .pickerStyle(.inline).labelsHidden()
        } label: {
            HStack(spacing: DeckToken.s2) {
                Text(options.first { $0.value == selection }?.name ?? "")
                Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(Color.deck.textSecondary)
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(DeckButton())
    }
}

struct SettingsStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 2) {
            IconButton(symbol: "minus", size: 26, iconSize: 11, disabled: value <= range.lowerBound) { value -= 1 }
            Text("\(value)").deckText(DeckType.bodyStrong).monospacedDigit().foregroundStyle(Color.deck.textPrimary).frame(minWidth: 24)
            IconButton(symbol: "plus", size: 26, iconSize: 11, disabled: value >= range.upperBound) { value += 1 }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: DeckToken.rSm, style: .continuous).fill(Color.deck.bgField))
    }
}

struct SettingsStatus: View {
    let text: String
    var body: some View {
        HStack(spacing: DeckToken.s1_5) {
            Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.deck.success)
            Text(text).deckText(DeckType.small).foregroundStyle(Color.deck.textSecondary)
        }
    }
}
