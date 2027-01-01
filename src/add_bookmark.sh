#!/usr/bin/env bash

if (($# > 0)); then
    printf 'Usage  sb\n' >&2
    exit 2
fi

# Imports.
SHUNPO_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SHUNPO_SCRIPT_DIR"/colors.sh
source "$SHUNPO_SCRIPT_DIR"/functions.sh

# File to store bookmarks.
SHUNPO_MAX_BOOKMARKS=128

# The bookmark file stores one physical path per line.
cd -P . || exit 1
current_dir="$PWD"
if [[ $current_dir == *$'\n'* ]]; then
    printf 'Shunpo: cannot bookmark a path containing a newline.\n' >&2
    exit 1
fi

mkdir -p "$SHUNPO_BOOKMARKS_DIR" || exit 1
shunpo_lock_bookmarks || exit 1
current_bookmarks=0
separator=''
if [[ -f $SHUNPO_BOOKMARKS_FILE ]]; then
    while true; do
        if ! IFS= read -r bookmark; then
            [[ -n $bookmark ]] || break
            separator=$'\n'
        fi
        if [ "$bookmark" = "$current_dir" ]; then
            printf '%s\n' "${SHUNPO_ORANGE}${SHUNPO_BOLD}Bookmark exists:${SHUNPO_RESET} $current_dir"
            exit 0
        fi
        current_bookmarks=$((current_bookmarks + 1))
        [[ -z $separator ]] || break
    done <"$SHUNPO_BOOKMARKS_FILE" || exit 1
fi

if ((current_bookmarks >= SHUNPO_MAX_BOOKMARKS)); then
    printf '%s\n' "${SHUNPO_CYAN}${SHUNPO_BOLD}Bookmarks list is full!${SHUNPO_RESET} Maximum of $SHUNPO_MAX_BOOKMARKS bookmarks allowed."
    exit 1
fi

printf '%s%s\n' "$separator" "$current_dir" >>"$SHUNPO_BOOKMARKS_FILE" || exit 1
printf '%s\n' "${SHUNPO_GREEN}${SHUNPO_BOLD}Bookmark added:${SHUNPO_RESET} $current_dir"
