#!/usr/bin/env bats

load common.sh
load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    setup_env
    export TEST_OS=Darwin
    export PATH="$HOME/bin:$PATH"
    mkdir -p "$HOME/bin" "$HOME/brew prefix/share/shunpo"
    printf '#!/bin/sh\necho "$TEST_OS"\n' >"$HOME/bin/uname"
    printf '#!/bin/sh\necho "$HOME/brew prefix"\n' >"$HOME/bin/brew"
    chmod +x "$HOME/bin/"{uname,brew}
    printf 'export BREW_SHUNPO_LOADED=yes\n' >"$HOME/brew prefix/share/shunpo/shunpo.sh"
}

@test "macOS uses an existing Bash login profile and preserves its symlink" {
    printf 'export KEEP_ME=yes\n' >"$HOME/profile"
    ln -s "$HOME/profile" "$HOME/.bash_profile"
    run ./install.sh <<<$'\nbash'
    assert_success
    assert_output --partial "Bash  source $HOME/.bash_profile"
    ./install.sh <<<$'\nbash'
    assert_equal "$(grep -c shunpo_cmd "$HOME/profile")" 1
    /bin/bash -ec 'source "$HOME/.bash_profile"; shunpo --version; shunpo uninstall' <<<$'y\nn'
    assert_equal "$(cat "$HOME/profile")" 'export KEEP_ME=yes'

    ./homebrew/shunpo-setup bash
    ./homebrew/shunpo-setup bash
    assert_equal "$(grep -c shunpo.sh "$HOME/profile")" 1
    /bin/bash -ec 'source "$HOME/.bash_profile"; [[ $BREW_SHUNPO_LOADED == yes ]]'
    assert [ -L "$HOME/.bash_profile" ]
    refute [ -e "$HOME/.bashrc" ]
}

@test "macOS falls back to .bashrc without shadowing other login files" {
    printf 'return 7\n' >"$HOME/.profile"
    printf 'return 8\n' >"$HOME/.bash_login"
    ./install.sh <<<$'\nbash'
    assert grep -q shunpo_cmd "$HOME/.bashrc"
    ./uninstall.sh <<<$'y\nn'
    ./homebrew/shunpo-setup bash
    assert grep -q shunpo.sh "$HOME/.bashrc"
    refute [ -e "$HOME/.bash_profile" ]
    assert_equal "$(cat "$HOME/.profile")" 'return 7'
    assert_equal "$(cat "$HOME/.bash_login")" 'return 8'
}

@test "Linux uses .bashrc even with an existing .bash_profile" {
    export TEST_OS=Linux
    printf 'return 7\n' >"$HOME/.bash_profile"
    ./install.sh <<<$'\nbash'
    assert grep -q shunpo_cmd "$HOME/.bashrc"
    ./uninstall.sh <<<$'y\nn'
    ./homebrew/shunpo-setup bash
    assert grep -q shunpo.sh "$HOME/.bashrc"
    assert_equal "$(cat "$HOME/.bash_profile")" 'return 7'
}

@test "manual reinstall migrates only the managed Bash entry and follows relocation" {
    printf 'export KEEP_ME=yes\n' >"$HOME/.bashrc"
    ./install.sh <<<$'\nbash'
    printf 'source "$HOME/.bashrc"\n' >"$HOME/.bash_profile"
    ./install.sh <<<$'\nbash'
    assert_equal "$(cat "$HOME/.bashrc")" 'export KEEP_ME=yes'
    ./install.sh <<<$'~/new location\nzsh'
    /bin/bash -ec 'source "$HOME/.bash_profile"; [[ $SHUNPO_DIR == "$HOME/new location" ]]'
    ./uninstall.sh <<<$'y\nn'
    assert_equal "$(cat "$HOME/.bash_profile")" 'source "$HOME/.bashrc"'
    assert_equal "$(cat "$HOME/.bashrc")" 'export KEEP_ME=yes'
}
