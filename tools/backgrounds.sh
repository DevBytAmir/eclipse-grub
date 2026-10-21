#!/usr/bin/env bash
#
# backgrounds.sh: draw the bundled background images into backgrounds/.
#
# Usage:
#   tools/backgrounds.sh [--size WxH]
#
# Options:
#   --size WxH   image size (default: 3840x2160, large enough for every
#                supported resolution)
#   -h, --help   show this help and exit
#
# Both images are drawn from seeded noise and shapes with ImageMagick, so
# they are original to this project and covered by its license:
#   nebula   a teal nebula and a starfield
#   dusk     layered hills against an evening sky

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

usage() { sed -n '2,/^set -euo/p' "$0" | sed 's/^# \{0,1\}//; $d'; }

size="3840x2160"
while (( $# )); do
    case "$1" in
        --size)    size="${2:?}"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown option: $1 (try --help)" ;;
    esac
done
[[ "$size" =~ ^[0-9]+x[0-9]+$ ]] || die "bad --size '$size' (want e.g. 3840x2160)"

require magick awk
W="${size%x*}"
H="${size#*x}"
t="$(mktemp -d "${TMPDIR:-/tmp}/${THEME_NAME}-backgrounds.XXXXXX")"
trap 'rm -rf "$t"' EXIT
mkdir -p backgrounds

# octave SEED DIVISOR BLUR: grey noise drawn at 1/DIVISOR of the size, then
# blurred and stretched to full size.
octave() {
    magick -seed "$1" -size "$((W / $2))x$((H / $2))" xc:gray +noise Random -colorspace gray \
        -blur "0x$3" -auto-level -resize "${W}x${H}!" -depth 16 "$t/o$1.png"
}

nebula() {
    local out="$1"

    # Cloud shape: four octaves of noise added together.
    octave 11 16 2.5; octave 12 8 2.5; octave 13 4 2.5; octave 14 2 2.5
    magick "$t/o11.png" "$t/o12.png" "$t/o13.png" "$t/o14.png" -depth 16 \
        -poly "0.5,1 0.27,1 0.15,1 0.08,1" -auto-level "$t/fbm.png"

    # Faint filaments: ridged noise from three more octaves.
    octave 21 24 3; octave 22 12 3; octave 23 6 3
    magick "$t/o21.png" "$t/o22.png" "$t/o23.png" -poly "0.55,1 0.3,1 0.15,1" -auto-level \
        -fx '1-abs(2*u-1)' -evaluate pow 10 -blur 0x2 "$t/ridge.png"

    # The cloud sits in a soft, tilted band across the upper right, away from
    # the menu in the lower left.
    magick -size "${W}x${H}" xc:black -fill white \
        -draw "translate $((W * 64 / 100)),$((H * 36 / 100)) rotate -24 ellipse 0,0 $((W * 38 / 100)),$((H * 17 / 100)) 0,360" \
        -blur "0x$((W / 14))" -auto-level "$t/mask.png"
    magick "$t/fbm.png" "$t/mask.png" -compose multiply -composite -level 12%,85% -evaluate pow 1.25 "$t/dens.png"
    magick "$t/ridge.png" "$t/mask.png" -compose multiply -composite -evaluate multiply 0.16 "$t/wisp.png"

    # Colour: a teal body with near-white cores, violet at the edges.
    magick "$t/dens.png" \
        \( -size 1x512 gradient:'#000000'-'#0e3a4a' \( -size 1x512 gradient:'#0e3a4a'-'#4fb3bf' \) -append \
           \( -size 1x256 gradient:'#4fb3bf'-'#d9f1ef' \) -append \) -clut "$t/teal.png"
    magick "$t/fbm.png" -negate "$t/mask.png" -compose multiply -composite -level 35%,90% \
        \( -size 1x256 gradient:'#000000'-'#3a1a5a' \) -clut -evaluate multiply 0.6 "$t/violet.png"
    magick "$t/wisp.png" \( -size 1x256 gradient:'#000000'-'#bfe9ee' \) -clut "$t/wispc.png"

    # Stars: many faint ones, denser inside the cloud, and a few brighter ones
    # at seeded random points with a small glow.
    magick -seed 31 -size "${W}x${H}" xc:black +noise Random -channel R -separate +channel \
        -level 99.7%,100% -evaluate pow 2.5 -blur 0x0.45 -level 0,45% "$t/s0.png"
    magick "$t/s0.png" \( "$t/mask.png" -level 0,70% -evaluate add 25% \) -compose multiply -composite "$t/s1.png"
    awk -v w="$W" -v h="$H" 'BEGIN {
        srand(32); n = int(w * h / 26000)
        for (i = 0; i < n; i++) {
            x = rand() * w; y = rand() * h; r = 0.5 + rand() ^ 4 * 1.6; g = int(150 + rand() * 105)
            printf "fill rgb(%d,%d,%d) circle %.1f,%.1f %.1f,%.1f\n", g, g, int(g * (0.93 + rand() * 0.07)), x, y, x + r, y
        }
    }' >"$t/stars.mvg"
    magick -size "${W}x${H}" xc:black -draw "@$t/stars.mvg" \
        \( +clone -blur 0x4 -level 0,30% \) -compose screen -composite "$t/s2.png"

    magick -size "${W}x${H}" xc:'#03050b' \
        "$t/violet.png" -compose screen -composite "$t/teal.png" -compose screen -composite \
        "$t/wispc.png" -compose screen -composite \
        "$t/s1.png" -compose screen -composite "$t/s2.png" -compose screen -composite \
        -seed 51 -attenuate 0.15 +noise Gaussian -depth 8 -quality 86 "$out"
}

# ridge SEED BASE AMPLITUDE COLOUR: an MVG path for one line of hills, a sum of
# seeded sine waves, closed along the bottom edge.
ridge() {
    awk -v w="$W" -v h="$H" -v s="$1" -v base="$2" -v amp="$3" -v col="$4" 'BEGIN {
        srand(s)
        for (k = 1; k <= 5; k++) { f[k] = (0.6 + rand() * 1.4) * k; p[k] = rand() * 6.283; a[k] = 1 / k ^ 1.3 }
        printf "fill %s path '\''M 0,%d", col, h
        for (x = 0; x <= w; x += w / 240) {
            y = 0
            for (k = 1; k <= 5; k++) y += a[k] * sin(x / w * 6.283 * f[k] + p[k])
            printf " L %.1f,%.1f", x, h * base - y * h * amp
        }
        printf " L %d,%d Z'\''\n", w, h
    }'
}

dusk() {
    local out="$1"
    {
        ridge 41 0.62 0.05  '#1d2a3c'
        ridge 42 0.70 0.045 '#162130'
        ridge 43 0.78 0.04  '#101824'
        ridge 44 0.87 0.03  '#0a1019'
    } >"$t/hills.mvg"
    magick -size "${W}x${H}" gradient:'#2b3d57'-'#d9a27e' \
        \( -size "${W}x${H}" xc:black -fill '#7a5a40' \
           -draw "ellipse $((W * 62 / 100)),$((H * 58 / 100)) $((W * 30 / 100)),$((H * 22 / 100)) 0,360" \
           -blur "0x$((W / 12))" \) -compose screen -composite \
        -draw "@$t/hills.mvg" -seed 52 -attenuate 0.15 +noise Gaussian -depth 8 -quality 86 "$out"
}

step "Drawing backgrounds at ${size}"
info "nebula"
nebula backgrounds/nebula.jpg
info "dusk"
dusk backgrounds/dusk.jpg
ok "written to backgrounds/"
