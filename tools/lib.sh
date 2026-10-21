# shellcheck shell=bash
#
# Shared library for the theme tooling. Source it, do not execute it:
#
#     source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
#     cd "$REPO_ROOT"
#
# Provides logging helpers and dependency checks.

# --- constants -------------------------------------------------------------------

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly REPO_ROOT
readonly THEME_NAME="eclipse"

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
