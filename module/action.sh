#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Status report shown by the root manager's Action button.
ID=com.android.shell:IgBlack
TARGET=com.instagram.android
PROC=${PROC:-/proc}

echo "Instagram AMOLED Black - status"
echo

ver="$(dumpsys package "$TARGET" 2>/dev/null | grep -m1 -o 'versionName=[^ ]*')"
echo "Instagram: ${ver#versionName=}"
[ -n "$ver" ] || echo "  Instagram is not installed."

line="$(cmd overlay list "$TARGET" 2>/dev/null | grep -F "$ID")"
case "$line" in
  *"[x]"*) echo "  [OK]   Overlay enabled: $line" ;;
  "")      echo "  [--]   Overlay not registered (reboot, then see overlay.log)." ;;
  *"---"*)
    if [ -z "$ver" ]; then
      echo "  [..]   Overlay registered, waiting for Instagram to be installed."
    else
      echo "  [--]   Overlay registered but not enabled: $line"
    fi ;;
  *)       echo "  [--]   Overlay registered but not enabled: $line" ;;
esac

# What counts is the running process: does it have the overlay loaded?
pid="$(pidof "$TARGET" 2>/dev/null | cut -d' ' -f1)"
if [ -z "$pid" ]; then
  echo "  [..]   Instagram is not running: open it and check again."
elif grep -q 'com.android.shell-IgBlack-' "$PROC/$pid/maps" 2>/dev/null; then
  echo "  [OK]   Instagram has loaded the overlay"
else
  echo "  [--]   Instagram has not loaded the overlay (force-stop it and open it again)"
fi

# Versions up to 1.1.0 mounted a folder; it stays until the next reboot.
if grep -q ' - overlay igamoled ' "$PROC/1/mountinfo" 2>/dev/null; then
  echo "  [--]   The mount of an older version is still there: reboot"
fi
echo
echo "Colors only change when Instagram itself is in dark mode."
