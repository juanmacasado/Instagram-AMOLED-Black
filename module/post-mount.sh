#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# KernelSU: runs after the metamodule has mounted the other modules.
[ "$KSU" = true ] || exit 0
MODDIR=${0%/*}
. "$MODDIR/mount.sh"
