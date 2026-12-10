#!/bin/bash
# Builds deck.app and packs it as a release zip: .build/release/Deck-<version>-macos-arm64.zip
# The app is signed with the local "Deck Local" certificate, not an Apple Developer ID,
# so downloads are not notarized (see "Install" in README.md).
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)
OUT=.build/release
ZIP="$OUT/Deck-$VERSION-macos-arm64.zip"

# CHANGELOG.md must have a section for this version; it becomes the release notes.
NOTES="$OUT/notes-$VERSION.md"
mkdir -p "$OUT"
awk -v v="$VERSION" '/^## /{p = ($2 == v)} p && !/^## /' CHANGELOG.md > "$NOTES"
if ! grep -q '[^[:space:]]' "$NOTES"; then
  echo "CHANGELOG.md has no \"## $VERSION\" section. Rename Unreleased to it before releasing." >&2
  exit 1
fi

scripts/build.sh
codesign --verify --deep --strict .build/deck/deck.app

mkdir -p "$OUT"
rm -f "$ZIP"
# ditto keeps the bundle's symlinks, permissions and signature intact
ditto -c -k --keepParent .build/deck/deck.app "$ZIP"
# bare file name, so `shasum -a 256 -c` works next to the downloaded zip
(cd "$OUT" && shasum -a 256 "$(basename "$ZIP")" | tee "$(basename "$ZIP").sha256")

echo
echo "Release file: $ZIP"
echo "Publish with:"
echo "  gh release create v$VERSION \"$ZIP\" \"$ZIP.sha256\" --title \"Deck $VERSION\" --notes-file \"$NOTES\""
