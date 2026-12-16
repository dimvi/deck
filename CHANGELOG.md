# Changelog

Notable changes to Deck. Add an entry under **Unreleased** with each user-visible change; at release time, rename that section to `## <version> - <date>`; `scripts/release.sh` requires it and turns it into the release notes.

## 0.1.7 - 2026-12-17

### Added

- **Tab → Sleep All Tabs** (⌘.) puts every tab to sleep, including the one you are viewing, so Deck frees its memory while you work in other apps. It keeps the same tabs awake as **Sleep All Other Tabs**, except that a tab an agent used is spared only while a `deck` command is still running on it.
- A **Keyboard Shortcuts** section in Settings, where the Sleep All Tabs shortcut can be changed, removed or restored.

### Changed

- Putting the tab you are viewing to sleep (⌥⌘S) no longer switches to another tab and wakes it. The tab sleeps in place and wakes when you click the page. The sleeping page shows the same clock and bookmarks as a new tab.
- `deck tabs` marks the current tab `asleep` when it is sleeping.

## 0.1.6 - 2026-12-15

### Fixed

- The downloads panel at the bottom of the sidebar is no longer cut off at the sidebar's edge: it opens over the page, closes when you click outside it, and scrolls when the list is longer than the window.

## 0.1.5 - 2026-12-14

### Changed

- The window can be made as narrow as 400 points. Below 640 points the sidebar folds away by itself and comes back when the window is widened again; a sidebar hidden with ⌘S stays hidden. Showing the sidebar in a narrow window widens the window to fit it.

## 0.1.4 - 2026-12-13

### Changed

- Translations read more naturally, and each language now uses the same words throughout: the update notice, agent and tab sleep terms, and several error and settings messages.

## 0.1.3 - 2026-12-13

### Added

- A settings tab (**Deck → Settings…**, ⌘, or the gear at the bottom of the sidebar) for the language, search engine, default browser, tab sleep time, active tab limit, command line tool and headless tab timeout.
- Clicking the tab count and memory at the bottom of the sidebar lists the awake tabs with their memory and why each is awake. Tabs can be put to sleep there one by one or all at once.
- The app language can be set separately from the macOS language. It applies after Deck reopens.
- The address bar can search with Google, Naver, Bing or DuckDuckGo.

### Changed

- The sidebar footer shows the active tab count and memory as icons with numbers in a more readable color, and downloads are now an icon button on the right.

## 0.1.2 - 2026-12-11

### Added

- Deck checks GitHub for a new version when it comes to the front (at most once an hour) and shows an update tile at the bottom of the sidebar. **Update** downloads the release, checks its checksum and signing certificate, then restarts Deck into the new version with your tabs. **Deck → Check for Updates…** checks right away.

### Fixed

- The mouse's side buttons now go back and forward in the current tab.
- A page opened by another page no longer starts with the address bar in edit mode showing a stale address.
- A background tab whose page calls `focus()` no longer takes keyboard focus from the address bar or the visible page.
