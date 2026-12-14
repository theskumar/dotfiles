#!/usr/bin/env bash
set -euo pipefail

# Usage: ./install.sh [--update]
#   (default)  stow packages, install missing third-party plugins; no upgrades
#   --update   also pull/upgrade third-party plugins (rex-extrakto, yazi)
UPDATE=0
for arg in "$@"; do
    case "$arg" in
        --update) UPDATE=1 ;;
        -h|--help) sed -n '4,6p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg (try --help)" >&2; exit 1 ;;
    esac
done

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES"

OS="$(uname -s)"

COMMON=(shell zsh git vim tools ssh fonts claude pi)

XDG=(starship tmux ghostty rex gh gh-dash lazygit jj mise sesh zed tmuxinator clove helix karabiner newsboat yazi)

case "$OS" in
    Darwin)
        OS_PKGS=(macos)
        XDG+=(omniwm pi-web pi-pocket)
        ;;
    Linux)
        OS_PKGS=(linux)
        ;;
    FreeBSD)
        OS_PKGS=(freebsd)
        ;;
    *)
        OS_PKGS=()
        ;;
esac

mkdir -p "$HOME/.config"

# Claude Code rewrites ~/.claude/settings.json when you change the model, theme,
# output style, or effort level. If it replaces the symlink with a real file,
# stow aborts. Absorb the file back into the repo first, then let stow relink it.
CLAUDE_SETTINGS="$HOME/.claude/settings.json"
if [ -f "$CLAUDE_SETTINGS" ] && [ ! -L "$CLAUDE_SETTINGS" ]; then
    echo "==> Absorbing unlinked ~/.claude/settings.json into the claude package"
    cp "$CLAUDE_SETTINGS" "$DOTFILES/claude/.claude/settings.json"
    rm "$CLAUDE_SETTINGS"
fi

# Pi writes ~/.pi/agent/settings.json in place, so the link normally survives.
# Absorb it the same way if something replaced the link with a real file.
PI_SETTINGS="$HOME/.pi/agent/settings.json"
if [ -f "$PI_SETTINGS" ] && [ ! -L "$PI_SETTINGS" ]; then
    echo "==> Absorbing unlinked ~/.pi/agent/settings.json into the pi package"
    cp "$PI_SETTINGS" "$DOTFILES/pi/.pi/agent/settings.json"
    rm "$PI_SETTINGS"
fi

echo "==> Stowing common packages to \$HOME"
stow --target="$HOME" --restow "${COMMON[@]}"

echo "==> Stowing XDG packages to \$HOME/.config"
stow --target="$HOME/.config" --restow "${XDG[@]}"

if [ ${#OS_PKGS[@]} -gt 0 ]; then
    echo "==> Stowing OS-specific packages ($OS)"
    stow --target="$HOME" --restow "${OS_PKGS[@]}"
fi

if command -v brew >/dev/null 2>&1; then
    echo "==> Setting up Homebrew tap"
    brew tap theskumar/tap 2>/dev/null || true
    brew trust theskumar/tap 2>/dev/null || true
fi

if [ ! -f "$HOME/.gitignore" ]; then
    echo "==> Copying global .gitignore (stow skips .gitignore files)"
    cp "$DOTFILES/.gitignore" "$HOME/.gitignore"
fi

if command -v ya >/dev/null 2>&1 && [ -f "$HOME/.config/yazi/package.toml" ]; then
    if [ "$UPDATE" = 1 ]; then
        echo "==> Upgrading yazi plugins"
        ya pkg upgrade || true
    else
        echo "==> Installing yazi plugins"
        ya pkg install || true
    fi
fi

REX_EXTRAKTO="$HOME/.config/rex/plugins/rex-extrakto"
if command -v git >/dev/null 2>&1; then
    if [ ! -d "$REX_EXTRAKTO/.git" ]; then
        echo "==> Installing rex-extrakto plugin"
        git clone -q https://github.com/iloveitaly/rex-extrakto.git "$REX_EXTRAKTO" || true
    elif [ "$UPDATE" = 1 ]; then
        echo "==> Updating rex-extrakto plugin"
        git -C "$REX_EXTRAKTO" pull -q --ff-only || echo "    skipped: local changes or diverged history"
    fi
    command -v rex >/dev/null 2>&1 && rex config reload >/dev/null 2>&1 || true
fi

echo "==> Done. Run 'source ~/.zshrc' to reload shell."
