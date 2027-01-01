#!/usr/bin/env bash
# Keep menu variables, traps and shell options out of the caller in both shells.
_shunpo_navigate() {
    local destination
    # Keep the menu on the caller's stdout (4). Only the path goes to the capture (3).
    destination=$("$SHUNPO_DIR/scripts/navigate.sh" "$@" 3>&1 >&4) || return $?
    if [ -n "$destination" ] && [ "$destination" != "$PWD" ]; then
        builtin cd -- "$destination" || return 1
    fi
} 4>&1

shunpo() {
    "$SHUNPO_DIR/scripts/help.sh" "$@" || return $?
    # Only the calling shell can unload the functions after a successful removal.
    if [[ ${1:-} == uninstall && ! -f $SHUNPO_DIR/scripts/commands.sh ]]; then
        unset SHUNPO_DIR
        unset -f _shunpo_navigate sj sd sg sb sr sl sc shunpo
    fi
}
sj() { _shunpo_navigate jump_to_parent.sh "$@"; }
sd() { _shunpo_navigate jump_to_child.sh "$@"; }
sg() { _shunpo_navigate go_to_bookmark.sh "$@"; }
sb() { "$SHUNPO_DIR/scripts/add_bookmark.sh" "$@"; }
sr() { "$SHUNPO_DIR/scripts/remove_bookmark.sh" "$@"; }
sl() { "$SHUNPO_DIR/scripts/list_bookmarks.sh" "$@"; }
sc() { "$SHUNPO_DIR/scripts/clear_bookmarks.sh" "$@"; }
