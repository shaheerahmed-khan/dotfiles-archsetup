# ╔═══════════════════════════════════════════════════════════╗
# ║  Zsh — Catppuccin Mocha · Fast · Feature-rich             ║
# ╚═══════════════════════════════════════════════════════════╝

# ── History ───────────────────────────────────────────────
HISTFILE=~/.zsh_history
HISTSIZE=100000
SAVEHIST=100000
setopt EXTENDED_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_FIND_NO_DUPS
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_VERIFY
setopt HIST_REDUCE_BLANKS
setopt HIST_FCNTL_LOCK
setopt SHARE_HISTORY
setopt APPEND_HISTORY
setopt INC_APPEND_HISTORY

# ── Shell options ─────────────────────────────────────────
setopt AUTO_CD
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT
setopt CORRECT
setopt COMPLETE_IN_WORD
setopt ALWAYS_TO_END
setopt GLOB_DOTS
setopt NO_BEEP
setopt INTERACTIVE_COMMENTS
setopt PROMPT_SUBST
setopt EXTENDED_GLOB
setopt NUMERIC_GLOB_SORT
unsetopt FLOW_CONTROL
stty -ixon 2>/dev/null

KEYTIMEOUT=1
WORDCHARS='*?_-.[]~=/&;!#$%^(){}<>'

# ── Completion ────────────────────────────────────────────
# Arch ships the zsh-completions package into vendor-completions.
for _d in /usr/share/zsh/vendor-completions $HOME/.zsh/completions; do
  [[ -d $_d ]] && fpath=($_d $fpath)
done
unset _d
autoload -Uz compinit
_cache_dir="$HOME/.cache/zsh"
mkdir -p "$_cache_dir"
_compdump="$_cache_dir/compdump"
if [[ ! -f "$_compdump" ]] || [[ -n "$(find "$_compdump" -mtime +1 2>/dev/null)" ]]; then
  compinit -d "$_compdump"
else
  compinit -C -d "$_compdump"
fi

zstyle ':completion:*' completer _extensions _complete _approximate
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$_cache_dir/zcompcache"
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' menu select
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' squeeze-slashes true
zstyle ':completion:*' list-prompt ''
zstyle ':completion:*' select-prompt ''
zstyle ':completion:*' format ' %F{cyan}── %d ──%f'
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{blue}── %d ──%f'
zstyle ':completion:*:warnings' format '%F{red}No matches%f'
zstyle ':completion:*:functions' list-colors '=*=#cba6f7'
zstyle ':completion:*:directories' list-colors '=*=#89b4fa'
zstyle ':completion:*:commands' list-colors '=*=#f9e2af'
zstyle ':completion:*:executables' list-colors '=*=#a6e3a1'
zstyle ':completion:*:kill:*' list-colors '=(#b) #0=0;font-weight=bold;fg=#f38ba8'
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #0=0;type=service;fg=#a6e3a1'
zstyle ':completion:*:sudo:*' command-path /usr/local/sbin /usr/local/bin /usr/sbin /usr/bin /sbin /bin /usr/bin/core_perl
zstyle ':completion:*' rehash true

# ── fzf-tab ───────────────────────────────────────────────
# Swaps the plain completion menu for an fzf picker (files, dirs, git refs,
# kill targets). Must be sourced after compinit; guarded by a tty like the fzf
# key-bindings below, because `zle -N` fails without one.
if [[ -t 0 && -t 1 && -f ~/.zsh/plugins/fzf-tab/fzf-tab.zsh ]]; then
  source ~/.zsh/plugins/fzf-tab/fzf-tab.zsh
  # match the Catppuccin/Mocha look of FZF_DEFAULT_OPTS
  zstyle ':fzf-tab:*' fzf-flags --height=60% --border=rounded
  zstyle ':fzf-tab:*' fzf-bindings 'tab:accept'
  zstyle ':fzf-tab:*' continuous-trigger '/'
  zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza --tree --icons --level=2 $realpath 2>/dev/null | head -60'
  zstyle ':fzf-tab:complete:git-(add|diff|restore|checkout):*' fzf-preview 'git diff --color=always $word 2>/dev/null | head -100'
fi

# ── Autosuggestions ───────────────────────────────────────
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=#6c7086'
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=20
ZSH_AUTOSUGGEST_USE_ASYNC=1
for _p in /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
          ~/.zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh; do
  [[ -f $_p ]] && { source $_p; break }
done

# ── Key bindings ──────────────────────────────────────────
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
# zle is only available in interactive shells with a tty; `zsh -i -c` has no zle,
# so calling these unguarded printed "can't change option: zle" on every launch.
if [[ -o zle ]] && zmodload -e zsh/zle 2>/dev/null; then
  zle -N up-line-or-beginning-search
  zle -N down-line-or-beginning-search
fi
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[[C' forward-word
bindkey '^[[D' backward-word
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word
bindkey '^[[1;3C' forward-word
bindkey '^[[1;3D' backward-word
bindkey '^H' backward-kill-word
bindkey '^[[3~' delete-char
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[Z' reverse-menu-complete
bindkey '^U' backward-kill-line
bindkey '^K' kill-line


# ── Aliases: shortcuts, never definitions ────────────────────────────────
# Canon: ~/AI-OS/Tools/Cheatsheets/COMMAND-CANON.md
#
# The aliases below are conveniences. The command that exists in the real
# world is always one backslash away — a genuine shell feature, not a trick:
#
#     \cat file      # real cat, not bat
#     \ls -la        # real ls, not eza
#     \diff a b      # real diff, not delta
#     command cat f   # same thing, more portable
#
# `cat`, `ls` and `diff` are the only aliases here that swap in a *different*
# program. `rm`, `cp`, `mv`, `mkdir`, `ln`, `grep` and `mount` keep the real
# binary but add flags that can hang a script (see COMMAND-CANON.md §2).
# Everything else is a pure addition (ll, gs, dps), so nothing is hidden.
# Use the original when you are learning flags, writing a script, or piping.

# ── File listing / preview / diff ─────────────────────────
alias ls='eza --icons --group-directories-first'
alias ll='eza -la --icons --group-directories-first --git'
alias lt='eza -T --icons --group-directories-first --level=2'
alias lt3='eza -T --icons --group-directories-first --level=3'
alias la='eza -a --icons --group-directories-first'
alias l='eza -l --icons --group-directories-first --git'
alias l.='eza -d .* --icons --group-directories-first'
alias lx='eza -la --icons --group-directories-first --sort=extension'
alias lf='eza -la --icons --group-directories-first --sort=size'
alias lh='eza -la --icons --group-directories-first --sort=modified'
alias tree='eza --tree --icons --group-directories-first'
alias cat='bat --paging=never --style=auto'
alias catp='bat --paging=never'
alias catg='bat --paging=never --style=numbers,grid'
alias grep='grep --color=auto'
alias diff='delta'
alias pg='ps aux | grep'

# ── Navigation ────────────────────────────────────────────
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias ......='cd ../../../../..'
alias -- -='cd -'

# ── Safety ────────────────────────────────────────────────
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
alias mkdir='mkdir -pv'
alias ln='ln -iv'

# ── Network / system ──────────────────────────────────────
alias ports='ss -tulanp'
alias myip='curl -s https://ipinfo.io/json | bat -l json'
alias localip='ip -brief addr'
alias ping3='ping -c 3'
alias fastping='ping -c 10 -s 1'
alias now='date "+%Y-%m-%d %H:%M:%S"'
alias week='date +%V'
alias mount='mount | column -t'
alias h='history -20'
alias j='jobs -l'
alias path='echo -e ${PATH//:/\\n}'

# ── Git ───────────────────────────────────────────────────
alias gs='git status -sb'
alias ga='git add'
alias gaa='git add --all'
alias gc='git commit'
alias gcm='git commit -m'
alias gca='git commit --amend'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias gl='git log --oneline --graph --decorate -20'
alias gla='git log --oneline --graph --decorate --all -30'
alias gd='git diff'
alias gds='git diff --staged'
alias gdw='git diff --word-diff'
alias gb='git branch -vv'
alias gco='git checkout'
alias gcb='git checkout -b'
alias gst='git stash'
alias gstp='git stash pop'
alias gstl='git stash list'
alias gcp='git cherry-pick'
alias grb='git rebase'
alias grbi='git rebase -i'
alias grbc='git rebase --continue'
alias grba='git rebase --abort'
alias gbl='git blame -w'
alias gls='git ls-files --others --exclude-standard'

# ── Node ──────────────────────────────────────────────────
alias dev='npm run dev'
alias build='npm run build'
alias tst='npm test'
alias ni='npm install'
alias nis='npm install -S'
alias nid='npm install -D'
alias nrd='npm run dev'
alias nrb='npm run build'
alias nrt='npm run test'
alias nlg='npm list -g --depth=0'
alias ncu='npm outdated'

# ── Docker ────────────────────────────────────────────────
if command -v docker >/dev/null 2>&1; then
alias d='docker'
alias dc='docker compose'
alias dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias dpa='docker ps -a'
alias di='docker images'
alias dex='docker exec -it'
alias dlog='docker logs -f'
alias dprune='docker system prune -a'
alias dvol='docker volume ls'
alias dnet='docker network ls'
alias dup='docker compose up -d'
alias ddown='docker compose down'
alias drestart='docker compose restart'
alias dstats='docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}"'
fi

# ── Tools ─────────────────────────────────────────────────
alias lg='lazygit'
alias bt='btop'
alias vim='nvim'
alias v='nvim'
alias vf='nvim $(fzf)'
alias yz='yazi'

# `y` opens yazi and leaves the shell in the directory you quit from, so the
# terminal follows your browsing instead of staying put (yazi --cwd-file).
y() {
  local tmp cwd
  tmp="$(mktemp -t yazi-cwd.XXXXXX)"
  yazi "$@" --cwd-file="$tmp"
  if cwd="$(command cat -- "$tmp" 2>/dev/null)" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
    builtin cd -- "$cwd"
  fi
  rm -f -- "$tmp"
}
alias tt='tmux attach -t 0 || tmux new-session'
alias tn='tmux new-session -s'
alias serve='python3 -m http.server 8000'
alias reload='source ~/.zshrc && echo "Zsh config reloaded!"'
alias quickref='bat --paging=auto --style=numbers "$HOME/AI-OS/00 - Dashboard/Shortcuts.md"'

# ── Python / uv ───────────────────────────────────────────
alias py='python3'
alias avenv='source .venv/bin/activate'
if (( $+commands[uv] )); then
  alias pip='uv pip'
  alias venv='uv venv'
  alias uvinit='uv init'
  alias uvadd='uv add'
  alias uvsync='uv sync'
fi

# ── Functions ─────────────────────────────────────────────
mkcd() { mkdir -p "$1" && cd "$1"; }
take() { mkcd "$1"; }

extract() {
  if [ -f "$1" ]; then
    case "$1" in
      *.tar.bz2) tar xjf "$1" ;;
      *.tar.gz)  tar xzf "$1" ;;
      *.tar.xz)  tar xJf "$1" ;;
      *.bz2)     bunzip2 "$1" ;;
      *.rar)     bsdtar -xf "$1" ;;
      *.gz)      gunzip "$1" ;;
      *.tar)     tar xf "$1" ;;
      *.tbz2)    tar xjf "$1" ;;
      *.tgz)     tar xzf "$1" ;;
      *.zip)     unzip "$1" 2>/dev/null || bsdtar -xf "$1" ;;
      *.Z)       uncompress "$1" ;;
      *.7z)      bsdtar -xf "$1" ;;
      *.xz)      unxz "$1" ;;
      *)         echo "'$1' cannot be extracted" ;;
    esac
  else
    echo "'$1' is not a valid file"
  fi
}

ex() {
  if [ -f "$1" ]; then extract "$1"
  elif [ -d "$1" ]; then cd "$1"
  else echo "'$1' is not a valid file or directory"; fi
}

ff()   { find . -type f -iname "*$1*" 2>/dev/null }
fdir() { find . -type d -iname "*$1*" 2>/dev/null }
bak()  { cp "$1"{,.bak-$(date +%Y%m%d-%H%M%S)} }
usage(){ du -sh * 2>/dev/null | sort -rh | head -20 }
gcmall(){ git add --all && git commit -m "$1" }
dclean(){ docker system prune -a && docker volume prune }

fkill() {
  local pid
  pid=$(ps -ef | sed 1d | fzf -m --reverse --header='Select process(es) to kill' | awk '{print $2}')
  if [ -n "$pid" ]; then
    echo "$pid" | xargs -r kill -${1:-15} && echo "Killed: $pid"
  fi
}

cdf() {
  local dir
  dir=$(find . -type d -not -path '*/.*' 2>/dev/null | fzf --reverse +m) && cd "$dir"
}

gitroot() { cd "$(git rev-parse --show-toplevel 2>/dev/null)" || echo "Not in a git repo"; }

weather() { curl -s "wttr.in/${1:-}?format=3"; }

sysinfo() {
  printf '\n  %s\n' "$(uname -nr)"
  printf '  Uptime : %s\n' "$(uptime -p | sed 's/up //')"
  printf '  Memory : %s\n' "$(free -h | awk '/Mem:/{print $3" / "$2}')"
  printf '  Load   : %s\n\n' "$(cut -d' ' -f1-3 /proc/loadavg)"
}

# ── Path ──────────────────────────────────────────────────
path_add() {
  if [[ -d "$1" ]] && [[ ":$PATH:" != *":$1:"* ]]; then
    export PATH="$1:$PATH"
  fi
}
path_add "$HOME/.local/bin"
path_add "$HOME/.cargo/bin"
path_add "$HOME/go/bin"
path_add "$HOME/.local/share/pnpm/bin"

# ── Environment ───────────────────────────────────────────
# EDITOR/VISUAL/PAGER/LESS/MANPAGER/LANG/TMPDIR/UV_CACHE_DIR/STARSHIP_CONFIG
# live in ~/.zshenv so non-interactive shells (scripts, ssh host cmd, systemd
# --user) see them too. Only interactive-only state is set here.
export GPG_TTY=$(tty 2>/dev/null || echo)

# ── fnm (Fast Node Manager) ───────────────────────────────
if command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env --use-on-cd --shell zsh)"
fi

# ── FZF ───────────────────────────────────────────────────
export FZF_DEFAULT_OPTS=" \
--color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8 \
--color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5c2e7 \
--color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8 \
--color=selected-bg:#45475a \
--color=border:#45475a,separator:#45475a,scrollbar:#585b70 \
--color=label:#a6adc8 \
--multi \
--height=45% \
--layout=reverse \
--border=rounded \
--info=inline-right \
--prompt='[ Neil ]> ' \
--pointer='  ' \
--marker='  '"
export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}' --bind 'ctrl-/:change-preview-window(down|hidden|)'"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
export FZF_ALT_C_OPTS="--preview 'eza --tree --icons --level=2 {} 2>/dev/null | head -60'"
# fzf's scripts call `zle -N` and then restore the zle option via eval; without a
# tty (e.g. `zsh -i -c ...` from scripts) that restore fails and prints
# "can't change option: zle" on every launch. Only load them with a real tty.
if [[ -t 0 && -t 1 ]]; then
  [[ -f /usr/share/fzf/key-bindings.zsh ]] && source /usr/share/fzf/key-bindings.zsh
  [[ -f /usr/share/fzf/completion.zsh ]]   && source /usr/share/fzf/completion.zsh
fi

# ── Zoxide ────────────────────────────────────────────────
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh --cmd cd)"
fi

# ── direnv / command-not-found ────────────────────────────
command -v direnv >/dev/null 2>&1 && eval "$(direnv hook zsh)"
[[ -f /usr/share/doc/pkgfile/command-not-found.zsh ]] && source /usr/share/doc/pkgfile/command-not-found.zsh

# ── Terminal title ────────────────────────────────────────
autoload -Uz add-zsh-hook
_title_precmd() { print -Pn "\e]2;%~\a\e]1;%~\a" }
_title_preexec() { print -Pn "\e]2;$1\a" }
add-zsh-hook precmd _title_precmd
add-zsh-hook preexec _title_preexec

# ── Starship ──────────────────────────────────────────────
if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"
fi


# Cyber Lab — lives in this repo at cyber/ (bin/cyberlab)
#
# The binary was renamed lab -> cyberlab on 2026-12-24: both the range and the
# AI-OS learning engine installed a command called `lab`, and this directory is
# earlier in PATH than ~/.local/bin, so `lab learn`, `lab review`, `lab render`
# resolved to the range and failed with "unknown command". Two tools must not
# share a name. The learning engine keeps `lab`; the range is `cyberlab`.
#
# Non-root virsh defaults to qemu:///session (a SEPARATE daemon with its own
# networks/domains), which makes the range look broken. Pin it to the system
# connection, which is where the VMs actually live.
export LIBVIRT_DEFAULT_URI=qemu:///system
# The old lab-spawn/lab-destroy shell functions are gone: they needed sudo for
# every call and never cleaned up overlay disks (that is how a 1.6G orphan was
# left behind). Use `cyberlab spawn` / `cyberlab destroy` instead.
# Resolve the repo root from the real path of this file (it is symlinked in from
# the repo), so a clone anywhere works instead of hardcoding $HOME.
_cyber_repo="${${(%):-%x}:A:h}"
path_add "$_cyber_repo/cyber/bin"
alias ssh="TERM=xterm-256color ssh"
# quick reach for the range when you are anywhere else
alias labcd="cd $_cyber_repo/cyber"
unset _cyber_repo
# ruby gem user bin, via path_add so a nested shell does not stack a second copy
# (pure-zsh glob avoids forking ruby — ~34 ms saved on every interactive shell)
gem_bins=("$HOME"/.local/share/gem/ruby/*/bin(N/))
(( ${#gem_bins[@]} )) && path_add "${gem_bins[-1]}"
unset gem_bins

# notify when a newer kernel is installed than the running one
[ -x ~/.local/bin/reboot-check.sh ] && source ~/.local/bin/reboot-check.sh

# ── Syntax highlighting (must load last) ──────────────────
for _p in /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
          ~/.zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
  [[ -f $_p ]] && { source $_p; break }
done
ZSH_HIGHLIGHT_HIGHLIGHTERS=(main brackets pattern cursor)
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[command]='fg=#89b4fa,bold'
ZSH_HIGHLIGHT_STYLES[builtin]='fg=#89b4fa,bold'
ZSH_HIGHLIGHT_STYLES[alias]='fg=#a6e3a1'
ZSH_HIGHLIGHT_STYLES[function]='fg=#a6e3a1'
ZSH_HIGHLIGHT_STYLES[hashed-command]='fg=#a6e3a1'
ZSH_HIGHLIGHT_STYLES[path]='fg=#f5e0dc'
ZSH_HIGHLIGHT_STYLES[globbing]='fg=#f9e2af'
ZSH_HIGHLIGHT_STYLES[options]='fg=#fab387'
ZSH_HIGHLIGHT_STYLES[unknown-token]='fg=#f38ba8,bold'
ZSH_HIGHLIGHT_STYLES[reserved-word]='fg=#cba6f7'
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=#a6e3a1'
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=#a6e3a1'
ZSH_HIGHLIGHT_STYLES[comment]='fg=#6c7086'
ZSH_HIGHLIGHT_STYLES[cursor]='fg=#11111b'

# Quick terminal typing warmup (usage: drill [linux|git|net|code|all])
drill() {
  local dir="$HOME/.local/share/typing-drills"
  local topic="${1:-all}"
  local tmp="/tmp/ttyper_session.txt"

  if [[ "$topic" == "all" ]]; then
    cat "$dir"/*.txt | shuf -n 8 > "$tmp"
  elif [[ -f "$dir/$topic.txt" ]]; then
    shuf "$dir/$topic.txt" > "$tmp"
  else
    echo "Available topics: linux, git, net, code, all"
    return 1
  fi

  ttyper "$tmp"
}

# cxx — compile and run a single C++ file in one step.
#   cxx main.cpp              g++ -std=c++17 -Wall -Wextra, then ./a.out
#   cxx -d main.cpp           debug build (-g -O0), run under gdb
#   cxx -n main.cpp           compile only
#   cxx -r main.cpp [args]    pass arguments through to the program
# The binary is always ./a.out, so the muscle memory from hand-typed
# `g++ file.cpp && ./a.out` still applies.
cxx() {
  local dbg=0 run_it=1
  while [[ $1 == -* ]]; do
    case $1 in
      -d) dbg=1 ;;
      -n) run_it=0 ;;
      -r) run_it=1 ;;
      -h|--help) echo "usage: cxx [-d] [-n] file.cpp [args...]" >&2; return 0 ;;
      *) echo "cxx: unknown flag $1 (try -h)" >&2; return 2 ;;
    esac
    shift
  done
  local src=$1; shift
  if [[ -z $src || ! -f $src ]]; then
    echo "usage: cxx [-d] [-n] file.cpp [args...]" >&2; return 2
  fi
  local flags=(-std=c++17 -Wall -Wextra)
  (( dbg )) && flags+=(-g -O0)
  g++ "${flags[@]}" "$src" -o a.out || return $?
  (( run_it )) || return 0
  if (( dbg )); then gdb -q ./a.out; else ./a.out "$@"; fi
}
