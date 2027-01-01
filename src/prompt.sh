#!/usr/bin/env bash

ask_yes_no() {
    local answer
    while true; do
        printf '%s [y/N] ' "$1" >&2
        # Distinguish a closed input stream from answering No.
        IFS= read -r answer || return 2
        case "$answer" in
            [Yy] | [Yy][Ee][Ss]) return 0 ;;
            '' | [Nn] | [Nn][Oo]) return 1 ;;
            *)
                [[ ${2:-} == --decline-on-invalid ]] && return 1
                printf 'Please answer y or n.\n' >&2
                ;;
        esac
    done
}
