#!/usr/bin/env bash

ask_yes_no() {
    local answer option choices='[y/N]' default_status=1 decline_on_invalid=no
    for option in "${@:2}"; do
        case "$option" in
            --default-yes)
                choices='[Y/n]'
                default_status=0
                ;;
            --decline-on-invalid) decline_on_invalid=yes ;;
        esac
    done
    while true; do
        printf '%s %s ' "$1" "$choices" >&2
        # Only an explicit Enter accepts the default, never EOF.
        IFS= read -r answer || return 2
        case "$answer" in
            '') return "$default_status" ;;
            [Yy] | [Yy][Ee][Ss]) return 0 ;;
            [Nn] | [Nn][Oo]) return 1 ;;
            *)
                [[ $decline_on_invalid == yes ]] && return 1
                printf 'Please answer y or n.\n' >&2
                ;;
        esac
    done
}
