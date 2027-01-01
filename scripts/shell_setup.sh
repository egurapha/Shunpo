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

# Older installations may have an unrelated help.sh in the same directory.
has_setup_commands() {
    local script
    for script in "$1/scripts/configure_fzf.sh" "$1/scripts/help.sh"; do
        if [[ -f $script ]] && grep -Fq SHUNPO_FZF_PATH "$script"; then
            return 0
        fi
    done
    return 1
}

# Both the repository script and the installed command remove the same files.
remove_shunpo() {
    local keep_data="$1" script
    update_startup "$BASHRC" uninstall
    if [[ -n $PREVIOUS_ZSHRC ]]; then
        update_startup "$PREVIOUS_ZSHRC" uninstall
    fi
    rm -f "$PREVIOUS_DIR/shunpo_cmd" "$DATA_DIR/.install_dir"
    if [[ $keep_data == no ]]; then
        rm -f "$DATA_DIR/.shunpo_bookmarks" "$CONFIG_DIR/config"
    fi
    # Legacy installations shared their scripts directory with user files.
    if has_setup_commands "$PREVIOUS_DIR"; then
        rm -f "$PREVIOUS_DIR/scripts/"{VERSION,configure_fzf.sh,help.sh,prompt.sh}
        # The setup scripts belong to the checkout when installed in place.
        if [[ ! -f $PREVIOUS_DIR/install.sh || ! -f $PREVIOUS_DIR/src/commands.sh ]]; then
            rm -f "$PREVIOUS_DIR/scripts/confirm_uninstall.sh" "$PREVIOUS_DIR/scripts/shell_setup.sh"
        fi
    fi
    for script in add_bookmark clear_bookmarks colors commands functions go_to_bookmark \
        jump_to_child jump_to_parent list_bookmarks navigate remove_bookmark; do
        rm -f "$PREVIOUS_DIR/scripts/$script.sh"
    done
    # Leave directories containing other files alone.
    rmdir "$PREVIOUS_DIR/scripts" "$PREVIOUS_DIR" "$DATA_DIR" "$CONFIG_DIR" 2>/dev/null || :
    printf 'Uninstalled Shunpo.\n'
    if [[ $keep_data == yes ]]; then
        if [[ -f $DATA_DIR/.shunpo_bookmarks ]]; then
            printf 'Bookmarks     %s\n' "$DATA_DIR/.shunpo_bookmarks"
        fi
        if [[ -f $CONFIG_DIR/config ]]; then
            printf 'Configuration %s\n' "$CONFIG_DIR/config"
        fi
    fi
}
