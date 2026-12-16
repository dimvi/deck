# Deck user guide

**English** · [한국어](guide.ko.md) · [README](../README.md)

- [Using Deck with an agent](#using-deck-with-an-agent)
- [Headless tabs](#headless-tabs)
- [Tab sleep](#tab-sleep)
- [Settings](#settings)
- [Private tabs](#private-tabs)
- [Address bar and tab navigation](#address-bar-and-tab-navigation)
- [Dialogs and site permissions](#dialogs-and-site-permissions)
- [Data](#data)
- [Isolated instance (for testing)](#isolated-instance-for-testing)
- [Limitations](#limitations)

## Using Deck with an agent

```sh
deck help              # every command and how to use it
deck tabs              # open tabs, including sleeping ones
deck find tripo        # search titles, URLs and page text
deck read 3            # page text plus actionable elements (@e1 …)
deck click 3 @e12      # act on an element
deck shot 3            # screenshot, prints the PNG path
```

`deck help` is the single source of truth for commands. If the app is not running, the CLI launches it in the background.

While an action command runs, the user sees yellow markers: a badge on the tab, a border around the page and a ring on the target element. **Stop** at the bottom of the sidebar blocks action commands; read commands keep working.

The Claude skill in `skill/deck` tells Claude Code when to use Deck and to confirm before anything hard to undo. Agents answer page dialogs with `deck dialog`, and `deck tabs` shows each tab's dialog, crash, error and blocked-popup state.

## Headless tabs

For testing that has nothing to do with the user's screen.

```sh
deck open localhost:3000 --headless          # its own empty storage: no cookies, no logins
deck open github.com --headless --login      # shares the user's logins
```

- They never appear in the tab list, never show yellow markers to the user and never change the current tab. The web view lives in an off-screen 1280×820 window, so `read`, `click` and `shot` work as they do on normal tabs.
- They do not sleep. Instead, each closes itself after 10 minutes without a command. Up to 4 can be open; pop-ups a page opens (login windows, for example) do not count.
- Anything that would surface on the user's screen is blocked. Downloads go to `$TMPDIR/deck/downloads/` and their paths appear in `deck tabs`. File pickers never open; fill them with `deck upload`. Camera and microphone requests are refused, and external-app URLs such as `mailto:` are not opened.
- While headless tabs exist, a "Headless tabs" row appears below the tab list. Its popover lists each one with title, URL and storage kind (empty, shared login, pop-up), and lets you close them or stop agent actions.

## Tab sleep

To save resources, only the tab you are viewing stays alive; the others sleep. A sleeping tab's web process exits and uses no memory. Open it again and the page reloads at the same scroll position.

- A tab you leave sleeps after 15 seconds, so switching back and forth briefly keeps its state.
- To keep a tab awake, use the cup button that appears on hover, or right-click → **Keep Awake**. A kept-awake tab always shows a yellow cup, stays awake across restarts and ignores the limit. Putting it to sleep yourself (⌥⌘S, `deck sleep`) turns this off.
- These tabs are not put to sleep right away:
  - tabs playing sound or using the camera or microphone
  - tabs showing a dialog
  - background tabs still loading for the first time (up to 1 minute)
  - tabs an agent used through `deck` (for 2 minutes), so page state survives while the agent prepares its next command
  - a login pop-up and the tab that opened it, while you are looking at either
- Even with these exceptions, no more than 6 tabs stay awake (the limit).
- Putting the tab you are viewing to sleep (⌥⌘S) keeps you on it: the page shows a moon until you click it, which wakes the tab.
- **Tab → Sleep All Tabs** (⌘.) puts every tab to sleep, the one you are viewing included, so Deck uses almost no memory while you work elsewhere. It leaves out the same tabs as **Sleep All Other Tabs** below, except that a tab an agent used stays awake only while a `deck` command is still running on it. Change its shortcut in [Settings](#settings).

Change the sleep time and the limit in [Settings](#settings).

The numbers at the bottom of the sidebar are the active tabs and their limit, then the memory Deck uses. Click them to list the awake tabs, largest memory first, with why each is awake or how long until it sleeps.

- Click a row to go to that tab, or its moon button to put it to sleep now.
- **Sleep All Other Tabs** leaves out the tab you are viewing, Keep Awake tabs, tabs using the camera or microphone, tabs showing a dialog, a sign-in pop-up and its opener, and tabs an agent is using. Tabs playing sound are put to sleep.
- When several tabs share one web process, only the first shows the memory and the others say "Shared".

## Settings

**Deck → Settings…**, ⌘, or the gear at the bottom of the sidebar opens it in a tab, or goes to that tab if it is already open.

| Setting | What it does |
|---|---|
| Language | Follows macOS by default. A change applies after Deck reopens |
| Search engine | Google, Naver, Bing or DuckDuckGo |
| Default browser | Opens links from other apps in Deck |
| Sleep tabs after | 15 seconds by default |
| Active tab limit | 6 by default |
| Command line tool | Installs the `deck` command and the Claude skill |
| Close headless tabs after | 10 minutes after the last command by default |
| Keyboard shortcuts | Click a shortcut and press new keys. Esc cancels, Delete removes it, the arrow button restores the default. A shortcut another menu item uses is refused |

## Private tabs

Open one with the private button on the right of the "New Tab" row, **File → New Private Tab**, or ⇧⌘N. Private tabs live in the sidebar next to normal tabs instead of in a separate window.

- While a private tab is shown, the sidebar and toolbar turn a dark violet and the address bar shows a "Private" chip.
- Private tabs share one cookie jar among themselves. When the last one closes, its cookies and site data are gone.
- They are never saved to session restore, history or Reopen Closed Tab (⌘⇧T), and they disappear when the app quits.
- They sleep like normal tabs and keep their private logins across sleep.
- Tabs opened from a private tab (⌘-click, pop-ups) are private too.

## Address bar and tab navigation

Type the start of an address and Deck completes the rest; press Return to open the site's home page (`git` → `github.com`). `www.` is optional.

- Bookmarked sites come first, then frequently visited ones. Only sites whose home page you opened, or that you visited at least three times, are completed. Sites you only passed through to log in (`accounts.`, `login.`, …) are skipped.
- To search for exactly what you typed, delete the completion with ⌫ or pick the search row with ↓.
- Nothing is completed while a Korean (or other IME) composition is in progress.

⌘↑ and ⌘↓ move to the tab above or below, wrapping around at the ends, even while focus is in a page field or the address bar. Drag tabs and bookmarks in the sidebar to reorder them: drop on the top half of a row to go before it, on the bottom half to go after.

## Dialogs and site permissions

Page dialogs and permission requests appear as sheets attached to the top of the page card. Only that tab is covered; other tabs and the sidebar stay usable.

| Kind | Behavior |
|---|---|
| `alert`, `confirm`, `prompt` | Shows the origin (site address). From the second dialog on a page, you can choose "Stop showing dialogs from this page" |
| Leave confirmation (`beforeunload`) | Asks when you close the tab or navigate away, if the page requests it |
| HTTP login (Basic, Digest, NTLM) | Asks for username and password. Cancels after three failures. Warns on unencrypted connections |
| Camera, microphone, screen sharing, location | Allow or don't allow. "Remember for this site" saves the choice per site |
| Opening an external app (`zoommtg:` …) | Shows the app's name and icon. `mailto:` and `tel:` links you clicked yourself open without asking |
| Multiple downloads | Asks from the second download on a page |
| Page not responding | Offers Wait or Reload Page, and closes itself if the page recovers |

Notification requests, password-save offers and blocked pop-ups show an indicator on the right of the address bar (bell, key, pop-up count) with a popover to answer. The lock on the left opens site info, where you can change per-site permissions (camera, microphone, location, notifications, pop-ups, multiple downloads) or clear cookies.

- **Pop-ups:** windows opened without a user gesture are blocked and counted in the address bar. Windows opened by `deck` commands count as user gestures.
- **Passwords:** Deck offers to save on login form submit and lists saved accounts when a login field is focused. Passwords are stored in the macOS login keychain (internet passwords, creator code `DECK`).
- **Web notifications:** notifications from allowed sites go to macOS Notification Center; clicking one shows its tab.
- **Error pages:** offline, unknown host (with similar addresses from history), connection refused (with a dev-server hint for `localhost`), timeouts and certificate errors (with certificate details).
- **Crashes:** a crashed web process is reloaded once; two crashes within 30 seconds show a crash page.
- **Also:** zoom HUD, full-screen hint, toasts (undo tab close, link copied, bookmark added, download finished or failed) and a quit confirmation while downloads are in progress.

## Data

Stored in `~/Library/Application Support/deck/`.

| File | Contents |
|---|---|
| `session.json` | Tabs to restore. Only the current tab and Keep Awake tabs load on launch; the rest come back asleep |
| `bookmarks.json` | Bookmarks |
| `history.json` | History (last 5,000 visits) |
| `deck.sock` | CLI socket (mode 600) |
| `permissions.json` | Per-site permission choices (by host, without `www.`) |
| `password-never.json` | Sites where Deck should not offer to save passwords |

Cookies and logins stay in the default WebKit data store. Private and headless tabs are never written to these files; the cookies of private tabs and of headless tabs opened without `--login` live only in memory and disappear when the tabs close.

## Isolated instance (for testing)

Launching the app with `DECK_HOME` set starts an instance completely separate from your everyday Deck.

```sh
export DECK_HOME=/tmp/deck-test
.build/deck/deck.app/Contents/MacOS/deck &   # the app (the CLI does not launch it for you here)
.build/deck/deck open http://127.0.0.1:8765/ # a CLI with the same DECK_HOME talks to this instance
```

- Data files live in `$DECK_HOME`, downloads in `$DECK_HOME/Downloads`, and cookies and logins in a separate store.
- The socket is `deck-<hash>.sock` in the user's temporary folder; the hash comes from the `DECK_HOME` path, so each path is its own instance.
- The app does not appear in the Dock and never activates. Its window sits just above the desktop so it never covers your work, but `screencapture -l <window number>` can capture it.
- Settings are stored separately in `dev.deck.browser.isolated`, so tests never change yours.
- Drop-downs, context menus and alerts also stay below the desktop (`IsolatedWindows`), so opening them never shows anything on the user’s screen.
- Keychain passwords use the separate creator code `DKTS`.
- `DECK_APPEARANCE=light` or `dark` forces an appearance. `-AppleLanguages "(en)"` or `"(ko)"` forces the UI language.

## Limitations

- Clicks and key presses are sent as JavaScript events inside the page. Sites that accept only real user input may not respond.
- No extensions, sync or profiles yet.
- Leave confirmation, unresponsive-page detection, screen sharing and location permissions, pop-up gesture detection and tab muting use private WebKit API. On macOS versions without those selectors only that feature turns off (for example, tabs close without a leave confirmation); the app keeps working.
- For camera and microphone, the macOS permission prompt comes first; Deck asks per site only after you allow it there.
- No per-site autoplay setting, because WebKit takes an autoplay policy only per web view.
- In headless tabs, action commands still draw the yellow badge and target ring inside the page. The user never sees them, but `deck shot` captures them.
