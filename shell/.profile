# Env for every shell: ~/.exports, ~/.extra (settings you don't want to commit)
# and the OS file. No forks here: agents start many shells.
for file in ~/.exports ~/.extra; do
	[ -r "$file" ] && . "$file"
done
unset file

case "$OSTYPE" in
	darwin*) . ~/.osx ;;
	linux*) . ~/.linux ;;
	freebsd*) . ~/.freebsd ;;
esac

[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"

# Ensure ~/.local/bin is on PATH
export PATH="$HOME/.local/bin:$PATH"

# Aliases and functions are for a person at a terminal. Coding agents start
# shells without one (Claude Code snapshots ~/.zshrc, editors run `zsh -ilc` to read env) and
# need the real commands, so they stop here.
[ -t 0 ] && [ -t 1 ] || return 0

for file in ~/.aliases ~/.functions; do
	[ -r "$file" ] && . "$file"
done
unset file
