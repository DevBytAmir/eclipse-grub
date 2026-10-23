#!/usr/bin/env bash
#
# preview.sh: build the theme and boot it in QEMU. Nothing touches the real
# bootloader. A throwaway rescue ISO with placeholder menu entries is built,
# shown, and discarded.
#
# Usage:
#   tools/preview.sh [options]
#
# Options:
#   -r, --resolution WxH    guest resolution (default: 2560x1440. QEMU's VGA
#                           cannot do 3440x1440, so preview at 2560x1440 or less)
#   -b, --background NAME   source image name (see tools/build.sh --list;
#                           default: your first image in assets/source/,
#                           else a bundled one)
#   -s, --font-scale N      font and layout scale (default: from the resolution)
#   -f, --fullscreen        start QEMU fullscreen instead of windowed
#       --screenshot FILE   boot without a window, save the menu as a PNG
#                           after a few seconds, and quit
#   -h, --help              show this help and exit
#
# In QEMU: Ctrl+Alt+F toggles fullscreen, Ctrl+Alt+G releases the mouse.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

usage() { sed -n '2,/^set -euo/p' "$0" | sed 's/^# \{0,1\}//; $d'; }

resolution="2560x1440"
background=""
font_scale=""
display_mode="window"
screenshot=""

while (( $# )); do
    case "$1" in
        -r|--resolution) resolution="${2:?}"; shift 2 ;;
        -b|--background) background="${2:?}"; shift 2 ;;
        -s|--font-scale) font_scale="${2:?}"; shift 2 ;;
        -f|--fullscreen) display_mode="fullscreen"; shift ;;
        --screenshot)    screenshot="${2:?}"; display_mode="headless"; shift 2 ;;
        -h|--help)       usage; exit 0 ;;
        *) die "unknown option: $1 (try --help)" ;;
    esac
done

[[ "$resolution" =~ ^[0-9]+x[0-9]+$ ]] || die "bad --resolution '$resolution'"

if [[ -z "$background" ]]; then
    background="$(default_background)"
    info "no --background given, using '$background'"
fi
require_background "$background"

scale="$(font_scale "$resolution" "$font_scale")"

require xorriso qemu-system-x86_64
[[ -z "$screenshot" ]] || require python3
mkrescue="$(grub_tool mkrescue)"

width="${resolution%x*}"
height="${resolution#*x}"
work="$(mktemp -d "${TMPDIR:-/tmp}/${THEME_NAME}-preview.XXXXXX")"
trap 'rm -rf "$work"' EXIT

grub_dir="$work/iso/boot/grub"
theme_dir="$grub_dir/themes/$THEME_NAME"
iso="$work/preview.iso"

assemble_theme "$theme_dir" "$background" "$resolution" "$scale"

step "Writing rescue grub.cfg"
{
    echo "insmod all_video"
    echo "insmod gfxterm"
    echo "insmod png"
    for f in "$theme_dir"/*.pf2; do
        echo "loadfont /boot/grub/themes/$THEME_NAME/$(basename "$f")"
    done
    cat <<CFG
set gfxmode=${resolution},auto
terminal_output gfxterm
set theme=/boot/grub/themes/$THEME_NAME/theme.txt
export theme
set timeout=30
set default=0

menuentry "Example boot entry 1" --class gnu-linux --class os { true }
menuentry "Example boot entry 2" --class gnu-linux --class os { true }
menuentry "Example boot entry 3" --class gnu-linux --class os { true }
menuentry "Example firmware settings" --class os              { true }
CFG
} >"$grub_dir/grub.cfg"

step "Building preview ISO"
# QEMU boots the ISO in BIOS mode, so only the BIOS image is needed. Building
# just that one also avoids the EFI image's need for mtools.
mkrescue_args=()
for d in /usr/lib/grub/i386-pc /usr/lib/grub2/i386-pc /usr/share/grub2/i386-pc; do
    if [[ -d "$d" ]]; then
        mkrescue_args=(-d "$d")
        break
    fi
done
if ! "$mkrescue" "${mkrescue_args[@]}" -o "$iso" "$work/iso" >"$work/mkrescue.log" 2>&1; then
    cat "$work/mkrescue.log" >&2
    die "$(basename "$mkrescue") failed"
fi
ok "$(du -h "$iso" | cut -f1) ISO"

# video memory for a double-buffered frame, rounded up to MiB (minimum 16)
vram=$(( (width * height * 8 + 1048575) / 1048576 ))
(( vram < 16 )) && vram=16

qemu=(qemu-system-x86_64
      -m 1024
      -device "VGA,vgamem_mb=${vram},xres=${width},yres=${height}"
      -cdrom "$iso" -boot d
      -name "$THEME_NAME preview")
if [[ -e /dev/kvm ]]; then
    qemu+=(-enable-kvm)
fi
case "$display_mode" in
    fullscreen) qemu+=(-full-screen) ;;
    window)     qemu+=(-display "gtk,zoom-to-fit=on") ;;
    headless)   qemu+=(-display none -monitor "unix:$work/monitor,server,nowait") ;;
esac

if [[ -n "$screenshot" ]]; then
    step "Booting QEMU without a window (${resolution})"
    "${qemu[@]}" &
    qemu_pid=$!
    # Give GRUB time to load the theme, then save the screen from the QEMU
    # monitor and quit.
    sleep 6
    python3 - "$work/monitor" "$work/screen.ppm" <<'PY'
import socket, sys, time
s = socket.socket(socket.AF_UNIX)
s.connect(sys.argv[1])
s.sendall(f"screendump {sys.argv[2]}\n".encode())
time.sleep(1)
s.sendall(b"quit\n")
time.sleep(0.5)
PY
    wait "$qemu_pid" || true
    [[ -s "$work/screen.ppm" ]] || die "QEMU did not save a screenshot"
    magick "$work/screen.ppm" "$screenshot"
    ok "saved $screenshot"
    exit 0
fi

step "Booting QEMU (${resolution}, ${display_mode})"
info "Ctrl+Alt+F fullscreen, Ctrl+Alt+G release mouse, close the window to quit"
exec "${qemu[@]}"
