#!/bin/bash
# Builds deck.app and the deck CLI. Calls swiftc directly instead of SwiftPM (the Command Line Tools' SwiftPM manifest library can be out of sync).
# Output: .build/deck/deck.app, .build/deck/deck
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=.build/deck
APP=$OUT/deck.app
mkdir -p "$OUT"

node tools/gen-tokens.mjs >/dev/null

FLAGS=(-sdk "$(xcrun --show-sdk-path)" -target arm64-apple-macos14.0 -swift-version 5 -O -wmo)

echo "▸ DeckProtocol"
swiftc "${FLAGS[@]}" -parse-as-library -module-name DeckProtocol \
  -emit-module -emit-module-path "$OUT/DeckProtocol.swiftmodule" \
  -c Sources/DeckProtocol/*.swift -o "$OUT/DeckProtocol.o"

echo "▸ DeckApp"
swiftc "${FLAGS[@]}" -I "$OUT" -module-name DeckApp \
  $(find Sources/DeckApp -name '*.swift' | sort) "$OUT/DeckProtocol.o" -o "$OUT/DeckApp"

echo "▸ deck CLI"
swiftc "${FLAGS[@]}" -I "$OUT" -module-name deck Sources/deck/main.swift "$OUT/DeckProtocol.o" -o "$OUT/deck"

echo "▸ deck.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fonts"
cp "$OUT/DeckApp" "$APP/Contents/MacOS/deck"
cp "$OUT/deck" "$APP/Contents/MacOS/deck-cli"
cp Resources/Fonts/* "$APP/Contents/Resources/Fonts/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
mkdir -p "$APP/Contents/Resources/skill" && cp -R skill/deck "$APP/Contents/Resources/skill/"
# Signing with a stable certificate keeps macOS permissions (Downloads folder etc.) across rebuilds.
# Without it the app is signed ad hoc and macOS asks again after every build. Create the certificate with scripts/setup-signing.sh.
if security find-identity -p codesigning 2>/dev/null | grep -q '"Deck Local"'; then
  codesign --force --sign "Deck Local" --timestamp=none "$APP" >/dev/null 2>&1
else
  echo "Warning: no 'Deck Local' certificate, signing ad hoc. macOS will ask for permissions again after every build. Run scripts/setup-signing.sh once."
  codesign --force --sign - --timestamp=none "$APP" >/dev/null
fi
echo "Done: $APP"
