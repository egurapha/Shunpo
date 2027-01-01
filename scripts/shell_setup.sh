#!/usr/bin/env bash
# Shared by install and uninstall. Never source a user's startup files from Bash.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/shunpo"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo"
BASHRC="$HOME/.bashrc"
ZSHRC="${ZDOTDIR:-$HOME}/.zshrc"
PREVIOUS_DIR="$DATA_DIR"
PREVIOUS_ZSHRC=
if [[ -s "$DATA_DIR/.install_dir" ]]; then
    # Remember the actual startup file, even if uninstall runs from another shell.
    {
        IFS= read -r PREVIOUS_DIR
        IFS= read -r PREVIOUS_ZSHRC || :
    } <"$DATA_DIR/.install_dir"
elif [[ -f $BASHRC ]]; then
    # Older installers wrote the unquoted path directly to .bashrc.
    legacy_dir=$(sed -n 's/^export SHUNPO_DIR=//p' "$BASHRC" | tail -n 1)
    if [[ -n $legacy_dir && -f "$legacy_dir/shunpo_cmd" ]]; then
        PREVIOUS_DIR="$legacy_dir"
    fi
fi

ask_yes_no() {
    local answer
    while true; do
        printf '%s [y/N] ' "$1" >&2
        # Distinguish a closed input stream from answering No.
        IFS= read -r answer || return 2
        case "$answer" in
            [Yy] | [Yy][Ee][Ss]) return 0 ;;
            '' | [Nn] | [Nn][Oo]) return 1 ;;
            *)
                [[ ${2:-} == --decline-on-invalid ]] && return 1
                printf 'Please answer y or n.\n' >&2
                ;;
        esac
    done
}

update_startup() {
    local rc="$1" action="$2" line tmp matched=false
    if [[ $action == install ]]; then
        mkdir -p "$(dirname "$rc")"
        touch "$rc"
    elif [[ ! -f $rc ]]; then
        return 0
    fi

    tmp=$(mktemp)
    # Match only Shunpo's managed entry and the two lines from the old installer.
    while IFS= read -r line || [[ -n $line ]]; do
        if [[ $line == 'source '*'/shunpo_cmd # Shunpo' || $line == 'source '*"/shunpo_cmd' # Shunpo" ]] ||
            [[ $rc == "$BASHRC" && ($line == "source \"$PREVIOUS_DIR/shunpo_cmd\"" || $line == "export SHUNPO_DIR=$PREVIOUS_DIR") ]]; then
            matched=true
            continue
        fi
        printf '%s\n' "$line"
    done <"$rc" >"$tmp"
    if [[ $action == install || ($action == relocate && $matched == true) ]]; then
        printf 'source %q # Shunpo\n' "$INSTALL_DIR/shunpo_cmd" >>"$tmp"
    fi
    # Preserve existing permissions and symlinks.
    if [[ $action == install || $matched == true ]] && ! cmp -s "$tmp" "$rc"; then
        cat "$tmp" >"$rc"
    fi
    rm -f "$tmp"
}
