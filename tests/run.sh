#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Host-side tests: overlay source checks and the module scripts against
# mocked Android commands.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
FAILS=0

python3 "$ROOT/tests/check_overlay.py" || FAILS=$((FAILS + 1))
python3 "$ROOT/tests/check_update_json.py" || FAILS=$((FAILS + 1))

check() { # name expected-substring actual
  case "$3" in
    *"$2"*) echo "ok   $1" ;;
    *) echo "FAIL $1: expected '$2' in:"; echo "$3"; FAILS=$((FAILS + 1)) ;;
  esac
}

ID=com.android.shell:IgBlack
MODDIR="$WORK/mod"; PROC="$WORK/proc"; STATE="$WORK/state"; CALLS="$WORK/calls"; TMP_XML="$WORK/tmp.xml"
export MODDIR PROC STATE CALLS TMP_XML

# Mocked Android: "cmd overlay" keeps the overlay's mark ("[x]", "[ ]", "---")
# in $STATE and records what it was asked in $CALLS.
setup() { # initial-mark instagram-version
  rm -rf "${WORK:?}/bin" "${WORK:?}/mod" "${WORK:?}/proc"
  mkdir -p "$WORK/bin" "$MODDIR" "$PROC/1" "$PROC/42"
  printf '%s' "$1" > "$STATE"; : > "$CALLS"; : > "$PROC/1/mountinfo"; : > "$PROC/42/maps"
  echo '<overlay/>' > "$MODDIR/colors.xml"
  cat > "$WORK/bin/cmd" <<'MOCK'
#!/bin/sh
echo "$2" >> "$CALLS"
case "$2" in
  list) echo com.instagram.android
        [ -s "$STATE" ] && echo "$(cat "$STATE") com.android.shell:IgBlack" ;;
  fabricate) [ -z "${FAIL_FABRICATE:-}" ] || { echo "refused"; exit 1; }
        [ -f "$TMP_XML" ] || exit 1
        [ -s "$STATE" ] || printf '[ ]' > "$STATE" ;;
  enable) [ "$(cat "$STATE")" = '---' ] || printf '[x]' > "$STATE" ;;
esac
exit 0
MOCK
  printf '#!/bin/sh\n[ -n "%s" ] && echo "    versionName=%s"\n' "$2" "$2" > "$WORK/bin/dumpsys"
  printf '#!/bin/sh\necho "%s"\n' "\${IG_PID:-}" > "$WORK/bin/pidof"
  printf '#!/bin/sh\nexit 0\n' > "$WORK/bin/chcon"
  chmod +x "$WORK/bin"/*
}
count() { grep -c "^$1\$" "$CALLS" || true; }

PATH="$WORK/bin:$PATH"; export PATH

# overlay.sh
setup "" 460.0.0.45.74
rc=0; sh "$ROOT/module/overlay.sh" || rc=$?
check "overlay: exit 0" "=0=" "=$rc="
check "overlay: created and enabled" "[x]" "$(cat "$STATE")"
check "overlay: temporary file removed" "gone" "$([ -e "$TMP_XML" ] || echo gone)"
sh "$ROOT/module/overlay.sh"
check "overlay: not created again on the next boot" "=1=" "=$(count fabricate)="
check "overlay: not enabled again on the next boot" "=1=" "=$(count enable)="
echo '<overlay><!-- new --></overlay>' > "$MODDIR/colors.xml"
sh "$ROOT/module/overlay.sh"
check "overlay: created again when the colors change" "=2=" "=$(count fabricate)="
printf '[ ]' > "$STATE"; sh "$ROOT/module/overlay.sh"
check "overlay: enabled again if it was off" "[x]" "$(cat "$STATE")"

setup "" 460.0.0.45.74
rc=0; FAIL_FABRICATE=1 sh "$ROOT/module/overlay.sh" || rc=$?
check "overlay: failure -> exit 1" "=1=" "=$rc="
check "overlay: failure logged" "fabricate failed (1): refused" "$(cat "$MODDIR/overlay.log")"
check "overlay: failure is retried on the next boot" "no stamp" "$([ -e "$MODDIR/applied" ] || echo "no stamp")"

# action.sh
setup "[x]" 460.0.0.45.74
echo "7000-8000 r--p 0 0:0 1 /data/resource-cache/data@resource-cache@com.android.shell-IgBlack-USSw.frro@idmap" > "$PROC/42/maps"
out=$(IG_PID=42 sh "$ROOT/module/action.sh")
check "action: enabled overlay"   "[OK]   Overlay enabled: [x] $ID" "$out"
check "action: Instagram version" "Instagram: 460.0.0.45.74" "$out"
check "action: loaded by the process" "[OK]   Instagram has loaded the overlay" "$out"
: > "$PROC/42/maps"
out=$(IG_PID=42 sh "$ROOT/module/action.sh")
check "action: not loaded by the process" "[--]   Instagram has not loaded" "$out"
check "action: Instagram closed" "Instagram is not running" "$(sh "$ROOT/module/action.sh")"
echo "99 1 0:1 / /odm/overlay ro shared:1 - overlay igamoled ro" > "$PROC/1/mountinfo"
check "action: mount of an older version" "older version is still there" "$(sh "$ROOT/module/action.sh")"

setup "" 460.0.0.45.74
check "action: not registered" "Overlay not registered" "$(sh "$ROOT/module/action.sh")"
setup "---" ""
out=$(sh "$ROOT/module/action.sh")
check "action: waiting for Instagram" "waiting for Instagram to be installed" "$out"
check "action: Instagram missing" "Instagram is not installed" "$out"
setup "[ ]" 460.0.0.45.74
check "action: disabled overlay" "registered but not enabled" "$(sh "$ROOT/module/action.sh")"

# uninstall.sh removes our two files and nothing else.
mkdir -p "$WORK/cache"
touch "$WORK/cache/com.android.shell-IgBlack-USSw.frro" \
      "$WORK/cache/data@resource-cache@com.android.shell-IgBlack-USSw.frro@idmap" \
      "$WORK/cache/com.android.systemui-accent-jCWq.frro"
CACHE="$WORK/cache" sh "$ROOT/module/uninstall.sh"
check "uninstall: only our files" "=com.android.systemui-accent-jCWq.frro=" "=$(ls "$WORK/cache")="
unset MODDIR PROC STATE CALLS TMP_XML

# Module ZIP layout.
python3 "$ROOT/scripts/build.py" >/dev/null
zip="$ROOT/dist/Instagram-AMOLED-Black-$(sed -n "s/^version=//p" "$ROOT/module/module.prop").zip"
names=$(python3 -c 'import sys,zipfile; print(" ".join(zipfile.ZipFile(sys.argv[1]).namelist()))' "$zip")
check "zip: exact contents" \
  "=module.prop customize.sh service.sh overlay.sh action.sh uninstall.sh colors.xml=" "=$names="

if [ "$FAILS" -ne 0 ]; then
  echo "$FAILS test group(s) failed."
  exit 1
fi
echo "All tests passed."
