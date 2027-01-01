#!/usr/bin/env bash
set -e

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/shell_setup.sh"
source "$script_dir/prompt.sh"

# A shell opened before a reinstall may still point at an older copy.
if [[ ! -s $DATA_DIR/.install_dir || $PREVIOUS_DIR != "${SHUNPO_DIR:-}" ||
    $script_dir != "$PREVIOUS_DIR/scripts" || ! -f $PREVIOUS_DIR/shunpo_cmd ||
    ! -f $PREVIOUS_DIR/scripts/functions.sh ]]; then
    printf 'Shunpo: cannot verify the active installation. Nothing removed.\n' >&2
    exit 1
fi

cancel_uninstall() {
    printf 'Uninstall cancelled.\n' >&2
    exit 1
}

ask_yes_no "Uninstall Shunpo from $PREVIOUS_DIR?" || cancel_uninstall
if ask_yes_no 'Delete your bookmarks and configuration?'; then
    keep_data=no
else
    [[ $? == 1 ]] || cancel_uninstall
    keep_data=yes
fi
remove_shunpo "$keep_data"
