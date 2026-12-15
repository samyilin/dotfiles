#!/bin/sh
. "$(dirname "$0")"/../common.sh
dir=$(cd -- "$(dirname -- "$0")" && pwd) || exit 1
dest=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}/AGENTS.md
if [ ! -L "$dest" ] && { [ -e "$dest.bak" ] || [ -L "$dest.bak" ]; }; then
  printf 'Existing backup at %s.bak; leaving Pi config alone.\n' "$dest" >&2
  exit 1
fi
link_config "$dir/AGENTS.md" "$dest"
