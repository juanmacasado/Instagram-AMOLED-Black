#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# shellcheck disable=SC2034  # read by the root manager
SKIPUNZIP=0

ui_print "- Instagram AMOLED Black"
api="$(getprop ro.build.version.sdk)"
if [ "${api:-0}" -lt 29 ]; then
  abort "! Android ${api:-?}: static overlays for apps need Android 10+ (API 29)."
fi

ver="$(dumpsys package com.instagram.android 2>/dev/null | grep -m1 -o 'versionName=[^ ]*')"
if [ -n "$ver" ]; then
  ui_print "- Instagram found (${ver#versionName=})"
else
  ui_print "! Instagram is not installed: the overlay stays idle until it is."
fi

ui_print "- At boot the overlay is mounted over /odm/overlay. Reboot to apply,"
ui_print "  then set Instagram to dark mode (or follow the system)."
