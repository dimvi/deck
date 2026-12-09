#!/bin/bash
# Installs the built deck.app into ~/Applications and links the CLI and the Claude skill.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/build.sh

DEST="$HOME/Applications/deck.app"
mkdir -p "$HOME/Applications" "$HOME/.local/bin" "$HOME/.claude/skills"

# Quit the app first if it is running
# (quitting via AppleScript would trigger an Automation permission prompt, so use the socket)
if [ -S "$HOME/Library/Application Support/deck/deck.sock" ] && [ -x "$DEST/Contents/MacOS/deck-cli" ]; then
  "$DEST/Contents/MacOS/deck-cli" quit >/dev/null 2>&1 || true
  sleep 1
fi
rm -rf "$DEST"
cp -R .build/deck/deck.app "$DEST"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"

ln -sf "$DEST/Contents/MacOS/deck-cli" "$HOME/.local/bin/deck"
ln -sfn "$PWD/skill/deck" "$HOME/.claude/skills/deck"

echo "Installed"
echo "  App:   $DEST"
echo "  CLI:  $HOME/.local/bin/deck"
echo "  Skill: $HOME/.claude/skills/deck"
echo "To make Deck your default browser, choose Deck → Set as Default Browser."
