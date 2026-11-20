#!/bin/sh
. "$(dirname "$0")"/../common.sh
unlink_config "${XDG_CONFIG_HOME:-$HOME/.config}/rex"
