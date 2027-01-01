#!/usr/bin/env bash
# Send the selected directory to the calling shell on fd 3.
script="$SHUNPO_DIR/scripts/$1"
shift
source "$script" "$@" || exit $?
printf '%s' "$PWD" >&3
