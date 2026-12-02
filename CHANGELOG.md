# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [v1.1.0] - 2026-12-02

### Added
- Updates from the root manager: `module.prop` declares `updateJson`, and
  `update.json` on `main` points at the ZIP attached to each GitHub release.
  KernelSU (Next) and Magisk show the update in their module list.
- The Action button says the overlay is waiting for Instagram when Instagram
  is not installed, instead of reporting it as disabled.

### Changed
- License changed from MIT to GPL-3.0-or-later.

## [v1.0.2] - 2026-12-02

### Fixed
- Devices where `/odm` or `/product` is a symlink (OnePlus 7: `/vendor/odm`,
  `/system/product`): the kernel records the resolved mount point, so the
  check missed the mount, logged a failure and mounted a second folder too,
  listing the APK twice. The check now uses the resolved path, accepts any
  existing mount of the module, and never tries a second folder after a
  successful mount.

## [v1.0.1] - 2026-12-02

### Fixed
- The overlay was registered and enabled but Instagram never loaded it:
  KernelSU unmounts module mounts in apps without root, so Instagram's process
  could not open the APK. The module now mounts its overlay folder itself with
  overlayfs in init's mount namespace (`mount.sh`, run from `post-mount.sh` on
  KernelSU and `post-fs-data.sh` on Magisk/APatch) and sets `skip_mount`.

### Added
- The Action button reports the mount and whether Instagram can read the APK.

## [v1.0.0] - 2026-12-02

### Added
- Static RRO for `com.instagram.android` that turns the "prism" dark palette
  black: primary `#0c1014`→`#000000`, elevated `#191c1f`→`#0a0a0a`,
  cards `#212328`→`#121212`, secondary `#25292e`→`#161616`,
  chips/buttons `#2b3036`→`#222222`, plus the night variants of the classic
  aliases, splash, Meta AI and Threads post cards.
