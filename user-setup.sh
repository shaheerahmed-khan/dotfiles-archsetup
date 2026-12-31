#!/usr/bin/env bash
set -uo pipefail

echo "== GTK / icon / cursor theme =="
gsettings set org.gnome.desktop.interface gtk-theme 'catppuccin-mocha-blue-standard+default' 2>/dev/null || true
gsettings set org.gnome.desktop.interface icon-theme 'Papirus-Dark' 2>/dev/null || true
gsettings set org.gnome.desktop.interface cursor-theme 'Catppuccin Mocha Dark' 2>/dev/null || true
gsettings set org.gnome.desktop.interface font-name 'JetBrainsMono Nerd Font 10' 2>/dev/null || true
gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' 2>/dev/null || true

echo "== Kvantum =="
mkdir -p "$HOME/.config/Kvantum"
if [ -d "$HOME/.config/Kvantum/catppuccin-mocha-blue" ]; then
    printf '[General]\ntheme=catppuccin-mocha-blue\n' > "$HOME/.config/Kvantum/kvantum.kvconfig"
fi

echo "== Fonts =="
fc-cache -f >/dev/null 2>&1 || true

echo "== Directories =="
mkdir -p "$HOME/Pictures/Screenshots"

echo "== Cyberpunk Hub =="
if command -v npm >/dev/null 2>&1; then
    REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    ( cd "$REPO/cyberpunk-hub" && npm install --no-audit --no-fund )
    systemctl --user daemon-reload
    systemctl --user enable --now cyberpunk-hub.service 2>/dev/null || true
else
    echo "npm missing; install nodejs/npm first."
fi

echo "Done."
