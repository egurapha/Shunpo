class Shunpo < Formula
  desc "Bookmark directories and jump between them in Bash and Zsh"
  homepage "https://github.com/egurapha/Shunpo"
  url "https://github.com/egurapha/Shunpo/archive/refs/tags/v1.1.0.tar.gz"
  sha256 "6daaa8b1f3140696eb37dc2199a830e9f1b56e07ede61f3f1acb5c73ffe45ee5"
  license "MIT"

  deny_network_access!

  def install
    libexec.install "src" => "scripts"
    bin.install "homebrew/shunpo-setup"
    (pkgshare/"shunpo.sh").write <<~SH
      export SHUNPO_DIR="#{opt_libexec}"
      source "$SHUNPO_DIR/scripts/commands.sh"
    SH

    # Route the upstream uninstall command to Homebrew without editing shell startup files.
    (libexec/"scripts/confirm_uninstall.sh").write <<~SH
      #!/bin/sh
      echo 'Run "brew uninstall shunpo" to remove Shunpo.'
      echo 'You can also remove the shunpo.sh line from .bash_profile, .bashrc or .zshrc.'
    SH
    chmod 0755, libexec/"scripts/confirm_uninstall.sh"
  end

  def caveats
    <<~EOS
      [!] SETUP REQUIRED
      Run one of these commands to enable Shunpo in your shell.

      -- Bash --
      shunpo-setup bash

      -- Zsh --
      shunpo-setup zsh

      Open a new terminal and run "shunpo" to check your configuration.
      (For optional fuzzy search, run "brew install fzf".)
    EOS
  end

  test do
    ENV["XDG_CONFIG_HOME"] = testpath/"config"
    ENV["XDG_DATA_HOME"] = testpath/"data"
    (testpath/"first project").mkpath
    system "bash", "-ec", <<~SH
      source "#{pkgshare}/shunpo.sh"
      cd "first project"
      sb
      cd ..
      sg a
      test "$PWD" -ef "#{testpath}/first project"
      sr a
    SH
    refute_path_exists testpath/"data/shunpo/.shunpo_bookmarks"
  end
end
