#!/usr/bin/env bash
# Deep-work sprint: 25 minutes, then it asks what you actually did and writes it
# into the vault. The old bind only fired a notification, so the "reflection
# logger" the manual promised never existed.

set -uo pipefail

vault="${AI_OS_VAULT:-$HOME/AI-OS}"
rofi_dir="$HOME/.config/rofi"
log_dir="$vault/06 - Daily Logs"
mkdir -p "$log_dir"
today="$(date +%Y-%m-%d)"
log="$log_dir/$today.md"
minutes="${1:-25}"

focus=$(rofi -dmenu -theme "$rofi_dir/clipboard-menu.rasi" -p "🎯 Focus ($minutes min) — what exactly?")
[ -n "${focus:-}" ] || exit 0

notify-send -a Focus "Focus started" "$focus · $minutes min"
sleep $((minutes * 60))
notify-send -a Focus -u critical "Time is up" "What did you actually produce?"

did=$(rofi -dmenu -theme "$rofi_dir/clipboard-menu.rasi" -p "✅ What did you produce? (blank = nothing)")
[ -n "${did:-}" ] || did="nothing — no artifact"

if [ ! -f "$log" ]; then
    printf -- '---\ntitle: Daily Log %s\ndate: %s\ntags: [dailylog, practice]\n---\n\n# 📅 Daily Log — %s\n' \
        "$today" "$today" "$today" > "$log"
fi

grep -q '^## 🎯 Focus Sessions' "$log" || printf '\n## 🎯 Focus Sessions\n' >> "$log"
printf -- '- **`%s`** %s min · focused on: %s · produced: %s\n' \
    "$(date +%H:%M)" "$minutes" "$focus" "$did" >> "$log"
notify-send -a Focus "Logged" "$today.md"
