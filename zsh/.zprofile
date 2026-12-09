# .zprofile — login shells, after /etc/zprofile (path_helper reorders PATH).
# Terminals (Rex) start login shells; Codex runs `/bin/zsh -lc` for
# every command, so keep this free of forks.

# `brew shellenv`, written out: the eval forked brew (~15 ms) in every login shell.
if [[ -x /opt/homebrew/bin/brew ]]; then
  export HOMEBREW_PREFIX=/opt/homebrew
  export HOMEBREW_CELLAR=/opt/homebrew/Cellar
  export HOMEBREW_REPOSITORY=/opt/homebrew
  path=(/opt/homebrew/bin /opt/homebrew/sbin $path)
  # Completions for brew-installed tools (brew, gh, fd, rg, ...).
  fpath=(/opt/homebrew/share/zsh/site-functions $fpath)
  export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
fi

# Added by OrbStack: command-line tools and integration
source ~/.orbstack/shell/init.zsh 2>/dev/null || :

# Added by Obsidian
export PATH="$PATH:/Applications/Obsidian.app/Contents/MacOS"

# Added by Antigravity CLI installer
export PATH="/Users/theskumar/.local/bin:$PATH"
