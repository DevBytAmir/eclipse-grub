#!/usr/bin/env bash
#
# build.sh: assemble the GRUB theme into a self-contained directory.
#
# Usage:
#   tools/build.sh [options]
#
# Options:
#   -b, --background NAME   source image name (see --list; default: your first
#                           image in assets/source/, else a bundled one)
#   -r, --resolution WxH    target resolution (default: 3440x1440)
#   -s, --font-scale N      multiply font and layout sizes by N (default: the
#                           target height divided by 1440, so 1920x1080 gets 0.75)
#   -o, --output DIR        output directory (default: dist/<theme-name>)
#   -l, --list              list available background images and exit
#   -h, --help              show this help and exit
#
# The output directory holds theme.txt, background.png, the .pf2 fonts and the
# selection pixmaps. Copy it to the GRUB directory under themes/<theme-name>/, or use
# tools/install.sh, which does that plus the /etc/default/grub changes.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

usage() { sed -n '2,/^set -euo/p' "$0" | sed 's/^# \{0,1\}//; $d'; }

background=""
resolution="$DEFAULT_RES"
font_scale=""
output="dist/${THEME_NAME}"

while (( $# )); do
    case "$1" in
        -b|--background) background="${2:?}"; shift 2 ;;
        -r|--resolution) resolution="${2:?}"; shift 2 ;;
        -s|--font-scale) font_scale="${2:?}"; shift 2 ;;
        -o|--output)     output="${2:?}"; shift 2 ;;
        -l|--list)       list_backgrounds; exit 0 ;;
        -h|--help)       usage; exit 0 ;;
        *) die "unknown option: $1 (try --help)" ;;
    esac
done

[[ "$resolution" =~ ^[0-9]+x[0-9]+$ ]] || die "bad --resolution '$resolution' (want e.g. 3440x1440)"

if [[ -z "$background" ]]; then
    background="$(default_background)"
    info "no --background given, using '$background'"
fi

require_background "$background"

scale="$(font_scale "$resolution" "$font_scale")"

assemble_theme "$output" "$background" "$resolution" "$scale"

step "Fonts in this build"
for f in "$output"/*.pf2; do
    info "$(basename "$f")  ->  \"$(pf2_name "$f")\""
done

ok "done. Install with:  sudo tools/install.sh"
