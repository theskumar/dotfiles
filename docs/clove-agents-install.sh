#!/usr/bin/env bash
# `clove agents install` for this machine. Rerun after `brew upgrade clove`.
#
# clove refuses to write through symlinks, and two of its targets are symlinks here:
# ~/.claude/settings.json (into dotfiles) and ~/.pi/agent/AGENTS.md (into agent-stuff).
# So: run it against a temp HOME seeded with copies, then copy every file it wrote back
# to the real path (cp writes through a symlink into its target), and fix the paths in
# clove's install record. Commit the two repo files afterwards, clove's lines only.
set -euo pipefail
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

for d in .claude .codex .pi/agent; do [ -d "$HOME/$d" ] && mkdir -p "$T/$d"; done
for f in .claude/settings.json .claude/CLAUDE.md .codex/AGENTS.md .pi/agent/AGENTS.md; do
  [ -e "$HOME/$f" ] && cp -L "$HOME/$f" "$T/$f"
done

HOME="$T" clove agents install

jq -r '.written | keys[]' "$T/.clove/agents.json" | while read -r p; do
  rel=${p#"$T"/}
  mkdir -p "$(dirname "$HOME/$rel")"
  cp "$T/$rel" "$HOME/$rel"
  echo "wrote ~/$rel"
done
mkdir -p "$HOME/.clove"
sed "s#$T/#$HOME/#g" "$T/.clove/agents.json" > "$HOME/.clove/agents.json"

# status marks every symlink "outdated" without reading it (agents.rs `state()`); ignore those two.
clove agents status
