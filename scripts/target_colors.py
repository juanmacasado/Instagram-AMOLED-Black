#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Lists the color resources of an Instagram APK as "name config" lines.

Usage: target_colors.py base.apk > tests/target-colors-<version>.txt
Used to check, after an Instagram update, that every overlaid name and
configuration still exists (overlays are matched by name).
"""
import re
import subprocess
import sys


def main() -> None:
    dump = subprocess.run(["aapt2", "dump", "resources", sys.argv[1]],
                          check=True, capture_output=True, text=True).stdout
    cur = None
    rows = set()
    for line in dump.splitlines():
        m = re.match(r"\s+resource 0x\w+ (\S+)", line)
        if m:
            cur = m.group(1) if m.group(1).startswith("color/") else None
            continue
        m = re.match(r"\s+\((.*?)\) ", line)
        if cur and m:
            rows.add(f"{cur[6:]} {m.group(1) or 'default'}")
    sys.stdout.write("".join(f"{r}\n" for r in sorted(rows)))


if __name__ == "__main__":
    main()
