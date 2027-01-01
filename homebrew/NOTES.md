# Shunpo for Homebrew Core

The draft formula still points to [v1.1.0](https://github.com/egurapha/Shunpo/releases/tag/v1.1.0), which lacks [shunpo-setup](shunpo-setup). Use the local build below until the helper ships.
Once v1.1.1 is published, update the formula's URL and SHA-256 and rerun the package checks before submitting.
Only [shunpo.rb](shunpo.rb) goes into `Homebrew/homebrew-core` at `Formula/s/shunpo.rb`.
The [development scripts](dev_scripts/) and [PR draft](pull-request.md) stay here.

## Try unreleased changes

From the repository root, use `install` for the first build or `reinstall` to update an existing local copy.

```sh
./homebrew/dev_scripts/local.sh install
./homebrew/dev_scripts/local.sh reinstall
./homebrew/dev_scripts/local.sh test
./homebrew/dev_scripts/local.sh uninstall
```

The helper uses your Homebrew installation and a dedicated `local/shunpo-test`
tap. Each build packages `src/`, `homebrew/shunpo-setup` and `LICENSE`, including uncommitted
changes. `test` runs `brew test` and the Bash and Zsh checks on the installed copy.
The helper leaves startup files, bookmarks and configuration alone and refuses
to replace Shunpo from another tap. Uninstalling keeps the local tap for reuse.
For persistent setup, run `shunpo-setup bash` or `shunpo-setup zsh`, then open
a new terminal. Bash setup uses an existing `.bash_profile` on macOS and
`.bashrc` otherwise. Zsh setup uses `.zshrc` and respects `ZDOTDIR`.

To try Shunpo in the current shell, run

```sh
source "$(brew --prefix shunpo)/share/shunpo/shunpo.sh"
shunpo
```

## Prepare the Core branch

If you installed a local test build, run `./homebrew/dev_scripts/local.sh uninstall`
before testing Core in the same Homebrew installation. Both use the name `shunpo`.

Check for [existing submissions](https://github.com/Homebrew/homebrew-core/pulls?q=is%3Apr+shunpo+in%3Atitle)
and fork [Homebrew Core](https://github.com/Homebrew/homebrew-core/fork). Start in this Shunpo checkout.

```sh
shunpo_repo="$PWD"
brew tap --force homebrew/core
cd "$(brew --repository homebrew/core)"
git status --short
```

Use a clean Core checkout. Run the following commands from there.

```sh
git fetch origin main
git switch -c shunpo origin/main
cp "$shunpo_repo/homebrew/shunpo.rb" Formula/s/shunpo.rb
git add Formula/s/shunpo.rb
```

## Verify the package

```sh
export HOMEBREW_NO_INSTALL_FROM_API=1
brew install --build-from-source shunpo
brew test shunpo
brew audit --new --strict shunpo
brew livecheck shunpo
brew lgtm --online
"$shunpo_repo/homebrew/dev_scripts/test.sh" homebrew/core/shunpo
git diff HEAD -- Formula/s/shunpo.rb
```

The formula installs the released scripts without running the interactive installer.
The test helper uses temporary homes and exercises Bash and Zsh. It also tests
automatic detection and fuzzy search when `fzf` is on `PATH`.

Homebrew manages upgrades and removal. Run `brew uninstall shunpo` to remove the
package. Bookmarks and configuration stay in their usual locations. You can
remove the `shunpo.sh` line from your shell's startup file or keep it for a reinstall.

## Submit

Review the formula and [PR draft](pull-request.md) personally. If the Core fork
remote already exists, skip the remote setup command.

```sh
git add Formula/s/shunpo.rb
git commit -m "shunpo 1.1.1 (new formula)"
git remote add egurapha git@github.com:egurapha/homebrew-core.git
git push -u egurapha shunpo
```

Open the PR against `Homebrew/homebrew-core:main` using the commit title. Keep the
[Core PR template](https://github.com/Homebrew/homebrew-core/blob/main/.github/PULL_REQUEST_TEMPLATE.md)
first and check only items you've completed. Append the [draft](pull-request.md)
below the checklist, with the disclosure visible in the initial PR.
Follow [Core's PR guidance](https://github.com/Homebrew/homebrew-core/blob/main/AGENTS.md#pr-description-template)
and add your estimate of the AI contribution and the checks you personally ran
on the published release. The draft reports automated checks on a local snapshot.

[Homebrew's contribution rules](https://docs.brew.sh/How-To-Open-a-Homebrew-Pull-Request)
require disclosure of AI assistance, human review and authorship, and personal
responses to maintainers without AI assistance. Non-maintainers may have one
AI-assisted PR open at a time.

If a newer release ships first, update the archive URL, SHA-256, commit title,
and PR draft, then repeat the build and checks.
