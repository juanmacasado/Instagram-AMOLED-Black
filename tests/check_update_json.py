#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""update.json (KernelSU/Magisk OTA) must match module.prop.

The root manager reads updateJson from the installed module.prop, offers the
update when update.json has a higher versionCode, and downloads zipUrl: the
ZIP the release workflow attaches to the tag named like the version.
"""
from pathlib import Path
import json
import sys

ROOT = Path(__file__).resolve().parents[1]
REPO = "juanmacasado/Instagram-AMOLED-Black"
prop = dict(l.split("=", 1) for l in (ROOT / "module" / "module.prop").read_text().splitlines() if "=" in l)
upd = json.loads((ROOT / "update.json").read_text())
ver = prop["version"]
expected = {
    "version": ver,
    "versionCode": int(prop["versionCode"]),
    "zipUrl": f"https://github.com/{REPO}/releases/download/{ver}/Instagram-AMOLED-Black-{ver}.zip",
    "changelog": f"https://raw.githubusercontent.com/{REPO}/main/CHANGELOG.md",
}
fails = 0
for key, want in expected.items():
    ok = upd.get(key) == want
    print(("ok   " if ok else "FAIL ") + f"update.json {key}" + ("" if ok else f": {upd.get(key)!r} != {want!r}"))
    fails += not ok
want = f"https://raw.githubusercontent.com/{REPO}/main/update.json"
ok = prop.get("updateJson") == want
print(("ok   " if ok else "FAIL ") + "module.prop updateJson" + ("" if ok else f": {prop.get('updateJson')!r}"))
fails += not ok
sys.exit(1 if fails else 0)
