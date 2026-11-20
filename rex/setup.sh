#!/bin/sh
. "$(dirname "$0")"/../common.sh
dir=$(cd -- "$(dirname -- "$0")" && pwd) || exit 1
link_config "$dir/rex" "${XDG_CONFIG_HOME:-$HOME/.config}/rex"
