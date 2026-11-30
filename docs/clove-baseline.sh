#!/usr/bin/env zsh
# Baseline for rosey: plain `git worktree add` + the 11 installs clove detected.
# Usage: clove-baseline.sh <rosey-checkout> <dest>. Prints per-step seconds, total, du and APFS free-space delta.
# Remove the worktree afterwards: git -C <rosey-checkout> worktree remove --force <dest>
set -euo pipefail
zmodload zsh/datetime
repo=$1 dest=$2
free_kb() { df -k "$HOME" | awk 'NR==2{print $4}'; }
log=$(mktemp)
t() { local s=$EPOCHREALTIME; ( cd "${3:-$dest}" && eval "$2" ) >"$log" 2>&1 || { echo "  FAILED $1"; tail -5 "$log"; }; printf "  %-28s %6.2fs\n" "$1" $((EPOCHREALTIME - s)); }

f0=$(free_kb); s0=$EPOCHREALTIME
t "git worktree add" "git worktree add --detach $dest origin/main" "$repo"
for d in agents/code-reviewer agents/qa agents/qa-mobile cli libs/auth libs/stacks memory/control-plane website; do
  t "pnpm $d" "cd $d && pnpm install --prefer-offline --frozen-lockfile"
done
t "npm dashboard/e2e" "cd dashboard/e2e && npm ci --prefer-offline --no-audit --no-fund"
t "uv dashboard" "cd dashboard && env -u PYTHONPATH uv sync --frozen"
t "uv memory" "cd memory && env -u PYTHONPATH uv sync --frozen"
for f in dashboard/.env memory/.env.memory; do cp "$repo/$f" "$dest/$f"; done
printf "TOTAL %.2fs\n" $((EPOCHREALTIME - s0))
sync; sleep 2
echo "du: $(du -sh $dest | cut -f1)   APFS free delta: $(( (f0 - $(free_kb)) / 1024 )) MB"
