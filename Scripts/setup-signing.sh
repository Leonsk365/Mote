#!/bin/sh
# Reuse one standard self-signed identity. No Developer ID or Apple account needed.
# The private key stays in the login keychain and is never added to this repo.
set -eu

IDENTITY="Mote Local Development"
IDENTITIES="$(security find-identity -v -p codesigning)"
case "$IDENTITIES" in
    *"\"$IDENTITY\""*)
        echo "Reusing signing identity: $IDENTITY"
        exit 0
        ;;
esac

cat <<'EOF'
Mote needs a one-time, standard self-signed code-signing identity.
Keychain Access is opening now. In its menu choose:
  Keychain Access > Certificate Assistant > Create a Certificate...

Use exactly these values:
  Name: Mote Local Development
  Identity Type: Self Signed Root
  Certificate Type: Code Signing
  Keychain: login

After creating it, select the certificate, choose Get Info > Trust, and set
"When using this certificate" to "Always Trust". Then rerun:
  Scripts/build-app.sh --install

Do not create a new identity for routine builds. Reusing this certificate,
Bundle ID app.mote.local, and /Applications/Mote.app preserves the code-signing
identity across normal code-only updates. No private key is stored in the repo.
EOF
open -a "Keychain Access"
exit 1
