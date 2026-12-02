#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Deterministic builder: dist/Instagram-AMOLED-Black-<version>.zip (+ .sha256).

The overlay APK in module/overlay/ is built by scripts/build_overlay.sh
and committed, so this step only needs Python.
"""
from pathlib import Path
import hashlib
import zipfile

ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "module"
DIST = ROOT / "dist"
FILES = ["module.prop", "customize.sh", "action.sh", "mount.sh",
         "post-mount.sh", "post-fs-data.sh", "skip_mount",
         "overlay/InstagramAmoledBlack.apk"]
FIXED_TIME = (2026, 12, 2, 12, 0, 0)


def version() -> str:
    for line in (MODULE / "module.prop").read_text().splitlines():
        if line.startswith("version="):
            return line.split("=", 1)[1].strip()
    raise SystemExit("version missing in module.prop")


def main() -> None:
    out = DIST / f"Instagram-AMOLED-Black-{version()}.zip"
    DIST.mkdir(exist_ok=True)
    out.unlink(missing_ok=True)
    # ZIP_STORED keeps the archive byte-for-byte reproducible across zlib versions.
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_STORED) as zf:
        for rel in FILES:
            info = zipfile.ZipInfo(rel, date_time=FIXED_TIME)
            info.create_system = 3
            info.external_attr = ((0o755 if rel.endswith(".sh") else 0o644) & 0xFFFF) << 16
            zf.writestr(info, (MODULE / rel).read_bytes())
    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    out.with_suffix(".zip.sha256").write_text(f"{digest}  {out.name}\n")
    print(out, digest, sep="\n")


if __name__ == "__main__":
    main()
