#!/usr/bin/env bats

load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    command -v zsh >/dev/null || skip "Zsh is required for integration tests"
    # Bookmarks use realpath (on macOS /var is a symlink to /private/var).
    HOME="$(realpath "$BATS_TEST_TMPDIR")/home"
    export HOME
    export ZDOTDIR="$HOME/zsh config"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_DATA_HOME="$HOME/.local/share"
    SHELL="$(command -v zsh)"
    export SHELL
    export LC_ALL=C.UTF-8 TERM=xterm-256color
    unset SHUNPO_DIR
    mkdir -p "$ZDOTDIR" "$HOME/parent/first child" "$HOME/parent/second"
    bookmarks="$XDG_DATA_HOME/shunpo/.shunpo_bookmarks"
}

@test "the success message shows only the chosen shells before the shunpo command" {
    local shell expected
    for shell in bash zsh both; do
        run ./install.sh <<<$'\n'"$shell"$'\nn'
        assert_success
        expected=$'Shunpo installed successfully!\n\nOpen a new terminal or run the command below for your shell.\n'
        if [[ $shell != zsh ]]; then
            expected+="$(printf '  Bash  source %q' "$HOME/.bashrc")"$'\n'
        fi
        if [[ $shell != bash ]]; then
            expected+="$(printf '  Zsh   source %q' "$ZDOTDIR/.zshrc")"$'\n'
        fi
        expected+=$'\nRun the "shunpo" command anytime for a quick reference.'
        assert_output --partial "$expected"
        refute_output --partial $'\033'
    done
}

@test "Zsh is the default for Zsh users and loads automatically at startup" {
    printf '\n\n' | ./install.sh
    refute [ -e "$HOME/.bashrc" ]
    assert [ -f "$ZDOTDIR/.zshrc" ]
    run zsh -ic 'for cmd in shunpo sb sg sr sl sc sj sd; do (( $+functions[$cmd] )) || exit 1; done'
    assert_success
}

@test "both shells share bookmarks and settings after repeated installation" {
    printf 'export USER_SETTING=kept\n' >"$HOME/.bashrc"
    printf 'setopt extendedglob\n' >"$ZDOTDIR/.zshrc"
    # Migrating a Bash install must not duplicate its original startup entries.
    printf 'source "%s/shunpo/shunpo_cmd"\nexport SHUNPO_DIR=%s/shunpo\n' "$XDG_DATA_HOME" "$XDG_DATA_HOME" >>"$HOME/.bashrc"
    printf '\nboth\n' | ./install.sh
    printf 'SHUNPO_SELECTION_KEYS="0123456789"\n' >"$XDG_CONFIG_HOME/shunpo/config"
    bash -c 'source "$HOME/.bashrc" && cd "$HOME/parent/first child" && sb'
    printf '\n3\n' | ./install.sh
    assert_equal "$(grep -c shunpo_cmd "$HOME/.bashrc")" 1
    assert_equal "$(grep -c shunpo_cmd "$ZDOTDIR/.zshrc")" 1
    run zsh -fc 'source "$ZDOTDIR/.zshrc" && sg && [[ $PWD == "$HOME/parent/first child" ]]' <<<"0"
    assert_success
    assert_output --partial 'Shunpo «Go»'
    assert_output --partial $'\033[38;5;208m0\033[0m] '
    assert_output --partial $'Changed to:\033[0m '"$HOME/parent/first child"
    refute_output --partial -- '-e '
    ./uninstall.sh <<<$'y\ny'
    assert_equal "$(cat "$HOME/.bashrc")" 'export USER_SETTING=kept'
    assert_equal "$(cat "$ZDOTDIR/.zshrc")" 'setopt extendedglob'
}

@test "Zsh-only install supports a custom path and uninstall without sourcing .zshrc" {
    printf 'return 9\n' >"$HOME/.bashrc"
    printf 'exit 7\n' >"$ZDOTDIR/.zshrc"
    printf '%s\ninvalid\nzsh\n' "$HOME/my shunpo" | ./install.sh
    assert [ -f "$HOME/my shunpo/shunpo_cmd" ]
    assert_equal "$(cat "$HOME/.bashrc")" 'return 9'
    run zsh -fc 'source "$HOME/my shunpo/shunpo_cmd" && cd "$HOME/parent" && sj s && [[ $PWD == "$HOME" ]]'
    assert_success
    ./uninstall.sh <<<$'y\ny'
    refute [ -e "$HOME/my shunpo" ]
    assert_equal "$(cat "$ZDOTDIR/.zshrc")" 'exit 7'
}

@test "Bash-only installation leaves Zsh untouched" {
    printf '\nbash\n' | ./install.sh
    assert [ -f "$HOME/.bashrc" ]
    refute [ -e "$ZDOTDIR/.zshrc" ]
    ./uninstall.sh <<<$'y\ny'
    refute [ -e "$ZDOTDIR/.zshrc" ]
}

@test "moving an existing install keeps both configured shells on the same copy" {
    printf '\nboth\nn\n' | ./install.sh
    printf '%s\n' "$HOME/parent" >"$bookmarks"
    for shell in bash zsh; do
        printf '~/new %s\n%s\n\n' "$shell" "$shell" | ./install.sh
        for interpreter in /bin/bash zsh; do
            rc="$HOME/.bashrc"
            [[ $interpreter == zsh ]] && rc="$ZDOTDIR/.zshrc"
            run "$interpreter" -c 'source "$1" && [[ $SHUNPO_DIR == "$2" ]] && sg a && [[ $PWD == "$HOME/parent" ]]' shunpo "$rc" "$HOME/new $shell"
            assert_success
        done
    done
    ./uninstall.sh <<<$'y\ny'
    refute [ -s "$HOME/.bashrc" ]
    refute [ -s "$ZDOTDIR/.zshrc" ]
}

@test "Zsh can add, list, visit, remove, and clear bookmarks" {
    printf '\n2\n' | ./install.sh
    run zsh -fc '
        source "$ZDOTDIR/.zshrc" || exit 1
        cd "$HOME/parent/first child" && sb && cd .. && sb || exit 1
        sl && sg a && [[ $PWD == "$HOME/parent/first child" ]] || exit 1
        sr a && sg a && [[ $PWD == "$HOME/parent" ]] && sc
    ' <<<"a"
    assert_success
    assert_output --partial 'Shunpo «Bookmarks»'
    assert_output --partial 'Removed bookmark'
    assert_output --partial 'Cleared Bookmarks'
    refute [ -e "$bookmarks" ]
}

@test "Zsh supports interactive parent, child, back, and Enter with default keys" {
    printf '\nzsh\n' | ./install.sh
    run zsh -fc '
        source "$ZDOTDIR/.zshrc" && cd "$HOME/parent/second" || exit 1
        sj && [[ $PWD == "$HOME/parent" ]] || exit 1
        sd && [[ $PWD == "$HOME/parent/first child" ]]
    ' <<<"ssba"
    assert_success
    assert_output --partial 'Shunpo «Jump»'
    assert_output --partial 'Shunpo «Dive»'
    assert_output --partial $'Selected Path: \033[38;5;245m~/parent/\033[0m\033[1m\033[37mfirst child\033[0m'
}

@test "failed and cancelled navigation leaves Zsh in the original directory" {
    printf '\nzsh\n' | ./install.sh
    printf '%s\n' "$HOME" "$HOME/missing" >"$bookmarks"
    run zsh -fc '
        source "$ZDOTDIR/.zshrc" || exit 1
        initial=$PWD
        sg s && exit 1
        sg l && exit 1
        sg x && exit 1
        sj 999 && exit 1
        sg && exit 1
        [[ $PWD == "$initial" ]]
    ' <<<"q"
    assert_success
    assert_output --partial 'Bookmark is Empty'
    assert_output --partial 'Invalid Bookmark Selection'
    assert_output --partial 'Invalid Parent Selection'
}

@test "Zsh bookmark pagination passes the selection back to the caller" {
    unset ZDOTDIR
    printf '\nzsh\n' | ./install.sh
    for i in {0..10}; do
        mkdir "$HOME/dir $i"
        printf '%s\n' "$HOME/dir $i" >>"$bookmarks"
    done
    run zsh -fc 'source "$HOME/.zshrc" && sg && [[ $PWD == "$HOME/dir 10" ]]' <<<"npna"
    assert_success
    assert_output --partial '[2 / 2]'
}

@test "reinstall and uninstall handle quoted paths and a different ZDOTDIR" {
    export LC_ALL=C
    printf 'setopt extendedglob\n' >"$HOME/settings"
    ln -s "$HOME/settings" "$ZDOTDIR/.zshrc"
    for i in 1 2; do
        printf '%s\nboth\n' "$HOME/shunpo 茶" | ./install.sh
    done
    assert_equal "$(grep -c shunpo_cmd "$ZDOTDIR/.zshrc")" 1
    run zsh -fc 'source "$ZDOTDIR/.zshrc" && cd "$HOME/parent" && sj s && [[ $PWD == "$HOME" ]]'
    assert_success
    env -u ZDOTDIR ./uninstall.sh <<<$'y\ny'
    assert [ -L "$ZDOTDIR/.zshrc" ]
    assert_equal "$(cat "$HOME/settings")" 'setopt extendedglob'
    refute [ -s "$HOME/.bashrc" ]
}

@test "CDPATH cannot redirect a relative installation or corrupt its startup path" {
    local repo="$PWD"
    mkdir -p "$HOME/other/app"
    cd "$HOME"
    printf 'app\nboth\nn\n' | CDPATH="$HOME/other:." "$repo/install.sh"
    run zsh -fc 'source "$ZDOTDIR/.zshrc" && [[ $SHUNPO_DIR == "$HOME/app" ]] && shunpo --version'
    assert_success
    refute [ -e "$HOME/other/app/shunpo_cmd" ]
}
