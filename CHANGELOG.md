# Changelog

All notable changes to this project are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-10-25

### Added

- MIT license, Git ignore rules and a README.
- GRUB theme definition in `src/theme.txt`. The boot menu sits low on the left, a console hint under it and a countdown in the bottom right corner.
- `tools/fetch-fonts.sh`, which downloads Space Grotesk and Chakra Petch and checks each file against a pinned SHA-256 hash. The fonts are downloaded, not stored in the repository.
- Font credits in `CREDITS.md`.
- Two bundled backgrounds, `nebula` and `dusk`, drawn by `tools/backgrounds.sh` from seeded noise and shapes.
- `tools/scale_theme.py`, which scales the font and menu sizes in `theme.txt`, with tests.
- `tools/build.sh`, which assembles the theme for a background and a resolution. Font and menu sizes scale with the target height, and `--font-scale` overrides them. Your own images in `assets/source/` are listed before the bundled ones. It uses the `grub2-*` or `grub-*` tools, whichever the system has.
- `tools/preview.sh`, which boots the theme in QEMU with placeholder menu entries. The real bootloader is not touched.
- `tools/preview.sh --screenshot FILE`, which boots the theme without a window and saves the menu as a PNG.
- `tools/install.sh`, which installs the theme into `/boot/grub2` or `/boot/grub` and sets it in `/etc/default/grub`. It offers the connected display's resolution, accepts any resolution, and keeps the first backup of `/etc/default/grub`. `tests/test_install.sh` checks it without root.
- `tools/install.sh --uninstall`, which restores `/etc/default/grub` from the backup and removes the theme. Without a backup it removes only the theme's `GRUB_THEME` line.
- `Makefile` with targets for fonts, build, preview, install, uninstall, test, lint and clean. `BG`, `RES` and `SCALE` pass through to the scripts, and `YES=1` skips the installer's questions.
- CI on GitHub Actions: shellcheck and the tests, and a build at three resolutions plus the install test on Fedora and Arch.
- Features list in the README, with screenshots of both backgrounds taken with `tools/preview.sh --screenshot`.

[Unreleased]: https://github.com/DevBytAmir/eclipse-grub/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/DevBytAmir/eclipse-grub/releases/tag/v1.0.0
