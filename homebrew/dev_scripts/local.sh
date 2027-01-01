#!/usr/bin/env bash
# Manage a snapshot of this checkout in a dedicated local Homebrew tap.
set -euo pipefail
unset CDPATH

fail() {
    printf 'Shunpo: %s\n' "$*" >&2
    exit 1
}

usage() {
    printf 'Usage: %s {install|reinstall|uninstall|test}\n' "$0"
}

if [[ $# != 1 ]]; then
    usage >&2
    exit 2
fi
case "$1" in
    install | reinstall | uninstall | test) ;;
    -h | --help)
        usage
        exit 0
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac

command -v brew >/dev/null || fail "Homebrew is required."
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
cd "$script_dir/../.."
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_AUTOREMOVE=1
tap=local/shunpo-test
formula=$tap/shunpo

# Check the installed source before writing to the tap or touching any keg.
installed=$(brew list --formula --full-name -1 | awk -F/ '$NF == "shunpo"')
if [[ -n $installed && $installed != "$formula" ]]; then
    fail "Found $installed outside $tap. Leaving it untouched."
fi

case "$1" in
    uninstall)
        if [[ -z $installed ]]; then
            echo "Local Shunpo is already uninstalled."
        else
            brew uninstall --formula "$formula"
        fi
        for rc in "$HOME/.bashrc" "$HOME/.bash_profile" "${ZDOTDIR:-$HOME}/.zshrc"; do
            if [[ -f $rc ]] && grep -q '^[^#]*source .*shunpo/shunpo[.]sh' "$rc"; then
                printf 'You can remove the shunpo.sh line from %s.\n' "$rc"
            fi
        done
        exit 0
        ;;
    test)
        [[ -n $installed ]] || fail "Run $0 install first."
        HOMEBREW_DEVELOPER=1 brew test "$formula"
        "$script_dir/test.sh" "$formula"
        exit 0
        ;;
    install)
        if [[ -n $installed ]]; then
            echo "Already installed. Run $0 reinstall to rebuild."
            exit 0
        fi
        ;;
    reinstall)
        [[ -n $installed ]] || fail "Run $0 install first."
        ;;
esac

dir=$(brew --repository "$tap")
if [[ ! -d $dir ]]; then
    HOMEBREW_DEVELOPER=1 brew tap-new --no-git "$tap"
fi
recipe=$dir/Formula/shunpo.rb
if [[ -e $recipe ]] && ! grep -Fxq '  homepage "https://github.com/egurapha/Shunpo"' "$recipe"; then
    fail "Refusing to replace an unrelated formula at $recipe."
fi

version=$(<src/VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "Invalid src/VERSION."
archive=$dir/shunpo-$version.tar.gz
work=$(mktemp -d "$dir/.shunpo.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
COPYFILE_DISABLE=1 tar -czf "$work/source.tar.gz" src LICENSE homebrew/shunpo-setup
hash=$(shasum -a 256 "$work/source.tar.gz" | cut -d' ' -f1)
awk -v archive="$archive" -v hash="$hash" '
    /^  url / { print "  url \"file://" archive "\""; urls++; next }
    /^  sha256 / { print "  sha256 \"" hash "\""; hashes++; next }
    { print }
    END { if (urls != 1 || hashes != 1) exit 1 }
' homebrew/shunpo.rb >"$work/shunpo.rb" || fail "Could not generate the local formula."
mv "$work/source.tar.gz" "$archive"
mv "$work/shunpo.rb" "$recipe"

# Let the first install establish formula trust. On rebuilds the URL can
# stay the same even though the snapshot and checksum have changed.
if [[ $1 == reinstall ]]; then
    brew fetch --force "$formula"
fi
brew "$1" "$formula"
