#!/usr/bin/env bash

if (($# > 1)); then
    printf 'Usage  sr [key | -f]\n' >&2
    exit 2
fi

# Colors and formatting.
SHUNPO_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SHUNPO_SCRIPT_DIR/colors.sh"
source "$SHUNPO_SCRIPT_DIR/functions.sh"

function shunpo_handle_kill() {
    shunpo_clear_output
    shunpo_cleanup
    exit 1
}

trap 'shunpo_handle_kill' SIGINT

# Check if bookmarks exist.
if ! shunpo_assert_bookmarks_exist; then
    exit 1
fi

if shunpo_interact_bookmarks "Remove" "${1:-}"; then
    [[ -n $shunpo_selected_dir && ${shunpo_selected_bookmark_index:-} =~ ^[0-9]+$ ]] || exit 1
else
    if [[ $? -eq 2 ]]; then
        printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Bookmark is Empty.${SHUNPO_RESET}"
    fi
    exit 1
fi

# Check the selected row against the file we actually rewrite. A second shell
# may have changed the bookmarks while this menu was open.
tmp=$(mktemp "$SHUNPO_BOOKMARKS_FILE.XXXXXX") || exit 1
trap 'rm -f "$tmp"' EXIT
if ! SHUNPO_SELECTED="$shunpo_selected_dir" awk -v line="$((shunpo_selected_bookmark_index + 1))" '
    NR == line { found = ($0 == ENVIRON["SHUNPO_SELECTED"]); next }
    { print }
    END { if (!found) exit 1 }
' "$SHUNPO_BOOKMARKS_FILE" >"$tmp"; then
    printf 'Shunpo: could not verify the selected bookmark. Nothing removed.\n' >&2
    exit 1
fi
if [[ -s $tmp ]]; then
    mv "$tmp" "$SHUNPO_BOOKMARKS_FILE" || exit 1
else
    rm "$SHUNPO_BOOKMARKS_FILE" || exit 1
fi
printf '%s\n' "${SHUNPO_RED}${SHUNPO_BOLD}Removed bookmark:${SHUNPO_RESET} $shunpo_selected_dir"
shunpo_cleanup
