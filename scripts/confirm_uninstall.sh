#!/usr/bin/env bash
set -e

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/shell_setup.sh"

# A shell opened before a reinstall may still point at an older copy.
if [[ ! -s $DATA_DIR/.install_dir || $PREVIOUS_DIR != "${SHUNPO_DIR:-}" ||
    $script_dir != "$PREVIOUS_DIR/scripts" || ! -f $PREVIOUS_DIR/shunpo_cmd ||
    ! -f $PREVIOUS_DIR/scripts/functions.sh ]]; then
    printf 'Shunpo: cannot verify the active installation. Nothing removed.\n' >&2
    exit 1
fi

confirm_uninstall "$script_dir"
