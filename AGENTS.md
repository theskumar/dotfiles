## Project

Dotfiles managed with GNU Stow. Each top-level directory is a stow package.

## Structure

- Packages targeting `$HOME`: shell, zsh, git, vim, tools, ssh, fonts, macos, linux, freebsd, xmonad
- Packages targeting `$HOME/.config`: ghostty, rex, gh, gh-dash, lazygit, mise, sesh, zed, omniwm, starship, tmux, tmuxinator, worktrunk, clove
- `karabiner/` targets `$HOME/.config` (plain JSON, no build step)
- `bin/` is not stowed (added to PATH via .exports)
- `brew-manage/` is a git submodule: `Brewfile` (declarative Homebrew package source) + analysis tools symlinked into `bin/` (`brew-info`, `brew-deps-graph`)
- `install.sh` is the entry point

## Commands

```shell
# Install all packages (offline-safe: installs missing plugins, upgrades nothing)
./install.sh

# Same, plus pull/upgrade third-party plugins
./install.sh --update

# Stow a single package
stow --target="$HOME" <package>
stow --target="$HOME/.config" <package>

# Unstow
stow -D --target="$HOME" <package>

# Dry run
stow -nv --target="$HOME" <package>
```

## Conventions

- Use `git mv` to move files and keep history
- Never commit secrets (API keys, tokens, credentials)
- Stow ignores `.gitignore` files by default. `install.sh` copies the global gitignore.

## Homebrew packages

- Edit the package list in `brew-manage/Brewfile` (the submodule), not in `setup/setup_mac.sh`.
- `setup/setup_mac.sh` runs `brew bundle --file=brew-manage/Brewfile`, then handles non-brew installs (bun, `npm -g`, `gh` extensions).
- Commit Brewfile changes inside the submodule and push to `theskumar/brew-manage`, then record the new submodule pointer in this repo.

## Third-party plugins

Plugins fetched from other repos (rex-extrakto in `~/.config/rex/plugins/`, yazi packages pinned in `yazi/yazi/package.toml`) live outside stow. `install.sh` owns them:

- Plain run installs a missing plugin and leaves an existing one at its current version.
- `--update` upgrades it. Upgrades are opt-in, because each one runs new upstream code.
- To add a plugin, put both branches in `install.sh` next to the rex-extrakto block, and load it from config with a guard so a missing plugin leaves the config working (see the `pcall(dofile, ...)` in `rex/rex/init.lua`).
- After `--update`, commit the changed `yazi/yazi/package.toml`; it records the new revisions.
