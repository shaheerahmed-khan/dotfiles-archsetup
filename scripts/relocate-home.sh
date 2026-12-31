#!/usr/bin/env bash
# relocate-home.sh — make the clone work for whoever runs it.
#
# A few configs have to name an absolute path: kitty's shell, alacritty's
# program, the Hyprland wallpaper, the Obsidian vaults, the opencode allowlist,
# the SDDM theme background. They are tracked with the author's home
# (/home/phoenix). Rewrite that to this machine's $HOME so the same clone works
# for any username.
#
# No-op when $HOME already is that path, so the author's machine is untouched.
# Idempotent: a second run finds nothing left to rewrite.
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AUTHOR_HOME="/home/phoenix"

[ -n "${HOME:-}" ] || exit 0
[ "$HOME" = "$AUTHOR_HOME" ] && exit 0

changed=0
for f in \
    config/kitty/kitty.conf \
    config/alacritty/alacritty.toml \
    config/hypr/hyprlock.conf \
    config/hypr/hyprpaper.conf \
    config/fastfetch/config.jsonc \
    config/obsidian/obsidian.json \
    config/opencode/opencode.jsonc \
    sddm/catppuccin-mocha/theme.conf \
    cyber/LAB-SETUP.md; do
    [ -f "$REPO/$f" ] || continue
    grep -qF "$AUTHOR_HOME" "$REPO/$f" 2>/dev/null || continue
    sed -i "s|$AUTHOR_HOME|$HOME|g" "$REPO/$f"
    echo "relocated home: $f -> $HOME"
    changed=$((changed + 1))
done

[ "$changed" -eq 0 ] || echo "relocated $changed file(s) from $AUTHOR_HOME to $HOME"
exit 0
