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
Shunpo works in Bash and Zsh. Both require Bash 3.2 or newer. [fzf](https://github.com/junegunn/fzf) is optional.

Installation
----
Run `./install.sh` and choose the installation directory. Select **Bash**, **Zsh**, or **both**. Press Enter to use your login shell. At any `[y/N]` prompt, Enter means **No**. Both shells share bookmarks and selection keys.

Open a new terminal or run the command for your shell.

| Shell | Reload command |
| --- | --- |
| Bash | `source ~/.bashrc` |
| Zsh | `source "${ZDOTDIR:-$HOME}/.zshrc"` |

To add another shell later, rerun `./install.sh` and choose **both**. Your bookmarks and settings are preserved. See the [Nix instructions](nix/NixREADME.md) for Nix installs.

Tutorial
----
Click [here](https://www.youtube.com/watch?v=TN66A3MPo50) for a video tutorial.  
<img src="assets/shunpo_demo.gif" width="600" height="auto" alt="Shunpo Demo">

Commands
----
Run `shunpo` to see your commands, selection keys, fzf status, and config path.

| Command | Action |
| --- | --- |
| `sb` | Bookmark the current directory |
| `sl` | List bookmarks |
| `sg [key]` | Go to a bookmark |
| `sr [key]` | Remove a bookmark |
| `sc` | Clear all bookmarks |
| `sj [key]` | Jump to an ancestor |
| `sd` | Browse child directories |
| `shunpo fzf` | Configure fuzzy search |
| `shunpo uninstall` | Remove Shunpo and optionally delete your data |

### Selection

Press the key beside an entry. The default keys are `asdfghjkl;`. Use `n` and `p` to change pages. In `sd`, press `b` to go back and **Enter** to open the selected directory.

Pass a first-page key to `sg`, `sr`, or `sj` to skip the menu. With the default keys, `sg a` opens the first bookmark and `sj s` goes up one level. Quote punctuation as in `sg ';'`.

### Optional fuzzy search

Run `shunpo fzf` to enable or disable search. Press Enter to keep your settings. When asked about the detected executable, type `y` to use it or `n` to enter a different path. Shunpo tests it before saving. Use `shunpo fzf --path` to change the executable.

Press `/` in `sg`, `sr`, `sj`, or `sd` to search across pages. Add `-f` to start in search mode, as in `sg -f`. If `/` is one of your selection keys, use `-f`.

Type to filter, then press **Enter** to confirm or **Esc** to cancel. Use **↑** and **↓** or **Tab** and **Shift+Tab** to move between matches.

Customization
----
Edit `~/.config/shunpo/config` to change your keys. For example, to use numbers, set `SHUNPO_SELECTION_KEYS="0123456789"`.

Choose 10 unique characters excluding `n`, `p`, and `b`. Invalid settings fall back to `asdfghjkl;`. Run `shunpo` to see the reason beside **Keys**.

Uninstalling
----
Run `shunpo uninstall` from any directory and confirm removal. When asked whether to delete your bookmarks and configuration, press Enter to keep both and see their paths, or answer **y** to delete both.

For Nix installs, the command shows removal instructions. The repository's `./uninstall.sh` still removes Shunpo and its data without prompting.

Testing
----
Install [Bats](https://github.com/bats-core/bats-core) and Zsh, then run `bats tests/` for both suites. To run only the Zsh integration tests, use `bats tests/test_zsh.bats`.

