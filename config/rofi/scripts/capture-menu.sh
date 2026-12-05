#!/usr/bin/env bash
# Quick capture → straight into the vault that everything else reads.
#
# This used to append to ~/.local/share/insights/inbox.md, a file nothing loaded,
# which is how a capture hotkey ends up capturing nothing for three months.
# Now it writes to today's AI-OS daily log (the trail `lab logs` scores) and
# notifies what happened, so the note is never orphaned.

set -uo pipefail

vault="${AI_OS_VAULT:-$HOME/AI-OS}"
[ -d "$vault" ] || { notify-send -u critical -a Capture "Vault not found" "$vault"; exit 1; }

rofi_dir="$HOME/.config/rofi"
log_dir="$vault/06 - Daily Logs"
mkdir -p "$log_dir"
today="$(date +%Y-%m-%d)"
log="$log_dir/$today.md"

thought=$(rofi -dmenu -theme "$rofi_dir/clipboard-menu.rasi" -p "💡 Capture → vault")
[ -n "${thought:-}" ] || exit 0

if [ ! -f "$log" ]; then
    cat > "$log" <<EOF
---
title: Daily Log $today
date: $today
tags: [dailylog, practice]
---

# 📅 Daily Log — $today

## 💡 Captured
EOF
fi

# group captures under one heading per day
grep -q '^## 💡 Captured' "$log" || printf '\n## 💡 Captured\n' >> "$log"
printf -- '- **`%s`** %s\n' "$(date +%H:%M)" "$thought" >> "$log"

if command -v dunstify >/dev/null 2>&1; then
    dunstify -a Capture -i dialog-information "Captured → $today.md" "$thought"
else
    notify-send -a Capture "Captured → $today.md" "$thought"
fi
