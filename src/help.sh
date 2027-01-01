#!/usr/bin/env bash

case "$#:${1:-}" in
    0: | 1:-h | 1:--help) ;;
    *)
        printf 'Usage  shunpo [-h | --help]\n' >&2
        exit 2
        ;;
esac

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
columns=80
if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
    if size=$(stty size 2>/dev/null); then
        columns=${size##* }
    fi
    if [[ -z ${NO_COLOR:-} ]]; then
        source "$script_dir/colors.sh"
    fi
fi
# Show key validation warnings inline in the guide.
source "$script_dir/functions.sh" >/dev/null

section() {
    printf '%s%s[%s]%s\n' "$SHUNPO_BOLD" "$SHUNPO_GREEN" "$1" "$SHUNPO_RESET"
}

row() {
    local label="$1" text="$2" color="$SHUNPO_ORANGE" width=15
    [[ $label == sc ]] && color="$SHUNPO_RED"
    if ((2 + width + ${#text} > columns)); then
        printf '  %s%s%s\n    %s\n' "$color" "$label" "$SHUNPO_RESET" "$text"
    else
        printf '  %s%-*s%s%s\n' "$color" "$width" "$label" "$SHUNPO_RESET" "$text"
    fi
}

config="$SHUNPO_CONFIG_FILE"
if [[ $config == "$HOME/"* ]]; then
    config="~${config#"$HOME"}"
fi
if [[ -z $SHUNPO_FZF_PATH ]]; then
    status=disabled
elif shunpo_check_fzf 2>/dev/null; then
    status="enabled ($SHUNPO_FZF_PATH)"
else
    status='unavailable'
fi

shunpo_print_header
section 'Commands'
row sb 'Bookmark here'
row sl 'List bookmarks'
row 'sg [key | -f]' 'Go to bookmark'
row 'sr [key | -f]' 'Remove bookmark'
row sc 'Clear all bookmarks'
row 'sj [key | -f]' 'Jump up'
row 'sd [-f]' 'Browse children'
if [[ $SHUNPO_SELECTION_KEYS == */* ]]; then
    row '-f' 'Fuzzy search'
else
    row '/' 'Fuzzy search (-f)'
fi

section 'Configuration'
keys="$SHUNPO_SELECTION_KEYS"
if [[ -n $SHUNPO_KEY_ERROR ]]; then
    keys+=" ($SHUNPO_KEY_ERROR, using defaults)"
fi
row Keys "$keys"
row fzf "$status"
row Config "$config"
