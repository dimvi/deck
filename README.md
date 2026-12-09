# Deck

**English** · [한국어](README.ko.md)

A lightweight AI browser for macOS. You browse with a normal tab UI; Claude Code, Codex and other coding agents drive the **same tabs and the same logins** through the `deck` CLI.

- **Lightweight.** Native Swift on the system WebKit, no bundled Chromium. The app is 12 MB (a 3.6 MB binary plus fonts). Background tabs hibernate: their web process exits and stops using memory, and at most 6 tabs stay awake.
- **Built for agents.** No browser extension, no remote-debugging port, no separate automation profile. An agent runs `deck read`, `deck click`, `deck type` against the tab you are looking at, already signed in.
- **You stay in control.** While an agent acts, the tab, the page border and the target element are highlighted in yellow. The **Stop** button in the sidebar blocks every action command; reads keep working.
- **Headless tabs for testing.** Agents can open off-screen tabs with an empty cookie jar (or your logins, opt-in) to check their own work without touching your screen.

> Requires macOS 14 or later. The app UI is available in English and Korean (it follows your macOS language); `deck` CLI output is English.

## Install

```sh
scripts/setup-signing.sh   # once: creates a self-signed "Deck Local" code-signing certificate
scripts/install.sh
```

| What | Where |
|---|---|
| App | `~/Applications/deck.app` |
| CLI | `~/.local/bin/deck` (a link to `deck-cli` inside the app) |
| Claude skill | `~/.claude/skills/deck` (a link to `skill/deck` in this repo) |

To use Deck as your default browser, choose **Deck → Set as Default Browser** from the app menu.

The build uses `swiftc` from the Command Line Tools; Xcode is not required. Signing every build with the same certificate keeps macOS permissions (such as Downloads folder access) across rebuilds.

## How agents use it

```sh
deck help              # every command and how to use it
deck tabs              # open tabs, including hibernated ones
deck find tripo        # search titles, URLs and page text
deck read 3            # page text plus actionable elements (@e1 …)
deck click 3 @e12      # act on an element
deck shot 3            # screenshot, prints the PNG path
```

`deck help` is the single source of truth for commands. If the app is not running, the CLI launches it in the background.

The Claude skill in `skill/deck` teaches Claude Code when to reach for Deck (for example "check the page I have open") and to confirm before irreversible actions such as posting, paying or deleting.

### Headless tabs

```sh
deck open localhost:3000 --headless          # isolated storage, no cookies or logins
deck open github.com --headless --login      # shares your logins
```

Headless tabs never appear in the sidebar, never switch your current tab and show no yellow markers. They render in an off-screen 1280×820 window, so `read`, `click` and `shot` behave as they do on normal tabs. Up to 4 can be open; each closes itself after 10 idle minutes. Downloads go to `$TMPDIR/deck/downloads/`, file pickers are filled with `deck upload`, and camera, microphone and external-app requests are refused.

## Browser features

- **Tab hibernation.** Only the tab you are viewing stays alive. A tab you leave hibernates after 15 seconds and reloads at the same scroll position when you return. Tabs playing audio, using the camera, showing a dialog or recently driven by an agent are kept awake. Pin a tab awake with the cup button or right-click → **Keep Awake**.
- **Private tabs** (⇧⌘N) live in the sidebar next to normal tabs, share one cookie jar among themselves and leave nothing behind when the last one closes.
- **Address bar autocompletion** from bookmarks and frequently visited sites; ⌘↑ / ⌘↓ move between tabs.
- **Site dialogs and permissions** appear as sheets on the page card, so other tabs stay usable. Camera, microphone, location, notifications, pop-ups and multiple downloads can be remembered per site. Passwords are saved in the macOS login keychain.
- **Error pages** for offline, unknown host, refused connection (with a dev-server hint for `localhost`), timeouts and certificate errors.

Tune hibernation with `defaults`:

```sh
defaults write dev.deck.browser sleepAfter -int 60   # seconds before a tab hibernates
```

## Data

Stored in `~/Library/Application Support/deck/`: `session.json`, `bookmarks.json`, `history.json` (last 5,000 visits), `permissions.json`, `password-never.json`, and the CLI socket `deck.sock` (mode 600). Cookies live in the default WebKit data store. Private and headless tabs are never written to these files.

## Layout

```
Sources/
  DeckProtocol/  socket protocol shared by the app and the CLI (one JSON line in, one JSON line out)
  deck/          the CLI
  DeckApp/
    Browser/     tabs, hibernation, bookmarks, history, downloads, WKWebView delegates, page scripts
    UI/          SwiftUI views: sidebar, address bar, page card, sheets, popovers, headless host window
    Control/     socket server and command registry (commands register themselves; help is generated)
    Design/      generated design tokens
design/          tokens.js, the single source of color, spacing and type tokens
tools/           token generator (design/tokens.js → Tokens.swift)
scripts/         build, install, signing setup
skill/deck/      Claude skill
```

To add a command, create a file in `Sources/DeckApp/Control/`, register a `Command` (its `summary`, `details` and `examples` become `deck help`), and call its `register` from `CommandRegistry.standard`. Commands that change the page set `mutates: true`, which makes them respect the Stop button and show the yellow markers.

User-facing text in the app goes through `L("English text")`; add its Korean translation to `Resources/ko.lproj/Localizable.strings`. CLI output stays plain English.

The full design notes (in Korean) are in [README.ko.md](README.ko.md).

## License

[MIT](LICENSE). Bundled Pretendard fonts are under the SIL Open Font License; see `Resources/Fonts/LICENSE.txt`.
