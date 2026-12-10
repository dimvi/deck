# Changelog

Notable changes to Deck. Add an entry under **Unreleased** with each user-visible change; at release time, rename that section to `## <version> - <date>`; `scripts/release.sh` requires it and turns it into the release notes.

## Unreleased

### Fixed

- The mouse's side buttons now go back and forward in the current tab.
- A page opened by another page no longer starts with the address bar in edit mode showing a stale address.
- A background tab whose page calls `focus()` no longer takes keyboard focus from the address bar or the visible page.
