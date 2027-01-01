#!/usr/bin/env bash

# Configuration Path.
SHUNPO_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo"
SHUNPO_CONFIG_FILE="$SHUNPO_CONFIG_DIR/config"

SHUNPO_TTY_STATE=""

# Menu defaults (can be overridden in config).
SHUNPO_ASCII_HEADERS=0
SHUNPO_FZF_PATH=auto

# Load and validate user configuration.
function shunpo_load_config() {
    local default_keys="asdfghjkl;"
    SHUNPO_SELECTION_KEYS="$default_keys"
    SHUNPO_KEY_ERROR=""
    if [ -f "$SHUNPO_CONFIG_FILE" ]; then
        local user_keys
        # Source the config to get SHUNPO_SELECTION_KEYS
        source "$SHUNPO_CONFIG_FILE"
        user_keys="$SHUNPO_SELECTION_KEYS"

        # Validate: exactly 10 characters
        if [ ${#user_keys} -ne 10 ]; then
            SHUNPO_KEY_ERROR="expected 10 keys"
            printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Warning: SHUNPO_SELECTION_KEYS must be exactly 10 characters. Using defaults.${SHUNPO_RESET}"
            SHUNPO_SELECTION_KEYS="$default_keys"
            return
        fi

        # Validate: no reserved keys (n, p, b)
        if [[ $user_keys == *n* ]] || [[ $user_keys == *p* ]] || [[ $user_keys == *b* ]]; then
            SHUNPO_KEY_ERROR="reserved key"
            printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Warning: SHUNPO_SELECTION_KEYS cannot contain 'n', 'p', or 'b'. Using defaults.${SHUNPO_RESET}"
            SHUNPO_SELECTION_KEYS="$default_keys"
            return
        fi

        # Validate: no duplicate characters
        local seen="" i
        for ((i = 0; i < ${#user_keys}; i++)); do
            local char="${user_keys:i:1}"
            if [[ $seen == *"$char"* ]]; then
                SHUNPO_KEY_ERROR="duplicate keys"
                printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Warning: SHUNPO_SELECTION_KEYS cannot contain duplicates. Using defaults.${SHUNPO_RESET}"
                SHUNPO_SELECTION_KEYS="$default_keys"
                return
            fi
            seen+="$char"
        done

        SHUNPO_SELECTION_KEYS="$user_keys"
    fi
}

# Get the index (0-9) for a given key, or return 1 if not found.
function shunpo_get_key_index() {
    local key="$1" i
    for ((i = 0; i < ${#SHUNPO_SELECTION_KEYS}; i++)); do
        if [[ ${SHUNPO_SELECTION_KEYS:i:1} == "$key" ]]; then
            echo "$i"
            return 0
        fi
    done
    return 1
}

# Load configuration on source.
shunpo_load_config

# Resolve the default for each command, without running fzf or saving its path.
# An explicit empty path disables search, even after a reinstall.
SHUNPO_FZF_MODE=custom
if [[ $SHUNPO_FZF_PATH == auto ]]; then
    SHUNPO_FZF_MODE=auto
    source "${BASH_SOURCE[0]%/*}/configure_fzf.sh"
    SHUNPO_FZF_PATH=$(shunpo_detect_fzf) || SHUNPO_FZF_PATH=''
    unset -f shunpo_detect_fzf
elif [[ -z $SHUNPO_FZF_PATH ]]; then
    SHUNPO_FZF_MODE=disabled
fi

# Default Bookmarks Path.
SHUNPO_BOOKMARKS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/shunpo"
SHUNPO_BOOKMARKS_FILE="$SHUNPO_BOOKMARKS_DIR/.shunpo_bookmarks"

# Serialize only writes. Never hold a lock while waiting for a menu selection.
# mkdir is atomic on both macOS and Linux, including systems without flock.
function shunpo_lock_bookmarks() {
    SHUNPO_BOOKMARK_LOCK="$SHUNPO_BOOKMARKS_FILE.lock"
    if ! mkdir -m 700 "$SHUNPO_BOOKMARK_LOCK" 2>/dev/null; then
        printf 'Shunpo: cannot lock bookmarks. Retry or check %s\n' "$SHUNPO_BOOKMARK_LOCK" >&2
        return 1
    fi
    trap 'rm -f "$SHUNPO_BOOKMARK_LOCK/updated"; rmdir "$SHUNPO_BOOKMARK_LOCK"' EXIT
}

function shunpo_utf8_headers() {
    local charset="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
    [[ $SHUNPO_ASCII_HEADERS != 1 && ${TERM:-dumb} != dumb && $charset =~ [Uu][Tt][Ff]-?8 ]]
}

function shunpo_print_header() {
    local title="${1:-Shunpo}"
    local label="<$title>"
    if shunpo_utf8_headers; then
        label="«${title}»"
    fi
    [[ -n ${1:-} ]] && label="Shunpo $label"
    printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_CYAN}${label}${SHUNPO_RESET}"
}

# Format only the display copy. Jump and Dive rows show just one directory.
function shunpo_print_path() {
    local path="$1" home="${HOME%/}"
    if [[ -n $home && $path == "$home" ]]; then
        path='~'
    elif [[ -n $home && $path == "$home/"* ]]; then
        path="~${path#"$home"}"
    fi

    if [[ $path != / && $path == */* ]]; then
        local prefix="${path%/*}/"
        if [[ ${2:-} == leaf ]]; then
            prefix=/
        fi
        printf '%s' "${SHUNPO_GRAY}${prefix}${SHUNPO_RESET}"
        path="${path##*/}"
    fi
    printf '%s' "${SHUNPO_BOLD}${SHUNPO_WHITE}${path}${SHUNPO_RESET}"
}

function shunpo_print_item() {
    printf '%s' "[${SHUNPO_BOLD}${SHUNPO_ORANGE}${SHUNPO_SELECTION_KEYS:$1:1}${SHUNPO_RESET}] "
    shunpo_print_path "$2" "${3:-}"
    printf '\n'
}

function shunpo_check_fzf() {
    if [[ $SHUNPO_FZF_MODE == auto && -z $SHUNPO_FZF_PATH ]]; then
        printf 'Shunpo: fzf not found. Install fzf or run "shunpo fzf --path".\n' >&2
        return 1
    fi
    if [[ $SHUNPO_FZF_MODE == disabled ]]; then
        printf 'Shunpo: fzf search is disabled. Run "shunpo fzf" to enable it.\n' >&2
        return 1
    fi
    if [[ $SHUNPO_FZF_PATH != /* || ! -f $SHUNPO_FZF_PATH || ! -x $SHUNPO_FZF_PATH ]]; then
        printf 'Shunpo: cannot run fzf at %s. Run "shunpo fzf --path" to configure it.\n' "$SHUNPO_FZF_PATH" >&2
        return 1
    fi
}

# fzf only ranks the supplied paths. Shunpo owns the terminal and keyboard.
function shunpo_filter_paths() {
    local query="$1" mode="$2" options=()
    shift 2
    # Match directory names without losing the full path returned by fzf.
    [[ $mode == leaf ]] && options=(--delimiter=/ --nth=-1)
    printf '%s\n' "$@" | FZF_DEFAULT_OPTS='' FZF_DEFAULT_OPTS_FILE='' \
        "$SHUNPO_FZF_PATH" --filter="$query" -i "${options[@]}"
}

function shunpo_interact_bookmarks() {
    local bookmarks=() bookmark i key_index
    unset shunpo_selected_dir shunpo_selected_bookmark_index
    while IFS= read -r bookmark || [[ -n $bookmark ]]; do
        bookmarks+=("$bookmark")
    done <"$SHUNPO_BOOKMARKS_FILE"

    if [[ ${#bookmarks[@]} -eq 0 ]]; then
        printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}No Bookmarks Found.${SHUNPO_RESET}"
        return 1
    fi

    if [[ ${2:-} == -f ]]; then
        shunpo_check_fzf || return 1
    elif [[ -n ${2:-} ]]; then
        if ! key_index=$(shunpo_get_key_index "$2"); then
            printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Invalid Bookmark Selection.${SHUNPO_RESET}"
            return 1
        fi
        ((key_index < ${#bookmarks[@]})) || return 2
        shunpo_selected_dir="${bookmarks[key_index]}"
        shunpo_selected_bookmark_index=$key_index
        return 0
    fi

    # The menu sets selection in this scope without parsing terminal output.
    local selection=''
    shunpo_path_menu "$1" "${2:-}" "${bookmarks[@]}" || return 1
    # A search rank is not a bookmark index. Validate against the original list.
    for ((i = 0; i < ${#bookmarks[@]}; i++)); do
        if [[ -n $selection && $selection == "${bookmarks[i]}" ]]; then
            shunpo_selected_dir="$selection"
            shunpo_selected_bookmark_index=$i
            return 0
        fi
    done
    return 1
}

# fzf --filter gives us ranked paths without character positions. Approximate
# the highlights on the visible rows only, leaving the original matches intact.
function shunpo_format_search_results() {
    local query="$1" selected="$2" mode="$3"
    shift 3
    printf '%s\n' "$@" | LC_ALL=C SHUNPO_QUERY="$query" awk \
        -v selected="$selected" -v mode="$mode" -v bold="$SHUNPO_BOLD" -v white="$SHUNPO_WHITE" \
        -v gray="$SHUNPO_GRAY" -v green="$SHUNPO_GREEN" -v reset="$SHUNPO_RESET" '
        # Prefer contiguous text. For gaps, find the end, then work backwards
        # so "prj" in "personal/Projects" marks the letters in "Projects".
        function mark(text, word,    i, j, pos, n) {
            n = length(word)
            if (!n) return
            pos = index(text, word)
            if (pos) {
                for (i = pos; i < pos + n; i++) hit[i] = 1
                return
            }
            # Never insert a color escape inside a multi-byte character.
            if (word ~ /[^ -~]/) return
            j = 1
            for (i = 1; i <= length(text) && j <= n; i++)
                if (substr(text, i, 1) == substr(word, j, 1)) j++
            if (j <= n) return
            for (i--; n > 0; i--)
                if (substr(text, i, 1) == substr(word, n, 1)) {
                    hit[i] = 1
                    n--
                }
        }
        BEGIN {
            home = ENVIRON["HOME"]
            sub(/\/$/, "", home)
            terms = split(tolower(ENVIRON["SHUNPO_QUERY"]), words, " ")
        }
        {
            path = $0
            if (home != "" && (index(path, home "/") == 1 || (path == home && mode != "leaf")))
                path = "~" substr(path, length(home) + 1)
            split("", hit)
            text = tolower(path)
            if (mode == "leaf") sub(/^.*\//, "", text)
            offset = length(path) - length(text)
            for (t = 1; t <= terms; t++) {
                word = words[t]
                if (word ~ /^!/ || word == "|") continue
                sub(/^[\047^]/, "", word)
                sub(/\$$/, "", word)
                mark(text, word)
            }
            base = (NR == selected ? bold white : gray)
            line = (NR == selected ? green ">>" reset " " : "   ") base
            active = 0
            for (i = 1; i <= length(path); i++) {
                if (((i - offset) in hit) != active) {
                    active = ((i - offset) in hit)
                    line = line (active ? green : base)
                }
                line = line substr(path, i, 1)
            }
            print line reset
        }'
}

# Give arrow and Shift+Tab sequences time to arrive before reading without
# blocking. Fractional read timeouts are unsupported on Bash 3.2 and can
# split a sequence on newer Bash. Keep the restore trap local to this read.
function shunpo_read_escape_sequence() (
    local state
    state=$(stty -g) || return 1
    trap 'stty "$state"' EXIT
    stty -echo -icanon min 0 time 0 || return 1
    sleep 0.02
    dd bs=1 count=2 2>/dev/null
)

# Clear the menu before reporting an error so the diagnostic stays visible.
function shunpo_search_paths() {
    local redraw="$2" result=0
    printf '%s' "$redraw"
    shunpo_check_fzf || return 1
    local restore_tty=''
    if [[ -n ${SHUNPO_TTY_STATE:-} ]]; then
        # An interrupted read can reset the terminal after the INT handler.
        printf -v restore_tty 'stty %q 2>/dev/null' "$SHUNPO_TTY_STATE"
        trap "$restore_tty" EXIT
    fi
    shunpo_search_loop "$@" || result=$?
    if [[ -n $restore_tty && -n ${SHUNPO_TTY_STATE:-} ]]; then
        stty "$SHUNPO_TTY_STATE" && trap - EXIT
    fi
    printf '%s' "$redraw"
    if ((result == 2)); then
        printf 'Shunpo: fzf search failed. Run "shunpo fzf --path" to configure it.\n' >&2
        return 1
    fi
    return "$result"
}

# Only Enter accepts a search result. Escape leaves the caller's selection empty.
function shunpo_search_loop() {
    local action="$1" redraw="$2" limit="$3" mode=path
    shift 3
    if [[ $action == Jump || $action == Dive ]]; then
        mode=leaf
    fi
    local matches=("$@") query='' previous='' results candidate input rows sequence
    local count=$# focus=0 start=0
    local prompt restore_cursor show_cursor hide_cursor
    restore_cursor=$(tput rc)
    show_cursor=$(tput cnorm)
    hide_cursor=$(tput civis)

    while true; do
        # Moving the selection doesn't need another fzf invocation.
        if [[ $query != "$previous" ]]; then
            previous="$query"
            focus=0
            start=0
            if [[ -z $query ]]; then
                matches=("$@")
            elif results=$(shunpo_filter_paths "$query" "$mode" "$@"); then
                matches=()
                while IFS= read -r candidate; do
                    [[ -n $candidate ]] && matches+=("$candidate")
                done <<<"$results"
            elif [[ $? -eq 1 ]]; then
                matches=()
            else
                return 2
            fi
            count=${#matches[@]}
        fi

        # Scroll only when the selection moves outside the visible rows.
        ((focus < start)) && start=$focus
        ((focus >= start + limit)) && start=$((focus - limit + 1))
        if ((count > 0)); then
            rows=$(shunpo_format_search_results "$query" "$((focus - start + 1))" "$mode" "${matches[@]:start:limit}") || return 1
        else
            rows="${SHUNPO_GRAY}No matches${SHUNPO_RESET}"
        fi
        printf '%s' "$redraw"
        shunpo_print_header "$action"
        prompt="${SHUNPO_ORANGE}Search>${SHUNPO_RESET} $query"
        printf '%s' "$prompt"
        if ((count > 1)); then
            printf '%s' "  ${SHUNPO_DIM}${SHUNPO_GRAY}tab to cycle${SHUNPO_RESET}"
        fi
        # Reprint the prompt from the saved menu origin so the terminal handles
        # character widths and the cursor lands before the optional hint.
        printf '\n%s%s\n%s%s' "$rows" "$restore_cursor" "$prompt" "$show_cursor"

        # Keep editing keys queued while fzf runs. Set the mode after drawing
        # each prompt so Bash handles pending interrupts before blocking.
        if [[ -n $restore_tty ]]; then
            stty -echo -icanon min 1 time 0 || return 1
        fi
        shunpo_read_key || return 1
        printf '%s' "$hide_cursor"
        case "$input" in
            $'\t')
                ((count > 0)) && focus=$(((focus + 1) % count))
                ;;
            $'\033')
                # Distinguish Escape from CSI and application-mode arrow keys.
                if [[ ! -t 0 ]]; then
                    IFS= read -rsn2 sequence || return 0
                else
                    sequence=$(shunpo_read_escape_sequence) || return 0
                fi
                case "$sequence" in
                    '[A' | OA) ((focus > 0)) && focus=$((focus - 1)) ;;
                    '[B' | OB) ((focus + 1 < count)) && focus=$((focus + 1)) ;;
                    '[Z') ((count > 0)) && focus=$(((focus + count - 1) % count)) ;;
                    '['* | O*) continue ;;
                    *) return 0 ;;
                esac
                ;;
            '' | $'\r')
                ((count > 0)) || continue
                # Only select a path from the original menu.
                for candidate in "$@"; do
                    if [[ $candidate == "${matches[focus]}" ]]; then
                        selection="$candidate"
                        return 0
                    fi
                done
                return 1
                ;;
            $'\177' | $'\b') query="${query%?}" ;;
            $'\025') query='' ;;
            [[:cntrl:]]) ;;
            [[:upper:]]) query+="$(LC_ALL=C tr 'A-Z' 'a-z' <<<"$input")" ;;
            *) query+="$input" ;;
        esac
    done
}

# Bash 3.2 reads one byte with read -n1, even in a UTF-8 locale. Complete
# the character before classifying keys or handing a query to fzf.
function shunpo_read_key() {
    IFS= read -rsn1 input || return 1
    if ((BASH_VERSINFO[0] < 4)) && [[ ${LC_ALL:-${LC_CTYPE:-${LANG:-}}} =~ [Uu][Tt][Ff]-?8 ]]; then
        local LC_ALL=C size rest
        case "$input" in
            [$'\302'-$'\337']) size=1 ;;
            [$'\340'-$'\357']) size=2 ;;
            [$'\360'-$'\364']) size=3 ;;
            *) return 0 ;;
        esac
        IFS= read -rsn"$size" rest || return 1
        [[ ${#rest} == "$size" ]] || return 1
        input+="$rest"
    fi
}

# Read into the caller's local input. Ignore an inactive shortcut without
# redrawing the menu or discarding a user-defined slash selection key.
function shunpo_read_menu_key() {
    while shunpo_read_key; do
        if [[ $input != / || $SHUNPO_SELECTION_KEYS == */* ]] || shunpo_check_fzf 2>/dev/null; then
            return 0
        fi
    done
    return 1
}

function shunpo_path_menu() {
    local action="$1" search="${2:-}"
    shift 2
    local paths=("$@") i input key_index redraw result=0 mode=path
    [[ $action == Jump ]] && mode=leaf
    local page=0 per_page=10 pages start end count=$# padding=$#
    pages=$(((count + per_page - 1) / per_page))

    # Reserve room once for both the menu and the search prompt.
    if ((padding > per_page)); then
        padding=$((per_page + 1))
    fi
    if [[ $action != Bookmarks && -n $SHUNPO_FZF_PATH ]]; then
        padding=$((padding + 1))
    fi
    tput civis
    shunpo_add_space "$((padding + 1))"
    tput sc
    redraw=$(
        tput rc
        tput ed
    )

    while [[ -z $search ]]; do
        start=$((page * per_page))
        end=$((start + per_page))
        ((end > count)) && end=$count
        printf '%s' "$redraw"
        shunpo_print_header "$action"
        for ((i = start; i < end; i++)); do
            shunpo_print_item "$((i - start))" "${paths[i]}" "$mode"
        done
        if ((pages > 1)); then
            printf '%s\n' "${SHUNPO_CYAN}[$((page + 1)) / $pages]${SHUNPO_RESET}"
        fi

        shunpo_read_menu_key || break
        if [[ $input == n ]]; then
            ((page + 1 < pages)) && page=$((page + 1))
        elif [[ $input == p ]]; then
            ((page > 0)) && page=$((page - 1))
        elif key_index=$(shunpo_get_key_index "$input"); then
            if ((start + key_index < count)); then
                selection="${paths[start + key_index]}"
                break
            fi
        elif [[ $input == / && $action != Bookmarks ]]; then
            search=/
        else
            break
        fi
    done
    if [[ -n $search ]]; then
        # Jump's first menu key is the current directory. Search only ancestors.
        [[ $action == Jump ]] && shift
        shunpo_search_paths "$action" "$redraw" "$per_page" "$@" || result=1
    else
        printf '%s' "$redraw"
    fi
    tput cnorm
    return "$result"
}

function shunpo_jump_to_parent_dir() {
    local current_dir="$PWD" selection='' arg="${1:-}" key_index
    local parent_dirs=()
    if [[ $arg == -f ]]; then
        shunpo_check_fzf || return 1
    fi
    if [[ $current_dir == *$'\n'* ]]; then
        printf 'Shunpo: cannot browse a path containing a newline.\n' >&2
        return 1
    fi
    if [[ $current_dir == / ]]; then
        printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}No Parent Directories.${SHUNPO_RESET}"
        return 1
    fi
    while [[ $current_dir != / && ${#parent_dirs[@]} -lt 128 ]]; do
        parent_dirs+=("$current_dir")
        current_dir="${current_dir%/*}"
        current_dir="${current_dir:-/}"
    done
    parent_dirs+=("/")

    if [[ -n $arg && $arg != -f ]]; then
        key_index=$(shunpo_get_key_index "$arg") || return 2
        ((key_index < ${#parent_dirs[@]})) || return 2
        selection="${parent_dirs[key_index]}"
    else
        shunpo_path_menu Jump "$arg" "${parent_dirs[@]}" || return 1
    fi
    [[ -n $selection ]] || return 1
    cd -- "$selection" || return 1
    printf '%s\n' "${SHUNPO_GREEN}${SHUNPO_BOLD}Changed to:${SHUNPO_RESET} $selection"
}

function shunpo_jump_to_child_dir() {
    local current_dir="$PWD" selection='' search="${1:-}" input='' key_index selected_index i dir redraw
    if [[ $search == -f ]]; then
        shunpo_check_fzf || return 1
    fi
    local max_per_page=10
    local current_page=0
    local last_page
    local start_index
    local end_index
    local child_dirs=()
    local cache_index
    local selected_path="$current_dir" # selected path gets updated in each iteration.
    if [[ $current_dir == *$'\n'* ]]; then
        printf 'Shunpo: cannot browse a path containing a newline.\n' >&2
        return 1
    fi
    local is_start_dir=1
    local total_child_dirs
    local padding_lines displayed_path=""

    tput civis

    # Cache previously traversed directories.
    local cache_keys=()
    local cache_values=()

    function shunpo_is_cached() {
        local path="$1"
        for i in "${!cache_keys[@]}"; do
            if [[ ${cache_keys[$i]} == "$path" ]]; then
                echo "$i"
                return 0
            fi
        done
        return 1
    }

    while true; do
        # Reuse the directory listing and cursor position when paging.
        if [[ $displayed_path != "$selected_path" ]]; then
            displayed_path="$selected_path"
            # Keep cached paths newline-delimited, including literal pipes in names.
            if ! cache_index=$(shunpo_is_cached "$selected_path"); then
                cache_index=${#cache_keys[@]}
                cache_keys+=("$selected_path")
                # Follow a symlink used to enter the current directory, but not
                # symlinks below it. Only single-line names fit the path list.
                cache_values+=("$(find -H "$selected_path" -maxdepth 1 -mindepth 1 -type d ! -name $'*\n*' | sort)")
            fi
            child_dirs=()
            while IFS= read -r dir; do
                [[ -n $dir ]] && child_dirs+=("$dir")
            done <<<"${cache_values[cache_index]}"
            total_child_dirs=${#child_dirs[@]}

            if ((total_child_dirs == 0 && is_start_dir)); then
                printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}No Child Directories.${SHUNPO_RESET}"
                tput cnorm
                return 1
            fi

            last_page=$(((total_child_dirs + max_per_page - 1) / max_per_page))
            padding_lines=$total_child_dirs
            ((last_page > 1)) && padding_lines=$((max_per_page + 1))
            ((padding_lines == 0)) && padding_lines=1
            shunpo_add_space "$((padding_lines + 2))"
            tput sc
        fi

        # Determine the visible range.
        start_index=$((current_page * max_per_page))
        end_index=$((start_index + max_per_page))
        if [ "$end_index" -gt "$total_child_dirs" ]; then
            end_index=$total_child_dirs
        fi

        if [[ $search != -f ]]; then
            shunpo_print_header Dive

            # Print selected path and options.
            printf 'Selected Path: '
            shunpo_print_path "$selected_path"
            if [[ $is_start_dir -eq 1 ]]; then
                printf '%s' " ${SHUNPO_ORANGE}(Initial)${SHUNPO_RESET}"
            fi
            printf '\n'

            if ((total_child_dirs == 0)); then
                printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}No Child Directories.${SHUNPO_RESET}"
            else
                # Print child directories.
                for ((i = start_index; i < end_index; i++)); do
                    shunpo_print_item "$((i - start_index))" "${child_dirs[i]}" leaf
                done

                if [ $last_page -gt 1 ]; then
                    printf '%s\n' "${SHUNPO_CYAN}[$((current_page + 1)) / $last_page]${SHUNPO_RESET}"
                fi
            fi

            # Process input.
            shunpo_read_menu_key || break
        fi

        if [[ $search == -f || ($input == / && $SHUNPO_SELECTION_KEYS != */*) ]]; then
            if ((total_child_dirs == 0)); then
                shunpo_clear_output
                continue
            fi
            redraw=$(
                tput rc
                tput ed
            )
            if ! shunpo_search_paths Dive "$redraw" "$max_per_page" "${child_dirs[@]}"; then
                tput cnorm
                return 1
            fi
            tput cnorm
            [[ -n $selection ]] || return 1
            cd -- "$selection" || return 1
            printf '%s\n' "${SHUNPO_GREEN}${SHUNPO_BOLD}Changed to:${SHUNPO_RESET} $selection"
            return 0
        elif [[ $input == "n" ]]; then
            if [ $((current_page + 1)) -lt "$last_page" ]; then
                current_page=$((current_page + 1))
            fi
            shunpo_clear_output

        elif [[ $input == "p" ]]; then
            if [ $((current_page - 1)) -ge 0 ]; then
                current_page=$((current_page - 1))
            fi
            shunpo_clear_output

        elif [[ $input == "b" ]]; then
            if [[ $is_start_dir -eq 1 ]]; then
                shunpo_clear_output
                continue
            else
                selected_path=${selected_path%/*}
                selected_path=${selected_path:-/}
            fi

            if [[ $selected_path == "$current_dir" ]]; then
                is_start_dir=1
            else
                is_start_dir=0
            fi
            current_page=0
            shunpo_clear_output

        elif [[ $input == "" ]]; then
            shunpo_clear_output
            if [[ $is_start_dir -ne 1 ]]; then
                cd "$selected_path" || return 1
                printf '%s\n' "${SHUNPO_GREEN}${SHUNPO_BOLD}Changed to:${SHUNPO_RESET} $selected_path"
            fi
            break

        elif key_index=$(shunpo_get_key_index "$input"); then
            selected_index=$((start_index + key_index))
            if [[ $selected_index -lt $total_child_dirs ]]; then
                selected_path="${child_dirs[selected_index]}"
                is_start_dir=0
                current_page=0
            fi
            shunpo_clear_output

        else
            shunpo_clear_output
            tput cnorm
            break
        fi
    done
    tput cnorm
    return 0
}

# Reserve space by scrolling, without reading terminal replies from stdin.
# A cursor-position read can swallow keys typed before the terminal replies.
function shunpo_add_space() {
    local rows="$1" height i
    # Bash can run an INT trap before a silent single-key read restores echo.
    if [[ -t 0 && -z ${SHUNPO_TTY_STATE:-} ]]; then
        SHUNPO_TTY_STATE=$(stty -g 2>/dev/null) || SHUNPO_TTY_STATE=''
    fi
    if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
        height=$(tput lines)
        if ((rows >= height)); then
            rows=$((height - 1))
        fi
        for ((i = 0; i < rows; i++)); do
            printf '\n'
        done
        ((rows > 0)) && tput cuu "$rows"
    fi
    tput ed
}

function shunpo_clear_output() {
    tput rc # Restore saved cursor position.
    tput ed # Clear everything below the cursor.
}

function shunpo_assert_bookmarks_exist() {
    # Ensure the bookmarks file exists and is not empty.
    if [ ! -f "$SHUNPO_BOOKMARKS_FILE" ] || [ ! -s "$SHUNPO_BOOKMARKS_FILE" ]; then
        printf '%s\n' "${SHUNPO_ORANGE}${SHUNPO_BOLD}No Bookmarks Found.${SHUNPO_RESET}"
        shunpo_cleanup
        return 1
    fi
}

function shunpo_cleanup() {
    # Clean up to avoid namespace pollution.
    #
    # Restore terminal state.
    if [[ -n ${SHUNPO_TTY_STATE:-} ]]; then
        stty "$SHUNPO_TTY_STATE" 2>/dev/null
        unset SHUNPO_TTY_STATE
    fi
    [ -t 0 ] && tput cnorm 2>/dev/null
    trap - SIGINT

    # Clean up variables.
    unset SHUNPO_BOOKMARKS_FILE
    unset SHUNPO_BOOKMARKS_DIR
    unset SHUNPO_CONFIG_DIR
    unset SHUNPO_CONFIG_FILE
    unset SHUNPO_SELECTION_KEYS
    unset SHUNPO_KEY_ERROR
    unset SHUNPO_ASCII_HEADERS
    unset SHUNPO_FZF_PATH SHUNPO_FZF_MODE
    IFS=$' \t\n' # Restore IFS to default.
    unset shunpo_selected_dir
    unset shunpo_selected_bookmark_index

    # Clean up functions.
    unset -f shunpo_print_header
    unset -f shunpo_utf8_headers
    unset -f shunpo_print_path
    unset -f shunpo_print_item
    unset -f shunpo_check_fzf
    unset -f shunpo_filter_paths
    unset -f shunpo_search_paths
    unset -f shunpo_search_loop
    unset -f shunpo_read_escape_sequence
    unset -f shunpo_read_key
    unset -f shunpo_read_menu_key
    unset -f shunpo_format_search_results
    unset -f shunpo_path_menu
    unset -f shunpo_interact_bookmarks
    unset -f shunpo_add_space
    unset -f shunpo_clear_output
    unset -f shunpo_assert_bookmarks_exist
    unset -f shunpo_jump_to_parent_dir
    unset -f shunpo_jump_to_child_dir
    unset -f shunpo_is_cached
    unset -f shunpo_handle_kill
    unset -f shunpo_load_config
    unset -f shunpo_lock_bookmarks
    unset -f shunpo_get_key_index
    unset -f shunpo_cleanup
}
