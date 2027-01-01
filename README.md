<div align="center">
  <picture>
    <source srcset="assets/shunpo_logo.png" media="(prefers-color-scheme: dark)">
    <img src="assets/shunpo_logo_inverted.png" alt="Logo" width="400" style="margin: 0; padding: 0;">
  </picture>
  <h4><i>Quick navigation with minimal mental overhead.</i></h4>
</div>

----
Shunpo is a minimalist shell tool for bookmarking directories and jumping between them with a few keystrokes.
If you frequently need to use commands like `cd`, `pushd`, or `popd`, Shunpo is for you.  

![Powered by 🍵](https://img.shields.io/badge/Powered%20by-%F0%9F%8D%B5-blue?style=flat-square)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Buy%20me%20Tea-ff5f5f?logo=kofi&style=flat-square)](https://ko-fi.com/egurapha)
![Built With Nix](https://img.shields.io/badge/Built%20with-Nix-5277C3?logo=nixos&logoColor=white&style=flat-square)
![Code Formatting](https://img.shields.io/github/actions/workflow/status/egurapha/Shunpo/code_formatting.yml?branch=main&label=Code%20Formatting&style=flat-square)
![Unit Tests](https://img.shields.io/github/actions/workflow/status/egurapha/Shunpo/unit_testing.yml?branch=main&label=Unit%20Tests&style=flat-square)

Requirements
----
- Bash 3.2+, Zsh (Zsh is supported but requires Bash 3.2+).
- [fzf](https://github.com/junegunn/fzf) (Optional).

Installation
----
Run `./install.sh`.

For Nix installation, click [here](nix/NixREADME.md).

Tutorial
----
The [video tutorial](https://www.youtube.com/watch?v=TN66A3MPo50) covers the basics. Shunpo now also supports Zsh, optional fuzzy search, and custom hotkeys.

<img src="assets/shunpo_demo.gif" width="600" height="auto" alt="Shunpo Demo">

Commands
----
Run `shunpo` for a quick reference.

| Command | Action |
| --- | --- |
| `sb` | Bookmark the current directory |
| `sl` | List bookmarks |
| `sg [key \| -f]` | Go to a bookmark |
| `sr [key \| -f]` | Remove a bookmark |
| `sc` | Clear all bookmarks |
| `sj [key \| -f]` | Jump to an ancestor |
| `sd [-f]` | Browse child directories |

### Navigation

Press the key beside an entry. Use `n` and `p` to change pages. In `sd`, press `b` to go back and **Enter** to open the selected directory.

### Optional Fuzzy Search

Bookmarking and navigation work as usual without `fzf`.

Shunpo automatically detects `fzf` on your `PATH`. Press `/` in `sg`, `sr`, `sj`, or `sd` to search, or add `-f` to start in search mode.

Run `shunpo fzf` to disable or re-enable search, or `shunpo fzf --path` to choose an executable.

Customization
----
To customize your keys, set `SHUNPO_SELECTION_KEYS` in `~/.config/shunpo/config` to 10 unique characters excluding `n`, `p`, and `b`. The default is `asdfghjkl;`.

Uninstalling
----
Run `shunpo uninstall`.

Testing
----
Install [Bats](https://github.com/bats-core/bats-core) and Zsh, then run `bats tests/` for both suites. To run only the Zsh integration tests, use `bats tests/test_zsh.bats`.

