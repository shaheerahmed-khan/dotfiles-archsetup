# ╔═══════════════════════════════════════════════════════════╗
# ║  Fish — Catppuccin Mocha · Fast · Feature-rich            ║
# ╚═══════════════════════════════════════════════════════════╝

set -g fish_greeting ""

# ── Environment ───────────────────────────────────────────
set -gx EDITOR nvim
set -gx VISUAL nvim
set -gx PAGER less
set -gx LESS '-R -F -X -i -M'
set -gx MANPAGER 'sh -c "col -bx | bat -l man -p"'
set -gx LANG en_US.UTF-8
set -gx LC_ALL en_US.UTF-8
set -gx STARSHIP_CONFIG "$HOME/.config/starship.toml"
set -gx UV_CACHE_DIR "$HOME/.cache/uv"

# ── PATH ──────────────────────────────────────────────────
fish_add_path -g ~/.local/bin ~/.npm-global/bin ~/.cargo/bin ~/go/bin ~/.local/share/fnm

# ── Catppuccin Mocha palette ──────────────────────────────
set -g fish_color_normal cdd6f4
set -g fish_color_command 89b4fa
set -g fish_color_keyword cba6f7
set -g fish_color_quote a6e3a1
set -g fish_color_redirection f2cdcd
set -g fish_color_end fab387
set -g fish_color_error f38ba8
set -g fish_color_param f5e0dc
set -g fish_color_comment 6c7086
set -g fish_color_selection --background=313244
set -g fish_color_search_match --background=313244
set -g fish_color_operator f5c2e7
set -g fish_color_escape f9e2af
set -g fish_color_autosuggestion 6c7086
set -g fish_color_cwd 89b4fa
set -g fish_color_cwd_root f38ba8
set -g fish_color_user a6e3a1
set -g fish_color_host cba6f7
set -g fish_color_host_remote f38ba8
set -g fish_color_status f38ba8
set -g fish_color_cancel f38ba8
set -g fish_color_history_current --bold
set -g fish_color_valid_path --underline
set -g fish_pager_color_progress 6c7086
set -g fish_pager_color_prefix cba6f7 --bold
set -g fish_pager_color_completion cdd6f4
set -g fish_pager_color_description 6c7086
set -g fish_pager_color_selected_background --background=313244
set -g fish_pager_color_selected_completion f5e0dc

# ── Key bindings / cursor ─────────────────────────────────
fish_vi_key_bindings
set -g fish_cursor_default block
set -g fish_cursor_insert line
set -g fish_cursor_replace_one underscore
set -g fish_cursor_visual block

# ── Integrations ──────────────────────────────────────────
if type -q starship
    starship init fish | source
end

if type -q zoxide
    zoxide init fish --cmd cd | source
end

if type -q fzf
    if test -f /usr/share/fzf/key-bindings.fish
        source /usr/share/fzf/key-bindings.fish
    else
        fzf --fish 2>/dev/null | source
    end
end

set -gx FZF_DEFAULT_OPTS "\
--color=bg+:#313244,bg:#1e1e2e,spinner:#f5e0dc,hl:#f38ba8 \
--color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5c2e7 \
--color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8 \
--color=selected-bg:#45475a \
--color=border:#45475a,separator:#45475a,scrollbar:#585b70 \
--color=label:#a6adc8 \
--multi --height=45% --layout=reverse --border=rounded \
--border-color='#45475a' --info=inline-right"
set -gx FZF_DEFAULT_COMMAND 'fd --type f --hidden --follow --exclude .git'
set -gx FZF_CTRL_T_COMMAND $FZF_DEFAULT_COMMAND
set -gx FZF_CTRL_T_OPTS "--preview 'bat --color=always --style=numbers --line-range=:200 {}' --bind 'ctrl-/:change-preview-window(down|hidden|)'"
set -gx FZF_ALT_C_COMMAND 'fd --type d --hidden --follow --exclude .git'
set -gx FZF_ALT_C_OPTS "--preview 'eza --tree --icons --level=2 {} 2>/dev/null | head -60'"

# ── Abbreviations ─────────────────────────────────────────
# ── Aliases: shortcuts, never definitions ────────────────────────────────
# Canon: ~/AI-OS/Tools/Cheatsheets/COMMAND-CANON.md
# fish abbrs expand in place, so the original is always visible in your history.
# For the real binary behind an abbreviation:  command cat file
abbr -a ls 'eza --icons --group-directories-first'
abbr -a ll 'eza -la --icons --group-directories-first --git'
abbr -a lt 'eza -T --icons --group-directories-first --level=2'
abbr -a la 'eza -a --icons --group-directories-first'
abbr -a l 'eza -l --icons --group-directories-first --git'
abbr -a tree 'eza --tree --icons --group-directories-first'
abbr -a cat 'bat --paging=never --style=auto'
abbr -a grep 'grep --color=auto'
abbr -a diff 'delta'
abbr -a vim nvim
abbr -a v nvim
abbr -a lg lazygit
abbr -a bt btop
abbr -a yz yazi
abbr -a reload 'source ~/.config/fish/config.fish; and echo "Fish config reloaded!"'

abbr -a gs 'git status -sb'
abbr -a ga 'git add'
abbr -a gaa 'git add --all'
abbr -a gc 'git commit'
abbr -a gcm 'git commit -m'
abbr -a gca 'git commit --amend'
abbr -a gp 'git push'
abbr -a gpf 'git push --force-with-lease'
abbr -a gl 'git log --oneline --graph --decorate -20'
abbr -a gla 'git log --oneline --graph --decorate --all -30'
abbr -a gd 'git diff'
abbr -a gds 'git diff --staged'
abbr -a gb 'git branch -vv'
abbr -a gco 'git checkout'
abbr -a gcb 'git checkout -b'
abbr -a gst 'git stash'
abbr -a gstp 'git stash pop'

abbr -a dps 'docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
abbr -a di 'docker images'
abbr -a dex 'docker exec -it'
abbr -a dlog 'docker logs -f'
abbr -a dup 'docker compose up -d'
abbr -a ddown 'docker compose down'
abbr -a dstats 'docker stats --no-stream --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}"'

# ── Completions ───────────────────────────────────────────
complete -c gcm -x -a '(git branch --format="%(refname:short)" 2>/dev/null)'
complete -c gco -x -a '(git branch --format="%(refname:short)" 2>/dev/null)'
complete -c gstp -x -a '(git stash list --format="%(gdref:short)" 2>/dev/null)'

# ── Functions ─────────────────────────────────────────────
function mkcd
    mkdir -p $argv[1]; and cd $argv[1]
end

function take
    mkdir -p $argv[1]; and cd $argv[1]
end

function extract
    if test -f $argv[1]
        switch $argv[1]
            case '*.tar.bz2'; tar xjf $argv[1]
            case '*.tar.gz';  tar xzf $argv[1]
            case '*.tar.xz';  tar xJf $argv[1]
            case '*.bz2';     bunzip2 $argv[1]
            case '*.rar';     bsdtar -xf $argv[1]
            case '*.gz';      gunzip $argv[1]
            case '*.tar';     tar xf $argv[1]
            case '*.tar.tbz2'; tar xjf $argv[1]
            case '*.tgz';     tar xzf $argv[1]
            case '*.zip';     unzip $argv[1]; or bsdtar -xf $argv[1]
            case '*.7z';      bsdtar -xf $argv[1]
            case '*.xz';      unxz $argv[1]
            case '*';         echo "'$argv[1]' cannot be extracted"
        end
    else
        echo "'$argv[1]' is not a valid file"
    end
end

function ex
    if test -f $argv[1]
        extract $argv[1]
    else if test -d $argv[1]
        cd $argv[1]
    else
        echo "'$argv[1]' is not a valid file or directory"
    end
end

function ff
    find . -type f -iname "*$argv[1]*" 2>/dev/null
end

function fdir
    find . -type d -iname "*$argv[1]*" 2>/dev/null
end

function bak
    cp $argv[1]{,.bak-(date +%Y%m%d-%H%M%S)}
end

function usage
    du -sh * 2>/dev/null | sort -rh | head -20
end

function gcmall
    git add --all; and git commit -m "$argv[1]"
end

function dclean
    docker system prune -af; and docker volume prune -f
end

function fkill
    set -l pid (ps -ef | sed 1d | fzf -m --reverse --header='Select process(es) to kill' | awk '{print $2}')
    if test -n "$pid"
        echo $pid | xargs -r kill -9; and echo "Killed: $pid"
    end
end

function cdf
    set -l dir (find . -type d -not -path '*/.*' 2>/dev/null | fzf --reverse +m)
    and cd $dir
end

function gitroot
    cd (git rev-parse --show-toplevel 2>/dev/null); or echo "Not in a git repo"
end

function weather
    curl -s "wttr.in/$argv[1]?format=3"
end

function sysinfo
    printf '\n  %s\n' (uname -nr)
    printf '  Uptime : %s\n' (uptime -p | string replace 'up ' '')
    printf '  Memory : %s\n' (free -h | awk '/Mem:/{print $3" / "$2}')
    printf '  Load   : %s\n\n' (cut -d' ' -f1-3 /proc/loadavg)
end
