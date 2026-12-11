#!/bin/bash
# Creates a self-signed code-signing certificate ("meetPhreak Local Signing") in the login keychain.
# Why: macOS ties the Microphone and Screen Recording permissions to the app's code identity. Ad-hoc
# signing makes that identity change on every build, so the permission silently stops applying.
# A stable certificate keeps the identity the same across rebuilds. Idempotent. Remove it any time with:
#   security delete-identity -c "meetPhreak Local Signing"
set -euo pipefail
NAME="meetPhreak Local Signing"
if security find-identity -p codesigning | grep -q "$NAME"; then exit 0; fi

T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cat > "$T/ssl.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$T/ssl.cnf" -keyout "$T/key.pem" -out "$T/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$T/key.pem" -in "$T/cert.pem" -out "$T/id.p12" -passout pass:meetphreak 2>/dev/null
security import "$T/id.p12" -k "$HOME/Library/Keychains/login.keychain-db" -P meetphreak -T /usr/bin/codesign >/dev/null
echo "Created signing identity: $NAME"
