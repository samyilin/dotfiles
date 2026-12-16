#!/bin/sh
. "$(dirname "$0")"/../common.sh

# Leave the flag on and the next launch recreates the file.
enabled=$(defaults read com.abueammar.tinycast \
  settingsFileEnabled 2>/dev/null) || enabled=
if [ "$enabled" = 1 ]; then
  if pgrep -qx Tinycast; then
    printf "Quitting Tinycast so it cannot write the flag back.\n"
    osascript -e 'tell application "Tinycast" to quit' || exit 1
  fi
  defaults write com.abueammar.tinycast \
    settingsFileEnabled -bool false || exit 1
  printf "Turned the Tinycast settings file off.\n"
fi
unlink_config "$HOME/.config/tinycast/settings.json"
