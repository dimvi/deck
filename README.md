<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**A lightweight AI browser for macOS.<br>Your coding agent works in your real tabs, already signed in.**

<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/Swift-WebKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift + WebKit" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB app" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT license" /></a>

**English** · [한국어](README.ko.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck with Claude clicking a link: the page has a yellow border, the target link has a yellow ring labelled 'Click · @e15', and the sidebar shows 'Claude is in control' with a Stop button" /></p>

Deck is a small, native macOS browser you can use every day. Claude Code, Codex, or any agent that can run a shell command drives it through the `deck` CLI: it reads the tab you are looking at, clicks and types with your logins, and every action shows up on screen in yellow.

Agent browsing usually means a trade-off. A headless browser is signed out of everything. An extension takes over your Chrome while it works. A Chromium-based AI browser is heavy and comes with its own built-in agent. Deck is just the browser: light, with your sessions, and open to whichever agent you already use.

## Why Deck

- **Light.** Native Swift on the system WebKit, no bundled Chromium. The app is 12 MB. Background tabs sleep and free their memory; at most 6 tabs stay awake.
- **Your agent, your logins.** No extension, no remote-debugging port, no separate automation profile. The agent works in the same tabs you do.
- **You see every action, and can stop it.** The tab, the page border and the target element light up in yellow. **Stop** in the sidebar blocks all actions; reading keeps working.
- **Headless tabs for testing.** Agents can open off-screen tabs, with an empty cookie jar or with your logins, to check their own work without touching your screen.

## Quick start

Requires macOS 14+ on Apple Silicon, the Xcode Command Line Tools (`xcode-select --install`) and Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh            # once: local code-signing certificate
scripts/build.sh && scripts/install.sh
```

This installs `~/Applications/deck.app`, the `deck` CLI in `~/.local/bin` (make sure it is on your `PATH`), and a skill for Claude Code. To make Deck your default browser, choose **Deck → Set as Default Browser**.

## Ask your agent

With the skill installed, Claude Code reaches for Deck on its own. Other agents only need one line in `AGENTS.md`: *"Use the `deck` CLI to read and drive my browser. Run `deck help` first."*

| You say | The agent runs |
|---|---|
| "Summarize the page I have open" | `deck tabs` → `deck read current` |
| "Find my Jira tab and tell me what's blocked" | `deck find jira` → `deck read 5` |
| "Fill in this form from my notes" | `deck read 3` → `deck type 3 @e7 "…"` (asks before submitting) |
| "Open localhost:3000 and check the signup page" | `deck open localhost:3000 --headless` → `deck shot 9` |
| "Download last month's invoice" | `deck click 4 @e21` → `deck downloads` |

Agents confirm before anything hard to undo, such as posting, paying, deleting or sending. Full command reference: `deck help`.

## How it works

- The app listens on a local Unix socket (mode 600). The CLI sends one JSON line per command and prints the reply.
- `deck read` returns the page text and numbers every actionable element (`@e1`, `@e2`, …). Action commands take those refs.
- Agent scripts run in a separate WebKit content world, so pages cannot see or tamper with them.
- Sleeping tabs give their web process back to the system and reload where you left off.

## Documentation

- [User guide](docs/guide.md): tabs and sleep, private and headless tabs, dialogs and permissions, data files, settings, limitations
- [Development](docs/development.md): building, project layout, adding a command, design tokens, translations

## Status

Deck is early (0.1). There are no signed releases yet, so you build it from source. Known limitations are listed in the [user guide](docs/guide.md#limitations). Issues and pull requests are welcome.

## License

[MIT](LICENSE). Bundled Pretendard fonts are under the SIL Open Font License.
