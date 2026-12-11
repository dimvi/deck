# Changelog

Notable changes to Deck. Add an entry under **Unreleased** with each user-visible change; at release time, rename that section to `## <version> - <date>`; `scripts/release.sh` requires it and turns it into the release notes.

## 0.1.2 - 2026-12-11

### Added

- Deck checks GitHub for a new version when it comes to the front (at most once an hour) and shows an update tile at the bottom of the sidebar. **Update** downloads the release, checks its checksum and signing certificate, then restarts Deck into the new version with your tabs. **Deck → Check for Updates…** checks right away.

### Fixed

- The mouse's side buttons now go back and forward in the current tab.
- A page opened by another page no longer starts with the address bar in edit mode showing a stale address.
- A background tab whose page calls `focus()` no longer takes keyboard focus from the address bar or the visible page.
