#!/usr/bin/env bash

# Configuration Path.
SHUNPO_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/shunpo"
SHUNPO_CONFIG_FILE="$SHUNPO_CONFIG_DIR/config"

SHUNPO_TTY_STATE=""

# Menu defaults (can be overridden in config).
SHUNPO_ASCII_HEADERS=0

# Load and validate user configuration.
function shunpo_load_config() {
    local default_keys="asdfghjkl;"
    SHUNPO_SELECTION_KEYS="$default_keys"
    if [ -f "$SHUNPO_CONFIG_FILE" ]; then
        local user_keys
        # Source the config to get SHUNPO_SELECTION_KEYS
        source "$SHUNPO_CONFIG_FILE"
        user_keys="$SHUNPO_SELECTION_KEYS"

        # Validate: exactly 10 characters
        if [ ${#user_keys} -ne 10 ]; then
            printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Warning: SHUNPO_SELECTION_KEYS must be exactly 10 characters. Using defaults.${SHUNPO_RESET}"
            SHUNPO_SELECTION_KEYS="$default_keys"
            return
        fi

        # Validate: no reserved keys (n, p, b)
        if [[ $user_keys == *n* ]] || [[ $user_keys == *p* ]] || [[ $user_keys == *b* ]]; then
            printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_ORANGE}Warning: SHUNPO_SELECTION_KEYS cannot contain 'n', 'p', or 'b'. Using defaults.${SHUNPO_RESET}"
            SHUNPO_SELECTION_KEYS="$default_keys"
            return
        fi

        # Validate: no duplicate characters
        local seen="" i
        for ((i = 0; i < ${#user_keys}; i++)); do
            local char="${user_keys:i:1}"
            if [[ $seen == *"$char"* ]]; then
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

# Default Bookmarks Path.
SHUNPO_BOOKMARKS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/shunpo/"
SHUNPO_BOOKMARKS_FILE="$SHUNPO_BOOKMARKS_DIR/.shunpo_bookmarks"

function shunpo_print_header() {
    local charset="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
    local label="<$1>"
    if [[ $SHUNPO_ASCII_HEADERS != 1 && ${TERM:-dumb} != dumb && $charset =~ [Uu][Tt][Ff]-?8 ]]; then
        label="«$1»"
    fi
    printf '%s\n' "${SHUNPO_BOLD}${SHUNPO_CYAN}Shunpo $label${SHUNPO_RESET}"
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

    if [[ -n ${2:-} ]]; then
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
    shunpo_path_menu "$1" "${bookmarks[@]}" || return 1
    for ((i = 0; i < ${#bookmarks[@]}; i++)); do
        if [[ -n $selection && $selection == "${bookmarks[i]}" ]]; then
            shunpo_selected_dir="$selection"
            shunpo_selected_bookmark_index=$i
            return 0
        fi
    done
    return 1
}

function shunpo_path_menu() {
    local action="$1"
    shift
    local paths=("$@") i input key_index redraw mode=path
    [[ $action == Jump ]] && mode=leaf
    local page=0 per_page=10 pages start end count=$# padding=$#
    pages=$(((count + per_page - 1) / per_page))

    # Reserve room once so a cursor-position query never consumes the next key.
    if ((padding > per_page)); then
        padding=$((per_page + 1))
    fi
    tput civis
    shunpo_add_space "$((padding + 1))"
    tput sc
    redraw=$(
        tput rc
        tput ed
    )

    while true; do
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

        IFS= read -rsn1 input || break
        if [[ $input == n ]]; then
            ((page + 1 < pages)) && page=$((page + 1))
        elif [[ $input == p ]]; then
            ((page > 0)) && page=$((page - 1))
        elif key_index=$(shunpo_get_key_index "$input"); then
            if ((start + key_index < count)); then
                selection="${paths[start + key_index]}"
                break
            fi
        else
            break
        fi
    done
    printf '%s' "$redraw"
    tput cnorm
}

function shunpo_jump_to_parent_dir() {
    local current_dir="$PWD" selection='' arg="${1:-}" key_index
    local parent_dirs=()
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

    if [[ -n $arg ]]; then
        key_index=$(shunpo_get_key_index "$arg") || return 2
        ((key_index < ${#parent_dirs[@]})) || return 2
        selection="${parent_dirs[key_index]}"
    else
        shunpo_path_menu Jump "${parent_dirs[@]}" || return 1
    fi
    [[ -n $selection ]] || return 1
    cd -- "$selection" || return 1
    printf '%s\n' "${SHUNPO_GREEN}${SHUNPO_BOLD}Changed to:${SHUNPO_RESET} $selection"
}

function shunpo_jump_to_child_dir() {
    local current_dir="$PWD" input='' key_index selected_index i dir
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
        # Reuse the directory listing and cursor position when paging. A fresh
        # cursor query here could consume the next key in a rapid sequence.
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
        IFS= read -rsn1 input || break

        if [[ $input == "n" ]]; then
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

# Function to open several lines of space before writing when near the end of the terminal
# to avoid visual issues.
function shunpo_add_space() {
    local total_lines cursor_line lines_to_bottom i
    # Bash can run an INT trap before a silent single-key read restores echo.
    if [[ -t 0 && -z ${SHUNPO_TTY_STATE:-} ]]; then
        SHUNPO_TTY_STATE=$(stty -g 2>/dev/null) || SHUNPO_TTY_STATE=''
    fi
    # Get total terminal lines.
    total_lines=$(tput lines)

    # Fetch the current cursor row position using ANSI escape codes.
    cursor_line=$(IFS=';' read -rsdR -t 1 -p $'\033[6n' -a pos && printf '%s' "${pos[0]#*[}") || cursor_line=0
    [[ $cursor_line =~ ^[1-9][0-9]*$ ]] || cursor_line=0

    # Calculate lines from current position to bottom.
    lines_to_bottom=$((total_lines - cursor_line))
    if [ "$lines_to_bottom" -lt "$1" ]; then
        for ((i = 0; i < $1; i++)); do
            echo
        done
        tput cuu "$1"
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
    unset SHUNPO_ASCII_HEADERS
    IFS=$' \t\n' # Restore IFS to default.
    unset shunpo_selected_dir
    unset shunpo_selected_bookmark_index

    # Clean up functions.
    unset -f shunpo_print_header
    unset -f shunpo_print_path
    unset -f shunpo_print_item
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
    unset -f shunpo_get_key_index
    unset -f shunpo_cleanup
}
