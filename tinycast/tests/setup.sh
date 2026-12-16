#!/bin/sh
# Run with: sh tinycast/tests/setup.sh
set -eu
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' 0
trap 'exit 1' HUP INT TERM
export HOME="$tmp/home"
export PATH="$tmp/bin:$PATH"
mkdir -p "$HOME/Applications/Tinycast.app" \
  "$HOME/.config/tinycast" "$tmp/bin"
printf 'original\n' >"$HOME/.config/tinycast/settings.json"
: >"$HOME/.profile"
printf '1\n' >"$HOME/pgrep-status"

cat >"$tmp/bin/defaults" <<'EOF'
#!/bin/sh
state="$HOME/defaults-state"
log="$HOME/defaults.log"
case "$1" in
read)
  [ -f "$state" ] || exit 1
  cat "$state"
  ;;
write)
  printf '%s\n' "$*" >>"$log"
  if [ "$5" = true ]; then
    printf '1\n' >"$state"
  else
    printf '0\n' >"$state"
  fi
  ;;
*) exit 1 ;;
esac
EOF
cat >"$tmp/bin/pgrep" <<'EOF'
#!/bin/sh
exit "$(cat "$HOME/pgrep-status")"
EOF
cat >"$tmp/bin/osascript" <<'EOF'
#!/bin/sh
printf '%s\n' "$*" >>"$HOME/osascript.log"
EOF
chmod +x "$tmp/bin/defaults" "$tmp/bin/pgrep" "$tmp/bin/osascript"

"$root/setup.sh" -d tinycast
test -L "$HOME/.config/tinycast/settings.json"
test "$(readlink "$HOME/.config/tinycast/settings.json")" = \
  "$root/tinycast/settings.json"
test "$(cat "$HOME/.config/tinycast/settings.json.bak")" = "original"
test "$(cat "$HOME/defaults.log")" = \
  "write com.abueammar.tinycast settingsFileEnabled -bool true"
test ! -e "$HOME/osascript.log"
"$root/setup.sh" -d tinycast
test "$(cat "$HOME/.config/tinycast/settings.json.bak")" = "original"
test "$(wc -l <"$HOME/defaults.log" | tr -d ' ')" = 1

printf '0\n' >"$HOME/pgrep-status"
printf '0\n' >"$HOME/defaults-state"
"$root/setup.sh" -d tinycast
test -s "$HOME/osascript.log"
test "$(tail -n 1 "$HOME/defaults.log")" = \
  "write com.abueammar.tinycast settingsFileEnabled -bool true"

printf '1\n' >"$HOME/pgrep-status"
"$root/remove.sh" tinycast
test ! -L "$HOME/.config/tinycast/settings.json"
test "$(cat "$HOME/.config/tinycast/settings.json")" = "original"
test "$(tail -n 1 "$HOME/defaults.log")" = \
  "write com.abueammar.tinycast settingsFileEnabled -bool false"
"$root/remove.sh" tinycast
test "$(cat "$HOME/.config/tinycast/settings.json")" = "original"
printf 'Tinycast setup: app detection, backup, flag, and removal OK\n'
