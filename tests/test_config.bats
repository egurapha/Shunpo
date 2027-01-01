#!/usr/bin/env bats

load common.sh
load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    echo "Setting Up Test."
    setup_env
    printf '\n' | ./install.sh
    working_dir=$(pwd)
    source ${SHUNPO_TEST_DIR}/home/.bashrc
}

teardown() {
    echo "Shutting Down Test."
    cd "$working_dir"
    ./uninstall.sh <<<$'y\ny'
}

@test "Test Config File Created During Install." {
    # Check that config file was created.
    assert [ -f "${XDG_CONFIG_HOME}/shunpo/config" ]
}

@test "Test Config File Removed During Uninstall." {
    # Verify config exists before uninstall.
    assert [ -f "${XDG_CONFIG_HOME}/shunpo/config" ]

    # Run uninstall.
    cd "$working_dir"
    ./uninstall.sh <<<$'y\ny'

    # Verify config is removed.
    refute [ -f "${XDG_CONFIG_HOME}/shunpo/config" ]
    refute [ -d "${XDG_CONFIG_HOME}/shunpo" ]

    # Reinstall for teardown.
    printf '\n' | ./install.sh
    source ${SHUNPO_TEST_DIR}/home/.bashrc
}

@test "Test Default Selection Keys." {
    # Source functions to load config.
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh

    assert grep -Fx 'SHUNPO_SELECTION_KEYS="asdfghjkl;"' "$SHUNPO_CONFIG_FILE"
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"
}

@test "Reinstalling preserves numeric selection keys." {
    printf 'SHUNPO_SELECTION_KEYS="0123456789"\n' >"$XDG_CONFIG_HOME/shunpo/config"
    printf '\nbash\n' | ./install.sh
    source "$SHUNPO_DIR/scripts/functions.sh"
    assert_equal "$SHUNPO_SELECTION_KEYS" "0123456789"
}

@test "Home row keys select positions zero through nine by default." {
    source "$SHUNPO_DIR/scripts/functions.sh"
    assert_equal "$(shunpo_get_key_index a)" "0"
    assert_equal "$(shunpo_get_key_index g)" "4"
    assert_equal "$(shunpo_get_key_index ';')" "9"
    run shunpo_get_key_index 1
    assert_failure
}

@test "Custom keys use the configured order." {
    printf 'SHUNPO_SELECTION_KEYS="9876543210"\n' >"$XDG_CONFIG_HOME/shunpo/config"
    source "$SHUNPO_DIR/scripts/functions.sh"
    assert_equal "$(shunpo_get_key_index 9)" "0"
    assert_equal "$(shunpo_get_key_index 5)" "4"
    assert_equal "$(shunpo_get_key_index 0)" "9"
    run shunpo_get_key_index a
    assert_failure
}

@test "Direct shortcuts use configured keys in Bash and Zsh, including digits and punctuation" {
    local bookmarks="$XDG_DATA_HOME/shunpo/.shunpo_bookmarks"
    mkdir -p "$HOME/first" "$HOME/second/child"
    printf 'SHUNPO_SELECTION_KEYS="9;asdfghjk"\n' >"$XDG_CONFIG_HOME/shunpo/config"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        printf '%s\n' "$HOME/first" "$HOME/second/child" >"$bookmarks"
        run "$shell" -c '
            source "$SHUNPO_DIR/shunpo_cmd" || exit 1
            sg 9 && [[ $PWD == "$HOME/first" ]] || exit 1
            sg ";" && [[ $PWD == "$HOME/second/child" ]] || exit 1
            sj ";" && [[ $PWD == "$HOME/second" ]] || exit 1
            sr 9
        '
        assert_success
        assert_equal "$(cat "$bookmarks")" "$HOME/second/child"
    done
}

@test "Unassigned numbers cannot select or remove bookmarks or navigate to parents" {
    local bookmarks="$XDG_DATA_HOME/shunpo/.shunpo_bookmarks"
    printf '%s\n' "$HOME" "$HOME/.config" >"$bookmarks"
    cp "$bookmarks" "$HOME/before"
    for cmd in sg sr sj; do
        for arg in 0 1 10; do
            run "$cmd" "$arg"
            assert_failure
            assert_output --partial 'Invalid'
        done
    done
    assert cmp "$bookmarks" "$HOME/before"
}

@test "Test Validation: Wrong Length Falls Back to Defaults." {
    # Write invalid config (too short).
    echo 'SHUNPO_SELECTION_KEYS="abc"' >"${XDG_CONFIG_HOME}/shunpo/config"

    # Source functions (should show warning and use defaults).
    source ${SHUNPO_DIR}/scripts/colors.sh
    run source ${SHUNPO_DIR}/scripts/functions.sh

    # Re-source to get the variable.
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh

    # Should fall back to defaults.
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"
}

@test "Test Validation: Reserved Keys Fall Back to Defaults." {
    # Write invalid config (contains 'n').
    echo 'SHUNPO_SELECTION_KEYS="acdefghijn"' >"${XDG_CONFIG_HOME}/shunpo/config"

    # Source functions.
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh

    # Should fall back to defaults.
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"

    # Test with 'p'.
    echo 'SHUNPO_SELECTION_KEYS="acdefghijp"' >"${XDG_CONFIG_HOME}/shunpo/config"
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"

    # Test with 'b'.
    echo 'SHUNPO_SELECTION_KEYS="acdefghijb"' >"${XDG_CONFIG_HOME}/shunpo/config"
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"
}

@test "Test Validation: Duplicate Keys Fall Back to Defaults." {
    # Write invalid config (duplicate 'a').
    echo 'SHUNPO_SELECTION_KEYS="aacdefghij"' >"${XDG_CONFIG_HOME}/shunpo/config"

    # Source functions.
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh

    # Should fall back to defaults.
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"
}

@test "Test Empty Config File Uses Defaults." {
    # Write empty config.
    echo "" >"${XDG_CONFIG_HOME}/shunpo/config"

    # Source functions.
    source ${SHUNPO_DIR}/scripts/colors.sh
    source ${SHUNPO_DIR}/scripts/functions.sh

    # Should use defaults.
    assert_equal "$SHUNPO_SELECTION_KEYS" "asdfghjkl;"
}
