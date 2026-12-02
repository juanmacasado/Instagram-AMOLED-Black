#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Magisk and APatch have no post-mount stage; KernelSU uses post-mount.sh.
[ "$KSU" = true ] && exit 0
MODDIR=${0%/*}
. "$MODDIR/mount.sh"
