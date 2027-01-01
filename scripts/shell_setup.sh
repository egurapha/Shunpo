#!/usr/bin/env bash
# Shared by install and uninstall. Never source a user's startup files from Bash.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/shunpo"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo"
BASHRC="$HOME/.bashrc"
BASH_STARTUP="$BASHRC"
# Creating .bash_profile can prevent Bash from reading .bash_login or .profile.
if [[ -f $HOME/.bash_profile && $(uname -s) == Darwin ]]; then
    BASH_STARTUP="$HOME/.bash_profile"
fi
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

setup_colors() {
    if [[ -t 1 && ${TERM:-dumb} != dumb && -z ${NO_COLOR:-} && -r $1 ]]; then
        source "$1"
    else
        SHUNPO_GREEN='' SHUNPO_ORANGE='' SHUNPO_RESET=''
    fi
}

update_bash_startup() {
    local action="$1"
    update_startup "$BASH_STARTUP" "$action"
    # Older installs used .bashrc even when a login profile existed.
    if [[ $BASH_STARTUP != "$BASHRC" && -f $BASHRC && ! $BASH_STARTUP -ef $BASHRC ]]; then
        if [[ $action == install ]]; then
            update_startup "$BASHRC" uninstall
        else
            update_startup "$BASHRC" "$action"
        fi
    fi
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

cancel_uninstall() {
    printf 'Uninstall cancelled.\n' >&2
    exit 1
}

# Use the same prompts in the checkout and the installed command.
confirm_uninstall() {
    local keep_data=yes record="$DATA_DIR/.install_dir" before='' after=''
    [[ ! -s $record ]] || before=$(<"$record")
    source "$1/prompt.sh"
    ask_yes_no "Uninstall Shunpo from $PREVIOUS_DIR?" || cancel_uninstall
    if ask_yes_no 'Delete your bookmarks and configuration?'; then
        keep_data=no
    else
        # A closed input stream cancels the entire uninstall.
        [[ $? == 1 ]] || cancel_uninstall
    fi
    # Another shell may have moved or removed Shunpo while we waited for input.
    # Older installs have no record, so also check the files we identified.
    [[ ! -s $record ]] || after=$(<"$record")
    if [[ $before != "$after" || ! -f $PREVIOUS_DIR/shunpo_cmd || ! -f $PREVIOUS_DIR/scripts/functions.sh ]]; then
        printf 'Shunpo: installation changed during confirmation. Nothing removed.\n' >&2
        return 1
    fi
    setup_colors "$1/colors.sh"
    remove_shunpo "$keep_data"
}

remove_shunpo() {
    local keep_data="$1" script
    update_bash_startup uninstall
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
    printf '\n%sShunpo uninstalled successfully!%s\n\n' "$SHUNPO_GREEN" "$SHUNPO_RESET"
    if [[ $keep_data == yes && (-f $DATA_DIR/.shunpo_bookmarks || -f $CONFIG_DIR/config) ]]; then
        printf 'Files kept\n'
        if [[ -f $DATA_DIR/.shunpo_bookmarks ]]; then
            printf '  Bookmarks      %s\n' "$DATA_DIR/.shunpo_bookmarks"
        fi
        if [[ -f $CONFIG_DIR/config ]]; then
            printf '  Configuration  %s\n' "$CONFIG_DIR/config"
        fi
    fi
}
