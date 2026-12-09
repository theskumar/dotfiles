# zmodload zsh/zprof

# ─── 1. Options ──────────────────────────────────────────────────────────────
# History
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000
setopt EXTENDED_HISTORY        # timestamps
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_IGNORE_SPACE       # ignore commands starting with space
setopt HIST_FIND_NO_DUPS
setopt HIST_SAVE_NO_DUPS
setopt HIST_VERIFY             # don't auto-execute !! expansions
setopt SHARE_HISTORY           # share across sessions
setopt INC_APPEND_HISTORY      # write immediately

# Shell behavior
setopt AUTO_CD                 # `cd foo` → just type `foo`
setopt AUTO_PUSHD              # `cd` pushes to dir stack
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT
setopt EXTENDED_GLOB
setopt INTERACTIVE_COMMENTS    # allow `# comments` in interactive shell
setopt NO_BEEP
# setopt CORRECT               # offer typo correction (optional)

# ─── 2. PATH / env ───────────────────────────────────────────────────────────
# PATH and core env vars live in ~/.zshenv (sourced for all invocations).
# ~/.profile loads env (~/.exports, ~/.extra, the OS file) for every shell, then
# ~/.aliases and ~/.functions only when a person is at the terminal.
source ~/.profile

# mise in --shims mode is only this PATH entry; no precmd hook, no fork.
# ~/.local/bin stays first (the Antigravity CLI installer asked for that).
path=("$HOME/.local/bin" "$HOME/.local/share/mise/shims" $path)

# ─── 3. Agent shells stop here ───────────────────────────────────────────────
# Coding agents start zsh without a terminal: Claude Code sources this file to
# snapshot it for its Bash tool, editors run `zsh -ilc` to read env. They need PATH
# and env, not plugins, prompt, completion or key bindings, and they start far
# more shells than a person does. Check: `zsh -ic 'alias | wc -l' </dev/null`.
[[ -t 0 && -t 1 ]] || return 0

# ─── 4. Cached tool init ─────────────────────────────────────────────────────
# `eval "$(tool init zsh)"` forks the tool on every new shell. _cache_eval keeps
# the output in a file and regenerates it when the tool's binary (a new
# version) or this file is newer. Reset: rm -rf ~/.cache/zsh
_zsh_cache=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
_cache_eval() {  # name binary generator-command
  local cache=$_zsh_cache/$1.zsh bin=${commands[$2]}
  [[ -n $bin ]] || return 0
  if [[ ! -s $cache || $bin -nt $cache || ~/.zshrc -nt $cache ]]; then
    mkdir -p $_zsh_cache
    eval "$3" >| $cache || { rm -f $cache; return 1; }
  fi
  source $cache
}

# Completion scripts that can autoload go into a directory on fpath, so compinit
# loads them on first <Tab> instead of every shell parsing them at startup.
_cache_completion() {  # binary generator-command
  local file=$_zsh_cache/completions/_$1 bin=${commands[$1]}
  [[ -n $bin ]] || return 0
  [[ -s $file && $file -nt $bin ]] && return 0
  mkdir -p ${file:h}
  eval "$2" >| $file || { rm -f $file; return 1; }
  # The turbo compinit runs with -C and never rescans fpath; drop the dump so
  # the next shell picks up the new file.
  rm -f ${ZDOTDIR:-$HOME}/.zcompdump
}

# ─── 5. fpath setup ──────────────────────────────────────────────────────────
# Add local completions to fpath (must precede compinit in turbo block).
_cache_completion uv 'uv generate-shell-completion zsh'
_cache_completion rex 'rex completion zsh'
fpath=(~/.zsh/completions $_zsh_cache/completions $fpath)

# ─── 6. Plugin manager + plugins (turbo/wait) ────────────────────────────────
### Added by Zinit's installer
if [[ ! -f $HOME/.local/share/zinit/zinit.git/zinit.zsh ]]; then
    print -P "%F{33} %F{220}Installing %F{33}ZDHARMA-CONTINUUM%F{220} Initiative Plugin Manager (%F{33}zdharma-continuum/zinit%F{220})…%f"
    command mkdir -p "$HOME/.local/share/zinit" && command chmod g-rwX "$HOME/.local/share/zinit"
    command git clone https://github.com/zdharma-continuum/zinit "$HOME/.local/share/zinit/zinit.git" && \
        print -P "%F{33} %F{34}Installation successful.%f%b" || \
        print -P "%F{160} The clone has failed.%f%b"
fi

source "$HOME/.local/share/zinit/zinit.git/zinit.zsh"

autoload -Uz _zinit
(( ${+_comps} )) && _comps[zinit]=_zinit

# Shim compdef until turbo compinit runs; _after_compinit replays the calls.
# Needed because the tool init scripts below call compdef synchronously at
# startup, before zicompinit has executed.
if ! (( ${+functions[compdef]} )); then
  typeset -ga __deferred_compdefs
  compdef() { __deferred_compdefs+=("${(j: :)@}") }
fi

# Runs once, after the first prompt, right after compinit.
_after_compinit() {
  local c
  # Unquoted: an unset or empty array gives no words. `sz` re-runs this with
  # the array unset, and "${arr[@]}" would call compdef with no arguments.
  for c in $__deferred_compdefs; do eval "compdef $c"; done
  unset __deferred_compdefs
  # bun's completion runs a full compinit when sourced before one exists
  # (~30 ms at startup); here compinit is already loaded.
  [[ -s $HOME/.bun/_bun ]] && source $HOME/.bun/_bun
}

# Turbo-loaded plugins (deferred until after first prompt).
# atinit on the first plugin runs compinit once, then replays cached completions.
zinit wait lucid light-mode for \
    atinit"ZINIT[COMPINIT_OPTS]=-C; zicompinit; zicdreplay; _after_compinit" \
        zsh-users/zsh-syntax-highlighting \
    atload"_zsh_autosuggest_start" \
        zsh-users/zsh-autosuggestions \
    blockf atpull'zinit creinstall -q .' \
        zsh-users/zsh-completions \
    atload"bindkey '^[[A' history-substring-search-up; bindkey '^[[B' history-substring-search-down" \
        zsh-users/zsh-history-substring-search \
    wfxr/forgit

# ─── 7. compinit ─────────────────────────────────────────────────────────────
# Handled inside the turbo block above (zicompinit + zicdreplay) for speed.

# ─── 8. Keybindings ──────────────────────────────────────────────────────────
# history-substring-search bindings are wired via atload above.
# fzf key-bindings are sourced below alongside its completions.
[[ -f /opt/homebrew/opt/fzf/shell/key-bindings.zsh ]] && source /opt/homebrew/opt/fzf/shell/key-bindings.zsh

# ─── 9. Tool initializations (cached) ────────────────────────────────────────
# Local completion config + fzf completions
source ~/.zsh/lib/completions.zsh
[[ -f /opt/homebrew/opt/fzf/shell/completion.zsh ]] && source /opt/homebrew/opt/fzf/shell/completion.zsh

_cache_eval zoxide zoxide 'zoxide init zsh --cmd j'
_cache_eval wt wt 'command wt config shell init zsh'
# clove: cd into new clones, load each clone's CLOVE_* env on cd. See docs/CLOVE.md.
# Its init sources `COMPLETE=zsh clove` at load time; the cache stores that
# output in place of the call.
_cache_eval clove clove 'command clove shell-init zsh | grep -v "COMPLETE=zsh"; COMPLETE=zsh command clove'

# ─── 10. Prompt ──────────────────────────────────────────────────────────────
# Faded divider between command output and the next prompt. Pure zsh: the old
# $(printf ... $(seq ...)) forked twice per prompt.
# add-zsh-hook skips hooks already added, so `sz` doesn't stack duplicates.
autoload -Uz add-zsh-hook
: ${_prompt_divider_first:=1}
_prompt_divider() {
  (( _prompt_divider_first )) && { _prompt_divider_first=0; return; }
  # Width goes through a variable: the `:` in ${COLUMNS:-80} would end the
  # (l:...:) flag argument early ("bad substitution").
  local width=${COLUMNS:-80}
  printf '\e[38;5;238m%s\e[0m\n' "${(l:width::─:)}"
}
add-zsh-hook precmd _prompt_divider

# Re-broadcast real cwd to the terminal every prompt. Counteracts transient
# `cd`s zinit performs while turbo-loading plugins, which otherwise leak the
# plugin dir into Zed's terminal dir tracking.
_zed_cwd_resync() { print -Pn "\e]7;file://${HOST}${PWD// /%20}\a" }
add-zsh-hook precmd _zed_cwd_resync

# starship's init runs starship again to render PROMPT2; cache the init with
# PROMPT2 rendered once, so a new shell starts no starship process.
_cache_eval starship starship 'starship init zsh --print-full-init | grep -v "^PROMPT2="; print -r -- "PROMPT2=${(q)$(STARSHIP_SHELL=zsh starship prompt --continuation)}"'

# Local LLM control: lcl start / stop / log / status / bench
lcl() { mise -C "$HOME/code/localLLM" run "$@"; }
