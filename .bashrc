#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

# ── fnm (Fast Node Manager) ───────────────────────────────
if command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env)"
fi

# ── PATH ──────────────────────────────────────────────────
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/go/bin:$HOME/.local/share/pnpm/bin:$PATH"

# ── History ───────────────────────────────────────────────
HISTSIZE=50000
HISTFILESIZE=50000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend
shopt -s checkwinsize
shopt -s globstar 2>/dev/null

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
# program. `rm`, `cp`, `mv`, `mkdir` keep the real binary but add -i/-p flags
# (see COMMAND-CANON.md §2). Everything else is a pure addition (ll, gs, dps).
# Use the original when you are learning flags, writing a script, or piping.

# ── File Listing ──────────────────────────────────────────
alias ls='eza --icons --group-directories-first'
alias ll='eza -la --icons --group-directories-first --git'
alias lt='eza -T --icons --group-directories-first --level=2'
alias la='eza -a --icons --group-directories-first'
alias l='eza -l --icons --group-directories-first --git'
alias l.='eza -d .* --icons --group-directories-first'

# ── Cat / Preview ─────────────────────────────────────────
alias cat='bat --paging=never --style=auto'
alias catp='bat --paging=never'

# ── Search / Diff ─────────────────────────────────────────
alias grep='grep --color=auto'
alias diff='delta'
alias pg='ps aux | grep'

# ── Navigation ────────────────────────────────────────────
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias .....='cd ../../../..'
alias -- -='cd -'

# ── Safety ────────────────────────────────────────────────
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
alias mkdir='mkdir -pv'

# ── Network ───────────────────────────────────────────────
alias localip='ip -brief addr'

# ── Git ───────────────────────────────────────────────────
alias gs='git status -sb'
alias ga='git add'
alias gaa='git add --all'
alias gc='git commit'
alias gcm='git commit -m'
alias gp='git push'
alias gpf='git push --force-with-lease'
alias gl='git log --oneline --graph --decorate -20'
alias gd='git diff'
alias gds='git diff --staged'
alias gb='git branch -vv'
alias gco='git checkout'
alias gcb='git checkout -b'
alias gst='git stash'
alias gstp='git stash pop'

# ── Dev ───────────────────────────────────────────────────
alias dev='npm run dev'
alias build='npm run build'
alias tst='npm test'
alias ni='npm install'
alias nis='npm install -S'
alias nid='npm install -D'
alias nrd='npm run dev'
alias nrb='npm run build'
alias nrt='npm run test'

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
alias dup='docker compose up -d'
alias ddown='docker compose down'
fi

# ── Tools ─────────────────────────────────────────────────
alias lg='lazygit'
alias bt='btop'
alias vim='nvim'
alias v='nvim'
alias yz='yazi'
alias reload='source ~/.bashrc && echo "Bash config reloaded!"'
alias quickref='bat --paging=auto --style=numbers "$HOME/AI-OS/00 - Dashboard/Shortcuts.md"'

# ── Python / uv ───────────────────────────────────────────
alias py='python3'
alias avenv='source .venv/bin/activate'
if command -v uv >/dev/null 2>&1; then
  alias pip='uv pip'
  alias venv='uv venv'
  alias uvinit='uv init'
  alias uvadd='uv add'
  alias uvsync='uv sync'
fi

# ── Functions ─────────────────────────────────────────────
mkcd() { mkdir -p "$1" && cd "$1"; }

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
      *.zip)     unzip "$1" 2>/dev/null || bsdtar -xf "$1" ;;
      *.7z)      bsdtar -xf "$1" ;;
      *)         echo "'$1' cannot be extracted" ;;
    esac
  else
    echo "'$1' is not a valid file"
  fi
}

# ── Environment ───────────────────────────────────────────
export EDITOR='nvim'
export VISUAL='nvim'
export MANPAGER='sh -c "col -bx | bat -l man -p"'

# ── FZF ───────────────────────────────────────────────────
export FZF_DEFAULT_OPTS=" \
--color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8 \
--color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5c2e7 \
--color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8 \
--color=selected-bg:#45475a \
--color=border:#45475a,separator:#45475a,scrollbar:#585b70 \
--multi \
--height=40% \
--layout=reverse \
--border=rounded \
--border-color='#45475a'"

export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"

# ── Starship & Zoxide ────────────────────────────────────
command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"
command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"

alias ports="ss -tulanp"
alias myip="curl -s https://ipinfo.io/json | bat -l json"
alias bench="python3 -c 'import time; t0=time.time(); sum(i*i for i in range(20000000)); print(f\"CPU Compute: {time.time()-t0:.3f}s\")'"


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
# The binary is always ./a.out, so the habit from hand-typed
# `g++ file.cpp && ./a.out` still applies.
cxx() {
  local dbg=0 run_it=1
  while [[ $1 == -* ]]; do
    case $1 in
      -d) dbg=1 ;;
      -n) run_it=0 ;;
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
