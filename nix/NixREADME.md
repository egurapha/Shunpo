# Shunpo with Nix ❄️
Shunpo provides a Nix flake at `nix/flake.nix`.

Testing without installing
---
From the repository root, run

```sh
nix flake check ./nix --no-write-lock-file -L
```

This runs all eight packaged commands in Bash and zsh, each with its own temporary home directory. Your shell startup files, bookmarks, and Nix profile stay unchanged.

Building
---   
1. Within the `nix/` directory, run `nix build .` which will generate a folder called `result/`.  
2. Initialize Shunpo in Bash or zsh with `source result/bin/shunpo_init`.

Installation
---
To install Shunpo using the nix flake,
1. Run `nix profile install .#shunpo` within the `nix/` directory.
2. Open a new terminal and run `source shunpo_init` in Bash or zsh.
3. To load Shunpo automatically, add the following line to `~/.bashrc` for Bash, `${ZDOTDIR:-$HOME}/.zshrc` for zsh, or both files.

```sh
source shunpo_init
```
