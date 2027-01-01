#!/usr/bin/env bats

load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    HOME="$(realpath "$BATS_TEST_TMPDIR")/home"
    export HOME TERM=xterm-256color SHELL=/bin/bash
    export XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config dir"
    unset SHUNPO_DIR ZDOTDIR
    mkdir -p "$HOME"
    printf '\nboth\nn\n' | ./install.sh >/dev/null
    source "$HOME/.bashrc"
    config="$XDG_CONFIG_HOME/shunpo/config"
}

@test "shunpo gives a compact plain-text reference in Bash and Zsh" {
    export LC_ALL=C.UTF-8
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -c 'source "$SHUNPO_DIR/shunpo_cmd" && shunpo' </dev/null
        assert_success
        assert_output --partial $'«Shunpo»\n[Commands]\n'
        assert_output --partial $'  shunpo uninstall  Remove Shunpo\n[Navigation]\n'
        assert_output --partial '  shunpo fzf        Configure fuzzy search'
        assert_output --partial $'[Navigation]\n  n                 Next page\n  p                 Previous page\n  b                 Back (sd only)\n[Configuration]'
        refute_output --partial '-f'
        assert_output --partial $'[Configuration]\n  Keys              asdfghjkl;\n  fzf               disabled\n  Config'
        assert_output --partial '~/config dir/shunpo/config'
        for cmd in sg sr sj; do
            assert_output --partial "  $cmd [key]  "
        done
        assert_output --partial '  sj [key]          Jump to parent'
        assert_output --partial '  sd                Go to children'
        refute_output --partial 'Menu keys'
        refute_output --partial 'sg a'
        refute_output --partial 'sr s'
        refute_output --partial 'sj s'
        refute_output --partial 'sg -f'
        refute_output --partial 'Backspace'
        refute_output --partial 'sg 0'
        refute_output --partial $'\033'
        assert [ "${#lines[@]}" -le 19 ]
        for cmd in sb sl sg sr sc sj sd; do
            assert_output --partial "  $cmd "
        done
    done
}

@test "help explains invalid keys only beside the active defaults" {
    for keys in abc acdefghijn aacdefghij; do
        case "$keys" in
            abc) reason='expected 10 keys' ;;
            acdefghijn) reason='reserved key' ;;
            aacdefghij) reason='duplicate keys' ;;
        esac
        printf 'SHUNPO_SELECTION_KEYS="%s"\n' "$keys" >"$config"
        run shunpo
        assert_success
        assert_output --partial "  Keys              asdfghjkl; ($reason, using defaults)"
        refute_output --partial 'Warning:'
        assert_equal "$(cat "$config")" "SHUNPO_SELECTION_KEYS=\"$keys\""
        run source "$SHUNPO_DIR/scripts/functions.sh"
        assert_output --partial 'Warning: SHUNPO_SELECTION_KEYS'
    done
}

@test "help uses the active keys, header preference and fzf status without running fzf" {
    printf '#!/bin/sh\ntouch "$HOME/called"\n' >"$HOME/my fzf"
    chmod +x "$HOME/my fzf"
    cat >>"$config" <<'CONFIG'
SHUNPO_SELECTION_KEYS="/123456789"
SHUNPO_FZF_PATH="$HOME/my fzf"
SHUNPO_ASCII_HEADERS=1
CONFIG
    run shunpo -h
    assert_success
    assert_equal "${lines[0]}" '<Shunpo>'
    assert_output --partial '/123456789'
    assert_output --partial '  -f                Fuzzy search'
    assert_output --partial '  sj [key | -f]     Jump to parent'
    assert_output --partial '  sd [-f]           Go to children'
    refute_output --partial 'sg /'
    refute_output --partial 'sj 1'
    refute_output --partial '/ or -f'
    assert_output --partial "enabled ($HOME/my fzf)"
    refute [ -e "$HOME/called" ]
    chmod -x "$HOME/my fzf"
    run shunpo --help
    assert_success
    assert_output --partial 'fzf               unavailable'
    refute_output --partial 'Fuzzy search'
    refute_output --partial "$HOME/my fzf"
    refute_output --partial 'cannot run fzf'
    refute [ -e "$HOME/called" ]
}

@test "help never creates bookmark data and uninstallation removes the helper" {
    XDG_DATA_HOME="$HOME/empty" shunpo >/dev/null
    refute [ -e "$HOME/empty" ]
    assert [ -x "$SHUNPO_DIR/scripts/help.sh" ]
    ./uninstall.sh
    refute [ -e "$SHUNPO_DIR/scripts/help.sh" ]
}
