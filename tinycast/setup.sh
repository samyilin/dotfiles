#!/bin/sh
. "$(dirname "$0")"/../common.sh
link_config "$PWD/settings.json" "$HOME/.config/tinycast/settings.json"

# Next launch imports the file only if this is already true. A running
# app keeps false in memory and writes it back over a defaults write.
enabled=$(defaults read com.abueammar.tinycast \
  settingsFileEnabled 2>/dev/null) || enabled=
if [ "$enabled" != 1 ]; then
  if pgrep -qx Tinycast; then
    printf "Quitting Tinycast so it cannot write the flag back.\n"
    osascript -e 'tell application "Tinycast" to quit' || exit 1
  fi
  defaults write com.abueammar.tinycast \
    settingsFileEnabled -bool true || exit 1
  printf "Settings file enabled. Relaunch Tinycast to import it.\n"
fi
