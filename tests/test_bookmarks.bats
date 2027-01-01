#!/usr/bin/env bats

load common.sh
load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    echo "Setting Up Test."
    setup_env
    export LC_ALL=C.UTF-8 TERM=xterm-256color
    printf '\n' | ./install.sh
    working_dir=$(pwd)
    source ${SHUNPO_TEST_DIR}/home/.bashrc
    cd ${SHUNPO_TEST_DIR}
}

teardown() {
    echo "Shutting Down Test."
    cd "$working_dir"
    ./uninstall.sh <<<$'y\ny'
}

@test "Bash installation copies the scripts and defines all eight commands." {
    assert_equal "$SHUNPO_DIR" "$XDG_DATA_HOME/shunpo"
    assert [ -f "$SHUNPO_DIR/shunpo_cmd" ]
    assert [ -x "$SHUNPO_DIR/scripts/shell_setup.sh" ]
    assert [ -x "$SHUNPO_DIR/scripts/confirm_uninstall.sh" ]
    for script in "$working_dir"/src/*.sh; do
        assert cmp "$script" "$SHUNPO_DIR/scripts/${script##*/}"
        assert [ -x "$SHUNPO_DIR/scripts/${script##*/}" ]
    done
    for cmd in shunpo sb sg sr sl sc sj sd; do
        assert declare -F "$cmd"
    done
}

@test "Reinstalling restores executable scripts from outside the repository." {
    chmod a-x "$SHUNPO_DIR/scripts/navigate.sh"
    printf '\nbash\n\n' | "$working_dir/install.sh"
    assert [ -x "$SHUNPO_DIR/scripts/navigate.sh" ]
}

@test "sg fails if the bookmarked directory has been deleted." {
    printf '%s\n' "$HOME/missing" >"$SHUNPO_DIR/.shunpo_bookmarks"
    run sg a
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
    run sg f && assert_success
    sg f >/dev/null && echo $(pwd) #&& assert_success
    assert_equal $(pwd) "${SHUNPO_TEST_DIR}/1/2/3"

    run sg d && assert_success
    sg d >/dev/null && echo $(pwd) #&& assert_success
    assert_equal $(pwd) "${SHUNPO_TEST_DIR}/1/2"

    run sg k && assert_failure
    run sg "b" && assert_failure
}

@test "sg loads the bookmark menu in system Bash with POSIX mode enabled." {
    printf '%s\n' "$HOME" >"$SHUNPO_DIR/.shunpo_bookmarks"

    run /bin/bash --posix -O xpg_echo -c 'source "$SHUNPO_DIR/shunpo_cmd" && sg && [[ $PWD == "$HOME" ]]' <<<a
    assert_success
    refute_output --partial -- '-e '
    assert_output --partial $'\033[36mShunpo «Go»\033[0m'
    assert_output --partial $'a\033[0m] \033[1m\033[37m~\033[0m'
    assert_output --partial $'Changed to:\033[0m '"$HOME"
}

@test "Bookmark menus shorten only home paths and highlight the final component." {
    local file="$SHUNPO_DIR/.shunpo_bookmarks"
    printf '%s\n' "$HOME/Projects/work/My App" "$HOME-other/Projects/My App" / >"$file"
    run sl <<<a
    assert_success
    assert_output --partial 'Shunpo «Bookmarks»'
    assert_output --partial $'\033[38;5;245m~/Projects/work/\033[0m\033[1m\033[37mMy App\033[0m'
    assert_output --partial "$HOME-other/Projects/"
    assert_output --partial $'\033[1m\033[37m/\033[0m'
    refute_output --partial '[1 / 1]'

    run sr <<<a
    assert_success
    assert_output --partial 'Shunpo «Remove»'
    assert_output --partial $'Removed bookmark:\033[0m '"$HOME/Projects/work/My App"
    assert_equal "$(head -n 1 "$file")" "$HOME-other/Projects/My App"
}

@test "Headers fall back to single angle brackets for non-UTF-8 locales and ASCII settings." {
    printf '%s\n' "$HOME" >"$SHUNPO_DIR/.shunpo_bookmarks"
    run env LC_ALL=C "$SHUNPO_DIR/scripts/list_bookmarks.sh" <<<a
    assert_success
    assert_output --partial 'Shunpo <Bookmarks>'

    printf 'SHUNPO_ASCII_HEADERS=1\n' >>"$XDG_CONFIG_HOME/shunpo/config"
    run sg <<<a
    assert_success
    assert_output --partial 'Shunpo <Go>'
}

@test "Test Remove Bookmark." {
    # Set up directory structure.
    make_directories 1
    assert [ -f ${SHUNPO_DIR}/.shunpo_bookmarks ]

    # Store the last bookmark.
    bookmark3=$(sed -n 4p ${SHUNPO_DIR}/.shunpo_bookmarks)

    # Check failure handling.
    run sr -1 >/dev/null && assert_failure
    run sr ';' >/dev/null && assert_failure
    run sr "c" >/dev/null && assert_failure

    # Remove bookmarks and check counts.
    run sr s && assert_success
    num_bookmarks=$(get_num_bookmarks)
    assert_equal "$num_bookmarks" "3"

    run sr s && assert_success
    num_bookmarks=$(get_num_bookmarks)
    assert_equal "$num_bookmarks" "2"

    # Check shifting.
    bookmark1=$(sed -n 2p ${SHUNPO_DIR}/.shunpo_bookmarks)
    assert_equal "$bookmark3" "$bookmark1"

    # Remove until file is removed.
    run sr a && assert_success
    run sr a && assert_success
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

@test "bookmarks use literal paths and reject embedded line breaks" {
    local file="$SHUNPO_DIR/.shunpo_bookmarks" dir
    for dir in "a[1]" "a[1]" aXb a.b 'a\b' 'a|b'; do
        mkdir -p "$dir"
        (cd "$dir" && sb)
    done
    printf '%s\n' "$PWD/a[1]" "$PWD/aXb" "$PWD/a.b" "$PWD/a\b" "$PWD/a|b" >expected
    assert cmp expected "$file"
    mkdir $'new\nline'
    cd $'new\nline'
    run sb
    assert_failure
    assert cmp ../expected "$file"
    sr f
    refute grep -Fx "$SHUNPO_TEST_DIR/a\b" "$file"
    assert_equal "$(get_num_bookmarks)" 4
}

@test "a final bookmark without a newline can be visited, appended to and removed" {
    local file="$SHUNPO_DIR/.shunpo_bookmarks"
    printf '%s\n%s' "$HOME" "$PWD" >"$file"
    cd "$HOME"
    sg s
    assert_equal "$PWD" "$SHUNPO_TEST_DIR"
    mkdir third
    cd third
    sb
    assert_equal "$(get_num_bookmarks)" 3
    printf '%s\n%s' "$HOME" "$PWD" >"$file"
    sr s
    assert_equal "$(cat "$file")" "$HOME"
}

@test "unexpected arguments cannot clear, remove, add or navigate in either shell" {
    local file="$SHUNPO_DIR/.shunpo_bookmarks" shell
    printf '%s\n' "$HOME" >"$file"
    cp "$file" expected
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -c '
            source "$SHUNPO_DIR/shunpo_cmd" || exit 1
            original=$PWD
            for cmd in sg sr sj; do
                "$cmd" a extra && exit 1
            done
            for cmd in sc sb sl sd; do
                "$cmd" --help && exit 1
            done
            shunpo -h extra && exit 1
            [[ $PWD == "$original" ]]
        ' </dev/null
        assert_success
        assert cmp expected "$file"
    done
}

@test "navigation preserves Bash variables, interrupt traps and strict shell settings" {
    printf '%s\n' "$HOME" >"$SHUNPO_DIR/.shunpo_bookmarks"
    for shell in /bin/bash bash; do
        run "$shell" -uc '
            source "$SHUNPO_DIR/shunpo_cmd"
            i=777
            IFS=:
            trap "echo caller" INT
            original=$(trap -p INT)
            sg && [[ $PWD == "$HOME" ]] || exit 1
            sj s && [[ $i == 777 && $IFS == : && $(trap -p INT) == "$original" ]]
        ' <<<a
        assert_success
    done
}

@test "concurrent bookmark writers cannot silently overwrite a pending update" {
    local file="$SHUNPO_DIR/.shunpo_bookmarks"
    sb
    cp "$file" saved
    mkdir "$file.lock" other
    cd other
    run sb
    assert_failure
    run sr a
    assert_failure
    run sc
    assert_failure
    assert cmp "$file" ../saved
    rmdir "$file.lock"
    sb
    sr a
    assert_equal "$(cat "$file")" "$PWD"
    sc
    refute [ -e "$file.lock" ]
}
