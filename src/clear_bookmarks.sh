#!/usr/bin/env bash

if (($# > 0)); then
    printf 'Usage  sc\n' >&2
    exit 2
fi

# Colors and formatting.
SHUNPO_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SHUNPO_SCRIPT_DIR"/colors.sh
source "$SHUNPO_SCRIPT_DIR"/functions.sh

# Remove the bookmarks file if it exists.
if [ ! -f "$SHUNPO_BOOKMARKS_FILE" ] || [ ! -s "$SHUNPO_BOOKMARKS_FILE" ]; then
    printf '%s\n' "${SHUNPO_ORANGE}${SHUNPO_BOLD}No Bookmarks Found.${SHUNPO_RESET}"
    exit 1

else
    shunpo_lock_bookmarks || exit 1
    rm "$SHUNPO_BOOKMARKS_FILE" || exit 1
    printf '%s\n' "${SHUNPO_RED}${SHUNPO_BOLD}Cleared Bookmarks.${SHUNPO_RESET}"
fi
