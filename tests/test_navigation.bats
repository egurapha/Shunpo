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
    source ${SHUNPO_DIR}/scripts/functions.sh
    cd ${SHUNPO_TEST_DIR}
}

teardown() {
    echo "Shutting Down Test."
    cd "$working_dir"
    ./uninstall.sh <<<$'y\ny'
}

@test "Test Jump to Parent." {
    # Set up directory structure.
    make_directories 1
    cd ${SHUNPO_TEST_DIR}/1/2/3/4.2

    # Check expected success and failures.
    run sj s >/dev/null && assert_success
    run sj -3 >/dev/null && assert_failure
    run sj "b" >/dev/null && assert_failure

    # Check that post-jump directories are correct.
    sj s >/dev/null
    assert_equal $(pwd) "${SHUNPO_TEST_DIR}/1/2/3"

    sg d >/dev/null
    assert_equal $(pwd) "${SHUNPO_TEST_DIR}/1/2"
}

@test "sd lists sorted child directories and recognizes an empty directory." {
    cd "$BATS_TEST_TMPDIR"
    mkdir "second" "first child"

    # Select the first child and press Enter.
    sd <<<a >"$BATS_TEST_TMPDIR/menu"
    assert_equal "$PWD" "$BATS_TEST_TMPDIR/first child"
    assert grep -q "No Child Directories" "$BATS_TEST_TMPDIR/menu"
}

@test "sd handles logical paths through symlinks and skips multiline names" {
    mkdir -p tree/child "tree/"$'aaa\nsecond'
    ln -s tree link
    cd link
    sd <<<"aba"
    assert_equal "$PWD" "$SHUNPO_TEST_DIR/link/child"
}

@test "sd accepts rapid page changes and selects the right row on the last page" {
    local i
    mkdir pages
    cd pages
    for ((i = 0; i < 130; i++)); do
        mkdir "$(printf 'dir %03d' "$i")"
    done
    sd <<<"npnnnnnnnnnnnn;"
    assert_equal "$PWD" "$SHUNPO_TEST_DIR/pages/dir 129"
}

@test "sj cannot jump to a different directory when a parent ends with a newline" {
    mkdir -p parent $'parent\n/child'
    cd $'parent\n/child'
    if sj s; then
        return 1
    fi
    assert_equal "$PWD" "$SHUNPO_TEST_DIR/"$'parent\n/child'
}
