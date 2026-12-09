#!/bin/bash
# Creates a self-signed code-signing certificate "Deck Local" in the login keychain. Run once.
# Signing every build with the same certificate lets macOS treat rebuilds as the same app and keep granted permissions.
set -euo pipefail

if security find-identity -p codesigning | grep -q '"Deck Local"'; then
  echo "Already exists: Deck Local"
  exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/cert.cnf" <<'CNF'
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = Deck Local
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$TMP/key.pem" -out "$TMP/cert.pem" -days 3650 -config "$TMP/cert.cnf" 2>/dev/null
openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "Deck Local" -out "$TMP/deck.p12" -passout pass:deck
security import "$TMP/deck.p12" -k "$HOME/Library/Keychains/login.keychain-db" -P deck -T /usr/bin/codesign
echo "Created: Deck Local (login keychain)"
