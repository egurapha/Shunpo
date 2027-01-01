#!/usr/bin/env bash

# Never pick up a program from the directory being browsed via "." or an
# empty PATH entry. A custom executable can still be selected with --path.
shunpo_detect_fzf() {
    local dir dirs=()
    IFS=: read -r -a dirs <<<"$PATH"
    for dir in "${dirs[@]}"; do
        if [[ $dir == /* && -f $dir/fzf && -x $dir/fzf ]]; then
            printf '%s/fzf\n' "${dir%/}"
            return 0
        fi
    done
    return 1
}

# Installation and menus only need the lookup above.
[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0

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
    local config="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo/config"
    local binary='' detected='' current=auto mode=custom
    local assignment='^[[:space:]]*(export[[:space:]]+)?SHUNPO_FZF_PATH='
    # Read the last saved value without evaluating shell code from the config.
    if [[ -f $config ]]; then
        current=$(awk -v assignment="$assignment" 'BEGIN { value = "auto" }
            sub(assignment, "") { value = $0 } END { print value }' "$config")
        [[ $current == '""' || $current == "''" ]] && current=''
    fi

    if [[ $1 != --path ]]; then
        detected=$(shunpo_detect_fzf) || detected=''
        if [[ $current == auto ]]; then
            current=$detected
        fi
        if [[ -n $current ]]; then
            ask_yes_no 'Disable fzf search?' || return 0
            mode=disabled
        else
            ask_yes_no 'Enable fzf search?' || return 0
            # Re-enable automatic detection without pinning today's executable.
            if [[ -n $detected ]] && verify_fzf "$detected"; then
                mode=auto
            elif [[ -n $detected ]]; then
                printf 'Could not verify fzf at %s. Try another path.\n' "$detected" >&2
            fi
        fi
    fi

    while [[ $mode == custom ]]; do
        printf 'fzf path (Enter to skip): ' >&2
        read -r binary || return 0
        [[ -n $binary ]] || return 0
        case "$binary" in
            /*) ;;
            \~/*) binary="$HOME/${binary#*/}" ;;
            *) binary="$PWD/$binary" ;;
        esac
        if verify_fzf "$binary"; then
            break
        fi
        printf 'Could not verify fzf at %s. Try another path.\n' "$binary" >&2
    done

    # Preserve other settings without executing the user's configuration.
    mkdir -p "${config%/*}"
    tmp=$(mktemp)
    trap 'rm -f "$tmp"' EXIT
    if [[ -f $config ]]; then
        awk -v assignment="$assignment" '$0 !~ assignment' "$config" >"$tmp"
    fi
    if [[ $mode == disabled ]]; then
        printf 'SHUNPO_FZF_PATH=""\n' >>"$tmp"
    elif [[ $mode == custom ]]; then
        printf 'SHUNPO_FZF_PATH=%q\n' "$binary" >>"$tmp"
    fi
    cat "$tmp" >"$config"
    if [[ $mode == disabled ]]; then
        printf 'fzf search disabled.\n'
    else
        printf 'fzf search enabled. Use -f with sg, sr, sj, or sd.\n'
    fi
}

configure_fzf "${1:-}"
