#!/usr/bin/env bash
#
# fetch-fonts.sh: download the theme fonts and check them against pinned hashes.
#
# Usage:
#   tools/fetch-fonts.sh [--force]
#
# Options:
#   --force     download again even if the files are already present
#   -h, --help  show this help and exit
#
# The fonts are not stored in this repository. Each file is downloaded from its
# upstream source and must match a pinned SHA-256 hash. Both families are
# licensed under the SIL Open Font License 1.1, and their license texts are
# downloaded alongside them.

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

usage() { sed -n '2,/^set -euo/p' "$0" | sed 's/^# \{0,1\}//; $d'; }

force=0
case "${1:-}" in
    --force)   force=1 ;;
    -h|--help) usage; exit 0 ;;
    "")        ;;
    *)         die "unknown option: $1 (try --help)" ;;
esac

require curl sha256sum

readonly SG_URL="https://raw.githubusercontent.com/floriankarsten/space-grotesk/master/fonts/ttf/static"
readonly GF_URL="https://raw.githubusercontent.com/google/fonts/main/ofl"

# url | path under fonts/ | expected SHA-256 of the upstream file
FILES=(
    "$SG_URL/SpaceGrotesk-Regular.ttf|space-grotesk/SpaceGrotesk-Regular.ttf|5ede28c4425f3fe4830c8f4754b39e9a87a93d0c3baa5e0a9924532aaa8a98bd"
    "$SG_URL/SpaceGrotesk-Bold.ttf|space-grotesk/SpaceGrotesk-Bold.ttf|7209bbb75fc0f5c546a5f5773b0db74ffc6abf04c2148c1105cace5765a96bdb"
    "$GF_URL/chakrapetch/ChakraPetch-SemiBold.ttf|chakra-petch/ChakraPetch-SemiBold.ttf|45264de3204ddbd5fb3e14a2402acd5c630d16650ae5fc221d2c52da46a6734b"
    "$GF_URL/spacegrotesk/OFL.txt|space-grotesk/OFL.txt|564ce565c371c5e5bbf286006565a7c9aa55a9f56e7ca58d56e05d649dd61a72"
    "$GF_URL/chakrapetch/OFL.txt|chakra-petch/OFL.txt|13831d02389d917d22fcfa6c79f98f8acbf61d230add0e73a4d4dc5f3bfb9e56"
)

sha_of() { sha256sum "$1" | cut -d' ' -f1; }

step "fonts"
for entry in "${FILES[@]}"; do
    IFS='|' read -r url rel want <<<"$entry"
    dest="fonts/$rel"
    mkdir -p "$(dirname "$dest")"

    if (( ! force )) && [[ -f "$dest" && "$(sha_of "$dest")" == "$want" ]]; then
        ok "$rel (already present)"
        continue
    fi

    info "downloading $rel"
    tmp="$(mktemp)"
    if ! curl -fsSL --retry 2 -o "$tmp" "$url"; then
        rm -f "$tmp"
        die "download failed: $url"
    fi
    if [[ "$(sha_of "$tmp")" != "$want" ]]; then
        rm -f "$tmp"
        die "hash mismatch for $rel. The upstream file has changed; check it before updating the pinned hash."
    fi
    chmod 644 "$tmp"
    mv "$tmp" "$dest"
    ok "$rel"
done

ok "fonts are ready in fonts/"
