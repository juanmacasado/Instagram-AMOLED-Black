#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Builds the signed static RRO into module/overlay/ (mounted at boot by module/mount.sh).
#
# Needs aapt2, zipalign and apksigner (Android build-tools) and an android.jar
# (Android SDK platform). Paths can be forced with AAPT2, ZIPALIGN, APKSIGNER
# and ANDROID_JAR. The signing key is a throwaway key kept out of git: a
# preinstalled overlay on a target without <overlayable> is accepted whatever
# key signs it, so it only has to be stable between builds.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC="$ROOT/overlay"
OUT="$ROOT/module/overlay/InstagramAmoledBlack.apk"
KEY="${OVERLAY_KEYSTORE:-$SRC/.signing/overlay.jks}"
PASS="${OVERLAY_KEYSTORE_PASS:-overlay}"

sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
tool() { # name -> path from env, PATH or newest build-tools
  eval "v=\${$(echo "$1" | tr '[:lower:]' '[:upper:]'):-}"
  if [ -n "$v" ]; then echo "$v"; return; fi
  if command -v "$1" >/dev/null 2>&1; then command -v "$1"; return; fi
  # SDK paths are plain; sort -V picks the newest.
  # shellcheck disable=SC2012
  ls -d "$sdk"/build-tools/*/"$1" 2>/dev/null | sort -V | tail -n1
}
AAPT2=$(tool aapt2); ZIPALIGN=$(tool zipalign); APKSIGNER=$(tool apksigner)
# shellcheck disable=SC2012
ANDROID_JAR="${ANDROID_JAR:-$(ls -d "$sdk"/platforms/android-*/android.jar 2>/dev/null | sort -V | tail -n1)}"
for t in "$AAPT2" "$ZIPALIGN" "$APKSIGNER" "$ANDROID_JAR"; do
  [ -n "$t" ] && [ -e "$t" ] || { echo "missing build tool or android.jar" >&2; exit 1; }
done

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

"$AAPT2" compile --dir "$SRC/res" -o "$WORK/res.zip"
"$AAPT2" link -o "$WORK/unsigned.apk" -I "$ANDROID_JAR" \
  --manifest "$SRC/AndroidManifest.xml" --min-sdk-version 29 --target-sdk-version 35 \
  --no-auto-version --no-resource-deduping --no-resource-removal \
  "$WORK/res.zip"
"$ZIPALIGN" -f -p 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"

if [ ! -f "$KEY" ]; then
  mkdir -p "$(dirname "$KEY")"
  keytool -genkeypair -keystore "$KEY" -storepass "$PASS" -keypass "$PASS" \
    -alias overlay -keyalg RSA -keysize 2048 -validity 36500 \
    -dname "CN=Instagram AMOLED Black overlay" >/dev/null 2>&1
fi
mkdir -p "$(dirname "$OUT")"
"$APKSIGNER" sign --ks "$KEY" --ks-pass "pass:$PASS" --ks-key-alias overlay \
  --v1-signing-enabled false --v2-signing-enabled true --v3-signing-enabled false \
  --out "$OUT" "$WORK/aligned.apk"
rm -f "$OUT.idsig"
"$APKSIGNER" verify "$OUT"
echo "$OUT"
