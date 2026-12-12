#!/usr/bin/env bash
# Prints the SHA-256 fingerprint to publish as ANDROID_APP_SHA256_FINGERPRINTS, so Android will open
# https://uphaar.apps.grok.bot/s/CODE links straight in the app.
#
#   scripts/android-link-fingerprint.sh                      your release key (~/uphaar-upload.jks, alias uphaar)
#   scripts/android-link-fingerprint.sh /path/to.jks myalias a different key
#   scripts/android-link-fingerprint.sh --debug              the debug key, for testing builds only
#
# keytool asks for the keystore password itself. This script never sees or stores it.
# If the app is also published on Google Play with Play App Signing, add Google's app-signing
# fingerprint too (Play Console > App integrity). Separate several values with commas.
set -euo pipefail

if [ "${1:-}" = "--debug" ]; then
  store="$HOME/.android/debug.keystore"; alias_name="androiddebugkey"
  # The debug keystore's password is the public default, so it can be passed here.
  out=$(keytool -list -v -keystore "$store" -alias "$alias_name" -storepass android 2>/dev/null)
else
  store="${1:-$HOME/uphaar-upload.jks}"; alias_name="${2:-uphaar}"
  if [ ! -f "$store" ]; then
    echo "No keystore at $store. Pass its path: $0 /path/to.jks [alias]" >&2
    exit 1
  fi
  out=$(keytool -list -v -keystore "$store" -alias "$alias_name")
fi

fingerprint=$(printf '%s\n' "$out" | awk -F': ' '/SHA256:/ {print $2; exit}' | tr -d ' ')
if [ -z "$fingerprint" ]; then
  echo "Could not read a SHA-256 fingerprint. Check the password and alias." >&2
  exit 1
fi
echo "ANDROID_APP_SHA256_FINGERPRINTS=\"$fingerprint\""
