#!/usr/bin/env bash

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1
version=$(<"$script_dir/VERSION")
# Shells opened before an upgrade also forward all shunpo arguments here.
case "$#:${1:-}" in
    0: | 1:-h | 1:--help) ;;
    1:--version)
        printf 'Shunpo v%s\n' "$version"
        exit 0
        ;;
    1:fzf) exec "$script_dir/configure_fzf.sh" ;;
    2:fzf)
        if [[ $2 != --path ]]; then
            printf 'Usage  shunpo fzf [--path]\n' >&2
            exit 2
        fi
        exec "$script_dir/configure_fzf.sh" --path
        ;;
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
        printf 'Usage  shunpo [-h | --help | --version | fzf | uninstall]\n' >&2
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
    printf '%s[%s]%s\n' "$SHUNPO_ORANGE" "$1" "$SHUNPO_RESET"
}

row() {
    local label="$1" text="$2" width=18
    local color="$SHUNPO_BOLD$SHUNPO_WHITE"
    local description="$SHUNPO_RESET$SHUNPO_DIM$text$SHUNPO_RESET"
    if ((2 + width + ${#text} > columns)); then
        printf '  %s%s\n    %s\n' "$color" "$label" "$description"
    else
        printf '  %s%-*s%s\n' "$color" "$width" "$label" "$description"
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
elif [[ $SHUNPO_FZF_MODE == disabled ]]; then
    status=disabled
elif [[ $SHUNPO_FZF_MODE == auto ]]; then
    status='not installed'
else
    status='unavailable'
fi

banner() {
    local title="<Shunpo>  v$version" rule
    local color="${SHUNPO_BOLD}${SHUNPO_CYAN}"
    # Keep the title searchable in redirected output and compact on narrow screens.
    if [[ -t 1 && ${TERM:-dumb} != dumb ]] && ((columns >= 46 && ${#version} <= 8)); then
        rule='+--------------------------------------------+'
        printf '%s\n' "$color$rule" \
            '|      _____ __                              |' \
            '|     / ___// /_  __  ______  ____  ____     |' \
            '|     \__ \/ __ \/ / / / __ \/ __ \/ __ \    |' \
            '|    ___/ / / / / /_/ / / / / /_/ / /_/ /    |' \
            '|   /____/_/ /_/\__,_/_/ /_/ .___/\____/     |'
        printf '|                         /_/%12s    |\n' "v$version"
        printf '%s\n' "$rule$SHUNPO_RESET"
        return
    fi
    # Measure the ASCII title so both bracket styles have the same display width.
    local inner=$((${#title} + 2))
    if shunpo_utf8_headers; then
        title="«Shunpo»  v$version"
    fi
    if ((columns < inner + 2)) || [[ ${TERM:-dumb} == dumb ]]; then
        printf '%s\n' "$color$title$SHUNPO_RESET"
        return
    fi
    printf -v rule '%*s' "$inner" ''
    rule="+${rule// /-}+"
    printf '%s\n' "$color$rule" "| $title |" "$rule$SHUNPO_RESET"
}

banner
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
