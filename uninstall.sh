#!/usr/bin/env bash
set -e
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$ROOT/scripts/shell_setup.sh"

if [[ ! -f "$PREVIOUS_DIR/shunpo_cmd" || ! -f "$PREVIOUS_DIR/scripts/functions.sh" ]]; then
    printf 'No Shunpo installation found.\n' >&2
    exit 1
fi

update_startup "$BASHRC" uninstall
if [[ -n $PREVIOUS_ZSHRC ]]; then
    update_startup "$PREVIOUS_ZSHRC" uninstall
fi
rm -f "$PREVIOUS_DIR/shunpo_cmd" "$DATA_DIR/.install_dir" "$DATA_DIR/.shunpo_bookmarks" "$CONFIG_DIR/config"
for script in add_bookmark clear_bookmarks colors commands functions go_to_bookmark help \
    jump_to_child jump_to_parent list_bookmarks navigate remove_bookmark; do
    rm -f "$PREVIOUS_DIR/scripts/$script.sh"
done
# Leave directories containing other files alone.
rmdir "$PREVIOUS_DIR/scripts" "$PREVIOUS_DIR" "$DATA_DIR" "$CONFIG_DIR" 2>/dev/null || :
printf 'Uninstalled Shunpo.\n'
