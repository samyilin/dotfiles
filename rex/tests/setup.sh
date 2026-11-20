#!/bin/sh
# Run with: sh rex/tests/setup.sh
set -eu
dir=$(cd -- "$(dirname -- "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
trap 'exit 1' HUP INT TERM
export HOME="$tmp/home"
unset XDG_CONFIG_HOME

mkdir -p "$HOME/.config/rex"
printf 'original\n' >"$HOME/.config/rex/original"
"$dir/setup.sh"
test -L "$HOME/.config/rex"
test "$(readlink "$HOME/.config/rex")" = "$dir/rex"
test -f "$HOME/.config/rex.bak/original"
"$dir/setup.sh"
test -f "$HOME/.config/rex.bak/original"
"$dir/remove.sh"
test ! -L "$HOME/.config/rex"
test -f "$HOME/.config/rex/original"
"$dir/remove.sh"
test -f "$HOME/.config/rex/original"

export XDG_CONFIG_HOME="$tmp/xdg config"
"$dir/setup.sh"
test "$(readlink "$XDG_CONFIG_HOME/rex")" = "$dir/rex"
"$dir/remove.sh"
test ! -e "$XDG_CONFIG_HOME/rex"
test -f "$HOME/.config/rex/original"
printf 'Rex setup: backup, repeat setup/removal, and XDG paths OK\n'
