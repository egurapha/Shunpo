#!/usr/bin/env bash
# Exercise the installed formula without loading the user's shell or Shunpo settings.
set -eu

prefix="$(brew --prefix "${1:-shunpo}")"
init="$prefix/share/shunpo/shunpo.sh"
if [[ ! -r $init ]]; then
    printf 'Missing Homebrew initialization file: %s\n' "$init" >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fzf_bin=$(type -P fzf || :)

for shell in bash zsh; do
    home="$work/$shell"
    mkdir -p "$home/parent/first project" "$home/parent/second"
    rc="$home/.${shell}rc"
    env -i HOME="$home" PATH="$PATH" "$prefix/bin/shunpo-setup" "$shell"
    cp "$rc" "$home/before"
    env -i HOME="$home" PATH="$PATH" "$prefix/bin/shunpo-setup" "$shell"
    cmp "$home/before" "$rc"
    # The shell under test expands the script's arguments and variables.
    # shellcheck disable=SC2016
    if ! env -i HOME="$home" PATH="$PATH" TERM=xterm-256color \
        XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" \
        "$shell" -ec '
        source "$1"
        shunpo --version
        if [[ -n $2 ]]; then
            [[ $(shunpo) == *"enabled ($2)"* ]]
        else
            [[ $(shunpo) == *"not installed"* ]]
        fi
        cd "$HOME/parent/first project"
        sb
        cd ../second
        sb
        sl <<<a
        sg a
        [[ $PWD -ef "$HOME/parent/first project" ]]
        sj s
        sd <<<s
        [[ $PWD -ef "$HOME/parent/second" ]]

        if [[ -n $2 ]]; then
            sg -f <<<frst
            [[ $PWD -ef "$HOME/parent/first project" ]]
            shunpo fzf <<<y
            [[ $(shunpo) == *disabled* ]]
            shunpo fzf <<<y
            [[ $(shunpo) == *"enabled ($2)"* ]]
        else
            sg <<</a
            [[ $PWD -ef "$HOME/parent/first project" ]]
        fi

        removal=$(shunpo uninstall)
        [[ $removal == *"brew uninstall shunpo"* && $removal == *"shunpo.sh"* ]]
        sr a
        sg a
        [[ $PWD -ef "$HOME/parent/second" ]]
        sc
        ' shunpo-test "$rc" "$fzf_bin" </dev/null >"$home/output" 2>&1; then
        cat "$home/output" >&2
        exit 1
    fi
    printf '%s passed\n' "$shell"
done

if [[ -z $fzf_bin ]]; then
    printf 'Skipped optional fuzzy search because fzf was unavailable.\n'
fi
