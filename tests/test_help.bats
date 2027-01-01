#!/usr/bin/env bats

load bats/assert.sh
load bats/error.sh
load bats/lang.sh
load bats/output.sh

setup() {
    HOME="$(realpath "$BATS_TEST_TMPDIR")/home"
    export HOME TERM=xterm-256color SHELL=/bin/bash
    export XDG_DATA_HOME="$HOME/data" XDG_CONFIG_HOME="$HOME/config dir"
    unset SHUNPO_DIR ZDOTDIR
    mkdir -p "$HOME"
    printf '\nboth\n' | ./install.sh >/dev/null
    source "$HOME/.bashrc"
    config="$XDG_CONFIG_HOME/shunpo/config"
}

@test "shunpo gives a compact plain-text reference in Bash and Zsh" {
    printf 'SHUNPO_FZF_PATH=""\n' >>"$config"
    export LC_ALL=C.UTF-8
    for shell in /bin/bash zsh; do
        command -v "$shell" >/dev/null || continue
        run "$shell" -c 'source "$SHUNPO_DIR/shunpo_cmd" && shunpo' </dev/null
        assert_success
        assert_output --partial "«Shunpo»  v$(<src/VERSION)"
        assert_output --partial $'+\n[Commands]\n'
        assert_output --partial $'  sd                Go to children\n[Navigation]\n'
        assert_output --partial $'[Navigation]\n  n                 Next page\n  p                 Previous page\n  b                 Back (sd only)\n[Setup]'
        assert_output --partial $'[Setup]\n  shunpo fzf        Configure fuzzy search\n  shunpo uninstall  Remove Shunpo\n[Configuration]'
        refute_output --partial '-f'
        assert_output --partial $'[Configuration]\n  Keys              asdfghjkl;\n  fzf               disabled\n  Config'
        assert_output --partial '~/config dir/shunpo/config'
        for cmd in sg sr sj; do
            assert_output --partial "  $cmd [key]  "
        done
        assert_output --partial '  sj [key]          Jump to parent'
        refute_output --partial 'Menu keys'
        refute_output --partial 'sg a'
        refute_output --partial 'sr s'
        refute_output --partial 'sj s'
        refute_output --partial 'sg -f'
        refute_output --partial 'Backspace'
        refute_output --partial 'sg 0'
        refute_output --partial $'\033'
        assert [ "${#lines[@]}" -le 22 ]
        for cmd in sb sl sg sr sc sj sd; do
            assert_output --partial "  $cmd "
        done
    done
}

@test "terminal help uses bold cyan for the nameplate and regular orange for section headings" {
    command -v python3 >/dev/null || skip "python3 is needed for a pseudo-terminal"
    python3 - <<'PY'
import fcntl, os, pty, re, select, struct, subprocess, termios
from pathlib import Path

script = Path(os.environ["SHUNPO_DIR"]) / "scripts" / "help.sh"
version = (script.parent / "VERSION").read_text().strip()
for width in (45, 46, 80):
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 32, width, 0, 0))
    with subprocess.Popen([script], stdin=slave, stdout=slave, env=dict(os.environ, NO_COLOR="")) as proc:
        data = b""
        while b"[Configuration]" not in data:
            assert select.select([master], [], [], 5)[0], data
            data += os.read(master, 4096)
        assert proc.wait(timeout=5) == 0
    os.close(master)
    os.close(slave)
    output = data.decode()
    assert output.startswith("\033[1m\033[36m+")
    for section in ("Commands", "Navigation", "Setup", "Configuration"):
        assert f"\n\033[38;5;208m[{section}]" in output
    assert "\033[1m\033[37msb" in output and "\033[2mBookmark here" in output
    plate = re.sub(r"\033\[[0-9;]*m", "", output).split("[Commands]")[0].splitlines()
    assert plate[0] == plate[-1] and len(set(map(len, plate))) == 1
    assert len(plate) == (8 if width >= 46 else 3)
    assert "v" + version in plate[-2]
    if width >= 46:
        assert all(" o " not in line for line in plate)
        assert plate[-2].endswith("v" + version + "    |")
PY
}

@test "the compact title and version use an ASCII box with either bracket style" {
    export LC_ALL=C.UTF-8
    local shell line
    for shell in /bin/bash bash; do
        run "$shell" "$SHUNPO_DIR/scripts/help.sh"
        assert_success
        [[ ${lines[0]} =~ ^\+-+\+$ ]]
        assert_equal "${lines[0]}" "${lines[2]}"
        assert_equal "${lines[1]}" "| «Shunpo»  v$(<src/VERSION) |"
        assert_equal "${lines[3]}" '[Commands]'
    done
    printf 'SHUNPO_ASCII_HEADERS=1\n' >"$config"
    run shunpo
    assert_success
    [[ ${lines[0]} == +-*-+ ]]
    assert_equal "${lines[0]}" "${lines[2]}"
    assert_equal "${lines[1]}" "| <Shunpo>  v$(<src/VERSION) |"
    for line in "${lines[@]:0:3}"; do
        assert_equal "${#line}" "${#lines[0]}"
    done
}

@test "the installed version is available without loading settings or printing the header" {
    local version
    version=$(<src/VERSION)
    assert cmp src/VERSION "$SHUNPO_DIR/scripts/VERSION"
    printf 'exit 7\n' >"$config"
    cd "$HOME"
    run shunpo --version
    assert_success
    assert_output "Shunpo v$version"
}

@test "basic terminals show the version without a box" {
    export TERM=dumb
    run shunpo
    assert_success
    assert_equal "${lines[0]}" "<Shunpo>  v$(<src/VERSION)"
    assert_equal "${lines[1]}" '[Commands]'
}

@test "help explains invalid keys only beside the active defaults" {
    for keys in abc acdefghijn aacdefghij; do
        case "$keys" in
            abc) reason='expected 10 keys' ;;
            acdefghijn) reason='reserved key' ;;
            aacdefghij) reason='duplicate keys' ;;
        esac
        printf 'SHUNPO_SELECTION_KEYS="%s"\n' "$keys" >"$config"
        run shunpo
        assert_success
        assert_output --partial "  Keys              asdfghjkl; ($reason, using defaults)"
        refute_output --partial 'Warning:'
        assert_equal "$(cat "$config")" "SHUNPO_SELECTION_KEYS=\"$keys\""
        run source "$SHUNPO_DIR/scripts/functions.sh"
        assert_output --partial 'Warning: SHUNPO_SELECTION_KEYS'
    done
}

@test "help uses the active keys, header preference and fzf status without running fzf" {
    printf '#!/bin/sh\ntouch "$HOME/called"\n' >"$HOME/my fzf"
    chmod +x "$HOME/my fzf"
    cat >>"$config" <<'CONFIG'
SHUNPO_SELECTION_KEYS="/123456789"
SHUNPO_FZF_PATH="$HOME/my fzf"
SHUNPO_ASCII_HEADERS=1
CONFIG
    run shunpo -h
    assert_success
    assert_output --partial "<Shunpo>  v$(<src/VERSION)"
    assert_output --partial '/123456789'
    assert_output --partial $'  -f                Fuzzy search\n[Setup]'
    assert_output --partial '  sj [key | -f]     Jump to parent'
    assert_output --partial '  sd [-f]           Go to children'
    refute_output --partial 'sg /'
    refute_output --partial 'sj 1'
    refute_output --partial '/ or -f'
    assert_output --partial "enabled ($HOME/my fzf)"
    refute [ -e "$HOME/called" ]
    chmod -x "$HOME/my fzf"
    run shunpo --help
    assert_success
    assert_output --partial 'fzf               unavailable'
    refute_output --partial 'Fuzzy search'
    refute_output --partial "$HOME/my fzf"
    refute_output --partial 'cannot run fzf'
    refute [ -e "$HOME/called" ]
}

@test "help never creates bookmark data and uninstallation removes the helper" {
    XDG_DATA_HOME="$HOME/empty" shunpo >/dev/null
    refute [ -e "$HOME/empty" ]
    assert [ -x "$SHUNPO_DIR/scripts/help.sh" ]
    ./uninstall.sh <<<$'y\ny'
    refute [ -e "$SHUNPO_DIR/scripts/help.sh" ]
    refute [ -e "$SHUNPO_DIR/scripts/VERSION" ]
}
