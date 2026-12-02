#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Status report shown by the root manager's Action button.
PKG=overlay.amoled.instagram
TARGET=com.instagram.android
APK=InstagramAmoledBlack.apk
MOUNTINFO=${MOUNTINFO:-/proc/1/mountinfo}

echo "Instagram AMOLED Black - status"
echo

ver="$(dumpsys package "$TARGET" 2>/dev/null | grep -m1 -o 'versionName=[^ ]*')"
echo "Instagram: ${ver#versionName=}"
[ -n "$ver" ] || echo "  Instagram is not installed."

mnt="$(awk '{ for (i = 7; i < NF && $i != "-"; i++) {}
              if ($(i+1) == "overlay" && $(i+2) == "igamoled") print $5 }' "$MOUNTINFO" 2>/dev/null)"
if [ -n "$mnt" ]; then
  echo "  [OK]   Overlay folder mounted at $mnt"
else
  echo "  [--]   Overlay folder not mounted (see mount.log in the module folder)"
fi

line="$(cmd overlay list "$TARGET" 2>/dev/null | grep "$PKG")"
case "$line" in
  *"[x]"*) echo "  [OK]   Overlay enabled: $line" ;;
  "")      echo "  [--]   Overlay not registered (reboot after installing)." ;;
  *"---"*)
    if [ -z "$ver" ]; then
      echo "  [..]   Overlay registered, waiting for Instagram to be installed."
    else
      echo "  [--]   Overlay registered but not enabled: $line"
    fi ;;
  *)       echo "  [--]   Overlay registered but not enabled: $line" ;;
esac

# The overlay only works if Instagram's own process can open the APK.
pid="$(pidof "$TARGET" 2>/dev/null | cut -d' ' -f1)"
if [ -n "$pid" ] && [ -n "$mnt" ]; then
  if nsenter -t "$pid" -m -- test -f "$mnt/$APK" 2>/dev/null; then
    echo "  [OK]   Instagram can read $mnt/$APK"
  else
    echo "  [--]   Instagram cannot see $mnt/$APK (restart Instagram or reboot)"
  fi
fi
echo
echo "Colors only change when Instagram itself is in dark mode."
