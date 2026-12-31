#!/usr/bin/env bash
set -euo pipefail
tools="$ANDROID_HOME/build-tools/36.0.0"
apk=dist/candidate.apk
certs=$("$tools/apksigner" verify --print-certs "$apk")
fingerprint=$(sed -n 's/^Signer #[0-9]* certificate SHA-256 digest: //p' <<< "$certs")
[[ "$fingerprint" == "$(cat tool/android_alpha/cert.sha256)" ]] || {
  echo 'APK signing certificate mismatch' >&2
  exit 1
}

version=$(awk '/^version:/ {print $2}' pubspec.yaml)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+-alpha\.[0-9]+(\.[0-9]+)?\+[0-9]+$ ]]
name=${version%+*}
code=${version##*+}
package=io.github.mr233333.esjnext
badging=$("$tools/aapt" dump badging "$apk")
grep -F "package: name='$package' versionCode='$code' versionName='$name'" <<< "$badging"
if grep -q 'application-debuggable' <<< "$badging"; then
  echo 'Unexpected debuggable application' >&2
  exit 1
fi
"$tools/zipalign" -c -P 16 4 "$apk"
python3 tool/android_alpha/size.py "$apk" | tee -a "$GITHUB_STEP_SUMMARY"

file="ESJ-NEXT-$name-arm64-v8a.apk"
mv "$apk" "dist/$file"
cd dist
sha256sum "$file" > SHA256SUMS.txt
sha256sum --check SHA256SUMS.txt
echo "ALPHA_VERSION=$name" >> "$GITHUB_ENV"
{
  echo "### $version · $package · arm64-v8a Release"
  echo "- Commit $GITHUB_SHA"
  echo "- Certificate SHA-256 $fingerprint"
  echo "- APK SHA-256 $(cut -d' ' -f1 SHA256SUMS.txt)"
} | tee -a "$GITHUB_STEP_SUMMARY"
