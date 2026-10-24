#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../tools/lib.sh"
cd "$REPO_ROOT"

work="$(mktemp -d "$REPO_ROOT/tests/install.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT

export GRUB_DEFAULT_FILE="$work/default grub"
export GRUB_DIR="$work/boot/grub"
export NO_MKCONFIG=1
export TMPDIR="$work"

mkdir -p "$GRUB_DIR"
cat >"$work/original" <<'GRUB'
GRUB_TIMEOUT=5
GRUB_DEFAULT=saved
#GRUB_TERMINAL_OUTPUT="console"
GRUB_GFXMODE="auto"
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
GRUB
cp "$work/original" "$GRUB_DEFAULT_FILE"

theme_dir="$GRUB_DIR/themes/$THEME_NAME"
install_args=(--yes --background "$(default_background)" --resolution 1920x1080)
shopt -s nullglob

for run in 1 2; do
    tools/install.sh "${install_args[@]}"
    [[ -s "$theme_dir/theme.txt" ]] || die "install $run did not write theme.txt"
    grep -Fxq "GRUB_THEME=\"$theme_dir/theme.txt\"" "$GRUB_DEFAULT_FILE"
    backups=("$GRUB_DEFAULT_FILE.$THEME_NAME.bak."*)
    (( ${#backups[@]} == 1 )) || die "install $run should leave one backup"
    cmp "$work/original" "${backups[0]}"
done

tools/install.sh --uninstall
cmp "$work/original" "$GRUB_DEFAULT_FILE"
[[ ! -e "$theme_dir" ]] || die "uninstall left the theme directory"
backups=("$GRUB_DEFAULT_FILE.$THEME_NAME.bak."*)
(( ${#backups[@]} == 0 )) || die "uninstall left a pending backup"
ok "two installs and an uninstall restored the original file byte for byte"

mkdir -p "$theme_dir"
cat >"$GRUB_DEFAULT_FILE" <<GRUB
GRUB_THEME="$theme_dir/theme.txt"
GRUB_THEME="$GRUB_DIR/themes/other/theme.txt"
GRUB_TERMINAL_OUTPUT="gfxterm"
GRUB_GFXMODE="1920x1080,auto"
GRUB
sed '1d' "$GRUB_DEFAULT_FILE" >"$work/expected"
tools/install.sh --uninstall
cmp "$work/expected" "$GRUB_DEFAULT_FILE"
[[ ! -e "$theme_dir" ]] || die "uninstall without a backup left the theme directory"
ok "uninstall without a backup removed only this theme's setting and directory"
