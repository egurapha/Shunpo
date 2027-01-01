# Shunpo with Nix ❄️
Shunpo provides a Nix flake at `nix/flake.nix`. Fuzzy search works automatically when `fzf` is on your `PATH`.

Testing without installing
---
From the repository root, run

```sh
nix flake check ./nix --no-write-lock-file -L
```

This runs all eight packaged commands in Bash and Zsh, including real fzf searches, each with its own temporary home directory. Your shell startup files, bookmarks, and Nix profile stay unchanged.

The flake exposes Linux and macOS builds for architectures supported by the selected Nixpkgs input. On Intel Macs, current Nixpkgs no longer provides packages. For compatibility testing with the older 26.05 release, append `--override-input nixpkgs github:NixOS/nixpkgs/nixpkgs-26.05-darwin` to the check or build command.

Building
---   
1. Within the `nix/` directory, run `nix build .` which will generate a folder called `result/`.  
2. Initialize Shunpo in Bash or Zsh with `source result/bin/shunpo_init`.

Installation
---
To install Shunpo using the nix flake,
1. Run `nix profile install .#shunpo` within the `nix/` directory.
2. Open a new terminal and run `source shunpo_init` in Bash or Zsh.
3. To load Shunpo automatically, add the following line to `~/.bashrc` for Bash, `${ZDOTDIR:-$HOME}/.zshrc` for Zsh, or both files.

```sh
source shunpo_init
```
