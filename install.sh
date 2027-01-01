#!/usr/bin/env bash
set -e
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$ROOT/scripts/shell_setup.sh"

read -r -p "Installation directory [default: $PREVIOUS_DIR]: " user_input || :
INSTALL_DIR=${user_input:-"$PREVIOUS_DIR"}
case "$INSTALL_DIR" in
    \~) INSTALL_DIR="$HOME" ;;
    \~/*) INSTALL_DIR="$HOME/${INSTALL_DIR#*/}" ;;
esac

default_shell=bash
if [[ ${SHELL##*/} == zsh ]]; then
    default_shell=zsh
fi
while true; do
    read -r -p "Install for 1) Bash, 2) zsh, or 3) both [default: $default_shell]: " choice || :
    case "${choice:-$default_shell}" in
        1 | bash | Bash) shells=bash ;;
        2 | zsh | Zsh) shells=zsh ;;
        3 | both | Both) shells=both ;;
        *)
            printf 'Please enter bash, zsh, or both.\n' >&2
            continue
            ;;
    esac
    break
done

mkdir -p "$INSTALL_DIR/scripts" "$DATA_DIR" "$CONFIG_DIR"
INSTALL_DIR=$(cd "$INSTALL_DIR" && pwd)
install -m 755 "$ROOT"/src/*.sh "$INSTALL_DIR/scripts/"
printf 'export SHUNPO_DIR=%q\nsource "$SHUNPO_DIR/scripts/commands.sh"\n' "$INSTALL_DIR" >"$INSTALL_DIR/shunpo_cmd"

if [[ ! -f "$CONFIG_DIR/config" ]]; then
    cat >"$CONFIG_DIR/config" <<'EOF_CONFIG'
# Shunpo Configuration
# Selection keys (exactly 10 characters, one per menu item)
# Reserved keys that cannot be used: n, p, b
# Note: CLI arguments (e.g., sg 3, sj 1) always use numeric indices 0-9
SHUNPO_SELECTION_KEYS="0123456789"
EOF_CONFIG
fi

if [[ $shells == bash || $shells == both ]]; then
    update_startup "$BASHRC" install
    printf 'Bash: source %q\n' "$BASHRC"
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
    printf 'zsh: source %q\n' "$ZSHRC"
elif [[ $INSTALL_DIR != "$PREVIOUS_DIR" && -n $PREVIOUS_ZSHRC ]]; then
    update_startup "$PREVIOUS_ZSHRC" relocate
fi
printf '%s\n' "$INSTALL_DIR" "$PREVIOUS_ZSHRC" >"$DATA_DIR/.install_dir"
printf 'Installed Shunpo. Run the matching command above or open a new terminal.\n'
