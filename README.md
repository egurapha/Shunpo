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
Shunpo supports Bash and zsh. Both require Bash 3.2 or newer. In zsh, Shunpo runs its menus in Bash and changes directories in your current zsh session.

Installation
----
Run `./install.sh` and choose the installation directory. Select **Bash**, **zsh**, or **both**. Press Enter to use your login shell. Both shells share bookmarks and selection keys.

Open a new terminal or run the command for your shell.

| Shell | Reload command |
| --- | --- |
| Bash | `source ~/.bashrc` |
| zsh | `source "${ZDOTDIR:-$HOME}/.zshrc"` |

To add another shell later, rerun `./install.sh` and choose **both**. Your bookmarks and settings are preserved. See the [Nix instructions](nix/NixREADME.md) for Nix installs.

Tutorial
----
Click [here](https://www.youtube.com/watch?v=TN66A3MPo50) for a video tutorial.  
<img src="assets/shunpo_demo.gif" width="600" height="auto" alt="Shunpo Demo">

Commands
----
#### Bookmarking:
`sb`: Add the current directory to bookmarks.  
`sg`, `sg [#]` : Go to a bookmark.  
`sr`, `sr [#]` : Remove a bookmark.  
`sl`: List all bookmarks.  
`sc`: Clear all bookmarks.   

#### Navigation:
`sj`, `sj [#]`: "Jump" up to a parent directory.  
`sd`: "Dive" down to a child directory.

#### Selection:
`0~9`: Select an option.  
`n`: Next page.  
`p`: Previous page.  
`b`: Move selection back to parent directory. (For `sd` only.)  
`Enter`: Navigate to selected directory (For `sd` only.)

Customization
----
You can customize the selection keys by editing the config file at `~/.config/shunpo/config`:

```bash
# Selection keys (exactly 10 characters, one per menu item)
SHUNPO_SELECTION_KEYS="asdfghjkl;"
```

**Rules:**
- Must be exactly 10 characters (one for each menu item).
- Cannot contain `n`, `p`, or `b` (reserved for navigation).
- No duplicate characters allowed.
- Invalid configs fall back to the default `0123456789`.

**Note:** CLI arguments (e.g., `sg 3`, `sj 1`) always use numeric indices 0-9, regardless of your custom keys.

Menu headers use `Shunpo «Go»` in UTF-8 terminals and fall back to `Shunpo <Go>` in other locales or when `TERM=dumb`. If your font lacks `« »`, add `SHUNPO_ASCII_HEADERS=1` to `~/.config/shunpo/config` to use single angle brackets in every menu.

Uninstalling
----
Run `./uninstall.sh` to remove Shunpo from both shells. This also deletes your bookmarks and Shunpo configuration.

Testing
----
Install [Bats](https://github.com/bats-core/bats-core) and zsh, then run `bats tests/` for both suites. To run only the zsh integration tests, use `bats tests/test_zsh.bats`.

