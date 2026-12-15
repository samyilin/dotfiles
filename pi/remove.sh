#!/bin/sh
. "$(dirname "$0")"/../common.sh
dir=$(cd -- "$(dirname -- "$0")" && pwd) || exit 1
dest=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}/AGENTS.md
if [ "$(readlink "$dest")" = "$dir/AGENTS.md" ]; then
  unlink_config "$dest"
fi
