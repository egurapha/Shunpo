#!/usr/bin/env bash

if (($# > 1)) || [[ -n ${1:-} && $1 != -f ]]; then
    printf 'Usage  sd [-f]\n' >&2
    return 2
fi

# This script should be sourced and not executed.

SHUNPO_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SHUNPO_SCRIPT_DIR"/colors.sh
source "$SHUNPO_SCRIPT_DIR"/functions.sh

function shunpo_handle_kill() {
    shunpo_clear_output
    if declare -f shunpo_cleanup >/dev/null; then
        shunpo_cleanup
    fi
    return 0
}

trap 'shunpo_handle_kill; return 1' SIGINT

if ! shunpo_jump_to_child_dir "${1:-}"; then
    if declare -f shunpo_cleanup >/dev/null; then
        shunpo_cleanup
    fi
    return 1
fi
if declare -f shunpo_cleanup >/dev/null; then
    shunpo_cleanup
fi
