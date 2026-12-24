# Instagram AMOLED Black

KernelSU / Magisk module that makes Instagram's dark mode pure black
(`#000000`) with a **fabricated resource overlay**, the mechanism behind
Android's own dynamic colors. Nothing is mounted and no APK is installed.
Tested with Instagram 460.0.0.45.74 and KernelSU Next on a OnePlus 7 and a
OnePlus 12, both with Android 17.

## Why an overlay

- Instagram's APK, its signature and its code are not touched. Nothing is
  hooked (no Xposed/LSPosed) and nothing changes in what the app sends to
  Meta's servers.
- Android swaps color values when Instagram loads its resources. The app could
  notice the overlay locally (`ApplicationInfo.overlayPaths` shows a file in
  `/data/resource-cache`), but this module leaves no mount and no root path in
  its view. No bans for theming are known to this project, which is not a
  guarantee.
- Instagram declares no `<overlayable>`, so Android accepts an overlay owned by
  a preinstalled package for any of its resources.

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

## How it works

After boot, `service.sh` runs `overlay.sh`, which asks Android's overlay
manager to create the overlay from `colors.xml` (`cmd overlay fabricate`) and
enables it as `com.android.shell:IgBlack`. Android stores it in
`/data/resource-cache`. Every boot the module checks that it is there and
creates it again if it is not.

Up to v1.1.0 the module mounted an overlay APK over `/odm/overlay`. Apps could
see that mount, and kernels with SUSFS hid the file from Instagram, which then
stayed gray. **[How it works](docs/how-it-works.md)** has the comparison, the
file format, what Instagram can still notice, and a troubleshooting table.

Only the traces of this module are gone: other modules may still leave mounts
that apps can see.

## Install

1. Download `Instagram-AMOLED-Black-<version>.zip` from
   [Releases](../../releases/latest) and check it against its `.sha256` file.
2. Install it from the KernelSU (Next) / Magisk manager and reboot.
3. Set Instagram to dark mode (or follow the system).
4. With Instagram open, the module's **Action** button should show `[OK]` for
   the overlay and for "Instagram has loaded the overlay". `overlay.log` in the
   module folder records what happened at boot.

Requirements: KernelSU / KernelSU Next or Magisk, and an Android version whose
`cmd overlay fabricate` accepts `--file` (the installer checks it). Otherwise
stay on v1.1.0. Only KernelSU Next on Android 17 has been tested.

### Updates

`module.prop` declares `updateJson`, so the root manager checks
[`update.json`](update.json) and offers new versions in its module list
(KernelSU Next: **Modules → Update**). Each release ships the ZIP the update
button downloads. Reboot after updating.

### Uninstall

Remove the module from the root manager and reboot: `uninstall.sh` deletes the
overlay early in that boot.

*Disabling* the module only stops that check: Android may keep the overlay. To
turn it off, also run as root:

```sh
cmd overlay disable --user 0 com.android.shell:IgBlack
```

## Build

```sh
python3 scripts/build.py      # module/ + overlay/res -> dist/Instagram-AMOLED-Black-<version>.zip
sh tests/run.sh
```

The colors live in `overlay/res`; `build.py` turns them into `colors.xml`. It
needs only Python and produces a byte-for-byte reproducible ZIP (`ZIP_STORED`).

After an Instagram update, check the names still exist:

```sh
adb pull "$(adb shell pm path com.instagram.android | sed -n 's/^package://p' | grep base.apk)"
python3 scripts/target_colors.py base.apk > tests/target-colors-<version>.txt
sh tests/run.sh
```

## Releasing

1. Bump `version`/`versionCode` in `module/module.prop` and move the changelog
   entries under the new version.
2. Commit, then push a `vX.Y.Z` tag: CI runs the tests, builds the ZIP and
   publishes the release with the notes from `CHANGELOG.md`.
3. Once the release has its ZIP, set the same version, `versionCode` and
   `zipUrl` in `update.json` and push it to `main`. This step offers the update
   to installed modules, so doing it earlier would offer a ZIP that does not
   exist yet.

## Disclaimer

Not affiliated with, endorsed by or sponsored by Instagram or Meta Platforms.
Instagram is a trademark of its owner, named here only to describe what the
module themes. Use at your own risk.

## License

Copyright (C) 2026 juanmacasado. Licensed under the [GNU General Public License v3.0 or later](LICENSE).
