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
    ./uninstall.sh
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

    # Select the first child and press Enter, answering both cursor queries.
    sd <<<$'\033[1;1Ra\033[1;1R' >"$BATS_TEST_TMPDIR/menu"
    assert_equal "$PWD" "$BATS_TEST_TMPDIR/first child"
    assert grep -q "No Child Directories" "$BATS_TEST_TMPDIR/menu"
}

@test "sd handles logical paths through symlinks and skips multiline names" {
    local cursor=$'\033[1;1R'
    mkdir -p tree/child "tree/"$'aaa\nsecond'
    ln -s tree link
    cd link
    sd <<<"${cursor}a${cursor}b${cursor}a${cursor}"
    assert_equal "$PWD" "$SHUNPO_TEST_DIR/link/child"
}

@test "sd accepts rapid page changes and selects the right row on the last page" {
    local cursor=$'\033[1;1R' i
    mkdir pages
    cd pages
    for ((i = 0; i < 130; i++)); do
        mkdir "$(printf 'dir %03d' "$i")"
    done
    sd <<<"${cursor}npnnnnnnnnnnnn;${cursor}"
    assert_equal "$PWD" "$SHUNPO_TEST_DIR/pages/dir 129"
}
