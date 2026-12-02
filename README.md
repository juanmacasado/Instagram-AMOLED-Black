# Instagram AMOLED Black

KernelSU / Magisk module that makes Instagram's dark mode pure black
(`#000000`) with a static **Runtime Resource Overlay** (RRO), the same
technique Substratum and Swift themes used. Tested with Instagram
457.0.0.55.73 on a OnePlus 12 with YAAP 17 (Android 17) and KernelSU Next.

## Why an overlay

- Instagram's APK, its signature and its code are not touched. Nothing is
  hooked (no Xposed/LSPosed) and nothing changes in what the app sends to
  Meta's servers.
- Android swaps color values when Instagram loads its resources. The app could
  notice the overlay locally (`ApplicationInfo.overlayPaths`), but no bans for
  theming are known.
- Instagram declares no `<overlayable>`, so Android accepts a *preinstalled*
  overlay (one on a system partition) for any of its resources.

## What changes

Instagram's dark mode comes in two palettes, chosen by the app itself:

| Surface | "Prism" (2025+) stock | With the module |
|---|---|---|
| Main background, status bar, Reels bar | `#0c1014` | `#000000` |
| Sheets, menus, dialogs (comments...) | `#191c1f` | `#0a0a0a` |
| Cards, toasts, shared posts | `#212328` | `#121212` |
| Secondary background, pills, search fields, separators | `#25292e` | `#161616` |
| Chips, secondary buttons, form fields | `#2b3036` | `#222222` |

Elevated surfaces stay slightly above black so sheets and fields remain
distinguishable. Colors that have a night variant in Instagram (splash, the
classic `igds_*` aliases, Meta AI, Threads post cards) are replaced only in
their night variant.

Light mode: the prism colors above have no night variant, so they are
replaced in every mode. In light mode they only appear as near-black text,
media letterboxing and the always-dark Reels chrome (`#0c1014` → `#000000`
text is not visible to the eye).

## Limits

- **Screens that paint colors from code** keep the stock palette. On
  457.0.0.55.73 the **DM inbox** is one of them (`#0c1014` background,
  `#25292e` search field): the value is a constant in the app's code
  (21 occurrences of `0xff0c1014` in the dex), not a resource, so no overlay
  can reach it. The same applies to server-driven (Bloks) and React Native
  screens.
- **Classic palette**: if Instagram serves your account the older dark palette,
  the main background is already black, but secondary (`#1a1a1a`) and
  elevated (`#262626`) surfaces stay gray: those two values are shared with
  light-mode text and cannot be changed by name without breaking light mode.
- **Instagram updates**: the overlay is matched by resource name and Android
  rebuilds the idmap after every update. Instagram's build merges colors with
  the same value under one name; if an update renames one, that color silently
  goes back to stock (it never breaks the app). `scripts/target_colors.py`
  plus `tests/check_overlay.py` tell you which names are still there.

## How it is mounted

KernelSU unmounts module mounts in apps without root access, so an overlay
placed by the root manager is registered by Android but Instagram's own process
cannot open it. The module therefore ships `skip_mount` and mounts its folder
itself: `mount.sh` (from `post-mount.sh` on KernelSU, `post-fs-data.sh` on
Magisk/APatch) puts an overlayfs over `/odm/overlay` (falls back to
`/product/overlay`) in init's mount namespace, before zygote starts. Nothing is
written to a partition and the mount is gone after a reboot.

## Install

1. Download `Instagram-AMOLED-Black-<version>.zip` from
   [Releases](../../releases/latest) and check it against its `.sha256` file.
2. Install it from the KernelSU (Next) / Magisk manager and reboot.
3. Set Instagram to dark mode (or follow the system).
4. The module's **Action** button should show `[OK]` for the mount, the overlay
   and, with Instagram open, "Instagram can read ...".

Requirements: Android 10+ (API 29), KernelSU / KernelSU Next or Magisk.
Tested on a OnePlus 12 (YAAP 17) and a OnePlus 7 (Android 17).

### Updates

`module.prop` declares `updateJson`, so the root manager checks
[`update.json`](update.json) and offers new versions in its module list
(KernelSU Next: **Modules → Update**). Each release ships the ZIP the update
button downloads. Reboot after updating.

### Uninstall

Remove the module from the root manager and reboot. Nothing is left behind:
the overlay folder is only mounted in memory.

## Build

```sh
sh scripts/build_overlay.sh   # overlay/ -> module/overlay/InstagramAmoledBlack.apk
python3 scripts/build.py      # module/ -> dist/Instagram-AMOLED-Black-<version>.zip
sh tests/run.sh
```

`build_overlay.sh` needs Android build-tools (`aapt2`, `zipalign`,
`apksigner`) and an `android.jar`; it signs with a throwaway key kept out of
git (`overlay/.signing/`). The APK is committed, so `build.py` needs only
Python and produces a byte-for-byte reproducible ZIP (`ZIP_STORED`).

After an Instagram update, check the names still exist:

```sh
adb pull "$(adb shell pm path com.instagram.android | sed -n 's/^package://p' | grep base.apk)"
python3 scripts/target_colors.py base.apk > tests/target-colors-<version>.txt
sh tests/run.sh
```

## Releasing

1. Bump `version`/`versionCode` in `module/module.prop` and the same values
   plus `zipUrl` in `update.json` (`sh tests/run.sh` checks they match).
2. Move the changelog entries under the new version.
3. Commit, then push a `vX.Y.Z` tag: CI runs the tests, builds the ZIP and
   publishes the release with the notes from `CHANGELOG.md`.

## Disclaimer

Not affiliated with, endorsed by or sponsored by Instagram or Meta Platforms.
Instagram is a trademark of its owner, named here only to describe what the
module themes. Use at your own risk.

## License

Copyright (C) 2026 Juanma Casado. Licensed under the [GNU General Public License v3.0 or later](LICENSE).
