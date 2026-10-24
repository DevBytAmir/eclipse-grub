#!/usr/bin/env bash
#
# install.sh: install the theme into GRUB. Interactive by default: it asks which
# background image and which resolution to build for, prints a summary, then
# narrates every step. Run with sudo.
#
# Usage:
#   sudo tools/install.sh [options]
#
# Options:
#   -b, --background NAME   skip the prompt, use this image (default: your first
#                           image in assets/source/, else a bundled one)
#   -r, --resolution WxH    skip the prompt, use this resolution (default: the
#                           resolution of the connected display, if it can be read)
#   -s, --font-scale N      font and layout scale (default: from the resolution)
#   -y, --yes               non-interactive: use the options above and the defaults
#       --uninstall         remove the theme and restore /etc/default/grub
#   -h, --help              show this help and exit
#
# Changes made:
#   * <GRUB directory>/themes/<theme-name>/    theme files
#   * /etc/default/grub (a timestamped backup is kept until uninstall)
#         GRUB_TERMINAL_OUTPUT=gfxterm
#         GRUB_GFXMODE=<chosen>,<fallbacks>,auto
#         GRUB_THEME=<GRUB directory>/themes/<theme-name>/theme.txt
#   * grub.cfg (regenerated with the system's GRUB mkconfig tool)
#
# Test-only environment overrides:
#   GRUB_DEFAULT_FILE   use a fixture in place of /etc/default/grub and allow
#                       running without root when it points to a non-system file
#   GRUB_DIR            use a fixture in place of /boot/grub2 or /boot/grub
#   NO_MKCONFIG=1       skip regenerating grub.cfg
#
# Everything is reversible with:  sudo tools/install.sh --uninstall

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
cd "$REPO_ROOT"

readonly SYSTEM_DEFGRUB="/etc/default/grub"
readonly DEFGRUB="${GRUB_DEFAULT_FILE:-$SYSTEM_DEFGRUB}"
readonly GRUB_DIR="${GRUB_DIR:-$(default_grub_dir)}"
readonly DEST="${GRUB_DIR%/}/themes/${THEME_NAME}"

usage() { sed -n '2,/^set -euo/p' "$0" | sed 's/^# \{0,1\}//; $d'; }

# find_grub_cfg: the grub.cfg this system actually boots from.
find_grub_cfg() {
    local p
    for p in "${GRUB_DIR%/}/grub.cfg" /boot/grub2/grub.cfg /boot/grub/grub.cfg; do
        [[ -f "$p" ]] && { printf '%s\n' "$p"; return; }
    done
    printf '%s\n' "${GRUB_DIR%/}/grub.cfg"
}

regenerate_grub_cfg() {
    if [[ "${NO_MKCONFIG:-}" == 1 ]]; then
        info "Skipping grub.cfg regeneration (NO_MKCONFIG=1)"
    else
        "$mkconfig" -o "$grub_cfg"
    fi
}

# detect_resolution: print the preferred mode of the first connected display,
# read from sysfs. Prints nothing and returns 1 if no display can be read.
detect_resolution() {
    local status modes res
    for status in /sys/class/drm/card*-*/status; do
        [[ -r "$status" ]] || continue
        [[ "$(cat "$status")" == "connected" ]] || continue
        modes="$(dirname "$status")/modes"
        [[ -r "$modes" ]] || continue
        res="$(head -n1 "$modes" || true)"
        if [[ "$res" =~ ^[0-9]+x[0-9]+$ ]]; then
            printf '%s\n' "$res"
            return 0
        fi
    done
    return 1
}

# as_user CMD...: run CMD as the user who invoked sudo, so build output under
# the repo is not left owned by root. Falls back to running directly.
as_user() {
    if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != "root" ]]; then
        runuser -u "$SUDO_USER" -- "$@"
    else
        "$@"
    fi
}

# choose PROMPT OPTION...: print a numbered menu on stderr, echo the pick.
choose() {
    local prompt="$1"; shift
    local -a opts=("$@")
    local i reply
    printf '\n%s%s%s\n' "$_c_bold" "$prompt" "$_c_reset" >&2
    for i in "${!opts[@]}"; do
        printf '   %2d) %s\n' $(( i + 1 )) "${opts[i]}" >&2
    done
    while :; do
        printf '   choice [1-%d]: ' "${#opts[@]}" >&2
        read -r reply || die "no input"
        if [[ "$reply" =~ ^[0-9]+$ ]] && (( reply >= 1 && reply <= ${#opts[@]} )); then
            printf '%s\n' "${opts[reply - 1]}"
            return
        fi
        warn "enter a number between 1 and ${#opts[@]}"
    done
}

# set_grub_key KEY VALUE: ensure KEY="VALUE" in $DEFGRUB (idempotent).
set_grub_key() {
    local key="$1" val="$2"
    if grep -qE "^[#[:space:]]*${key}=" "$DEFGRUB"; then
        sed -i -E "s|^[#[:space:]]*${key}=.*|${key}=\"${val}\"|" "$DEFGRUB"
    else
        printf '%s="%s"\n' "$key" "$val" >>"$DEFGRUB"
    fi
    info "${key}=\"${val}\""
}

# Remove only active GRUB_THEME assignments that point to this installation.
remove_theme_key() {
    local lines
    lines="$(theme="$DEST/theme.txt" awk '
        /^[[:space:]]*GRUB_THEME[[:space:]]*=/ {
            value = $0
            sub(/^[^=]*=[[:space:]]*/, "", value)
            sub(/[[:space:]]*$/, "", value)
            path = ENVIRON["theme"]
            if (value == path || value == "\"" path "\"" || value == "\047" path "\047")
                print NR "d"
        }
    ' "$DEFGRUB")"
    if [[ -n "$lines" ]]; then
        sed -i -e "$lines" "$DEFGRUB"
    fi
}

# --- parse args --------------------------------------------------------------

background=""
resolution=""
font_scale=""
assume_yes=0
action="install"

while (( $# )); do
    case "$1" in
        -b|--background) background="${2:?}"; shift 2 ;;
        -r|--resolution) resolution="${2:?}"; shift 2 ;;
        -s|--font-scale) font_scale="${2:?}"; shift 2 ;;
        -y|--yes)        assume_yes=1; shift ;;
        --uninstall)     action="uninstall"; shift ;;
        -h|--help)       usage; exit 0 ;;
        *) die "unknown option: $1 (try --help)" ;;
    esac
done

if [[ $EUID -ne 0 ]]; then
    [[ "$(realpath -m -- "$DEFGRUB")" != "$(realpath -m -- "$SYSTEM_DEFGRUB")" &&
        ! "$DEFGRUB" -ef "$SYSTEM_DEFGRUB" ]] || die "run with sudo"
fi

grub_cfg="${GRUB_DIR%/}/grub.cfg"
if [[ "${NO_MKCONFIG:-}" != 1 ]]; then
    mkconfig="$(grub_tool mkconfig)"
    grub_cfg="$(find_grub_cfg)"
fi

# Backups sort by their timestamp, so the first one is the original file.
shopt -s nullglob
backups=("${DEFGRUB}.${THEME_NAME}.bak."*)
shopt -u nullglob

# --- uninstall ---------------------------------------------------------------

if [[ "$action" == "uninstall" ]]; then
    if (( ${#backups[@]} )); then
        backup="${backups[0]}"
        step "Restoring $DEFGRUB"
        cp -p -- "$backup" "$DEFGRUB"
        ok "restored from $(basename "$backup")"
    else
        remove_theme_key
        warn "no backup found. GRUB_TERMINAL_OUTPUT and GRUB_GFXMODE were left as-is in $DEFGRUB."
    fi

    step "Updating $grub_cfg"
    regenerate_grub_cfg

    step "Removing $DEST"
    rm -rf -- "$DEST"
    ok "removed"

    if (( ${#backups[@]} )); then
        rm -- "${backups[@]}"
    fi
    ok "done. Reboot to return to the plain menu."
    exit 0
fi

# --- gather choices ----------------------------------------------------------

mapfile -t backgrounds < <(list_backgrounds)
(( ${#backgrounds[@]} )) || die "no background images found. Add a .jpg or .png image to assets/source/ (see README.md)."

detected="$(detect_resolution || true)"

if (( assume_yes )); then
    [[ -n "$background" ]] || background="${backgrounds[0]}"
    [[ -n "$resolution" ]] || resolution="${detected:-$DEFAULT_RES}"
else
    [[ -n "$background" ]] || background="$(choose "Background image:" "${backgrounds[@]}")"

    if [[ -z "$resolution" ]]; then
        options=()
        [[ -n "$detected" ]] && options+=("$detected (this display)")
        for m in "${SUPPORTED_RES[@]}"; do
            [[ "$m" == "$detected" ]] || options+=("$m")
        done
        options+=("custom")

        pick="$(choose "Target resolution:" "${options[@]}")"
        if [[ "$pick" == "custom" ]]; then
            while :; do
                printf '   enter WxH (for example 1600x900): ' >&2
                read -r resolution || die "no input"
                [[ "$resolution" =~ ^[0-9]+x[0-9]+$ ]] && break
                warn "format must be WIDTHxHEIGHT"
            done
        else
            resolution="${pick%% *}"
        fi
    fi
fi

require_background "$background"
[[ "$resolution" =~ ^[0-9]+x[0-9]+$ ]] || die "bad resolution '$resolution'"

scale="$(font_scale "$resolution" "$font_scale")"

# GRUB tries the chosen mode first, then the supported ones, then whatever it
# finds automatically.
modes="$resolution"
for m in "${SUPPORTED_RES[@]}"; do
    [[ "$m" == "$resolution" ]] || modes+=",$m"
done
modes+=",auto"

cat >&2 <<SUMMARY

  ${_c_bold}Summary${_c_reset}
    background    : ${background}
    resolution    : ${resolution}
    font scale    : ${scale}
    GRUB_GFXMODE  : ${modes}
    theme path    : ${DEST}
    grub.cfg      : ${grub_cfg}
SUMMARY

if (( ! assume_yes )); then
    printf '\n  Proceed? [y/N] ' >&2
    read -r reply || reply=""
    [[ "$reply" =~ ^[Yy]$ ]] || { info "aborted"; exit 0; }
fi

# --- install -----------------------------------------------------------------

step "1/5  Building theme"
as_user "$REPO_ROOT/tools/build.sh" \
    --background "$background" --resolution "$resolution" \
    --font-scale "$scale" --output "$REPO_ROOT/dist/$THEME_NAME"

step "2/5  Installing theme to $DEST"
rm -rf "$DEST"
mkdir -p "$DEST"
install -m 0644 "$REPO_ROOT/dist/$THEME_NAME"/* "$DEST"/
ok "$(find "$DEST" -type f | wc -l) files"

step "3/5  Backing up $DEFGRUB"
if (( ${#backups[@]} )); then
    ok "keeping $(basename "${backups[0]}")"
else
    backup="${DEFGRUB}.${THEME_NAME}.bak.$(date +%Y%m%d-%H%M%S)"
    cp -p -- "$DEFGRUB" "$backup"
    ok "$(basename "$backup")"
fi

step "4/5  Updating $DEFGRUB"
set_grub_key GRUB_TERMINAL_OUTPUT "gfxterm"
set_grub_key GRUB_GFXMODE         "$modes"
set_grub_key GRUB_THEME           "${DEST}/theme.txt"

step "5/5  Updating $grub_cfg"
regenerate_grub_cfg

ok "installed. Reboot to see it."
info "revert with:  sudo tools/install.sh --uninstall"
