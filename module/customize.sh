#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# shellcheck disable=SC2034  # read by the root manager
SKIPUNZIP=0

ui_print "- Instagram AMOLED Black"
# Android 12 added fabricated overlays; creating one from a file came later.
if ! cmd overlay help 2>/dev/null | grep -q -e '--file'; then
  abort "! This Android version cannot create overlays from a file. Keep v1.1.0."
fi

ver="$(dumpsys package com.instagram.android 2>/dev/null | grep -m1 -o 'versionName=[^ ]*')"
if [ -n "$ver" ]; then
  ui_print "- Instagram found (${ver#versionName=})"
else
  ui_print "! Instagram is not installed: the overlay stays idle until it is."
fi

ui_print "- The overlay is created after the next boot; nothing is mounted."
ui_print "  Reboot, then set Instagram to dark mode (or follow the system)."
