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
    cd ${SHUNPO_TEST_DIR}
}

teardown() {
    echo "Shutting Down Test."
    cd "$working_dir"
    ./uninstall.sh
}

@test "Bash installation copies the scripts and defines all seven commands." {
    assert_equal "$SHUNPO_DIR" "$XDG_DATA_HOME/shunpo"
    assert [ -f "$SHUNPO_DIR/shunpo_cmd" ]
    for script in "$working_dir"/src/*.sh; do
        assert cmp "$script" "$SHUNPO_DIR/scripts/${script##*/}"
    done
    for cmd in sb sg sr sl sc sj sd; do
        assert declare -F "$cmd"
    done
}

@test "sg fails if the bookmarked directory has been deleted." {
    printf '%s\n' "$HOME/missing" >"$SHUNPO_DIR/.shunpo_bookmarks"
    run sg 0
    assert_failure
    assert_output --partial 'Directory does not exist'
}

@test "Test Add Bookmark." {
    # Set up directory structure.
    make_directories 1
    assert_success

    # Check if bookmarks are created.
    num_bookmarks=$(get_num_bookmarks)
    assert_equal "$num_bookmarks" "4"

    # Check if bookmark entry is correct.
    bookmark2=$(sed -n 3p ${SHUNPO_DIR}/.shunpo_bookmarks)
    expected_bookmark2="${SHUNPO_TEST_DIR}/1/2"
    assert_equal "$bookmark2" "$expected_bookmark2"
}

@test "Test Go To Bookmark." {
    # Set up directory structure.
    make_directories 1

    # Check sg behavior.
    run sg 3 && assert_success
    sg 3 >/dev/null && echo $(pwd) #&& assert_success
    assert_equal $(pwd) "${SHUNPO_TEST_DIR}/1/2/3"

    run sg 2 && assert_success
    sg 2 >/dev/null && echo $(pwd) #&& assert_success
    assert_equal $(pwd) "${SHUNPO_TEST_DIR}/1/2"

    run sg 7 && assert_failure
    run sg "b" && assert_failure
}

@test "sg loads the bookmark menu in system Bash with POSIX mode enabled." {
    printf '%s\n' "$HOME" >"$SHUNPO_DIR/.shunpo_bookmarks"

    # Supply the terminal cursor position, then select bookmark 0.
    run /bin/bash --posix -O xpg_echo -c 'source "$SHUNPO_DIR/shunpo_cmd" && sg && [[ $PWD == "$HOME" ]]' <<<$'\033[1;1R0'
    assert_success
    refute_output --partial -- '-e '
    assert_output --partial $'\033[36mShunpo <Go To Bookmark>\033[0m'
    assert_output --partial $'0\033[0m] '"$HOME"
}

@test "Test Remove Bookmark." {
    # Set up directory structure.
    make_directories 1
    assert [ -f ${SHUNPO_DIR}/.shunpo_bookmarks ]

    # Store the last bookmark.
    bookmark3=$(sed -n 4p ${SHUNPO_DIR}/.shunpo_bookmarks)

    # Check failure handling.
    run sr -1 >/dev/null && assert_failure
    run sr 9 >/dev/null && assert_failure
    run sr "c" >/dev/null && assert_failure

    # Remove bookmarks and check counts.
    run sr 1 && assert_success
    num_bookmarks=$(get_num_bookmarks)
    assert_equal "$num_bookmarks" "3"

    run sr 1 && assert_success
    num_bookmarks=$(get_num_bookmarks)
    assert_equal "$num_bookmarks" "2"

    # Check shifting.
    bookmark1=$(sed -n 2p ${SHUNPO_DIR}/.shunpo_bookmarks)
    assert_equal "$bookmark3" "$bookmark1"

    # Remove until file is removed.
    run sr 0 && assert_success
    run sr 0 && assert_success
    refute [ -f ${SHUNPO_DIR}/.shunpo_bookmarks ]
}

@test "Test Clear Bookmarks." {
    # Set up directory structure.
    make_directories 1

    # Check that the file exists
    assert [ -f ${SHUNPO_DIR}/.shunpo_bookmarks ]

    # Confirm that the file is removed after clearing.
    run sc && assert_success
    refute [ -f ${SHUNPO_DIR}/.shunpo_bookmarks ]
}
