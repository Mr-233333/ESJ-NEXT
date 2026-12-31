#!/usr/bin/env bash
set -euo pipefail
umask 077
: "${ANDROID_KEYSTORE_BASE64:?Missing ANDROID_KEYSTORE_BASE64}"
: "${ANDROID_KEYSTORE_PASSWORD:?Missing ANDROID_KEYSTORE_PASSWORD}"
: "${ANDROID_KEY_ALIAS:?Missing ANDROID_KEY_ALIAS}"
: "${ANDROID_KEY_PASSWORD:?Missing ANDROID_KEY_PASSWORD}"
[[ "$ANDROID_KEY_ALIAS" == esj-next ]] || { echo 'Wrong signing alias' >&2; exit 1; }
tmp=$(mktemp -d "$RUNNER_TEMP/esj-sign.XXXXXXXX")
trap 'rm -f "$tmp/key.jks"; rmdir "$tmp"' EXIT
printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > "$tmp/key.jks"
unset ANDROID_KEYSTORE_BASE64

expected=$(cat tool/android_alpha/cert.sha256)
actual=$(keytool -exportcert -alias "$ANDROID_KEY_ALIAS" -storetype JKS \
  -keystore "$tmp/key.jks" -storepass:env ANDROID_KEYSTORE_PASSWORD | sha256sum | cut -d' ' -f1)
[[ "$actual" == "$expected" ]] || { echo 'Unexpected signing certificate' >&2; exit 1; }

mkdir dist
"$ANDROID_HOME/build-tools/36.0.0/apksigner" sign \
  --ks "$tmp/key.jks" --ks-type JKS --ks-key-alias "$ANDROID_KEY_ALIAS" \
  --ks-pass env:ANDROID_KEYSTORE_PASSWORD --key-pass env:ANDROID_KEY_PASSWORD \
  --v4-signing-enabled false --out dist/candidate.apk \
  build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
