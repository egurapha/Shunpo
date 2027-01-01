#!/usr/bin/env bash
# zsh runs the same navigation scripts as Bash and receives the result on fd 3.
script="$SHUNPO_DIR/scripts/$1"
shift
source "$script" "$@" || exit $?
printf '%s' "$PWD" >&3
