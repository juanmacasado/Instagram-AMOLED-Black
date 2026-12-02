#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Host-side tests: overlay sources/APK checks and the module scripts against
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

setup() { # overlay-list-output dumpsys-output
  rm -rf "${WORK:?}/bin"; mkdir -p "$WORK/bin"
  # $2 below belongs to the generated mock, not to this script.
  # shellcheck disable=SC2016
  printf '#!/bin/sh\n[ "$2" = list ] && printf "%%s\\n" "%s"\nexit 0\n' "$1" > "$WORK/bin/cmd"
  printf '#!/bin/sh\nprintf "%%s\\n" "%s"\n' "$2" > "$WORK/bin/dumpsys"
  chmod +x "$WORK/bin"/*
}

PATH="$WORK/bin:$PATH"; export PATH

setup "com.instagram.android
[x] overlay.amoled.instagram" "    versionName=457.0.0.55.73"
out=$(sh "$ROOT/module/action.sh")
check "action: enabled overlay"   "[OK]   Overlay enabled" "$out"
check "action: Instagram version" "Instagram: 457.0.0.55.73" "$out"

setup "com.instagram.android" "    versionName=457.0.0.55.73"
out=$(sh "$ROOT/module/action.sh")
check "action: not registered" "Overlay not registered" "$out"

setup "com.instagram.android
--- overlay.amoled.instagram" ""
out=$(sh "$ROOT/module/action.sh")
check "action: waiting for Instagram" "waiting for Instagram to be installed" "$out"
check "action: Instagram missing" "Instagram is not installed" "$out"

setup "com.instagram.android
[ ] overlay.amoled.instagram" "    versionName=457.0.0.55.73"
out=$(sh "$ROOT/module/action.sh")
check "action: disabled overlay" "registered but not enabled" "$out"

# mount.sh: overlayfs in init's namespace, idempotent, with fallback target.
mount_setup() {
  rm -rf "${WORK:?}/m"; mkdir -p "$WORK/m/mod/overlay" "$WORK/m/odm/overlay" "$WORK/m/product/overlay"
  : > "$WORK/m/mountinfo"
  # Fake "nsenter -t 1 -m -- mount -t overlay -o lowerdir=SRC:T TAG T": record a mountinfo line.
  cat > "$WORK/m/ns" <<'MOCK'
#!/bin/sh
while [ "$1" != mount ]; do shift; done
[ -n "${FAIL_TARGET:-}" ] && [ "$7" = "$FAIL_TARGET" ] && { echo "mount: refused" >&2; exit 1; }
echo "99 1 0:1 / $(readlink -f "$7") ro shared:1 - overlay $6 ro,$5" >> "$MOUNTINFO"
MOCK
  chmod +x "$WORK/m/ns"
  MODDIR="$WORK/m/mod" MOUNTINFO="$WORK/m/mountinfo" NS="$WORK/m/ns"
  OVERLAY_TARGETS="$WORK/m/odm/overlay $WORK/m/product/overlay"
  export MODDIR MOUNTINFO NS OVERLAY_TARGETS
}

mount_setup
sh "$ROOT/module/mount.sh"; rc=$?
check "mount: exit 0" "0" "$rc"
check "mount: overlay over odm" "$WORK/m/odm/overlay ro shared:1 - overlay igamoled ro,lowerdir=$WORK/m/mod/overlay:$WORK/m/odm/overlay" "$(cat "$WORK/m/mountinfo")"
sh "$ROOT/module/mount.sh"
check "mount: idempotent" "1" "$(wc -l < "$WORK/m/mountinfo" | tr -d ' ')"
out=$(PATH="$WORK/bin:$PATH" sh "$ROOT/module/action.sh")
check "action: reports mount" "[OK]   Overlay folder mounted at $WORK/m/odm/overlay" "$out"

mount_setup
FAIL_TARGET="$WORK/m/odm/overlay" sh "$ROOT/module/mount.sh"
check "mount: falls back to product" "$WORK/m/product/overlay ro" "$(cat "$WORK/m/mountinfo")"
check "mount: failure logged" "failed: mount: refused" "$(cat "$WORK/m/mod/mount.log")"

mount_setup
rm -rf "$WORK/m/odm" "$WORK/m/product"
rc=0; sh "$ROOT/module/mount.sh" || rc=$?
check "mount: no target -> exit 1" "1" "$rc"
# OnePlus 7 layout: /odm is a symlink, the kernel records the resolved path.
mount_setup
mkdir -p "$WORK/m/vendor/odm"; rm -rf "$WORK/m/odm"; mv "$WORK/m/vendor" "$WORK/m/vendor.tmp"
mkdir -p "$WORK/m/vendor"; mv "$WORK/m/vendor.tmp/odm" "$WORK/m/vendor/odm"; rmdir "$WORK/m/vendor.tmp"
mkdir -p "$WORK/m/vendor/odm/overlay"; ln -s "$WORK/m/vendor/odm" "$WORK/m/odm"
sh "$ROOT/module/mount.sh"; rc=$?
check "symlinked odm: exit 0" "0" "$rc"
check "symlinked odm: one mount only" "1" "$(wc -l < "$WORK/m/mountinfo" | tr -d ' ')"
check "symlinked odm: resolved path" "$WORK/m/vendor/odm/overlay ro" "$(cat "$WORK/m/mountinfo")"
sh "$ROOT/module/mount.sh"
check "symlinked odm: idempotent" "1" "$(wc -l < "$WORK/m/mountinfo" | tr -d ' ')"
unset MODDIR MOUNTINFO NS OVERLAY_TARGETS

# Module ZIP layout.
python3 "$ROOT/scripts/build.py" >/dev/null
zip="$ROOT/dist/Instagram-AMOLED-Black-$(sed -n "s/^version=//p" "$ROOT/module/module.prop").zip"
names=$(python3 -c 'import sys,zipfile; print(" ".join(zipfile.ZipFile(sys.argv[1]).namelist()))' "$zip")
check "zip: overlay APK" "overlay/InstagramAmoledBlack.apk" "$names"
check "zip: skip_mount (no root-manager mount)" "skip_mount" "$names"
check "zip: post-mount.sh" "post-mount.sh" "$names"
check "zip: module.prop" "module.prop" "$names"

if [ "$FAILS" -ne 0 ]; then
  echo "$FAILS test group(s) failed."
  exit 1
fi
echo "All tests passed."
