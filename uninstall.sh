#!/usr/bin/env bash
set -e
unset CDPATH
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$ROOT/scripts/shell_setup.sh"

if [[ ! -f "$PREVIOUS_DIR/shunpo_cmd" || ! -f "$PREVIOUS_DIR/scripts/functions.sh" ]]; then
    printf 'No Shunpo installation found.\n' >&2
    exit 1
fi

remove_shunpo no
