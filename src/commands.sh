#!/usr/bin/env bash
# Sourced by both Bash and zsh. Keep menus in Bash and cd in the caller.
if [[ -n ${ZSH_VERSION:-} ]]; then
    _shunpo_navigate() {
        local destination
        # Keep the menu on the caller's stdout (4). Only the path goes to the capture (3).
        destination=$("$SHUNPO_DIR/scripts/navigate.sh" "$@" 3>&1 >&4) || return $?
        if [[ -n $destination && $destination != "$PWD" ]]; then
            builtin cd -- "$destination"
        fi
    } 4>&1
else
    _shunpo_navigate() {
        local script="$SHUNPO_DIR/scripts/$1"
        shift
        source "$script" "$@"
    }
fi

sj() { _shunpo_navigate jump_to_parent.sh "$@"; }
sd() { _shunpo_navigate jump_to_child.sh "$@"; }
sg() { _shunpo_navigate go_to_bookmark.sh "$@"; }
sb() { "$SHUNPO_DIR/scripts/add_bookmark.sh" "$@"; }
sr() { "$SHUNPO_DIR/scripts/remove_bookmark.sh" "$@"; }
sl() { "$SHUNPO_DIR/scripts/list_bookmarks.sh" "$@"; }
sc() { "$SHUNPO_DIR/scripts/clear_bookmarks.sh" "$@"; }
