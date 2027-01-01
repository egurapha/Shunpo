#!/usr/bin/env bash
set -e
unset CDPATH
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$ROOT/scripts/shell_setup.sh"

read -r -p "Installation directory [default: $PREVIOUS_DIR]: " user_input || :
INSTALL_DIR=${user_input:-"$PREVIOUS_DIR"}
case "$INSTALL_DIR" in
    \~) INSTALL_DIR="$HOME" ;;
    \~/*) INSTALL_DIR="$HOME/${INSTALL_DIR#*/}" ;;
esac

default_shell=Bash
if [[ ${SHELL##*/} == zsh ]]; then
    default_shell=Zsh
fi
while true; do
    read -r -p "Install for 1) Bash, 2) Zsh, or 3) both [default: $default_shell]: " choice || :
    case "${choice:-$default_shell}" in
        1 | bash | Bash) shells=bash ;;
        2 | zsh | Zsh) shells=zsh ;;
        3 | both | Both) shells=both ;;
        *)
            printf 'Please enter Bash, Zsh, or both.\n' >&2
            continue
            ;;
    esac
    break
done

mkdir -p "$INSTALL_DIR/scripts" "$DATA_DIR" "$CONFIG_DIR"
INSTALL_DIR=$(cd "$INSTALL_DIR" && pwd)
# A custom destination may already have its own scripts or VERSION file.
# Check for collisions before copying anything or touching startup files.
check_destination() {
    if [[ -e $1 || -L $1 ]]; then
        printf 'Shunpo: refusing to overwrite %s. Choose another installation directory.\n' "$1" >&2
        exit 1
    fi
}
if [[ ! -f $INSTALL_DIR/shunpo_cmd || ! -f $INSTALL_DIR/scripts/functions.sh ]]; then
    check_destination "$INSTALL_DIR/shunpo_cmd"
    for file in "$ROOT"/src/*.sh; do
        check_destination "$INSTALL_DIR/scripts/${file##*/}"
    done
fi
# Older releases did not own these filenames.
if ! has_setup_commands "$INSTALL_DIR"; then
    check_destination "$INSTALL_DIR/scripts/configure_fzf.sh"
    check_destination "$INSTALL_DIR/scripts/help.sh"
    check_destination "$INSTALL_DIR/scripts/prompt.sh"
    check_destination "$INSTALL_DIR/scripts/VERSION"
    if [[ ! $INSTALL_DIR/scripts -ef $ROOT/scripts ]]; then
        check_destination "$INSTALL_DIR/scripts/shell_setup.sh"
        check_destination "$INSTALL_DIR/scripts/confirm_uninstall.sh"
    fi
fi
install -m 755 "$ROOT"/src/*.sh "$INSTALL_DIR/scripts/"
install -m 644 "$ROOT/src/VERSION" "$INSTALL_DIR/scripts/"
# An in-place install already has the checkout's setup scripts.
if [[ ! $INSTALL_DIR/scripts -ef $ROOT/scripts ]]; then
    install -m 755 "$ROOT/scripts/shell_setup.sh" "$ROOT/scripts/confirm_uninstall.sh" "$INSTALL_DIR/scripts/"
fi
printf 'export SHUNPO_DIR=%q\nsource "$SHUNPO_DIR/scripts/commands.sh"\n' "$INSTALL_DIR" >"$INSTALL_DIR/shunpo_cmd"

if [[ ! -f "$CONFIG_DIR/config" ]]; then
    cat >"$CONFIG_DIR/config" <<'EOF_CONFIG'
# Shunpo Configuration
# Selection keys (exactly 10 characters, one per menu item)
# Reserved keys that cannot be used: n, p, b
# sg, sr, and sj accept these same keys for the first page.
SHUNPO_SELECTION_KEYS="asdfghjkl;"
EOF_CONFIG
fi

if [[ $shells == bash || $shells == both ]]; then
    update_startup "$BASHRC" install
elif [[ $INSTALL_DIR != "$PREVIOUS_DIR" ]]; then
    # Keep existing integrations on the same copy without enabling new ones.
    update_startup "$BASHRC" relocate
fi
if [[ $shells == zsh || $shells == both ]]; then
    if [[ -n $PREVIOUS_ZSHRC && $PREVIOUS_ZSHRC != "$ZSHRC" ]]; then
        update_startup "$PREVIOUS_ZSHRC" uninstall
    fi
    update_startup "$ZSHRC" install
    PREVIOUS_ZSHRC="$ZSHRC"
elif [[ $INSTALL_DIR != "$PREVIOUS_DIR" && -n $PREVIOUS_ZSHRC ]]; then
    update_startup "$PREVIOUS_ZSHRC" relocate
fi
printf '%s\n' "$INSTALL_DIR" "$PREVIOUS_ZSHRC" >"$DATA_DIR/.install_dir"

setup_colors "$ROOT/src/colors.sh"
printf '\n%sShunpo installed successfully!%s\n\n' "$SHUNPO_GREEN" "$SHUNPO_RESET"
printf 'Open a new terminal or run the command below for your shell.\n'
if [[ $shells == bash || $shells == both ]]; then
    printf '  Bash  source %q\n' "$BASHRC"
fi
if [[ $shells == zsh || $shells == both ]]; then
    printf '  Zsh   source %q\n' "$ZSHRC"
fi
printf '\nRun the "%sshunpo%s" command anytime for a quick reference.\n' "$SHUNPO_ORANGE" "$SHUNPO_RESET"
source "$ROOT/src/configure_fzf.sh"
if ! shunpo_detect_fzf >/dev/null && ! grep -Eq '^[[:space:]]*(export[[:space:]]+)?SHUNPO_FZF_PATH=' "$CONFIG_DIR/config"; then
    printf 'Install fzf to enable optional fuzzy search.\n'
fi
