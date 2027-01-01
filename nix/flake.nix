{
  description = "Shunpo: A minimalist shell tool for quick directory navigation";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      # Intel macOS is available when using a Nixpkgs input that still supports it.
      supportedSystems = builtins.filter (system: builtins.elem system nixpkgs.lib.systems.flakeExposed)
        [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems (system:
        let pkgs = import nixpkgs { inherit system; };
        in f pkgs
      );
    in
    {
      packages = forAllSystems
        (pkgs: {
          default = self.packages.${pkgs.stdenv.hostPlatform.system}.shunpo;
          shunpo = pkgs.stdenvNoCC.mkDerivation {
            pname = "shunpo";
            version = nixpkgs.lib.removeSuffix "\n" (builtins.readFile ../src/VERSION);
            src = builtins.path { path = ../src; };
            buildInputs = [ pkgs.bash ];

            installPhase = ''
              # Generate installation directories and files.
              INSTALL_DIR=$out/bin
              SCRIPT_DIR=$out/scripts
              mkdir -p $INSTALL_DIR
              mkdir -p $SCRIPT_DIR

              # Store scripts in SCRIPTS_DIR.
              cp $src/* $SCRIPT_DIR

              # Write initialization file that must be sourced.
              SHUNPO_INIT=$INSTALL_DIR/shunpo_init
              cat > "$SHUNPO_INIT" <<'INIT_EOF'
# Create default config file if it doesn't exist.
SHUNPO_CONFIG_DIR=''${XDG_CONFIG_HOME:-$HOME/.config}/shunpo
SHUNPO_CONFIG_FILE=$SHUNPO_CONFIG_DIR/config
if [ ! -f "$SHUNPO_CONFIG_FILE" ]; then
    mkdir -p "$SHUNPO_CONFIG_DIR"
    cat >"$SHUNPO_CONFIG_FILE" <<'CONFIG_EOF'
# Shunpo Configuration
# Selection keys (exactly 10 characters, one per menu item)
# Reserved keys that cannot be used: n, p, b
# sg, sr, and sj accept these same keys for the first page.
SHUNPO_SELECTION_KEYS="asdfghjkl;"
CONFIG_EOF
fi
unset SHUNPO_CONFIG_DIR SHUNPO_CONFIG_FILE
INIT_EOF
              echo "export SHUNPO_DIR=$out" >> "$SHUNPO_INIT"
              echo "source $SCRIPT_DIR/commands.sh" >> "$SHUNPO_INIT"
              chmod +x $SHUNPO_INIT # not necessary, but keep for auto-complete.
            '';


            meta = {
              description = "Shunpo: A minimalist shell tool for quick directory navigation";
              license = nixpkgs.lib.licenses.mit;
              maintainers = [ "egurapha" ];
              platforms = supportedSystems;
            };
          };
        });

      checks = forAllSystems (pkgs: {
        shells = pkgs.runCommand "shunpo-shells" {
          nativeBuildInputs = [ pkgs.ncurses pkgs.fzf ];
        } ''
          export TERM=xterm-256color
          export init=${self.packages.${pkgs.stdenv.hostPlatform.system}.shunpo}/bin/shunpo_init
          for shell in ${pkgs.bash}/bin/bash ${pkgs.zsh}/bin/zsh; do
            shell_name=$(basename "$shell")
            echo "Testing ''${shell_name^} ($shell)"
            export HOME="$TMPDIR/$shell_name"
            mkdir -p "$HOME/parent/first child" "$HOME/parent/second"
            "$shell" -c '
              source "$init" &&
              [[ $(shunpo --version) == "Shunpo v${self.packages.${pkgs.stdenv.hostPlatform.system}.shunpo.version}" ]] &&
              shunpo >help.txt && grep -Fxq "[Commands]" help.txt &&
              grep -Fxq "[Navigation]" help.txt && grep -Fxq "[Setup]" help.txt &&
              grep -Fxq "[Configuration]" help.txt &&
              grep -Fq "enabled ($(command -v fzf))" help.txt &&
              cd "$HOME/parent/first child" && sb && cd ../second && sb &&
              sj -f <<<parent && [[ "$PWD" == "$HOME/parent" ]] &&
              sd -f <<<scnd && [[ "$PWD" == "$HOME/parent/second" ]] &&
              sg -f <<<frst && [[ "$PWD" == "$HOME/parent/first child" ]] &&
              sr -f <<<scnd && ! sg s &&
              shunpo fzf <<<y && shunpo >help.txt && grep -Fq "disabled" help.txt &&
              shunpo uninstall </dev/null >removal.txt && grep -q "Nix" removal.txt &&
              test -f "$HOME/.config/shunpo/config" &&
              sl <<<a &&
              sj s && [[ "$PWD" == "$HOME/parent" ]] &&
              sg <<</a && [[ "$PWD" == "$HOME/parent/first child" ]] &&
              sj s && sd <<</a && [[ "$PWD" == "$HOME/parent/first child" ]] &&
              shunpo fzf <<<y && shunpo >help.txt && grep -Fq "enabled (" help.txt &&
              ! grep -q "^SHUNPO_FZF_PATH=" "$HOME/.config/shunpo/config" &&
              sr a && sb && sc
            ' </dev/null >menu.log || {
              cat menu.log
              exit 1
            }
            echo "All eight commands passed in ''${shell_name^}"
          done
          touch "$out"
        '';
      });

      devShells = forAllSystems (pkgs: {
        shunpo = pkgs.mkShell {
          buildInputs = [ pkgs.bash pkgs.zsh pkgs.bats ];
        };
      });
    };
}
