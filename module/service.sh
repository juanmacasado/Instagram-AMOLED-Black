#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Late start: the overlay manager only answers once Android is up.
MODDIR=${0%/*}
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 2; done
# shellcheck source=module/overlay.sh
. "$MODDIR/overlay.sh"
