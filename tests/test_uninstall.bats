#!/usr/bin/env bats

load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    export HOME="$(realpath "$BATS_TEST_TMPDIR")/home" SHELL=/bin/bash
    export XDG_CONFIG_HOME="$HOME/my config" XDG_DATA_HOME="$HOME/my data"
    export ZDOTDIR="$HOME/zsh settings"
    unset SHUNPO_DIR
    mkdir -p "$ZDOTDIR"
    printf 'export KEEP_BASH=1\n' >"$HOME/.bashrc"
    printf 'export KEEP_ZSH=1\n' >"$ZDOTDIR/.zshrc"
    config="$XDG_CONFIG_HOME/shunpo/config"
    bookmarks="$XDG_DATA_HOME/shunpo/.shunpo_bookmarks"
    install_dir="$HOME/my install"
    repo=$PWD
    printf '%s\nboth\n\n' "$install_dir" | ./install.sh
    source "$HOME/.bashrc"
    cd "$HOME"
    sb
    cp "$bookmarks" saved-bookmarks
    cp "$config" saved-config
}

@test "uninstall can retain data and report exact paths outside the checkout" {
    printf 'keep me\n' >"$install_dir/unrelated"
    run /bin/bash -c '
        source "$HOME/.bashrc" || exit 1
        shunpo uninstall || exit 1
        [[ -z ${SHUNPO_DIR:-} ]] && ! declare -F shunpo && ! declare -F sg
    ' <<<$'yes\nN'
    assert_success
    [[ $output == *"Uninstall Shunpo from $install_dir? [y/N]"*"Delete your bookmarks and configuration? [y/N]"* ]]
    assert_output --partial "$bookmarks"
    assert_output --partial "$config"
    assert cmp saved-bookmarks "$bookmarks"
    assert cmp saved-config "$config"
    assert [ -f "$install_dir/unrelated" ]
    refute [ -e "$install_dir/scripts" ]
    refute [ -e "$install_dir/shunpo_cmd" ]
    refute [ -e "$XDG_DATA_HOME/shunpo/.install_dir" ]
    assert_equal "$(cat "$HOME/.bashrc")" 'export KEEP_BASH=1'
    assert_equal "$(cat "$ZDOTDIR/.zshrc")" 'export KEEP_ZSH=1'
    printf '\nboth\n\n' | "$repo/install.sh"
    source "$HOME/.bashrc"
    cd "$repo"
    sg a
    assert_equal "$PWD" "$HOME"
}

@test "Zsh can confirm removal of data with a different ZDOTDIR" {
    command -v zsh >/dev/null || skip "Zsh required"
    run env -u ZDOTDIR zsh -fc '
        source "$HOME/zsh settings/.zshrc" || exit 1
        shunpo uninstall || exit 1
        (( ! ${+functions[sg]} && ! ${+functions[shunpo]} ))
    ' <<<$'y\ny'
    assert_success
    assert_output --partial 'Delete your bookmarks and configuration? [y/N]'
    refute [ -e "$config" ]
    refute [ -e "$bookmarks" ]
    refute [ -e "$install_dir" ]
    assert_equal "$(cat "$ZDOTDIR/.zshrc")" 'export KEEP_ZSH=1'
    assert_equal "$(cat "$HOME/.bashrc")" 'export KEEP_BASH=1'
}

@test "Enter at the deletion prompt keeps both files and reports their paths" {
    run shunpo uninstall <<<$'y\n'
    assert_success
    assert cmp saved-config "$config"
    assert cmp saved-bookmarks "$bookmarks"
    assert_output --partial "$config"
    assert_output --partial "$bookmarks"
    refute [ -e "$install_dir" ]
}

@test "declining uninstall, missing input and extra arguments remove nothing" {
    cp "$HOME/.bashrc" before-bash
    cp "$ZDOTDIR/.zshrc" before-zsh
    for answers in '' n no $'invalid\nn'; do
        run shunpo uninstall <<<"$answers"
        assert_failure
        assert_output --partial 'cancelled'
        refute_output --partial 'Delete your bookmarks'
    done
    run shunpo uninstall </dev/null
    assert_failure
    run shunpo uninstall <<<y
    assert_failure
    assert_output --partial 'cancelled'
    run shunpo uninstall extra <<<$'n\ny'
    assert_failure
    assert_output --partial 'Usage'
    assert cmp before-bash "$HOME/.bashrc"
    assert cmp before-zsh "$ZDOTDIR/.zshrc"
    assert cmp saved-bookmarks "$bookmarks"
    assert cmp saved-config "$config"
    assert [ -x "$install_dir/scripts/confirm_uninstall.sh" ]
}

@test "a stale shell cannot remove the active installation" {
    printf '%s\nboth\n\n' "$HOME/new" | "$repo/install.sh"
    run shunpo uninstall <<<$'n\ny'
    assert_failure
    assert_output --partial 'cannot verify'
    assert [ -f "$HOME/new/shunpo_cmd" ]
    assert cmp saved-bookmarks "$bookmarks"
    assert cmp saved-config "$config"
}

@test "installing into the checkout and uninstalling preserves the setup scripts" {
    local checkout="$HOME/checkout"
    mkdir "$checkout"
    cp -R "$repo/src" "$repo/scripts" "$repo/install.sh" "$repo/uninstall.sh" "$checkout/"
    cd "$checkout"
    printf '.\nboth\nn\n' | ./install.sh
    source "$HOME/.bashrc"
    assert_equal "$SHUNPO_DIR" "$checkout"
    run shunpo uninstall <<<$'y\nn'
    assert_success
    refute [ -e "$checkout/shunpo_cmd" ]
    assert diff -r "$repo/scripts" "$checkout/scripts"
}

@test "shells opened before the upgrade can use the new uninstaller" {
    # The previous shell function forwards every argument to the installed guide.
    local shell wrapper='shunpo() { "$SHUNPO_DIR/scripts/help.sh" "$@"; }; shunpo uninstall'
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -c "$wrapper" <<<n
        assert_failure
        assert_output --partial 'Uninstall cancelled.'
        assert [ -f "$install_dir/shunpo_cmd" ]
    done
    run /bin/bash -c "$wrapper" <<<$'y\nn'
    assert_success
    assert_output --partial "$bookmarks"
    assert cmp saved-bookmarks "$bookmarks"
    assert cmp saved-config "$config"
    refute [ -e "$install_dir/shunpo_cmd" ]
}

@test "a custom destination cannot overwrite an unrelated file or change the active installation" {
    mkdir -p other/scripts
    printf 'not Shunpo\n' >other/scripts/VERSION
    cp "$HOME/.bashrc" before
    run "$repo/install.sh" <<<$'other\nboth\nn'
    assert_failure
    assert_output --partial "refusing to overwrite"
    assert_equal "$(cat other/scripts/VERSION)" "not Shunpo"
    refute [ -e other/scripts/functions.sh ]
    assert cmp "$HOME/.bashrc" before
    assert_equal "$(head -n 1 "$XDG_DATA_HOME/shunpo/.install_dir")" "$install_dir"
}

@test "legacy installs leave unrelated scripts and VERSION files alone" {
    cd "$install_dir/scripts"
    rm configure_fzf.sh help.sh prompt.sh shell_setup.sh confirm_uninstall.sh
    printf 'other project\n' >VERSION
    printf 'other prompt\n' >prompt.sh
    printf 'other help\n' >help.sh
    cd "$HOME"
    run "$repo/install.sh" <<<$'\nboth\nn'
    assert_failure
    assert_output --partial "refusing to overwrite"
    "$repo/uninstall.sh"
    assert_equal "$(cat "$install_dir/scripts/VERSION")" 'other project'
    assert_equal "$(cat "$install_dir/scripts/prompt.sh")" 'other prompt'
    assert_equal "$(cat "$install_dir/scripts/help.sh")" 'other help'
}
