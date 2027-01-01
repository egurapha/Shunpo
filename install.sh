#!/usr/bin/env bash
set -e
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$ROOT/scripts/shell_setup.sh"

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
    local config="$CONFIG_DIR/config" answer binary='' detected tmp
    local prompt="Enable optional fzf search for sg, sr, sj, and sd? [y/N] "
    if grep -q '^SHUNPO_FZF_PATH=' "$config"; then
        prompt="fzf is configured. Change the binary (y), disable (n), or keep it [Enter]? "
    fi
    while true; do
        read -r -p "$prompt" answer || return 0
        case "$answer" in
            '') return 0 ;;
            [Nn] | [Nn][Oo])
                grep -q '^SHUNPO_FZF_PATH=' "$config" || return 0
                break
                ;;
            [Yy] | [Yy][Ee][Ss]) break ;;
        esac
    done

    if [[ $answer == [Yy]* ]]; then
        if detected=$(type -P fzf); then
            read -r -p "Found $detected. Use and test this executable? [Y/n] " answer || return 0
            case "$answer" in
                '' | [Yy] | [Yy][Ee][Ss]) binary="$detected" ;;
            esac
        fi
        while true; do
            if [[ -z $binary ]]; then
                read -r -p "Path to fzf to test (Enter to skip): " binary || return 0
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

    # Do not execute the user's config during installation.
    tmp=$(mktemp)
    awk '!/^SHUNPO_FZF_PATH=/' "$config" >"$tmp"
    if [[ -n $binary ]]; then
        printf 'SHUNPO_FZF_PATH=%q\n' "$binary" >>"$tmp"
        printf 'Press / in sg, sr, sj, or sd to search, or start any of them with -f.\n'
    fi
    cat "$tmp" >"$config"
    rm -f "$tmp"
}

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
# sg, sr, and sj accept these same keys for the first page.
SHUNPO_SELECTION_KEYS="asdfghjkl;"
EOF_CONFIG
fi
configure_fzf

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
printf 'Type shunpo for a quick reference.\n'
