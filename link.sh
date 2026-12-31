#!/usr/bin/env bash
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"
BK="$HOME/.dotfiles-backup-$TS"

# ── Home relocation ─────────────────────────────────────────────────────────
# Some configs must name an absolute path (kitty/alacritty program, wallpaper,
# Obsidian vaults, opencode allowlist). Rewrite the author's home to $HOME so
# one clone works for any username — a no-op when they are the same.
[ -f "$REPO/scripts/relocate-home.sh" ] && bash "$REPO/scripts/relocate-home.sh"

link() {
    local src="$REPO/$1" dst="$2" rel
    [ -e "$src" ] || { echo "skip (missing): $1"; return; }
    if [ -e "$dst" ] || [ -L "$dst" ]; then
        if [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
            echo "ok (already linked): $dst"; return
        fi
        rel="${dst#"$HOME"/}"
        mkdir -p "$BK/$(dirname "$rel")"
        mv "$dst" "$BK/$rel"
        echo "backed up: $dst -> $BK/$rel"
    fi
    mkdir -p "$(dirname "$dst")"
    ln -s "$src" "$dst"
    echo "linked: $dst -> $src"
}

for f in .zshrc .zshenv .bashrc .bash_profile .profile .tmux.conf .gitconfig; do
    link "$f" "$HOME/$f"
done

for d in alacritty bat dunst environment.d fastfetch fish gtk-3.0 gtk-4.0 htop \
         hypr kitty lazygit nvim obsidian oh-my-posh rofi Thunar waybar xfce4 \
         xdg-desktop-portal; do
    link "config/$d" "$HOME/.config/$d"
done

link "config/Kvantum/kvantum.kvconfig" "$HOME/.config/Kvantum/kvantum.kvconfig"
link "config/starship/starship.toml" "$HOME/.config/starship.toml"
link "config/mimeapps.list/mimeapps.list" "$HOME/.config/mimeapps.list"
# Qt file-dialog state and Dolphin's file-manager settings
link "config/QtProject.conf" "$HOME/.config/QtProject.conf"
link "config/dolphinrc" "$HOME/.config/dolphinrc"
# KDE / Qt apps (Dolphin): colour scheme, icon theme and fonts. Without a
# kdeglobals KDE falls back to Breeze Light, which reads as dark-on-dark next
# to the Kvantum widget style.
link "config/kdeglobals" "$HOME/.config/kdeglobals"
link "config/color-schemes/CatppuccinMochaBlue.colors" \
     "$HOME/.local/share/color-schemes/CatppuccinMochaBlue.colors"
# AI CLI (opencode): config, the shared skill library and the vault plugin.
# node_modules, package.json and lockfiles stay untracked - they are runtime
# state, and the plugin tree holds no secrets.
link "config/opencode/opencode.jsonc" "$HOME/.config/opencode/opencode.jsonc"
for d in skills plugins; do
    link "config/opencode/$d" "$HOME/.config/opencode/$d"
done

# VS Code. Arch's `code` resolves to code-oss, which reads "Code - OSS/User",
# so wire both names to the same tracked files.
for app in "Code" "Code - OSS"; do
    mkdir -p "$HOME/.config/$app/User"
    for f in settings.json keybindings.json tasks.json extensions.json; do
        link "config/vscode/$f" "$HOME/.config/$app/User/$f"
    done
    for f in config/vscode/snippets/*.json; do
        [ -e "$f" ] || continue
        link "config/vscode/snippets/$(basename "$f")" "$HOME/.config/$app/User/snippets/$(basename "$f")"
    done
done

# User .desktop overrides (e.g. burpsuite with a Java UI scale). A file in
# ~/.local/share/applications shadows the /usr/share/applications one.
for f in "$REPO"/config/applications/*.desktop; do
    [ -e "$f" ] || continue
    link "config/applications/$(basename "$f")" "$HOME/.local/share/applications/$(basename "$f")"
done

# XDG autostart overrides. A user .desktop with the same name as the one in
# /etc/xdg/autostart shadows it; these hold Hidden=true for applets that are
# not worth their idle memory (see config/autostart/).
for f in "$REPO"/config/autostart/*.desktop; do
    [ -e "$f" ] || continue
    link "config/autostart/$(basename "$f")" "$HOME/.config/autostart/$(basename "$f")"
done

# Cyber-Hub user service (the dashboard reads both Obsidian vaults).
link "config/systemd/user/cyberpunk-hub.service" "$HOME/.config/systemd/user/cyberpunk-hub.service"
mkdir -p "$HOME/.config/systemd/user/cyberpunk-hub.service.d"
NODE_BIN=$(command -v node 2>/dev/null || printf '%s' /usr/bin/node)
printf '[Service]\nWorkingDirectory=%s\nExecStart=\nExecStart=%s server.js\n' \
    "$REPO/cyberpunk-hub" "$NODE_BIN" > "$HOME/.config/systemd/user/cyberpunk-hub.service.d/override.conf"

# Offline FTS5 memory index rebuild — same trick: the unit has a repo path in
# ExecStart, so a drop-in carries the real clone location.
if [ -f "$REPO/systemd/user/cyber-memory-fts.service" ]; then
    link "systemd/user/cyber-memory-fts.service" "$HOME/.config/systemd/user/cyber-memory-fts.service"
    mkdir -p "$HOME/.config/systemd/user/cyber-memory-fts.service.d"
    printf '[Service]\nExecStart=\nExecStart=%s %s --fts-only\n' \
        "$NODE_BIN" "$REPO/cyberpunk-hub/scripts/memory-index-build.mjs" \
        > "$HOME/.config/systemd/user/cyber-memory-fts.service.d/override.conf"
fi

# ── Shared learning engine (the half of the system that builds skill) ──────
# `lab` is the Arch implementation of the state contract in
# AI-OS/Tools/State/SCHEMA.md. Windows runs Tools/Scripts/lab.ps1 against the
# same append-only log, so a review on either boot reaches the other.
mkdir -p "$HOME/.local/bin"
link "bin/lab" "$HOME/.local/bin/lab"
# The cyber range CLI ships inside this repo at cyber/bin/cyberlab.
link "cyber/bin/cyberlab" "$HOME/.local/bin/cyberlab"
link "config/lab" "$HOME/.config/lab"
for u in lab-health.service lab-health.timer lab-sync.service lab-sync.timer; do
    link "systemd/user/$u" "$HOME/.config/systemd/user/$u"
done

systemctl --user daemon-reload >/dev/null 2>&1 || true
systemctl --user enable cyberpunk-hub.service >/dev/null 2>&1 || true
# 10-minute health snapshot + 15-minute dual-boot memory sync
systemctl --user enable --now lab-health.timer lab-sync.timer >/dev/null 2>&1 || true

# Obsidian vaults are their own repos, so wire them to persist work history.
wire_vault() {
    local name="$1" repo="$2" dst="$HOME/$1"
    if [ -d "$dst/.git" ]; then
        echo "ok (vault wired): $name"
        return
    fi
    if [ -n "$(ls -A "$dst" 2>/dev/null)" ]; then
        echo "skip (non-empty, not a git repo): $dst"
        return
    fi
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        gh repo clone "$repo" "$dst" >/dev/null 2>&1 && echo "cloned vault: $name" || echo "could not clone: $name"
    else
        git clone "https://github.com/$repo.git" "$dst" >/dev/null 2>&1 && echo "cloned vault: $name" || echo "could not clone: $name (auth?)"
    fi
}
wire_vault "AI-OS" "shaheerahmed-khan/AI-OS"
wire_vault "AI History Vault" "shaheerahmed-khan/AI-History-Vault"

if [ -d "$BK" ]; then
    echo "Backup of replaced files: $BK"
else
    echo "No files needed backing up."
fi
