#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Registers and enables the color overlay as a *fabricated* overlay: the
# overlay manager stores it in /data/resource-cache, like Android's own dynamic
# colors. Nothing is mounted, so no app can find a module mount because of it.
#
# Android may keep the overlay across reboots: it is only created again when it
# is missing or colors.xml changed.
MODDIR=${MODDIR:-${0%/*}}
TARGET=com.instagram.android
OWNER=com.android.shell # fixed by "cmd overlay fabricate"
NAME=IgBlack
ID="$OWNER:$NAME"
SRC="$MODDIR/colors.xml"
STAMP="$MODDIR/applied"
LOG="$MODDIR/overlay.log"
TMP=${TMP_XML:-/data/local/tmp/.igblack.xml}

log() { echo "$(date '+%F %T' 2>/dev/null) $*" >> "$LOG"; }

# "[x] id" enabled, "[ ] id" disabled, "--- id" waiting for Instagram, or nothing.
state() { cmd overlay list "$TARGET" 2>/dev/null | grep -F "$ID"; }

sum=$(cksum < "$SRC") || { log "colors.xml is missing"; exit 1; }
if [ -z "$(state)" ] || [ "$(cat "$STAMP" 2>/dev/null)" != "$sum" ]; then
  # system_server reads the file. It cannot enter /data/adb, nor open files
  # with the default label of /data/local/tmp.
  cp "$SRC" "$TMP" && chmod 644 "$TMP" &&
    chcon u:object_r:resourcecache_data_file:s0 "$TMP"
  err=$(cmd overlay fabricate --target "$TARGET" --name "$NAME" --file "$TMP" 2>&1)
  rc=$?
  rm -f "$TMP"
  # A rejected file may leave no message: the reason is then in logcat.
  if [ "$rc" -ne 0 ]; then
    log "fabricate failed ($rc): $err"
    exit 1
  fi
  echo "$sum" > "$STAMP"
  log "overlay created"
fi

case "$(state)" in
  *"[x]"*) ;;
  *) err=$(cmd overlay enable --user 0 "$ID" 2>&1) || log "enable failed: $err" ;;
esac
now=$(state)
log "state: ${now:-not registered}"
[ -n "$now" ]
