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
    local config="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo/config" binary='' detected current='' disable=no
    local assignment='^[[:space:]]*(export[[:space:]]+)?SHUNPO_FZF_PATH='
    # Read the last saved value without evaluating shell code from the config.
    if [[ -f $config ]]; then
        current=$(awk -v assignment="$assignment" 'sub(assignment, "") { value = $0 } END { print value }' "$config")
        [[ $current == '""' || $current == "''" ]] && current=''
    fi

    if [[ $1 == --install && -n $current ]]; then
        ask_yes_no 'Change your existing fzf settings?' || return 0
        printf 'fzf: %s\nNew path, "off" to disable, or Enter to keep: ' "$current" >&2
        read -r binary || return 0
        [[ -n $binary ]] || return 0
        if [[ $binary == off ]]; then
            disable=yes
            binary=''
        fi
    elif [[ -n $current && $1 != --path ]]; then
        ask_yes_no 'Disable fzf search?' || return 0
        disable=yes
    else
        if [[ $1 == --install ]]; then
            ask_yes_no 'Enable optional fzf search?' --default-yes || return 0
        elif [[ -z $current ]]; then
            ask_yes_no 'Enable fzf search?' || return 0
        fi
        if [[ $1 != --path ]] && detected=$(type -P fzf); then
            if [[ $1 == --install ]]; then
                if ask_yes_no "Found $detected. Use and test this executable?" --default-yes --decline-on-invalid; then
                    binary="$detected"
                elif [[ $? == 2 ]]; then
                    return 0
                fi
            else
                printf 'Use %s? [y/N] ' "$detected" >&2
                read -r binary || return 0
                case "$binary" in
                    [Yy] | [Yy][Ee][Ss]) binary="$detected" ;;
                    '') return 0 ;;
                    *) binary='' ;;
                esac
            fi
        fi
    fi

    while [[ $disable == no ]]; do
        if [[ -z $binary ]]; then
            printf 'fzf path (Enter to skip): ' >&2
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
    if [[ -z $binary ]]; then
        printf 'fzf search disabled.\n'
    else
        printf 'fzf search enabled. Use -f with sg, sr, sj, or sd.\n'
    fi
}

configure_fzf "${1:-}"
