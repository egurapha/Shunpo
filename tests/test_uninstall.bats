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
    assert_output --partial $'Shunpo uninstalled successfully!\n\nFiles kept\n  Bookmarks      '"$bookmarks"$'\n  Configuration  '"$config"
    refute_output --partial $'\033'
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
    assert_output --partial 'Shunpo uninstalled successfully!'
    refute_output --partial 'Files kept'
    refute [ -e "$config" ]
    refute [ -e "$bookmarks" ]
    refute [ -e "$install_dir" ]
    assert_equal "$(cat "$ZDOTDIR/.zshrc")" 'export KEEP_ZSH=1'
    assert_equal "$(cat "$HOME/.bashrc")" 'export KEEP_BASH=1'
}

@test "both uninstallers print the same prompts and retain files by default" {
    run "$repo/uninstall.sh" <<<$'y\n'
    assert_success
    local script_output="$output"
    assert cmp saved-config "$config"
    assert cmp saved-bookmarks "$bookmarks"
    refute [ -e "$install_dir" ]
    printf '%s\nboth\nn\n' "$install_dir" | "$repo/install.sh"
    source "$HOME/.bashrc"
    run shunpo uninstall <<<$'y\n'
    assert_success
    assert_equal "$output" "$script_output"
}

@test "repository uninstall requires explicit confirmation to delete data" {
    run "$repo/uninstall.sh" <<<$'y\ny'
    assert_success
    assert_output --partial 'Shunpo uninstalled successfully!'
    refute_output --partial 'Files kept'
    refute_output --partial $'\033'
    refute [ -e "$config" ]
    refute [ -e "$bookmarks" ]
    refute [ -e "$install_dir" ]
}

@test "repository uninstall cancels on Enter, no, incomplete input, or extra arguments" {
    local answers
    for answers in '' n y; do
        run "$repo/uninstall.sh" <<<"$answers"
        assert_failure
        assert_output --partial 'Uninstall cancelled.'
    done
    run "$repo/uninstall.sh" </dev/null
    assert_failure
    run "$repo/uninstall.sh" extra <<<$'y\ny'
    assert_failure
    assert_output --partial 'Usage'
    assert cmp saved-config "$config"
    assert cmp saved-bookmarks "$bookmarks"
    assert [ -f "$install_dir/shunpo_cmd" ]
    assert grep -q shunpo_cmd "$HOME/.bashrc"
    assert grep -q shunpo_cmd "$ZDOTDIR/.zshrc"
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

@test "moving Shunpo during either uninstall prompt protects the new installation and data" {
    command -v python3 >/dev/null || skip "python3 is needed to coordinate the two processes"
    python3 - "$repo" <<'PY'
import os, select, subprocess, sys
from pathlib import Path

repo = Path(sys.argv[1])
home = Path.home()
for i, command in enumerate(([repo / "uninstall.sh"], ["/bin/bash", "-c", 'source "$HOME/.bashrc"; shunpo uninstall'])):
    dest = home / ("moved " + str(i))
    with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as proc:
        try:
            # Wait for the second prompt before changing the active installation.
            proc.stdin.write(b"y\n")
            proc.stdin.flush()
            prompts = b""
            while prompts.count(b"[y/N]") < 2:
                assert select.select([proc.stderr], [], [], 5)[0], prompts
                block = os.read(proc.stderr.fileno(), 1024)
                assert block, prompts
                prompts += block
            subprocess.run([repo / "install.sh"], input=f"{dest}\nboth\nn\n".encode(), check=True, timeout=10)
            _, error = proc.communicate(b"y\n", timeout=5)
            assert proc.returncode != 0 and b"installation changed" in error, error
            assert (dest / "shunpo_cmd").is_file()
        finally:
            if proc.poll() is None:
                proc.kill()
PY
    assert cmp saved-bookmarks "$bookmarks"
    assert cmp saved-config "$config"
    assert_equal "$(head -n 1 "$XDG_DATA_HOME/shunpo/.install_dir")" "$HOME/moved 1"
    assert grep -q shunpo_cmd "$HOME/.bashrc"
    assert grep -q shunpo_cmd "$ZDOTDIR/.zshrc"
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
    "$repo/uninstall.sh" <<<$'y\ny'
    assert_equal "$(cat "$install_dir/scripts/VERSION")" 'other project'
    assert_equal "$(cat "$install_dir/scripts/prompt.sh")" 'other prompt'
    assert_equal "$(cat "$install_dir/scripts/help.sh")" 'other help'
}
