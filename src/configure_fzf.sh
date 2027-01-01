#!/usr/bin/env bash
set -e
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/prompt.sh"

verify_fzf() {
    local binary="$1" version match
    local -x FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE=''
    [[ -f $binary && -x $binary ]] || return 1
    version=$("$binary" --version </dev/null 2>/dev/null) || return 1
    [[ $version =~ ^[0-9]+\.[0-9]+ ]] || return 1
    match=$(printf '%s\n' other shunpo-probe | "$binary" --filter=shunpo-probe -i 2>/dev/null) || return 1
    [[ $match == shunpo-probe ]] || return 1
    printf 'Verified fzf %s at %s\n' "$version" "$binary"
}

configure_fzf() {
    local config="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo/config" binary='' detected disable=no
    local assignment='^[[:space:]]*(export[[:space:]]+)?SHUNPO_FZF_PATH='
    if [[ -f $config ]] && grep -Eq "$assignment" "$config"; then
        if [[ $1 == --install ]]; then
            ask_yes_no 'Change your existing fzf settings?' || return 0
        else
            printf 'Press Enter to choose another fzf executable.\n'
        fi
        if ask_yes_no 'Disable fzf search?'; then
            disable=yes
        elif [[ $? == 2 ]]; then
            return 0
        fi
    elif [[ $1 == --install ]]; then
        ask_yes_no 'Enable optional fzf search?' || return 0
    fi

    if [[ $disable == no ]]; then
        if detected=$(type -P fzf) && ask_yes_no "Found $detected. Use and test this executable?" --decline-on-invalid; then
            binary="$detected"
        fi
        while true; do
            if [[ -z $binary ]]; then
                printf 'Path to fzf to test (Enter to skip): ' >&2
                read -r binary || return 0
                [[ -n $binary ]] || return 0
            fi
            case "$binary" in
                /*) ;;
                \~/*) binary="$HOME/${binary#*/}" ;;
                *) binary="$PWD/$binary" ;;
            esac
            if verify_fzf "$binary"; then
                break
            fi
            printf 'Could not verify fzf at %s. Try another path.\n' "$binary" >&2
            binary=
        done
    fi

    # Preserve other settings without executing the user's configuration.
    mkdir -p "${config%/*}"
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' EXIT
    if [[ -f $config ]]; then
        awk -v assignment="$assignment" '$0 !~ assignment' "$config" >"$tmp"
    fi
    if [[ -n $binary ]]; then
        printf 'SHUNPO_FZF_PATH=%q\n' "$binary" >>"$tmp"
    fi
    cat "$tmp" >"$config"
    if [[ $disable == yes ]]; then
        printf 'fzf search disabled.\n'
    else
        printf 'fzf search enabled. Use -f with sg, sr, sj, or sd.\n'
    fi
}

configure_fzf "${1:-}"
