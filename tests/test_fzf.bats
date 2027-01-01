#!/usr/bin/env bats

load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    HOME="$(realpath "$BATS_TEST_TMPDIR")/home"
    export HOME TERM=xterm-256color SHELL=/bin/bash
    export XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config"
    unset ZDOTDIR SHUNPO_DIR
    export PATH="$HOME/bin:$PATH"
    config="$XDG_CONFIG_HOME/shunpo/config"
    bookmarks="$XDG_DATA_HOME/shunpo/.shunpo_bookmarks"
    mkdir -p "$HOME/bin" "$HOME/first" "$HOME/second child"
    # Fail if Shunpo ever attempts to open the interactive fzf interface.
    cat >"$HOME/bin/fzf" <<'PICKER'
#!/usr/bin/env bash
printf '%s %s\n' "$0" "$1" >>"$HOME/calls"
case "$1" in
    --version) echo '0.60.0 (test)' ;;
    --filter=shunpo-probe) [[ $2 == -i ]] && grep -Fx shunpo-probe ;;
    --filter=*)
        [[ $2 == -i ]] || exit 2
        [[ -z $FZF_DEFAULT_OPTS && -z $FZF_DEFAULT_OPTS_FILE ]] || exit 2
        cat >"$HOME/candidates"
        case "${1#*=}" in
            ranked) cat "$HOME/ranked" ;;
            invalid) echo "$HOME/not a bookmark" ;;
            changed)
                # Simulate another shell removing the first row during search.
                printf '%s\n' "$HOME/second child" >"$XDG_DATA_HOME/shunpo/.shunpo_bookmarks"
                printf '%s\n' "$HOME/first"
                ;;
            error) exit 2 ;;
            *)
                if [[ $3 == --delimiter=/ && $4 == --nth=-1 ]]; then
                    awk -F/ -v q="${1#*=}" 'index(tolower($NF), tolower(q)) {print; found=1} END {exit !found}' "$HOME/candidates"
                else
                    grep -Fi -- "${1#*=}" "$HOME/candidates"
                fi
                ;;
        esac
        ;;
    *) echo "Unexpected interactive fzf invocation" >&2; exit 2 ;;
esac
PICKER
    chmod +x "$HOME/bin/fzf"
}

enable_search() {
    printf '\nboth\n' | ./install.sh
    source "$HOME/.bashrc"
    printf '%s\n' "$HOME/first" "$HOME/second child" >"$bookmarks"
}

@test "install and help detect fzf without prompting, running it or saving its path" {
    run ./install.sh <<<$'\nboth'
    assert_success
    refute_output --partial 'fzf'
    source "$HOME/.bashrc"
    run shunpo
    assert_success
    assert_output --partial "enabled ($HOME/bin/fzf)"
    refute grep -q '^SHUNPO_FZF_PATH=' "$config"
    refute [ -e "$HOME/calls" ]
}

@test "automatic detection tracks PATH changes without reinstalling or reloading the shell" {
    without_fzf
    enable_search
    cp "$config" "$HOME/before"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -ec '
            source "$SHUNPO_DIR/shunpo_cmd"
            export PATH="$HOME/tools"
            [[ $(shunpo) == *"not installed"* ]]
            if sg -f; then exit 1; fi
            export PATH="$HOME/bin:$PATH"
            [[ $(shunpo) == *"enabled ($HOME/bin/fzf)"* ]]
            sg -f <<<second
            [[ $PWD == "$HOME/second child" ]]
            export PATH="$HOME/tools"
            [[ $(shunpo) == *"not installed"* ]]
            sg <<</a
            [[ $PWD == "$HOME/first" ]]
        '
        assert_success
        assert_output --partial 'fzf not found'
        assert cmp "$config" "$HOME/before"
    done
}

@test "auto detection ignores relative PATH entries and non-executable files" {
    without_fzf
    enable_search
    cd "$HOME"
    touch "$HOME/tools/fzf"
    PATH=":.:bin:$HOME/tools" run shunpo
    assert_success
    assert_output --partial 'fzf               not installed'
    PATH="bin:$HOME/tools:$HOME/bin" run shunpo
    assert_success
    assert_output --partial "enabled ($HOME/bin/fzf)"
    refute [ -e "$HOME/calls" ]
}

@test "shunpo fzf enables search immediately and disables it from outside the checkout" {
    printf '\nboth\n' | ./install.sh
    printf 'SHUNPO_SELECTION_KEYS="0123456789"\n' >>"$config"
    printf 'SHUNPO_FZF_PATH=""\n' >>"$config"
    cp "$config" "$HOME/before"
    printf '%s\n' "$HOME/first" "$HOME/second child" >"$bookmarks"
    cd "$HOME"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -c '
            source "$HOME/$1" &&
            shunpo fzf <<<y && shunpo &&
            sg && [[ $PWD == "$HOME/second child" ]] &&
            shunpo fzf <<<y && sg 0 && [[ $PWD == "$HOME/first" ]]
        ' shunpo ".${shell##*/}rc" <<<"/second"
        assert_success
        assert_output --partial "enabled ($HOME/bin/fzf)"
        assert_output --partial '  /                 Fuzzy search (-f)'
        assert_output --partial 'fzf search disabled.'
        assert cmp "$HOME/before" "$config"
    done
}

@test "shunpo fzf leaves settings untouched on cancellation and verifies replacement paths" {
    printf '\nboth\n' | ./install.sh
    source "$HOME/.bashrc"
    printf '%s\n' 'touch "$HOME/config-ran"' >>"$config"
    printf 'SHUNPO_FZF_PATH=""\n' >>"$config"
    cp "$config" "$HOME/before"
    run shunpo fzf extra <<<y
    assert_failure
    shunpo fzf </dev/null
    for answer in '' n; do
        run shunpo fzf <<<"$answer"$'\ny'
        assert_success
        assert_output 'Enable fzf search? [y/N] '
    done
    shunpo fzf --path <<<""
    assert cmp "$HOME/before" "$config"
    refute [ -e "$HOME/calls" ]
    shunpo fzf <<<y
    cp "$config" "$HOME/enabled"
    cp "$HOME/calls" "$HOME/before-decline"
    for answer in '' n; do
        run shunpo fzf <<<"$answer"$'\ny'
        assert_success
        assert_output 'Disable fzf search? [y/N] '
    done
    assert cmp "$HOME/before-decline" "$HOME/calls"
    assert cmp "$HOME/enabled" "$config"
    shunpo fzf --path <<<$'/missing\n'
    assert cmp "$HOME/enabled" "$config"
    cp "$HOME/bin/fzf" "$HOME/my picker"
    run shunpo fzf --path <<<'~/my picker'
    assert_success
    refute_output --partial "Use $HOME/bin/fzf?"
    assert grep -Fx "$HOME/my picker --filter=shunpo-probe" "$HOME/calls"
    assert_equal "$(grep -c '^SHUNPO_FZF_PATH=' "$config")" 1
    run shunpo fzf <<<y
    assert_success
    assert_output 'Disable fzf search? [y/N] fzf search disabled.'
    assert cmp "$HOME/before" "$config"
    refute [ -e "$HOME/config-ran" ]
}

@test "shunpo fzf accepts a custom path without fzf on PATH or an existing configuration" {
    without_fzf
    printf '\nboth\n' | ./install.sh
    source "$HOME/.bashrc"
    export XDG_CONFIG_HOME="$HOME/new config"
    PATH="$HOME/tools" shunpo fzf <<<$'y\n'"$HOME/bin/fzf"
    run shunpo
    assert_success
    assert_output --partial "enabled ($HOME/bin/fzf)"
}

@test "explicit disable survives reinstall and re-enabling returns to automatic detection" {
    enable_search
    printf 'SHUNPO_ASCII_HEADERS=1\n' >>"$config"
    cp "$config" "$HOME/original"
    shunpo fzf <<<y
    cp "$config" "$HOME/disabled"
    run ./install.sh <<<$'\nboth'
    assert_success
    refute_output --partial 'fzf'
    assert cmp "$config" "$HOME/disabled"
    run shunpo
    assert_output --partial 'fzf               disabled'
    refute [ -e "$HOME/calls" ]
    shunpo fzf <<<y
    assert grep -Fx "$HOME/bin/fzf --version" "$HOME/calls"
    assert grep -Fx "$HOME/bin/fzf --filter=shunpo-probe" "$HOME/calls"
    assert cmp "$config" "$HOME/original"
}

@test "custom path is quoted literally and failed checks can be retried" {
    custom="$HOME/bin/my picker \$(touch SHOULD_NOT_RUN)"
    cp "$HOME/bin/fzf" "$custom"
    printf '#!/bin/sh\necho 0.60.0\n' >"$HOME/bad"
    chmod +x "$HOME/bad"
    enable_search
    run shunpo fzf --path <<EOF_INPUT
$HOME/missing
$HOME/bad
$custom
EOF_INPUT
    assert_success
    assert_output --partial "Could not verify fzf at $HOME/missing"
    assert_output --partial "Could not verify fzf at $HOME/bad"
    refute grep -Fq "$HOME/bin/fzf " "$HOME/calls"
    cd "$HOME"
    source "$config"
    assert_equal "$SHUNPO_FZF_PATH" "$custom"
    refute [ -e SHOULD_NOT_RUN ]
}

# Exclude both the test picker and any real fzf installed on the host.
without_fzf() {
    local tool
    mkdir "$HOME/tools"
    for tool in bash dirname mkdir rmdir install grep awk cat touch mktemp cmp rm mv wc realpath tput find sort; do
        ln -s "$(type -P "$tool")" "$HOME/tools/$tool"
    done
}

@test "a custom executable works when fzf is absent from PATH" {
    without_fzf
    mv "$HOME/bin/fzf" "$HOME/picker"
    PATH="$HOME/tools" /bin/bash install.sh <<<$'\nbash'
    source "$HOME/.bashrc"
    PATH="$HOME/tools" shunpo fzf --path <<<'~/picker'
    cp "$config" "$HOME/before"
    PATH="$HOME/tools" /bin/bash install.sh <<<$'\nbash'
    assert cmp "$config" "$HOME/before"
    source "$config"
    assert_equal "$SHUNPO_FZF_PATH" "$HOME/picker"
}

@test "without fzf, users can skip setup and run every command in Bash and Zsh" {
    without_fzf
    run env PATH="$HOME/tools" ./install.sh <<<$'\nboth\n\n'
    assert_success
    assert_output --partial 'Install fzf to enable optional fuzzy search.'
    refute_output --partial 'fzf path (Enter to skip)'
    refute_output --partial 'not found'
    refute grep -q '^SHUNPO_FZF_PATH=' "$config"
    mkdir "$HOME/first/child"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run env PATH="$HOME/tools" "$(type -P "$shell")" -c '
            command -v fzf && exit 1
            source "$HOME/$1" &&
            shunpo &&
            cd "$HOME/first" && sb &&
            cd "$HOME/second child" && sb && sl &&
            sg && [[ $PWD == "$HOME/first" ]] &&
            sd && [[ $PWD == "$HOME/first/child" ]] &&
            sj && [[ $PWD == "$HOME/first" ]] &&
            sr && sg a && [[ $PWD == "$HOME/second child" ]] && sc
        ' shunpo ".${shell##*/}rc" <<<$'//a//a//a/\n//s//a'
        assert_success
        assert_output --partial 'fzf               not installed'
        refute_output --partial 'Search>'
        refute_output --partial 'not found'
        refute_output --partial 'Shunpo:'
        refute [ -e "$bookmarks" ]
    done
}

check_search_failure() {
    local message="$1" shell cmd flag input flags=(-f)
    [[ $message == 'fzf search failed' ]] && flags+=('')
    cp "$bookmarks" "$HOME/before"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        for cmd in sg sr sj sd; do
            for flag in "${flags[@]}"; do
                input=""
                [[ -n $flag ]] || input+=/
                run "$shell" -c '
                    source "$SHUNPO_DIR/shunpo_cmd" || exit 1
                    cd "$HOME" || exit 1
                    "$@" && exit 1
                    [[ $PWD == "$HOME" ]]
                ' shunpo "$cmd" "$flag" <<<"${input}error"
                assert_success
                assert_output --partial "$message"
                if [[ $message == 'fzf search is disabled' ]]; then
                    assert_output --partial 'shunpo fzf'
                else
                    assert_output --partial 'shunpo fzf --path'
                fi
                # A cursor restore and erase after the diagnostic would hide it.
                [[ ${output##*"$message"} != *"$(tput ed)"* ]]
                if [[ -z $flag || $message == 'fzf search failed' ]]; then
                    assert_output --partial "$(tput cnorm)"
                fi
                assert cmp "$bookmarks" "$HOME/before"
            done
        done
    done
}

@test "disabled search explains -f, ignores slash on later pages and respects a custom slash key" {
    printf '\nboth\n' | ./install.sh
    source "$HOME/.bashrc"
    printf '%s\n' "$HOME/first" >"$bookmarks"
    shunpo fzf <<<y
    check_search_failure 'fzf search is disabled'
    for i in {2..11}; do
        mkdir "$HOME/item $i"
        printf '%s\n' "$HOME/item $i" >>"$bookmarks"
    done
    sg <<<"n//a"
    assert_equal "$PWD" "$HOME/item 11"
    printf 'SHUNPO_SELECTION_KEYS="/123456789"\n' >>"$config"
    sg <<<"/"
    assert_equal "$PWD" "$HOME/first"
    refute [ -e "$HOME/calls" ]
}

@test "a removed fzf does not break normal navigation or select a fallback binary" {
    enable_search
    shunpo fzf --path <<<"$HOME/bin/fzf"
    mkdir "$HOME/other"
    mv "$HOME/bin/fzf" "$HOME/other/fzf"
    export PATH="$HOME/other:$PATH"
    cp "$HOME/calls" "$HOME/install-calls"
    check_search_failure 'cannot run fzf'
    sg <<<"/s"
    assert_equal "$PWD" "$HOME/second child"
    assert cmp "$HOME/calls" "$HOME/install-calls"
}

@test "filter failures stay visible and leave directories and bookmarks untouched" {
    enable_search
    check_search_failure 'fzf search failed'
}

@test "sg -f and sr -f select exact bookmarks in Bash and Zsh" {
    enable_search
    export FZF_DEFAULT_OPTS=--multi FZF_DEFAULT_OPTS_FILE="$HOME/unrelated"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        printf '%s\n' "$HOME/first" "$HOME/second child" >"$bookmarks"
        run "$shell" -c 'source "$SHUNPO_DIR/shunpo_cmd" && sg -f && [[ $PWD == "$HOME/second child" ]] && sr -f' <<<"second child"$'\n'"second"
        assert_success
        assert_output --partial $'\033[38;5;208mSearch>\033[0m'
        assert_output --partial $'\033[2m\033[38;5;245mtab to cycle\033[0m'
        refute_output --partial 'Shift+'
        refute_output --partial $'\033[38;5;208ma\033[0m] '
        assert_output --partial $'\033[1m\033[37m~/first\033[0m'
        assert_output --partial $'\033[38;5;245m~/second child\033[0m'
        refute_output --partial '<< Enter'
        refute_output --partial $'\033[7m'
        refute_output --partial $'\033[36m> \033[0m'
        assert_output --partial 'Shunpo'
        refute_output --partial 'Unexpected interactive'
        assert_equal "$(cat "$bookmarks")" "$HOME/first"
    done
}

@test "search shows the cursor after the query while typing" {
    enable_search
    local prompt show hide
    prompt="$(tput rc)"$'\n\033[38;5;208mSearch>\033[0m '
    show=$(tput cnorm)
    hide=$(tput civis)
    run sg <<<"/x"$'\177second'
    assert_success
    assert_output --partial "${prompt}${show}${hide}"
    assert_output --partial "${prompt}x${show}${hide}"
    assert_output --partial "$HOME/second child"
}

@test "slash searches all pages and Escape exits even from a later page" {
    enable_search
    for i in {1..9}; do
        mkdir "$HOME/dir $i"
        printf '%s\n' "$HOME/dir $i" >>"$bookmarks"
    done
    sg <<<"/dir 9"
    assert_equal "$PWD" "$HOME/dir 9"
    assert cmp "$bookmarks" "$HOME/candidates"
    cd "$HOME"
    run sg <<<"n/first"$'\033'a
    assert_failure
    assert_output --partial '[2 / 2]'
    output="${output##*Search>}"
    refute_output --partial '[2 / 2]'
    sr <<<"/dir 9"
    assert_equal "$(tail -n 1 "$bookmarks")" "$HOME/dir 8"
}

@test "Escape cancels search in both shells without changing directories or bookmarks" {
    enable_search
    cp "$bookmarks" "$HOME/before"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        for cmd in sg sr; do
            for flag in '' -f; do
                prefix=/
                [[ $flag == -f ]] && prefix=''
                run "$shell" -c '
                    source "$SHUNPO_DIR/shunpo_cmd" || exit 1
                    initial=$PWD
                    "$@" && exit 1
                    [[ $PWD == "$initial" ]]
                ' shunpo "$cmd" "$flag" <<<"${prefix}second"$'\033'a
                assert_success
                assert_output --partial 'Search>'
                assert cmp "$bookmarks" "$HOME/before"
            done
        done
    done
}

@test "a standalone Escape on a terminal exits promptly and restores input mode" {
    command -v python3 >/dev/null || skip "python3 is needed for a pseudo-terminal"
    enable_search
    python3 - <<'PY'
import os, subprocess, termios, time

master, slave = os.openpty()
before = termios.tcgetattr(slave)
script = '''
source "$SHUNPO_DIR/scripts/colors.sh"
source "$SHUNPO_DIR/scripts/functions.sh"
shunpo_search_paths Go "" 10 "$HOME/first"
'''
with subprocess.Popen(["/bin/bash", "-c", script], stdin=slave, stdout=subprocess.PIPE) as proc:
    try:
        assert b"Search>" in proc.stdout.readline() + proc.stdout.readline()
        # The prompt is printed just before read switches to single-key input.
        deadline = time.monotonic() + 2
        while termios.tcgetattr(slave)[3] & termios.ICANON:
            assert time.monotonic() < deadline, "search did not start reading input"
            time.sleep(0.005)
        os.write(master, b"\x1b")
        assert proc.wait(timeout=0.75) == 0
        after = termios.tcgetattr(slave)
        flags = termios.ECHO | termios.ICANON
        assert before[3] & flags == after[3] & flags
        assert before[6] == after[6]
    finally:
        if proc.poll() is None:
            proc.kill()
        os.close(master)
        os.close(slave)
PY
}

@test "a custom slash selection key wins over the fuzzy shortcut" {
    enable_search
    printf 'SHUNPO_SELECTION_KEYS="/123456789"\n' >>"$config"
    sg <<<"/dir 9"
    assert_equal "$PWD" "$HOME/first"
    refute [ -e "$HOME/candidates" ]
}

@test "Enter visits or removes the top ranked bookmark in Bash and Zsh" {
    enable_search
    printf '%s\n' "$HOME/second child" "$HOME/first" >"$HOME/ranked"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        printf '%s\n' "$HOME/first" "$HOME/unrelated" "$HOME/second child" >"$bookmarks"
        run "$shell" -c 'source "$SHUNPO_DIR/shunpo_cmd" && sg -f && [[ $PWD == "$HOME/second child" ]] && sr' <<<"ranked"$'\n'"/ranked"
        assert_success
        assert_output --partial $'\033[1m\033[37m~/second child\033[0m'
        assert_equal "$(cat "$bookmarks")" "$(printf '%s\n' "$HOME/first" "$HOME/unrelated")"
    done
}

@test "search scrolls past ten matches and cycles in both directions" {
    enable_search
    for i in {1..11}; do
        mkdir "$HOME/match $i"
        printf '%s\n' "$HOME/match $i" >>"$bookmarks"
    done
    run sg -f <<<"match"
    assert_success
    # Ignore color changes between the query and the rest of the path.
    output=$(printf '%s\n' "$output" | sed $'s/\033\\[[0-9;]*m//g')
    assert_output --partial 'match 10'
    refute_output --partial 'match 11'
    refute_output --partial '[1 / 2]'
    sg -f <<<"match"$'\033[Z'
    assert_equal "$PWD" "$HOME/match 11"
    sg -f <<<"match"$'\033[Z\t'
    assert_equal "$PWD" "$HOME/match 1"
    sg -f <<<"match"$'\033[Z\033[A'
    assert_equal "$PWD" "$HOME/match 10"
    sg -f <<<"match 11"
    assert_equal "$PWD" "$HOME/match 11"
}

@test "arrows stop at the ends and Tab cycles without rerunning fzf in Bash and Zsh" {
    enable_search
    printf '%s\n' "$HOME/second child" "$HOME/first" >"$HOME/ranked"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        printf '%s\n' "$HOME/first" "$HOME/unrelated" "$HOME/second child" >"$bookmarks"
        : >"$HOME/calls"
        run "$shell" -c 'source "$SHUNPO_DIR/shunpo_cmd" && sg -f && [[ $PWD == "$HOME/first" ]] && sr -f' <<<"ranked"$'\033[A\033[B\033[B\n'"ranked"$'\t'
        assert_success
        assert_equal "$(grep -c -- '--filter=ranked' "$HOME/calls")" 2
        assert_equal "$(cat "$bookmarks")" "$(printf '%s\n' "$HOME/unrelated" "$HOME/second child")"
    done
}

@test "editing the query resets the selection and arrow keys can move back up" {
    enable_search
    sg -f <<<$'\033OB\033OA'
    assert_equal "$PWD" "$HOME/first"
    sg -f <<<$'\tsecond'
    assert_equal "$PWD" "$HOME/second child"
    sg -f <<<$'\t\t'
    assert_equal "$PWD" "$HOME/first"
}

@test "cycling and typing uppercase letters cannot remove a bookmark before Enter" {
    enable_search
    cp "$bookmarks" "$HOME/before"
    run sr -f <<<$'\tSecond\033'
    assert_failure
    assert grep -Fq -- '--filter=second' "$HOME/calls"
    assert cmp "$bookmarks" "$HOME/before"
    sg -f <<<"Second"
    assert_equal "$PWD" "$HOME/second child"
}

@test "Enter with an empty query selects the first path" {
    enable_search
    sg -f <<<""
    assert_equal "$PWD" "$HOME/first"
}

@test "search highlights separated letters on visible paths independently of selection" {
    enable_search
    source "$SHUNPO_DIR/scripts/colors.sh"
    source "$SHUNPO_DIR/scripts/functions.sh"
    local normal="$SHUNPO_GRAY" selected="$SHUNPO_BOLD$SHUNPO_WHITE" green="$SHUNPO_GREEN"
    run shunpo_format_search_results prj 2 path "$HOME/personal/Projects" "$HOME/Work/Projects"
    assert_success
    assert_equal "${lines[0]}" "   ${normal}~/personal/${green}Pr${normal}o${green}j${normal}ects${SHUNPO_RESET}"
    assert_equal "${lines[1]}" "${green}>>${SHUNPO_RESET} ${selected}~/Work/${green}Pr${selected}o${green}j${selected}ects${SHUNPO_RESET}"
}

@test "search highlights literal punctuation and multiple terms without modifying paths" {
    enable_search
    source "$SHUNPO_DIR/scripts/colors.sh"
    source "$SHUNPO_DIR/scripts/functions.sh"
    local selected="$SHUNPO_BOLD$SHUNPO_WHITE" green="$SHUNPO_GREEN"
    run shunpo_format_search_results 'v1. [x]' 1 path "$HOME/茶 [x]/V1.2"
    assert_success
    assert_equal "$output" "${green}>>${SHUNPO_RESET} ${selected}~/茶 ${green}[x]${selected}/${green}V1.${selected}2${SHUNPO_RESET}"
}

@test "search displays a lowercase query and preserves the selected path's case" {
    enable_search
    mkdir "$HOME/Project"
    printf '%s\n' "$HOME/Project" >>"$bookmarks"
    run sg -f <<<"PRoject"
    assert_success
    assert_output --partial $'Search>\033[0m project'
    assert_output --partial $'\033[1m\033[37m~/\033[38;5;43mProject\033[0m'
    assert_output --partial "$HOME/Project"
    assert grep -Fq -- '--filter=project' "$HOME/calls"
}

@test "digits and symbols filter with numeric menu keys" {
    enable_search
    printf 'SHUNPO_SELECTION_KEYS="0123456789"\n' >>"$config"
    mkdir "$HOME/v1! one" "$HOME/v1! two"
    printf '%s\n' "$HOME/v1! one" "$HOME/v1! two" >"$bookmarks"
    sg -f <<<"v1!"
    assert_equal "$PWD" "$HOME/v1! one"
    assert grep -Fq -- '--filter=v1!' "$HOME/calls"
}

@test "cancelled, unexpected, and unavailable fzf results cannot remove a bookmark" {
    enable_search
    cp "$bookmarks" "$HOME/before"
    for query in invalid error does-not-match $'first\033'; do
        run sr -f <<<"${query}"
        assert_failure
        assert cmp "$bookmarks" "$HOME/before"
    done
    shunpo fzf --path <<<"$HOME/bin/fzf"
    chmod -x "$HOME/bin/fzf"
    run sr -f
    assert_failure
    assert_output --partial 'cannot run fzf'
    assert cmp "$bookmarks" "$HOME/before"
    sg s
    assert_equal "$PWD" "$HOME/second child"
}

@test "removal fails safely if another shell replaced the selected row during search" {
    enable_search
    run sr -f <<<"changed"
    assert_failure
    assert_output --partial 'Nothing removed'
    assert_equal "$(cat "$bookmarks")" "$HOME/second child"
}

@test "Shunpo filters while typing and handles backspace and Ctrl-U" {
    enable_search
    run sg -f <<<$'nomatch\025fir\025seconx\177d'
    assert_success
    assert_output --partial 'No matches'
    assert_output --partial "$HOME/second child"
    assert grep -Fq -- '--filter=second' "$HOME/calls"
}

@test "Enter on an empty search result cannot remove a bookmark" {
    enable_search
    cp "$bookmarks" "$HOME/before"
    run sr -f <<<$'no-match\t\033[Z\033[A\033[B\n\033'
    assert_failure
    assert_output --partial 'No matches'
    assert cmp "$bookmarks" "$HOME/before"
}

@test "sj and sd search directory names directly and via slash in Bash and Zsh" {
    enable_search
    mkdir -p "$HOME/Work Space/Nested/first" "$HOME/Work Space/second"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        for flag in '' -f; do
            prefix=/
            [[ $flag == -f ]] && prefix=''
            run "$shell" -c '
                source "$SHUNPO_DIR/shunpo_cmd" || exit 1
                cd "$HOME/Work Space/Nested/first" || exit 1
                sj "$1" && [[ $PWD == "$HOME/Work Space" ]] || exit 1
                sd "$1" && [[ $PWD == "$HOME/Work Space/second" ]]
            ' shunpo "$flag" <<<"${prefix}work"$'\n'"${prefix}second"
            assert_success
            assert_output --partial $'\033[38;5;43m>>\033[0m \033[1m\033[37m~/\033[38;5;43mWork\033[1m\033[37m Space\033[0m'
            assert_output --partial 'Search>'
            assert_output --partial "$HOME/Work Space/second"
            refute_output --partial '<< Enter'
        done
    done
}

@test "Dive searches across pages at the current level and supports cycling" {
    enable_search
    mkdir -p "$HOME/tree/branch"
    for i in {10..21}; do
        mkdir "$HOME/tree/branch/child $i"
    done
    cd "$HOME/tree"
    sd <<<"a/child"$'\033[Z'
    assert_equal "$PWD" "$HOME/tree/branch/child 21"
    cd "$HOME/tree/branch"
    sd -f <<<"child"$'\t'
    assert_equal "$PWD" "$HOME/tree/branch/child 11"
}

@test "Escape from Jump or Dive search leaves the original directory unchanged" {
    enable_search
    mkdir -p "$HOME/tree/branch/child"
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -c '
            source "$SHUNPO_DIR/shunpo_cmd" && cd "$HOME/tree" || exit 1
            sj -f <<<"$1" && exit 1
            sd <<<"a/child$1" && exit 1
            [[ $PWD == "$HOME/tree" ]]
        ' shunpo $'\033'
        assert_success
        assert_output --partial $'Search>\033[0m child'
    done
}

@test "Jump and Dive reject results outside the original directory list" {
    enable_search
    mkdir -p "$HOME/not a bookmark" "$HOME/tree/branch"
    cd "$HOME/tree"
    for cmd in sj sd; do
        run "$cmd" -f <<<"invalid"
        assert_failure
        refute_output --partial 'Changed to:'
    done
}

@test "disabled search and empty directory lists cannot navigate" {
    enable_search
    cd "$HOME/first"
    run sd -f <<<""
    assert_failure
    assert_output --partial 'No Child Directories'
    cd /
    run sj -f
    assert_failure
    assert_output --partial 'No Parent Directories'
    printf 'SHUNPO_FZF_PATH=""\n' >>"$config"
    for cmd in sj sd; do
        run "$cmd" -f
        assert_failure
        assert_output --partial 'disabled'
    done
}

@test "interrupting sr during search restores input mode and keeps the bookmarks" {
    command -v python3 >/dev/null || skip "python3 is needed for a pseudo-terminal"
    enable_search
    cp "$bookmarks" "$HOME/before"
    python3 - <<'PY'
import os, select, signal, subprocess, termios, time

master, slave = os.openpty()
before = termios.tcgetattr(slave)
script = os.environ["SHUNPO_DIR"] + "/scripts/remove_bookmark.sh"
with subprocess.Popen([script, "-f"], stdin=slave, stdout=subprocess.PIPE, stderr=subprocess.PIPE) as proc:
    try:
        deadline = time.monotonic() + 4
        output = b""
        while b"Search>" not in output:
            assert select.select([proc.stdout], [], [], 3)[0], "no search prompt"
            block = os.read(proc.stdout.fileno(), 4096)
            assert block, proc.stderr.read()
            output += block
        while termios.tcgetattr(slave)[3] & termios.ICANON:
            assert time.monotonic() < deadline
            time.sleep(0.005)
        proc.send_signal(signal.SIGINT)
        assert proc.wait(timeout=3) != 0
        flags = termios.ECHO | termios.ICANON
        assert before[3] & flags == termios.tcgetattr(slave)[3] & flags
    finally:
        if proc.poll() is None:
            proc.kill()
        os.close(master)
        os.close(slave)
PY
    assert cmp "$bookmarks" "$HOME/before"
}

@test "editing keys typed while fzf is filtering reach the search prompt" {
    command -v python3 >/dev/null || skip "python3 is needed for a pseudo-terminal"
    enable_search
    cat >"$HOME/bin/fzf" <<'PICKER'
#!/usr/bin/env bash
if [[ $1 == --filter=x ]]; then
    echo filtering >&2
    sleep 0.2
fi
grep -Fi -- "${1#*=}"
PICKER
    python3 - <<'PY'
import os, select, subprocess, termios, time

master, slave = os.openpty()
before = termios.tcgetattr(slave)
script = 'source "$SHUNPO_DIR/scripts/go_to_bookmark.sh" -f && [[ $PWD == "$HOME/first" ]]'
with subprocess.Popen(["/bin/bash", "-c", script], stdin=slave, stdout=subprocess.PIPE,
                      stderr=subprocess.PIPE) as proc:
    try:
        deadline = time.monotonic() + 3
        while termios.tcgetattr(slave)[3] & termios.ICANON:
            assert time.monotonic() < deadline
            time.sleep(0.005)
        os.write(master, b"x")
        assert select.select([proc.stderr], [], [], 3)[0]
        assert proc.stderr.readline() == b"filtering\n"
        os.write(master, b"\x15firsq\x7ft\n")
        output, error = proc.communicate(timeout=5)
        assert proc.returncode == 0, (output, error)
        flags = termios.ECHO | termios.ICANON
        assert termios.tcgetattr(slave)[3] & flags == before[3] & flags
    finally:
        if proc.poll() is None:
            proc.kill()
        os.close(master)
        os.close(slave)
PY
}

@test "sr -f keeps the first burst of input without waiting for a terminal reply" {
    command -v python3 >/dev/null || skip "python3 is needed for a pseudo-terminal"
    enable_search
    python3 - <<'PY'
import os, subprocess, termios, time

master, slave = os.openpty()
try:
    before = termios.tcgetattr(slave)
    script = os.environ["SHUNPO_DIR"] + "/scripts/remove_bookmark.sh"
    proc = subprocess.Popen([script, "-f"], stdin=slave, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        deadline = time.monotonic() + 3
        while termios.tcgetattr(slave)[3] & termios.ICANON:
            assert time.monotonic() < deadline
            time.sleep(0.005)
        os.write(master, b"second\n")
        output, error = proc.communicate(timeout=5)
        assert proc.returncode == 0, error
        assert b"\x1b[6n" not in output + error
        flags = termios.ECHO | termios.ICANON
        assert termios.tcgetattr(slave)[3] & flags == before[3] & flags
    finally:
        if proc.poll() is None:
            proc.kill()
            proc.wait()
finally:
    os.close(master)
    os.close(slave)
PY
    assert_equal "$(cat "$bookmarks")" "$HOME/first"
}

@test "UTF-8 queries and menu keys stay intact, including with the system Bash" {
    export LC_ALL=C.UTF-8
    enable_search
    mkdir "$HOME/東京"
    printf '%s\n' "$HOME/東京" >>"$bookmarks"
    printf 'SHUNPO_SELECTION_KEYS="as東fghjkl;"\n' >>"$config"
    sg <<<東
    assert_equal "$PWD" "$HOME/東京"
    cd "$HOME"
    sg -f <<<$'東山\177京'
    assert_equal "$PWD" "$HOME/東京"
    assert grep -Fq -- '--filter=東京' "$HOME/calls"
}
