#!/usr/bin/env bash

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1
# Shells opened before an upgrade also forward all shunpo arguments here.
case "$#:${1:-}" in
    0: | 1:-h | 1:--help) ;;
    1:fzf) exec "$script_dir/configure_fzf.sh" ;;
    1:uninstall)
        if [[ -f $script_dir/../bin/shunpo_init ]]; then
            printf '%s\n' 'Remove Shunpo through Nix and remove the shunpo_init line from your shell startup files.' \
                'For a profile install, use nix profile list, then nix profile remove <name>.'
            exit 0
        fi
        if [[ ! -x $script_dir/confirm_uninstall.sh ]]; then
            printf 'Shunpo: installed uninstaller unavailable. Rerun ./install.sh to restore it.\n' >&2
            exit 1
        fi
        exec "$script_dir/confirm_uninstall.sh"
        ;;
    *)
        printf 'Usage  shunpo [-h | --help | fzf | uninstall]\n' >&2
        exit 2
        ;;
esac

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
    local label="$1" text="$2" color="$SHUNPO_ORANGE" width=18
    [[ $label == sc || $label == 'shunpo uninstall' ]] && color="$SHUNPO_RED"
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
key_args='[key]'
search_args=''
if shunpo_check_fzf 2>/dev/null; then
    status="enabled ($SHUNPO_FZF_PATH)"
    key_args='[key | -f]'
    search_args=' [-f]'
elif [[ -z $SHUNPO_FZF_PATH ]]; then
    status=disabled
else
    status='unavailable'
fi

shunpo_print_header
section 'Commands'
row sb 'Bookmark here'
row sl 'List bookmarks'
row "sg $key_args" 'Go to bookmark'
row "sr $key_args" 'Remove bookmark'
row sc 'Clear all bookmarks'
row "sj $key_args" 'Jump to parent'
row "sd$search_args" 'Go to children'

section 'Navigation'
row n 'Next page'
row p 'Previous page'
row b 'Back (sd only)'
if [[ -n $search_args ]]; then
    if [[ $SHUNPO_SELECTION_KEYS == */* ]]; then
        row '-f' 'Fuzzy search'
    else
        row '/' 'Fuzzy search (-f)'
    fi
fi

section 'Setup'
row 'shunpo fzf' 'Configure fuzzy search'
if [[ -f $script_dir/../bin/shunpo_init ]]; then
    row 'shunpo uninstall' 'Show Nix removal steps'
else
    row 'shunpo uninstall' 'Remove Shunpo'
fi

section 'Configuration'
keys="$SHUNPO_SELECTION_KEYS"
if [[ -n $SHUNPO_KEY_ERROR ]]; then
    keys+=" ($SHUNPO_KEY_ERROR, using defaults)"
fi
row Keys "$keys"
row fzf "$status"
row Config "$config"
