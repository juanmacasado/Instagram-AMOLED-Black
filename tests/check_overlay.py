#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Static checks of the overlay sources and the committed APK."""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "overlay" / "res"
APK = ROOT / "module" / "overlay" / "InstagramAmoledBlack.apk"
fails = 0


def check(name: str, ok: bool, detail: str = "") -> None:
    global fails
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f": {detail}"))
    fails += not ok


def sources() -> dict:
    out = {}
    for d in sorted(RES.iterdir()):
        config = "night" if d.name == "values-night" else "default"
        check(f"{d.name}: only values/ and values-night/", d.name in ("values", "values-night"))
        for f in d.glob("*.xml"):
            for c in ET.parse(f).getroot().iter("color"):
                key = (c.get("name"), config)
                check(f"{key} defined once", key not in out)
                out[key] = c.text.strip().lower()
    return out


src = sources()
for (name, config), value in src.items():
    check(f"{name} ({config}) is #aarrggbb", re.fullmatch(r"#[0-9a-f]{8}", value) is not None, value)

# Every overlaid name/config must exist in the target, or idmap silently drops it.
for ref in sorted((ROOT / "tests").glob("target-colors-*.txt")):
    target = set(tuple(l.split()) for l in ref.read_text().splitlines())
    for key in src:
        check(f"{ref.name}: {key[0]} ({key[1]}) exists in target", key in target)

# Light mode must stay intact: a name with a night variant in the target is
# only overridden in values-night.
for ref in sorted((ROOT / "tests").glob("target-colors-*.txt")):
    night = {l.split()[0] for l in ref.read_text().splitlines() if l.endswith(" night")}
    for name, config in src:
        if name in night:
            check(f"{name}: has a night variant, overridden only at night", config == "night")

man = ET.parse(ROOT / "overlay" / "AndroidManifest.xml").getroot()
A = "{http://schemas.android.com/apk/res/android}"
ov = man.find("overlay")
check("manifest: targets Instagram", ov.get(A + "targetPackage") == "com.instagram.android")
check("manifest: static overlay", ov.get(A + "isStatic") == "true")
check("manifest: no code", man.find("application").get(A + "hasCode") == "false")

aapt2 = shutil.which("aapt2")
if aapt2 and APK.exists():
    dump = subprocess.run([aapt2, "dump", "resources", str(APK)],
                          check=True, capture_output=True, text=True).stdout
    built, cur = {}, None
    for line in dump.splitlines():
        m = re.match(r"\s+resource 0x\w+ color/(\S+)", line)
        if m:
            cur = m.group(1)
            continue
        m = re.match(r"\s+\((.*?)\) (#\w+)", line)
        if cur and m:
            built[(cur, m.group(1) or "default")] = m.group(2).lower()
    check("committed APK matches overlay/res (rebuild with scripts/build_overlay.sh)",
          built == src, f"{len(built)} vs {len(src)} entries")
else:
    print("skip APK content check (aapt2 not found)")

sys.exit(1 if fails else 0)
