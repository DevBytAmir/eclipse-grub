# shellcheck shell=bash
#
# Shared library for the theme tooling. Source it, do not execute it:
#
#     source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
#     cd "$REPO_ROOT"
#
# Provides logging helpers, dependency checks, and the theme assembly functions
# used by build.sh, preview.sh and install.sh.

# --- constants -------------------------------------------------------------------

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly REPO_ROOT
readonly THEME_NAME="eclipse"
readonly DEFAULT_RES="3440x1440"
readonly SUPPORTED_RES=("3440x1440" "2560x1440" "1920x1080")

# The sizes in src/theme.txt are written for this height. Other resolutions are
# scaled from it by their height.
readonly BASE_HEIGHT=1440

# --- logging -------------------------------------------------------------------

if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
    _c_reset=$'\e[0m';  _c_bold=$'\e[1m';   _c_dim=$'\e[2m'
    _c_blue=$'\e[34m';  _c_green=$'\e[32m'; _c_yellow=$'\e[33m'; _c_red=$'\e[31m'
else
    _c_reset=''; _c_bold=''; _c_dim=''
    _c_blue=''; _c_green=''; _c_yellow=''; _c_red=''
fi

step() { printf '%s==>%s %s%s%s\n' "${_c_blue}${_c_bold}" "$_c_reset" "$_c_bold" "$*" "$_c_reset" >&2; }
info() { printf '    %s%s%s\n' "$_c_dim" "$*" "$_c_reset" >&2; }
ok()   { printf '  %s✓%s %s\n' "$_c_green"  "$_c_reset" "$*" >&2; }
warn() { printf '  %s!%s %s\n' "$_c_yellow" "$_c_reset" "$*" >&2; }
err()  { printf '  %s✗%s %s\n' "$_c_red"    "$_c_reset" "$*" >&2; }
die()  { err "$*"; exit 1; }

# require CMD... : die listing any commands that are not on PATH.
require() {
    local missing=() c
    for c in "$@"; do
        command -v "$c" >/dev/null 2>&1 || missing+=("$c")
    done
    (( ${#missing[@]} == 0 )) || die "missing required command(s): ${missing[*]}"
}

# --- helpers -------------------------------------------------------------------

# grub_tool NAME: find the GRUB command called grub2-NAME (Fedora, openSUSE)
# or grub-NAME (most other distributions).
grub_tool() {
    local name="$1"
    command -v "grub2-$name" || command -v "grub-$name" ||
        die "missing required command: grub2-$name or grub-$name"
}

default_grub_dir() {
    if [[ -d /boot/grub2 ]]; then
        printf '%s\n' /boot/grub2
    else
        printf '%s\n' /boot/grub
    fi
}

# Background images are looked up by name, without the extension: first in
# assets/source/ (your own images, not tracked by Git), then in backgrounds/
# (the images that ship with the theme).
readonly BACKGROUND_DIRS=("$REPO_ROOT/assets/source" "$REPO_ROOT/backgrounds")

# list_backgrounds: print the name of each background image, your own first.
list_backgrounds() {
    local d f
    for d in "${BACKGROUND_DIRS[@]}"; do
        for f in "$d"/*.jpg "$d"/*.png; do
            [[ -e "$f" ]] || continue
            basename "${f%.*}"
        done | sort -u
    done | awk '!seen[$0]++'
}

# default_background: print the first name list_backgrounds gives.
default_background() {
    local all
    all="$(list_backgrounds)"
    [[ -n "$all" ]] || die "no background images found. Add a .jpg or .png image to assets/source/ (see README.md)."
    printf '%s\n' "${all%%$'\n'*}"
}

# background_file NAME: print the path of the image called NAME.
background_file() {
    local d ext
    for d in "${BACKGROUND_DIRS[@]}"; do
        for ext in jpg png; do
            [[ -f "$d/$1.$ext" ]] && { printf '%s\n' "$d/$1.$ext"; return 0; }
        done
    done
    return 1
}

# require_background NAME: die unless an image called NAME exists.
require_background() {
    background_file "$1" >/dev/null \
        || die "no background named '$1'. Available: $(list_backgrounds | paste -sd' ' -)"
}

# pf2_name FILE: print the internal font name stored in a .pf2 file.
pf2_name() {
    python3 - "$1" <<'PY'
import sys
data = open(sys.argv[1], "rb").read()
i = data.find(b"NAME")
length = int.from_bytes(data[i + 4:i + 8], "big")
print(data[i + 8:i + 8 + length].decode("latin1").strip("\x00"))
PY
}

# font_scale RESOLUTION [OVERRIDE]: print the factor applied to the font and
# layout sizes. Without an override it is the target height over BASE_HEIGHT.
font_scale() {
    local res="$1" override="${2:-}"
    if [[ -n "$override" ]]; then
        [[ "$override" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "bad --font-scale '$override' (want a number such as 1.2)"
        printf '%s\n' "$override"
        return
    fi
    local h="${res#*x}"
    awk -v h="$h" -v b="$BASE_HEIGHT" 'BEGIN { printf "%.3f\n", h / b }'
}

# scaled_size BASE SCALE: print BASE * SCALE rounded to a whole number, never
# below 8 points.
scaled_size() {
    awk -v b="$1" -v s="$2" 'BEGIN { v = int(b * s + 0.5); if (v < 8) v = 8; print v }'
}

# --- theme assembly ----------------------------------------------------------

# grade_background RESOLUTION OUT NAME
# Crop NAME to fill RESOLUTION, keep it close to the original brightness, then
# add a soft gradient down the left and a fade along the bottom so the menu and
# the hint text stay readable. If assets/screen/<res>/NAME.png exists, that
# ready-made image is used instead of the source. The output is a PNG.
grade_background() {
    local res="$1" out="$2" name="$3"
    local w="${res%x*}" h="${res#*x}"
    local prepped="$REPO_ROOT/assets/screen/${res}/${name}.png"
    local src
    local -a input

    if [[ -f "$prepped" ]]; then
        input=("$prepped")
    else
        src="$(background_file "$name")" || die "no background named '$name'"
        if [[ "$src" == *.jpg ]]; then
            input=(-define "jpeg:size=$((w * 2))x$((h * 2))" "$src")
        else
            input=("$src")
        fi
    fi

    magick "${input[@]}" \
        -colorspace RGB -filter Lanczos -resize "${res}^" \
        -gravity center -extent "$res" -colorspace sRGB \
        -unsharp 0x0.6+0.6+0.008 \
        -brightness-contrast -4x3 \
        \( -size "${h}x${w}" gradient:'rgba(0,0,0,0.50)'-'rgba(0,0,0,0)' -rotate -90 \
           -channel A -evaluate pow 2.2 +channel \) -compose over -composite \
        \( -size "${w}x${h}" gradient:'rgba(0,0,0,0)'-'rgba(0,0,0,0.66)' \
           -channel A -evaluate pow 2.6 +channel \) -compose over -composite \
        -quality 95 -strip "$out"
}

# generate_fonts OUTDIR SCALE MKFONT: render the .pf2 fonts that src/theme.txt uses,
# with each size multiplied by SCALE. The GRUB font tool names each face
# "<-n value> <ttf style> <size>", and those names must match the ones written
# into the scaled theme.txt by write_theme.
generate_fonts() {
    local out="$1" scale="$2" mkfont="$3"
    local sg="$REPO_ROOT/fonts/space-grotesk"
    local cp="$REPO_ROOT/fonts/chakra-petch"
    local s

    s=$(scaled_size 20 "$scale")
    "$mkfont" -n "Space Grotesk" -s "$s" -o "$out/sg-regular-$s.pf2" "$sg/SpaceGrotesk-Regular.ttf"
    s=$(scaled_size 22 "$scale")
    "$mkfont" -n "Space Grotesk" -s "$s" -o "$out/sg-regular-$s.pf2" "$sg/SpaceGrotesk-Regular.ttf"
    s=$(scaled_size 26 "$scale")
    "$mkfont" -n "Space Grotesk" -s "$s" -o "$out/sg-regular-$s.pf2" "$sg/SpaceGrotesk-Regular.ttf"
    "$mkfont" -n "Space Grotesk" -s "$s" -o "$out/sg-bold-$s.pf2"    "$sg/SpaceGrotesk-Bold.ttf"
    s=$(scaled_size 44 "$scale")
    "$mkfont" -n "Chakra Petch SemiBold" -s "$s" -o "$out/cp-semibold-$s.pf2" "$cp/ChakraPetch-SemiBold.ttf"
}

# write_theme OUTDIR SCALE: copy src/theme.txt to OUTDIR with its font and menu
# item sizes multiplied by SCALE. See tools/scale_theme.py.
write_theme() {
    local out="$1" scale="$2"
    python3 "$REPO_ROOT/tools/scale_theme.py" "$REPO_ROOT/src/theme.txt" "$out/theme.txt" "$scale"
}

# generate_selection OUTDIR: 9-slice pixmap for the highlighted entry, a thin
# off-white bar to the left of the row, inset from its top and bottom.
#
# GRUB pins the pixmap's content edge to the entry text and lets the west column
# extend outward, so the gap between bar and text lives inside the pixmap. The
# west column is BAR + GAP wide, white only in its leftmost BAR pixels. All nine
# slices must exist; the six 1x1 transparent ones are required placeholders.
generate_selection() {
    local out="$1"
    local bar=8 gap=20 inset=6 s
    local col=$(( bar + gap ))

    magick -size "${bar}x1" xc:"#DDE3E8" -background none -gravity West -extent "${col}x1" \
        -depth 8 -strip "PNG32:$out/select_w.png"
    magick -size "${col}x${inset}" xc:none -depth 8 -strip "PNG32:$out/select_nw.png"
    magick -size "${col}x${inset}" xc:none -depth 8 -strip "PNG32:$out/select_sw.png"
    for s in n s c e ne se; do
        magick -size 1x1 xc:none -depth 8 -strip "PNG32:$out/select_${s}.png"
    done
}

# assemble_theme OUTDIR BACKGROUND RESOLUTION SCALE
# Build a complete, self-contained theme directory at OUTDIR.
assemble_theme() {
    local out="$1" bg="$2" res="$3" scale="$4"
    local mkfont

    require magick python3
    mkfont="$(grub_tool mkfont)" || exit 1
    [[ -f "$REPO_ROOT/src/theme.txt" ]] || die "src/theme.txt not found"
    [[ -f "$REPO_ROOT/fonts/space-grotesk/SpaceGrotesk-Regular.ttf" && -f "$REPO_ROOT/fonts/chakra-petch/ChakraPetch-SemiBold.ttf" ]] \
        || die "fonts are missing from fonts/. Run tools/fetch-fonts.sh first."

    step "Assembling theme  (background: ${bg}, resolution: ${res}, font scale: ${scale})"
    rm -rf "$out"
    mkdir -p "$out"

    info "grading background"
    grade_background "$res" "$out/background.png" "$bg"

    info "rendering fonts"
    generate_fonts "$out" "$scale" "$mkfont"

    info "building selection marker"
    generate_selection "$out"

    info "writing theme.txt"
    write_theme "$out" "$scale"

    ok "theme assembled at ${out#"$REPO_ROOT"/}"
}
