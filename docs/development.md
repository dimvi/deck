# Developing Deck

**English** · [한국어](development.ko.md) · [README](../README.md)

## Build

```sh
scripts/setup-signing.sh   # once: creates a self-signed "Deck Local" certificate in the login keychain
scripts/build.sh           # output: .build/deck/deck.app, .build/deck/deck
scripts/install.sh         # copies the app to ~/Applications and links the CLI and the Claude skill
```

The build calls `swiftc` from the Command Line Tools directly; Xcode is not required, and there is no SwiftPM manifest (the Command Line Tools' SwiftPM manifest library can be out of sync with the compiler). `scripts/build.sh` also regenerates the design tokens, which needs Node.js.

Every build is signed with the same certificate so macOS treats rebuilds as the same app and keeps permissions you granted (Downloads folder access and so on). Without the certificate the build is signed ad hoc and prints a warning; macOS then asks again after every build.

`scripts/install.sh` quits a running Deck through its socket before replacing it, so your tabs are saved.

To try a build without touching your everyday Deck, run an [isolated instance](guide.md#isolated-instance-for-testing).

## Release

```sh
scripts/release.sh   # output: .build/release/Deck-<version>-macos-arm64.zip and its .sha256
```

Before releasing, rename the **Unreleased** section of `CHANGELOG.md` to the version and date; `release.sh` stops if that section is missing and writes it out as the release notes. The version comes from `CFBundleShortVersionString` in `Resources/Info.plist`. The script prints the `gh release create` command to publish the zip. Releases are signed with the local "Deck Local" certificate, not an Apple Developer ID, so they are not notarized; the README explains how users open them. Signing every release with the same certificate keeps macOS permissions across updates.

Deck updates itself from the latest GitHub release (`Updater`). It looks for the assets `Deck-<version>-macos-arm64.zip` and `.zip.sha256` that `release.sh` makes, so keep those names. Before swapping the app it checks the checksum, the bundle ID and version, and that the new app is signed with the same certificate as the running one; a build signed ad hoc or with another certificate cannot update itself. Drafts and prereleases are ignored. An isolated instance (`DECK_HOME`) never checks.

The app bundles the Claude skill in `Contents/Resources/skill/deck`, and **Deck → Install Command Line Tool…** links it and the CLI into place for users who did not run `scripts/install.sh`.

## Layout

```
Sources/
  DeckProtocol/   socket protocol shared by the app and the CLI (one JSON line in, one JSON line out)
  deck/           the CLI: passes arguments to the app and prints the result
  DeckApp/
    Browser/      tabs, sleep, bookmarks, history and downloads (Browser), tab storage kinds (Models),
                  WKWebView delegates (WebController), agent page script (AgentScript),
                  site permissions, permission and login requests, keychain passwords,
                  login-form and notification shims (PageScripts), private WebKit calls (WebKitSPI),
                  self-update from GitHub Releases (Updater),
                  settings storage, search engines, app language and relaunch (Preferences)
    UI/           SwiftUI views: sidebar, address bar, page card, menus, settings page, changeable menu shortcuts (Shortcuts), tab and memory popover (ResourcePanel), sheets, popovers,
                  error and crash pages, toasts and indicators, off-screen host for headless tabs,
                  window hiding for isolated runs (IsolatedWindows)
    Control/      socket server and command registry; feature modules register commands and help is generated
    Design/       generated Tokens.swift, Theme.swift, and L() for translations
design/           tokens.js, the single source of color, spacing and type tokens
tools/            gen-tokens.mjs: design/tokens.js → Sources/DeckApp/Design/Tokens.swift
scripts/          build.sh, install.sh, setup-signing.sh
skill/deck/       the Claude skill
Resources/        Info.plist, app icon, fonts, translations (*.lproj)
```

## Adding a command

1. Create a file in `Sources/DeckApp/Control/` and register a `Command`. Its `summary`, `details` and `examples` become the `deck help` text.
2. Call the module's `register` from `CommandRegistry.standard`.
3. Commands that change the page set `mutates: true`. They are then blocked by the Stop button, and they call `markAgent` while running to show the yellow markers.

CLI output is plain English and is not translated.

## Design tokens

Edit `design/tokens.js`, then run `node tools/gen-tokens.mjs` (the build runs it too). Never edit `Tokens.swift` by hand.

## Translations

English is the base language. User-facing text in the app goes through `L("English text")`, defined in `Sources/DeckApp/Design/Localization.swift`; values use printf placeholders, as in `L("Close %d Tabs", n)`.

Add the translation to `Resources/ko.lproj/Localizable.strings` as `"English text" = "번역";`. A missing entry falls back to the English text. Info.plist strings (camera, microphone and location prompts) are translated in `InfoPlist.strings`.

Korean particles that depend on the preceding word (을/를, 이/가, 과/와, 으로/로) are written as a marker right after `%@`, for example `"%@을(를) 열지 못했습니다"`. `Korean.resolveParticle` picks the right form at runtime, so keep the markers as they are.

To add a language, create `Resources/<code>.lproj/` with both files and add the code to `CFBundleLocalizations` in `Resources/Info.plist`.
