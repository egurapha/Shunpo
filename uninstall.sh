#!/usr/bin/env bash
set -e
unset CDPATH
if (($#)); then
    printf 'Usage  ./uninstall.sh\n' >&2
    exit 2
fi
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$ROOT/scripts/shell_setup.sh"

if [[ ! -f "$PREVIOUS_DIR/shunpo_cmd" || ! -f "$PREVIOUS_DIR/scripts/functions.sh" ]]; then
    printf 'No Shunpo installation found.\n' >&2
    exit 1
fi

confirm_uninstall "$ROOT/src"
