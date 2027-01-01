#!/usr/bin/env bash

setup_env() {
    SHUNPO_TEST_DIR="$(realpath "$BATS_TEST_TMPDIR")/shunpo_test"
    export SHELL=/bin/bash TERM=xterm-256color
    unset ZDOTDIR SHUNPO_DIR
    export HOME="$SHUNPO_TEST_DIR/home"
    export XDG_DATA_HOME="$HOME/.local/share" XDG_CONFIG_HOME="$HOME/.config"
    mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
}

make_directories() {
    # Make directory structure.
    local depth=4
    local width=3
    for i in $(seq 1 $depth); do
        if [[ $1 -eq 1 ]]; then
            run sb >/dev/null
        fi
        mkdir -p "$i"
        if [[ $i -ne 1 ]]; then
            for j in $(seq 1 $width); do
                mkdir -p "$i.$j"
            done
        fi
        cd "$i"
    done
}

get_num_bookmarks() {
    SHUNPO_BOOKMARKS_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/shunpo/.shunpo_bookmarks"
    echo $(wc -l <"$SHUNPO_BOOKMARKS_FILE" | tr -d '[:space:]')
}
