<div align="center">

# Eclipse

**A GRUB theme for any screen size and background, with scripts to build, preview and install it.**

[![CI](https://img.shields.io/github/actions/workflow/status/DevBytAmir/eclipse-grub/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/DevBytAmir/eclipse-grub/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/DevBytAmir/eclipse-grub?style=flat-square)](https://github.com/DevBytAmir/eclipse-grub/releases/latest)
[![License](https://img.shields.io/github/license/DevBytAmir/eclipse-grub?style=flat-square)](LICENSE)

<img src="media/nebula.webp" alt="The Eclipse boot menu over the bundled nebula background: four entries low on the left, a console hint under them and a countdown in the bottom right" width="900">

</div>

Eclipse puts the boot menu low on the left, a short hint under it and the countdown in the bottom right corner. A build script fits the background and the font sizes to your screen's resolution, and a preview boots the result in QEMU before anything touches your bootloader.

## Features

- **Fits any resolution.** Fonts and menu spacing scale with the screen height, so 1920x1080 gets 0.75 times the sizes used at 1440 pixels high. `--font-scale` sets any size you like.
- **Two backgrounds included, or use your own.** Drop a `.jpg` or `.png` into `assets/source/` and pick it by name.
- **Preview first.** `tools/preview.sh` boots the theme in QEMU with example menu entries.
- **Works with both kinds of GRUB.** It uses the `grub2-*` tools and `/boot/grub2` (Fedora, openSUSE) or the `grub-*` tools and `/boot/grub` (Arch, Debian, Ubuntu), whichever the system has. CI builds it and runs the install test on Fedora and Arch.
- **Easy to undo.** The installer backs up `/etc/default/grub` first, and `--uninstall` puts it back.
- **Checked fonts.** The fonts are downloaded rather than stored here, and each file must match a pinned SHA-256 hash.

| Nebula | Dusk |
| --- | --- |
| ![Eclipse over the nebula background](media/nebula.webp) | ![Eclipse over the dusk background, layered hills against an evening sky](media/dusk.webp) |

## Requirements

- GRUB 2 with its font tool, `grub-mkfont` or `grub2-mkfont` (on Fedora it is in `grub2-tools-extra`)
- ImageMagick 7, which provides the `magick` command
- Python 3 and curl
- For the preview: QEMU (`qemu-system-x86_64`) and xorriso

## Quick start

```sh
git clone https://github.com/DevBytAmir/eclipse-grub.git
cd eclipse-grub
tools/fetch-fonts.sh                        # download the fonts once
tools/preview.sh --resolution 1920x1080     # see it in QEMU
sudo tools/install.sh                       # pick a background and a resolution
```

The installer offers your display's resolution first, when it can read it. Reboot to see the theme.

## Backgrounds

Two backgrounds ship in `backgrounds/`: `nebula` and `dusk`. `tools/backgrounds.sh` draws both from seeded noise and shapes with ImageMagick, so they are original to this project.

To use your own image, put it in `assets/source/`, which Git ignores. Its file name without the extension is the name the tools use, so `my-image.jpg` is `my-image`. Your images are listed before the bundled ones, and work best when they are at least as large as the target resolution.

```sh
mkdir -p assets/source
cp ~/Pictures/my-image.jpg assets/source/
tools/build.sh --list
```

The build crops the image to fill the screen and darkens the left side and the bottom a little, so the menu stays readable. If you have already prepared an image for one resolution, save it as `assets/screen/<resolution>/<name>.png` and the build starts from it instead of the source image.

## Building

```sh
tools/build.sh                                    # your first image, else dusk, at 3440x1440
tools/build.sh --background dusk --resolution 1920x1080
tools/build.sh --font-scale 1.2                   # override the automatic font size
```

The theme is written to `dist/eclipse/`: `theme.txt`, `background.png`, the fonts in GRUB's `.pf2` format and the images for the selection bar.

## Preview

```sh
tools/preview.sh                          # 2560x1440 in a window
tools/preview.sh --fullscreen
tools/preview.sh --background dusk --resolution 1920x1080
tools/preview.sh --screenshot menu.png    # save the menu as a picture and quit
```

The preview builds a throwaway rescue ISO with placeholder menu entries and deletes it when QEMU closes. QEMU's display cannot show 3440x1440, so preview at 2560x1440 or smaller. The screenshots above were taken with `--screenshot`.

## Installing

Installing changes GRUB, so it needs root:

```sh
sudo tools/install.sh
sudo tools/install.sh --background dusk --resolution 2560x1440 --yes    # no questions
```

The installer:

1. builds the theme for the background and resolution you chose
2. copies it to `/boot/grub2/themes/eclipse/` or `/boot/grub/themes/eclipse/`
3. backs up `/etc/default/grub`, then sets `GRUB_TERMINAL_OUTPUT`, `GRUB_GFXMODE` and `GRUB_THEME`
4. regenerates `grub.cfg` with `grub2-mkconfig` or `grub-mkconfig`

Running it again replaces the theme and keeps the first backup. To undo everything:

```sh
sudo tools/install.sh --uninstall
```

## Make targets

Each variable is optional.

```sh
make fonts                                  # download the fonts
make build BG=dusk RES=1920x1080            # assemble dist/eclipse
make preview                                # boot it in QEMU
sudo make install BG=nebula RES=2560x1440   # install, add YES=1 to skip the questions
sudo make uninstall                         # remove it again
make test                                   # the scaling tests and the install test
make lint                                   # shellcheck the scripts
make clean                                  # remove dist/
```

`make test` runs the installer twice and then uninstalls, against a temporary copy of a GRUB settings file, and checks that the file comes back byte for byte. It needs no root and changes nothing on your system.

## License

MIT, see [LICENSE](LICENSE). The bundled backgrounds are made by `tools/backgrounds.sh` and are under the same license. The fonts are under the SIL Open Font License, see [CREDITS.md](CREDITS.md).
