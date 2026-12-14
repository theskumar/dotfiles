## Project

Dotfiles managed with GNU Stow. `install.sh` is the entry point and the source of truth for packages: `COMMON` stows to `$HOME`, `XDG` to `$HOME/.config`, `OS_PKGS` per OS. Add a new package to the right array.

## Structure

- Not stowed: `bin/` (on PATH via `.exports`), `setup/`, `docs/`, `brew-manage/`.
- `brew-manage/` is a git submodule: `Brewfile` plus analysis tools symlinked into `bin/` (`brew-info`, `brew-deps-graph`).
- `claude/` and `pi/` hold agent settings the apps rewrite through the symlink. Commit those diffs as config changes; `install.sh` absorbs a settings file whose link got replaced.

## Commands

- `./install.sh`: stow everything, install missing plugins, upgrade nothing (offline-safe).
- `./install.sh --update`: also pull and upgrade third-party plugins.
- One package: `stow --target="$HOME" <package>` or `--target="$HOME/.config"`; `-D` unstows, `-nv` is a dry run.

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
