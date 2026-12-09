# clove: copy-on-write git worktrees

[clove](https://clove.fast) ([repo](https://github.com/pierre-borckmans/clove), MIT) keeps one **golden image** per repo: a worktree of the base branch with dependencies installed and `.env` files copied. `clove new <branch>` makes a copy-on-write clone of it (an APFS volume per clone on macOS), registers it as a normal git worktree, and reruns only the install steps whose lockfile changed since the golden commit.

Adopted 2026-11-30 on rosey. It replaced worktrunk (`wt`), which was removed on 2026-12-09.

## Setup on this machine

| Piece | Where |
|-------|-------|
| CLI | `brew "pierre-borckmans/tap/clove"` in `brew-manage/Brewfile` |
| Shell integration (cd into new clones, load `CLOVE_*` env on cd, ~10 ms startup) | `zsh/.zshrc`, after the `wt` line |
| Personal config, stowed to `~/.config/clove` | `clove/` package: `repos/<repo>.toml` holds per-repo overrides |
| State (golden images, clone images, trash) | `~/.clove/` (not in dotfiles) |
| Agent setup (`clove agents install`) | run `docs/clove-agents-install.sh`, again after each `brew upgrade clove` |
| Block `git worktree add` for pi agents in managed repos | `~/code/agent-stuff/extensions/clove-guard.ts` (`PI_CLOVE_GUARD=0` disables) |
| Background service (installed 2026-12-01) | `~/Library/LaunchAgents/dev.clove.{mount,refresh,prs}.plist`, logs in `~/.clove/logs/` |

The service's three launchd jobs, all low-priority:

- **mount**, at login: remounts every clone (each is its own volume; a reboot leaves the folders empty) and refills the spare, the premounted clone that makes `clove new` ~0.3 s.
- **refresh**, when a managed repo's `.git/FETCH_HEAD` changes (any fetch or pull) and every 4 h: `clove refresh --all-repos --if-stale`. Builds the next golden generation on a copy, reruns only steps whose inputs changed, swaps it in; clones are untouched. Stale = a step's inputs changed, 24 h old, or 100 commits behind. First run on rosey: 42.5 s, 6 of 11 steps.
- **prs**, every minute: PR state per clone, for the agents' attention lines. Deletes merged clones only with `prune.auto = true` (off).

Onboard a repo once, from inside it:

```shell
clove config          # shows the detected steps (pnpm/uv/... per folder) and .env files it will copy
clove init -y         # builds the golden image
clove doctor          # checks image format, steps, golden freshness
```

Run `clove init` and `clove deinit` from your own terminal, not from a pi agent: see the PATH gotcha.

## Daily use

```shell
clove new feat/x            # branch (new, local or from origin); cds into it
clove new pr:123            # a PR
clove new feat/x -x pi      # and start an agent in it
clove ls                    # clones with branch, changes, own disk
clove rm feat-x             # to the trash for 7 days; `clove restore feat-x` brings it back
clove update                # rebase the clone on the base, rerun changed steps
clove checkpoint / rewind   # freeze and restore a clone's working state
clove                       # terminal UI
```

Inside a clone, `CLOVE_PORT_OFFSET` (10, 20, ...) keeps dev servers apart: `PORT=$((3000 + CLOVE_PORT_OFFSET))`.

## Agents

Installed 2026-12-01. In repos clove manages:

| Agent | Gets | New worktrees |
|-------|------|---------------|
| pi | `clove_new`/`clove_list`/`clove_remove` tools and a system-prompt hint (`~/.pi/agent/extensions/clove.js`), skill, `AGENTS.md` block; `clove-guard.ts` blocks bash `git worktree add` | clones |
| Claude Code | `WorktreeCreate`/`WorktreeRemove` hooks, skill, `CLAUDE.md` block | `--worktree` and subagent worktrees: clones. A Bash `git worktree add` is asked against, not blocked |
| Codex | `~/.codex/AGENTS.md` block | asked only |

Still plain: pi-web agent worktrees, pi subagents with `isolation: worktree`, pi-pocket, ultimate, `wt`, and `git worktree add` typed by hand. They call git directly.

- **Use the script, not `clove agents install`.** clove refuses to write through a symlink, and `~/.claude/settings.json` (dotfiles) and `~/.pi/agent/AGENTS.md` (agent-stuff) are symlinks. The script runs it against a temp HOME and copies the result back. Commit only clove's lines in those two repos.
- **`clove agents status` shows both symlinked files as `outdated`** whatever they hold: it doesn't read symlinks. The other five rows should say `installed`.
- **Claude Code runs `clove hook attention` after every tool call** (`PostToolUse`) and on each prompt: one line when a clone's PR fails checks, gets change requests, conflicts or merges.

## Measured on rosey (2026-11-30)

macOS 27.0.1, clove 0.1.34, warm pnpm and uv caches. Baseline script: [`clove-baseline.sh`](clove-baseline.sh) (plain `git worktree add` plus the same 11 installs: 8 pnpm, 1 npm, 2 uv), run with `intercepted-commands` off PATH (see Gotchas).

| | `git worktree add` + installs | `clove new` |
|---|---|---|
| Time to a usable worktree | 7.1 s | 0.3 s (spare clone claimed) |
| Real disk per worktree (APFS free-space delta) | ~194 MB | ~7 MB |
| One-time cost | none | `clove init` 28 s, golden image 3.5 GB |
| Branch with 4 changed pnpm lockfiles | | 6.5 s, reran only those 4 installs |

Proof the clone works: dashboard `uv run pytest` 2898 passed, `cli` typecheck clean and 50/50 tests, `git status` clean.

`du` overstates worktree disk on APFS: pnpm and uv clone files from their caches, so a worktree that `du` calls 3.3 GB cost 194 MB. The golden image is its own volume, so it cannot share blocks with those caches: 3.5 GB once per repo.

## Gotchas

- **Fixed 2026-12-01 (agent-stuff `9fd5b2a`: `python -I` probes skip `uv run`; repro 20 s → 0.08 s). History:** the `python` shim in `~/code/agent-stuff/intercepted-commands` stalled `uv sync` for 10 minutes when the project needs a Python that uv does not manage (rosey's dashboard pins 3.15). uv asks each `python` on PATH for its version, the shim runs `uv run`, and that waits on the project lock the outer `uv sync` holds until uv's 300 s lock timeout, once for `python3` and once for `python`. Only installs run from a pi agent are hit: `extensions/uv.ts` puts the shim on PATH for pi's bash tool, and a login shell resolves `python3` to Homebrew. Fix tracked in agent-stuff todo `TODO-1a633401`. Workaround until the shim is fixed: install a stable patch release, e.g. `uv python install 3.15.1`. Plain `uv python install 3.15` is a no-op when a beta such as 3.15.0b3 is already installed, and uv skips pre-releases for a `3.15` request, so it still searches PATH. Check with `uv sync -v`: `Skipping pre-release installation` means it is still broken. Done on this machine 2026-11-30; dashboard `uv sync` went from ~600 s to 1 s.
- **Nested project cap**: clove installs at most `nested_installs` projects per language (default 10) and installs none of that language past it, reported only in `clove status`/`clove doctor`. rosey sits at 9 JS projects, so `clove/clove/repos/rosey.toml` raises it to 20.
- **Python venvs record absolute paths.** For uv projects clove relocates them into each clone (`move venvs`, ~150 ms) and skips `uv sync` while `uv.lock` is unchanged; the clone's `pytest` shebang pointed at the clone's own `.venv`. cargo `target/` does rebuild per clone.
- **Submodules are not set up** in clones. None of rosey's worktrees used `rosey-actions` or `rosey-demo`; run `git submodule update --init` in a clone that needs them.
- **`clove adopt` keeps tracked and untracked changes, not ignored files.** It stashes changes (untracked too), detaches the old worktree, makes the clone at `<repo>.clove/<name>/rosey`, applies the stash, then `git worktree remove`s the old folder. Ignored files there (local `rosey_dashboard.db`, a custom `memory/.env.memory`, Terraform `terraform.tfvars`/`.env.terraform`/`backend.hcl`) are deleted, and the clone gets the golden's copies instead. Back them up first and copy them into the clone after. Detached and locked worktrees are refused. The path changes, so pi sessions recorded under the old path stay on disk but `pi -c` in the clone starts fresh.
- **Removing a plain worktree has no trash.** `clove rm` on a worktree clove didn't make, and a manual `clove prune`, run `git worktree remove`: ignored files go for good. Only clones go to the 7-day trash. The service's auto-prune touches clones only, never plain worktrees.
- **The service jobs run with the PATH of whoever last wrote them** (harmless for `uv sync` since the shim fix; keep them on the login PATH anyway). `clove service install`, `init`, `deinit` and clove's self-upgrade all rewrite the plists with the caller's `$PATH`. From a pi agent that puts `agent-stuff/intercepted-commands` (the python shim above) first, and a background refresh can stall on `uv sync`. Check: `grep -l intercepted-commands ~/Library/LaunchAgents/dev.clove.*.plist` prints nothing. Fix: `env -i HOME=$HOME USER=$USER TERM=xterm-256color SHELL=/bin/zsh /bin/zsh -lic 'clove service install'` (ignore the `zle` warning).
- **One mounted volume per clone**, plus a spare clone kept mounted per repo. Mounts do not survive a reboot without the service.
- **Tools that call `git worktree add` themselves still make plain worktrees**: pi-pocket (`~/code/pi-pocket/src/server/worktrees.ts`), ultimate (`~/code/ultimate/extensions/workspaces/tree.ts`) and pi-web. They would need to call `clove new --json` in repos where `clove doctor` passes.

## Why clove over the alternatives

Compared 2026-11-30 by reading each repo:

- **git-cow** (v0.1.0): refuses repos with `.gitmodules` and falls back to plain `git worktree add`, so it does nothing for rosey. Copies build output from your checkout instead of running installs, and skips `.env`.
- **rift** (v0.0.13, "early software"): copies the whole folder including `.git`, so a workspace is a separate repo on a detached HEAD, not a worktree. Drops `node_modules`, `.venv`, `dist`, `build` by default. Good for forking uncommitted state; wrong shape for branch-to-PR work. Only OpenCode integration.
- **worktrunk** (`wt`): hooks and `copy-ignored` reflink file by file, so time grows with file count. On a repo rosey's size the gap is small; it widens on big monorepos.
- **Zed Delta**: the same copy-on-write idea, built into the Delta editor, not a standalone tool.

## Other repos worth onboarding

From a scan of `~/work` and `~/code` on 2026-11-30, ranked by worktree use and install weight:

| Repo | Why | Watch for |
|------|-----|-----------|
| `~/work/fueled/cs-lewis-backend` | 7 worktrees, active, npm + uv at the root | 3 of its 7 worktrees have no deps installed, so check what a working clone needs |
| `~/work/odyssey/odyssey-web` | 1.1 GB node_modules, Cursor made 6 agent worktrees | inactive since 2026-02 |
| `~/work/skuup/skuup-services` | 732 MB node_modules, pnpm + 3 npm | inactive since 2026-09 |

Skip: bare-layout repos (2ndfloor-backend, copa-backend), repos without lockfiles, and `ct-wordpress` (31 nested `package-lock.json`, over the cap unless `nested_installs` is raised).

## Undo

```shell
clove agents remove                   # fails on the two symlinks: delete the clove:begin..end block
                                      # and the 4 clove hooks from those files by hand
clove service uninstall               # the three launchd jobs
clove rm --all && clove trash empty   # per repo, removes clones
clove deinit                          # per repo, deletes the golden image and state
brew uninstall clove
```

Then remove the `clove` line from `zsh/.zshrc`, `stow -D --target="$HOME/.config" clove`, and `extensions/clove-guard.ts` from agent-stuff.
