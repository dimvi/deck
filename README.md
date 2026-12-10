<div align="center">

<img src="assets/icon.png" width="96" height="96" alt="Deck" />

# Deck

**A lightweight macOS browser you share with your AI agent**

<a href="https://github.com/dimvi/deck/releases/latest"><img src="https://img.shields.io/github/v/release/dimvi/deck?style=flat-square&label=download&color=111111" alt="Download" /></a>
<img src="https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
<img src="https://img.shields.io/badge/app-12%20MB-FFD000?style=flat-square" alt="12 MB" />
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="MIT" /></a>

**English** · [한국어](README.ko.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt-BR.md) · [Русский](README.ru.md) · [Italiano](README.it.md)

</div>

<p align="center"><img src="assets/screenshot.png" width="820" alt="Deck while Claude clicks a link: the page is outlined in yellow and the sidebar shows a Stop button" /></p>

Deck is a browser for everyday use that Claude Code, Codex and other agents can use too.\
Ask your agent to "sum up the page I'm on" and it looks at the tab you already have open.\
No new window, no logging in again.

- **Small.** 12 MB, built on the WebKit that ships with macOS instead of Chromium.\
  Tabs you aren't looking at go to sleep and give their memory back.
- **No second login.** Your agent uses the tabs you use.\
  No extension, no separate automation browser.
- **You see what it's doing.** Whatever the agent clicks lights up in yellow.\
  One Stop button halts it.
- **Tests stay out of sight.** When an agent checks a page it built, it opens a tab that never shows up on your screen.

## Install

macOS 14 or later, Apple Silicon.

1. Download the zip from [Releases](https://github.com/dimvi/deck/releases/latest) and unzip it.
2. Move `deck.app` to Applications and open it.
3. From the menu bar, choose **Deck → Install Command Line Tool…**\
   This adds the `deck` command, plus the Deck skill if you use Claude Code.

> [!NOTE]
> The first time you open Deck, macOS says it can't verify the app.\
> That's because Deck isn't signed with an Apple developer account yet.\
> Go to **System Settings → Privacy & Security** and click **Open Anyway**.\
> Or run `xattr -dr com.apple.quarantine /Applications/deck.app` in Terminal.

<details>
<summary>Build from source</summary>

You need the Xcode Command Line Tools and Node.js.

```sh
git clone https://github.com/dimvi/deck.git && cd deck
scripts/setup-signing.sh   # once
scripts/build.sh && scripts/install.sh
```

</details>

## Try asking

With the skill installed, Claude Code reaches for Deck by itself.\
For other agents, add one line to `AGENTS.md`: *Use the `deck` CLI to read and drive my browser. Run `deck help` first.*

| Ask | What happens |
|---|---|
| "Sum up the page I'm on" | Reads the tab you're looking at |
| "Find my Jira tab and tell me what's blocked" | Finds the tab and reads it |
| "Fill in this form from my notes" | Fills it in, then asks before submitting |
| "Open localhost:3000 and check the signup page" | Checks it in a hidden tab |
| "Download last month's invoice" | Clicks through and downloads it |

## Safety

> [!WARNING]
> Your agent acts as you.\
> It can read your mail, post, pay and delete, just like you can.
> - Web pages can hide instructions meant to trick AI agents. If something looks off, press Stop.
> - While Deck is running, any program on your Mac account can control it. Only install it on a Mac you trust.
> - Some sites don't allow automation. What your agent does with your account is on you.
>
> More in [SECURITY.md](SECURITY.md).

## More

- [User guide](docs/guide.md)
- [Development](docs/development.md)
- License: [MIT](LICENSE)
