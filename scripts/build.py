#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Deterministic builder: dist/Instagram-AMOLED-Black-<version>.zip (+ .sha256).

colors.xml, the input of "cmd overlay fabricate", is generated from overlay/res.
"""
from pathlib import Path
import hashlib
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "module"
RES = ROOT / "overlay" / "res"
DIST = ROOT / "dist"
FILES = ["module.prop", "customize.sh", "service.sh", "overlay.sh",
         "action.sh", "uninstall.sh"]
FIXED_TIME = (2026, 12, 24, 12, 0, 0)


def version() -> str:
    for line in (MODULE / "module.prop").read_text().splitlines():
        if line.startswith("version="):
            return line.split("=", 1)[1].strip()
    raise SystemExit("version missing in module.prop")


def colors_xml() -> str:
    """Android rejects an <item> that is not self-closed."""
    lines = ['<?xml version="1.0" encoding="utf-8"?>', "<overlay>"]
    for folder, config in (("values", ""), ("values-night", ' config="night"')):
        for color in ET.parse(RES / folder / "colors.xml").getroot().iter("color"):
            value = color.text.strip().lower().replace("#", "0x")
            lines.append(f'  <item target="color/{color.get("name")}" value="{value}"{config}/>')
    return "\n".join(lines + ["</overlay>", ""])


def main() -> None:
    out = DIST / f"Instagram-AMOLED-Black-{version()}.zip"
    DIST.mkdir(exist_ok=True)
    out.unlink(missing_ok=True)
    # ZIP_STORED keeps the archive byte-for-byte reproducible across zlib versions.
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_STORED) as zf:
        members = {rel: (MODULE / rel).read_bytes() for rel in FILES}
        members["colors.xml"] = colors_xml().encode()
        for rel, data in members.items():
            info = zipfile.ZipInfo(rel, date_time=FIXED_TIME)
            info.create_system = 3
            info.external_attr = ((0o755 if rel.endswith(".sh") else 0o644) & 0xFFFF) << 16
            zf.writestr(info, data)
    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    out.with_suffix(".zip.sha256").write_text(f"{digest}  {out.name}\n")
    print(out, digest, sep="\n")


if __name__ == "__main__":
    main()
