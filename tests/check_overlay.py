#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Static checks of the overlay sources and the colors.xml generated from them."""
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "overlay" / "res"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "scripts"))
from build import colors_xml  # noqa: E402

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

xml = colors_xml()
items = [l.strip() for l in xml.splitlines() if "<item" in l]
check("colors.xml: every item is self-closed (Android rejects it otherwise)",
      all(l.endswith("/>") for l in items) and "</item>" not in xml)
built = {}
for item in ET.fromstring(xml.encode()).iter("item"):
    check(f"colors.xml: {item.get('target')} value is 0xaarrggbb",
          re.fullmatch(r"0x[0-9a-f]{8}", item.get("value")) is not None)
    name = item.get("target").removeprefix("color/")
    built[(name, item.get("config", "default"))] = item.get("value").replace("0x", "#")
check("colors.xml matches overlay/res", built == src, f"{len(built)} vs {len(src)} entries")

sys.exit(1 if fails else 0)
