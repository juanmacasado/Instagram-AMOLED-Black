#!/system/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# The root manager runs this early in the next boot, before the overlay manager
# starts. Android has no command to delete a fabricated overlay: it forgets the
# ones whose file is gone.
CACHE=${CACHE:-/data/resource-cache}
rm -f "$CACHE"/com.android.shell-IgBlack-*.frro \
      "$CACHE"/data@resource-cache@com.android.shell-IgBlack-*.frro@idmap
