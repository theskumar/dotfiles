# Zsh Configuration: Optimization Log & Open Items

Living document tracking startup-perf and correctness work on `zsh/.zshrc` and
supporting files (`zsh/.zshenv`, `shell/.profile`, `zsh/.zsh/lib/completions.zsh`).

Benchmark cold start with:

```zsh
for i in {1..5}; do time zsh -i -c exit; done
```

Profile in-shell with:

```zsh
zmodload zsh/zprof    # uncomment line 1 of .zshrc
exec zsh
zprof
```

---

## ✅ Applied

| Change | Commit | Notes |
| --- | --- | --- |
| Remove duplicate `source ~/.profile` | `9413d13` | One source path through `.zshenv`/`.zshrc`. |
| `zcompile .zcompdump` + fixed cache check | `8344221` | ~30–80 ms. |
| Strengthen history settings | `bab9172` | `HISTFILE`, sharing, timestamps, dedup. |
| Defer compdef calls until turbo `compinit` | `d064e9b` | Shim queues pre-compinit `compdef`s, replayed in `atinit`. |
| Move PATH setup to `.zshenv` | `a828df7` | `typeset -U path PATH`; non-interactive shells see it. |
| Add navigation / globbing setopts | `b6ac092` | `AUTO_CD`, `AUTO_PUSHD`, `EXTENDED_GLOB`, etc. |
| Clean up duplicate / dead completion zstyles | `5f5dd8d` | Dropped `_approximate`, fixed `$ZSH` cache path, deduped `matcher-list`/`menu`. |
| Group `.zshrc` into labeled sections | `dab2603` | 1-Options, 2-PATH, 3-fpath, 4-Plugins, 5-compinit, 6-Keybindings, 7-Tools, 8-Prompt. |
| Drop `fnm` (mise replaces it) | `7e9736f` | Saves ~30–80 ms. |
| `mise activate --shims` mode | (in `7e9736f`) | No precmd hook; ~17 ms shell startup vs. ~10–30 ms per shim invocation. |
| Drop `OMZP::git`, inline used aliases | `76beb88` | Eliminated alias-clobber after first prompt; one less network/IO dep. |
| Track global `mise` config via stow | `e90bab6` | Reproducible toolchain across machines. |
| Avoid 5 `brew --prefix` forks at startup | `a084558` | Hardcoded `$HOMEBREW_PREFIX/opt` lookup; ~180 ms. |

### Agent audit (Dec 2026)

Agents start far more shells than I do: since May, pi ran ~54k shell commands,
Claude Code ~400 and Codex ~120, against ~6.9k typed into a terminal (Nov: 161
human vs ~9.9k agent). Measured with a PTY for human shells and `</dev/null`
for agent shells:

| Shell | Before | After |
| --- | --- | --- |
| Terminal, `zsh -i -c exit` | 261 ms | 42 ms |
| Terminal login, `zsh -l -i -c exit` | 277 ms | 45 ms |
| Agent, `zsh -i -c exit` without TTY | 261 ms | 13 ms (bare zsh) |
| Agent per command, `zsh -l -c true` | 24 ms | 9 ms |

| Change | Notes |
| --- | --- |
| Agent gate in `.zshrc`, `.profile`, `.osx` | Shells without a TTY get env + PATH only: no plugins, prompt, completion, aliases or functions. Claude Code's snapshot of `.zshrc` was 3,862 lines (zinit internals included). |
| Command-shadowing aliases are TTY-only | `cc` (was `claude --dangerously-skip-permissions`), `du -hs`, `df -h`, `ls`, `grep`, `w`, `dc`, `gc`, `grm`, `whois`, `ip`, `mosh`, `halt`, `reboot`. Indented in `.aliases`, so pi's `shellCommandPrefix` (evals `^alias` lines) skips them. |
| `ls` color fix | `--color` (always) leaked ANSI codes into 39 of 76 Claude Code `ls` outputs. Now `--color=auto`, picked after gnubin is on PATH (BSD `-G` used to hit GNU ls in fresh shells). |
| bun completion after compinit | `~/.bun/_bun` ran a full `compinit` at startup (~30 ms) and rewrote `.zcompdump` every shell. Now sourced in `_after_compinit`. |
| `_cache_eval` for zoxide, wt, clove, starship | Output cached in `~/.cache/zsh`, rebuilt when the binary or `.zshrc` is newer. clove's nested `COMPLETE=zsh clove` and starship's `PROMPT2` fork are baked into the cache. |
| uv completion as autoloaded `_uv` | `~/.cache/zsh/completions/_uv` on fpath; was a 70 ms eval per shell. |
| mise shims as a plain PATH entry | `mise activate --shims` only printed `export PATH=...shims:$PATH`. |
| `.zprofile` tracked, `brew shellenv` written out | Saved ~15 ms per login shell; Codex runs `/bin/zsh -lc` per command (it never reads `.zshrc`). |
| Fork-free prompt divider, `.profile`, `.osx`, `completions.zsh` | `${(l::─:)}` instead of `printf`+`seq`; `$OSTYPE` instead of `uname`; `$USER` instead of `whoami`; ssh hosts read without `cat \| sed`. |
| zinit files byte-compiled | `zcompile` on `~/.local/share/zinit/zinit.git/zinit*.zsh`, ~5 ms. Not in the repo; `zinit self-update` may need it again. |

---

## 🔴 Open items

### 1. zinit itself is the largest cost left (~16 ms of 42)

Replacing it with plain clones (owned by `install.sh`) plus a deferred loader
such as `romkatv/zsh-defer` would bring a terminal shell near 25 ms.

### 2. Address the `# fixme` in `completions.zsh`

`zsh/.zsh/lib/completions.zsh` opens with:

```zsh
# fixme - the load process here seems a bit bizarre
```

The file mixes setopts, `WORDCHARS`, `bindkey`, host-completion data harvesting,
and zstyles in one place. Split:

- shell behavior (`setopt`, `WORDCHARS`, `bindkey`) → top of `.zshrc` §1
- host completion list building → its own helper, only if SSH completion is used
- zstyles → stay here, renamed to e.g. `completion-styles.zsh`

This is maintainability, not perf — defer until something concretely breaks.

### 3. GNU coreutils on PATH for agents

`.osx` puts coreutils, findutils and grep gnubin ahead of the BSD tools.
Agents started from a terminal (pi, Claude Code) inherit that PATH, so
BSD-style commands such as `stat -f` or `date -v` get GNU behavior. pi-web,
started by launchd, gets the BSD tools. No breakage seen in the logs yet.

---

## Reference: file responsibilities

| File | Sourced for | Purpose |
| --- | --- | --- |
| `~/.zshenv` | all zsh (incl. scripts, cron) | env vars + PATH only |
| `~/.zprofile` | login shells | Homebrew env (no fork), OrbStack, installer PATH lines |
| `~/.zshrc` | interactive shells | env for all; plugins, prompt, completion, keybindings only with a TTY |
| `~/.profile` (via `.zshrc`) | interactive shells | env (`~/.{exports,extra}` + OS file) for all; `~/.{aliases,functions}` only with a TTY |
