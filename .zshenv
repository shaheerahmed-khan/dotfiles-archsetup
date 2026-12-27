# ╔═══════════════════════════════════════════════════════════╗
# ║  zshenv — environment for EVERY zsh, interactive or not    ║
# ╚═══════════════════════════════════════════════════════════╝
#
# .zshrc only runs for interactive shells, so anything exported there was
# invisible to `ssh host cmd`, systemd --user units, editors spawned by scripts
# and `zsh -c`. Only plain variables belong here — no functions, no aliases, no
# completion setup, and nothing that assumes a tty.

export EDITOR='nvim'
export VISUAL='nvim'
export PAGER='less'
export LESS='-R -F -X -i -M'
export MANPAGER='sh -c "col -bx | bat -l man -p"'
export LANG=en_US.UTF-8
export TMPDIR=/tmp
export UV_CACHE_DIR="$HOME/.cache/uv"
export STARSHIP_CONFIG="$HOME/.config/starship.toml"
